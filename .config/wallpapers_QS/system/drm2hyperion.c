// drm2hyperion — compositor-independent KMS/DRM screen grabber for Hyperion.
// Reads the scanout framebuffer (any tiling/modifier), downsizes it ON THE GPU
// to a tiny image and sends it to Hyperion via the JSON API (port 19444).
// No Wayland/X11 protocol, no screencast indicator, works under KWin, Hyprland, Sway, GNOME...
//
// Build:
//   gcc -O2 -o drm2hyperion drm2hyperion.c $(pkg-config --cflags --libs libdrm gbm egl glesv2)
// Needs CAP_SYS_ADMIN (to read the framebuffer handle):
//   sudo setcap cap_sys_admin+ep ./drm2hyperion
// Run:
//   ./drm2hyperion [-c /dev/dri/card1] [-r /dev/dri/renderD128] [-w 96] [-h 54] [-f 30] [-F]
//   -F flips the image vertically if it ends up upside down.
//
// 2026-12: економний і без «застиглих» кольорів —
//   * екран не змінився (той самий кадр) — нічого не захоплюємо й не шлемо;
//   * екран вимкнено / сон — джерело знімається, стрічка гасне, а не світить останнім кадром;
//   * при зупинці джерело теж знімається; Hyperion перезапустився — підключаємось знову без навантаження.

#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>

#include <xf86drm.h>
#include <xf86drmMode.h>
#include <drm_fourcc.h>
#include <gbm.h>
#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <GLES2/gl2ext.h>

static volatile sig_atomic_t g_stop = 0;
static void on_sig(int s) { (void)s; g_stop = 1; }

static const char *card_path = "/dev/dri/card1";
static const char *render_path = "/dev/dri/renderD128";
static int OW = 96, OH = 54, FPS = 30, FLIP = 0, PRIO = 50;
static const char *host = "127.0.0.1";
static int port = 19444;

/* ---------- base64 ---------- */
static size_t b64(const uint8_t *in, size_t n, char *out) {
    static const char t[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    size_t o = 0, i = 0;
    for (; i + 2 < n; i += 3) {
        uint32_t v = in[i] << 16 | in[i + 1] << 8 | in[i + 2];
        out[o++] = t[v >> 18]; out[o++] = t[(v >> 12) & 63]; out[o++] = t[(v >> 6) & 63]; out[o++] = t[v & 63];
    }
    if (i + 1 == n) {
        uint32_t v = in[i] << 16;
        out[o++] = t[v >> 18]; out[o++] = t[(v >> 12) & 63]; out[o++] = '='; out[o++] = '=';
    } else if (i + 2 == n) {
        uint32_t v = in[i] << 16 | in[i + 1] << 8;
        out[o++] = t[v >> 18]; out[o++] = t[(v >> 12) & 63]; out[o++] = t[(v >> 6) & 63]; out[o++] = '=';
    }
    out[o] = 0;
    return o;
}

/* ---------- DRM: find the primary plane that is currently scanning out ---------- */
static uint32_t g_plane = 0;                       /* знайдену площину пам'ятаємо: перебір усіх щокадру коштував більше за саме захоплення */
static uint32_t scan_fb(int fd);
static uint32_t find_fb(int fd) {
    if (g_plane) {
        drmModePlanePtr p = drmModeGetPlane(fd, g_plane);
        uint32_t fb = p && p->crtc_id ? p->fb_id : 0;
        if (p) drmModeFreePlane(p);
        if (fb) return fb;
        g_plane = 0;
    }
    return scan_fb(fd);
}
static uint32_t scan_fb(int fd) {
    drmModePlaneResPtr pr = drmModeGetPlaneResources(fd);
    if (!pr) return 0;
    uint32_t fb = 0;
    for (uint32_t i = 0; i < pr->count_planes && !fb; i++) {
        drmModePlanePtr p = drmModeGetPlane(fd, pr->planes[i]);
        if (!p) continue;
        if (p->fb_id && p->crtc_id) {
            drmModeObjectPropertiesPtr props = drmModeObjectGetProperties(fd, p->plane_id, DRM_MODE_OBJECT_PLANE);
            if (props) {
                for (uint32_t k = 0; k < props->count_props; k++) {
                    drmModePropertyPtr pp = drmModeGetProperty(fd, props->props[k]);
                    if (pp && !strcmp(pp->name, "type") && props->prop_values[k] == DRM_PLANE_TYPE_PRIMARY)
                        { fb = p->fb_id; g_plane = p->plane_id; }
                    if (pp) drmModeFreeProperty(pp);
                }
                drmModeFreeObjectProperties(props);
            }
        }
        drmModeFreePlane(p);
    }
    drmModeFreePlaneResources(pr);
    return fb;
}

/* ---------- EGL / GLES ---------- */
static PFNEGLCREATEIMAGEKHRPROC pCreateImage;
static PFNEGLDESTROYIMAGEKHRPROC pDestroyImage;
static PFNGLEGLIMAGETARGETTEXTURE2DOESPROC pImageTarget;

static GLuint compile(GLenum type, const char *src) {
    GLuint s = glCreateShader(type);
    glShaderSource(s, 1, &src, NULL);
    glCompileShader(s);
    GLint ok = 0; glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) { char log[1024]; glGetShaderInfoLog(s, sizeof log, NULL, log); fprintf(stderr, "shader: %s\n", log); exit(1); }
    return s;
}

static const char *VS =
    "attribute vec2 p; varying vec2 uv;"
    "void main(){ uv = p*0.5+0.5; gl_Position = vec4(p,0.0,1.0); }";
static const char *FS =
    "#extension GL_OES_EGL_image_external : require\n"
    "precision highp float;\n"
    "uniform samplerExternalOES tex; uniform vec2 texel; varying vec2 uv;\n"
    "#define N 8\n"
    "void main(){ vec3 a = vec3(0.0);\n"
    " for(int j=0;j<N;j++) for(int i=0;i<N;i++){\n"
    "  vec2 o = (vec2(float(i),float(j))+0.5)/float(N)-0.5;\n"
    "  a += texture2D(tex, uv + o*texel).rgb; }\n"
    " gl_FragColor = vec4(a/float(N*N), 1.0); }\n";

/* attribute names per dmabuf plane */
static const EGLint PL_FD[4]  = {EGL_DMA_BUF_PLANE0_FD_EXT, EGL_DMA_BUF_PLANE1_FD_EXT, EGL_DMA_BUF_PLANE2_FD_EXT, EGL_DMA_BUF_PLANE3_FD_EXT};
static const EGLint PL_OFF[4] = {EGL_DMA_BUF_PLANE0_OFFSET_EXT, EGL_DMA_BUF_PLANE1_OFFSET_EXT, EGL_DMA_BUF_PLANE2_OFFSET_EXT, EGL_DMA_BUF_PLANE3_OFFSET_EXT};
static const EGLint PL_PIT[4] = {EGL_DMA_BUF_PLANE0_PITCH_EXT, EGL_DMA_BUF_PLANE1_PITCH_EXT, EGL_DMA_BUF_PLANE2_PITCH_EXT, EGL_DMA_BUF_PLANE3_PITCH_EXT};
static const EGLint PL_ML[4]  = {EGL_DMA_BUF_PLANE0_MODIFIER_LO_EXT, EGL_DMA_BUF_PLANE1_MODIFIER_LO_EXT, EGL_DMA_BUF_PLANE2_MODIFIER_LO_EXT, EGL_DMA_BUF_PLANE3_MODIFIER_LO_EXT};
static const EGLint PL_MH[4]  = {EGL_DMA_BUF_PLANE0_MODIFIER_HI_EXT, EGL_DMA_BUF_PLANE1_MODIFIER_HI_EXT, EGL_DMA_BUF_PLANE2_MODIFIER_HI_EXT, EGL_DMA_BUF_PLANE3_MODIFIER_HI_EXT};

/* ---------- Hyperion socket ---------- */
static int hyp_connect(void) {
    int s = socket(AF_INET, SOCK_STREAM, 0);
    struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(port)};
    inet_pton(AF_INET, host, &a.sin_addr);
    if (connect(s, (struct sockaddr *)&a, sizeof a) < 0) { close(s); return -1; }
    return s;
}

static int send_all(int s, const char *b, size_t n) {
    while (n) { ssize_t w = send(s, b, n, MSG_NOSIGNAL); if (w <= 0) return -1; b += w; n -= w; }
    return 0;
}

static double now_s(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec + t.tv_nsec / 1e9; }
static void nap(double s) { if (s <= 0) return; struct timespec t = {(time_t)s, (long)((s - (time_t)s) * 1e9)}; nanosleep(&t, NULL); }
static int hyp_clear(int s) { char b[96]; int n = snprintf(b, sizeof b, "{\"command\":\"clear\",\"priority\":%d}\n", PRIO); return s >= 0 ? send_all(s, b, n) : 0; }

int main(int argc, char **argv) {
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-c") && i + 1 < argc) card_path = argv[++i];
        else if (!strcmp(argv[i], "-r") && i + 1 < argc) render_path = argv[++i];
        else if (!strcmp(argv[i], "-w") && i + 1 < argc) OW = atoi(argv[++i]);
        else if (!strcmp(argv[i], "-h") && i + 1 < argc) OH = atoi(argv[++i]);
        else if (!strcmp(argv[i], "-f") && i + 1 < argc) FPS = atoi(argv[++i]);
        else if (!strcmp(argv[i], "-F")) FLIP = 1;
        else if (!strcmp(argv[i], "-H") && i + 1 < argc) host = argv[++i];
        else if (!strcmp(argv[i], "-p") && i + 1 < argc) PRIO = atoi(argv[++i]);
        else { fprintf(stderr, "usage: %s [-c card] [-r render] [-w W] [-h H] [-f fps] [-F] [-H host] [-p prio]\n", argv[0]); return 2; }
    }
    signal(SIGINT, on_sig); signal(SIGTERM, on_sig);

    int dfd = open(card_path, O_RDWR | O_CLOEXEC);
    if (dfd < 0) { perror(card_path); return 1; }
    drmSetClientCap(dfd, DRM_CLIENT_CAP_UNIVERSAL_PLANES, 1);

    int rfd = open(render_path, O_RDWR | O_CLOEXEC);
    if (rfd < 0) { perror(render_path); return 1; }
    struct gbm_device *gbm = gbm_create_device(rfd);
    if (!gbm) { fprintf(stderr, "gbm_create_device failed\n"); return 1; }

    PFNEGLGETPLATFORMDISPLAYEXTPROC getPlat = (PFNEGLGETPLATFORMDISPLAYEXTPROC)eglGetProcAddress("eglGetPlatformDisplayEXT");
    EGLDisplay dpy = getPlat ? getPlat(EGL_PLATFORM_GBM_KHR, gbm, NULL) : eglGetDisplay((EGLNativeDisplayType)gbm);
    EGLint maj, min;
    if (!eglInitialize(dpy, &maj, &min)) { fprintf(stderr, "eglInitialize failed\n"); return 1; }
    const char *ext = eglQueryString(dpy, EGL_EXTENSIONS);
    if (!ext || !strstr(ext, "EGL_EXT_image_dma_buf_import_modifiers")) { fprintf(stderr, "EGL: no dma_buf_import_modifiers\n"); return 1; }
    eglBindAPI(EGL_OPENGL_ES_API);
    EGLint cfga[] = {EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT, EGL_SURFACE_TYPE, 0, EGL_NONE};
    EGLConfig cfg; EGLint nc = 0;
    if (!eglChooseConfig(dpy, cfga, &cfg, 1, &nc) || nc < 1) { fprintf(stderr, "eglChooseConfig failed\n"); return 1; }
    EGLint ctxa[] = {EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE};
    EGLContext ctx = eglCreateContext(dpy, cfg, EGL_NO_CONTEXT, ctxa);
    if (ctx == EGL_NO_CONTEXT || !eglMakeCurrent(dpy, EGL_NO_SURFACE, EGL_NO_SURFACE, ctx)) { fprintf(stderr, "EGL context failed (surfaceless)\n"); return 1; }

    pCreateImage = (PFNEGLCREATEIMAGEKHRPROC)eglGetProcAddress("eglCreateImageKHR");
    pDestroyImage = (PFNEGLDESTROYIMAGEKHRPROC)eglGetProcAddress("eglDestroyImageKHR");
    pImageTarget = (PFNGLEGLIMAGETARGETTEXTURE2DOESPROC)eglGetProcAddress("glEGLImageTargetTexture2DOES");
    if (!pCreateImage || !pDestroyImage || !pImageTarget) { fprintf(stderr, "missing EGL image entry points\n"); return 1; }

    GLuint prog = glCreateProgram();
    glAttachShader(prog, compile(GL_VERTEX_SHADER, VS));
    glAttachShader(prog, compile(GL_FRAGMENT_SHADER, FS));
    glBindAttribLocation(prog, 0, "p");
    glLinkProgram(prog);
    GLint ok = 0; glGetProgramiv(prog, GL_LINK_STATUS, &ok);
    if (!ok) { fprintf(stderr, "link failed\n"); return 1; }
    glUseProgram(prog);
    GLint uTexel = glGetUniformLocation(prog, "texel");
    glUniform1i(glGetUniformLocation(prog, "tex"), 0);

    GLuint fbo, otex, itex;
    glGenTextures(1, &otex);
    glBindTexture(GL_TEXTURE_2D, otex);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, OW, OH, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, otex, 0);
    if (glCheckFramebufferStatus(GL_FRAMEBUFFER) != GL_FRAMEBUFFER_COMPLETE) { fprintf(stderr, "FBO incomplete\n"); return 1; }
    glViewport(0, 0, OW, OH);
    glGenTextures(1, &itex);

    static const GLfloat quad[] = {-1, -1, 1, -1, -1, 1, 1, 1};
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, 0, quad);

    size_t npx = (size_t)OW * OH;
    uint8_t *rgba = malloc(npx * 4), *rgb = malloc(npx * 3);
    char *json = malloc(npx * 4 + 512);
    int sock = -1;
    double interval = 1.0 / (FPS > 0 ? FPS : 30);
    uint32_t last_fb = 0;
    unsigned long frames = 0, fails = 0;
    uint8_t *prev = calloc(npx, 3);
    double t_grab = 0, t_sent = 0, t_change = 0, t_conn = 0, t_ok = now_s(); int dark = 0;
    fprintf(stderr, "drm2hyperion: %s via %s -> %dx%d @%d fps -> %s:%d\n", card_path, render_path, OW, OH, FPS, host, port);

    while (!g_stop) {
        double t0 = now_s();
        uint32_t fbid = find_fb(dfd);
        if (!fbid) {                                /* екран вимкнено: погасити стрічку й перевіряти зрідка */
            if (!dark && t0 - t_ok > 0.8) {
                dark = 1; last_fb = 0;
                if (hyp_clear(sock) < 0) { close(sock); sock = -1; }
                fprintf(stderr, "екран вимкнено — стрічка погашена\n");
            }
            nap(dark ? 0.4 : interval);
            continue;
        }
        t_ok = t0;
        if (dark) { dark = 0; t_sent = 0; fprintf(stderr, "екран увімкнено\n"); }
        /* той самий буфер — на екрані нічого не змінилось; раз на 0,4 с звіряємо все одно */
        if (fbid == last_fb && t0 - t_grab < 0.4) { nap(t0 - t_change > 3 ? interval * 2 : interval); continue; }
        t_grab = t0;
        drmModeFB2Ptr fb = fbid ? drmModeGetFB2(dfd, fbid) : NULL;
        int dma[4] = {-1, -1, -1, -1};
        EGLImageKHR img = EGL_NO_IMAGE_KHR;
        int good = 0;

        if (fb && fb->handles[0]) {
            EGLint a[64]; int n = 0;
            a[n++] = EGL_WIDTH; a[n++] = fb->width;
            a[n++] = EGL_HEIGHT; a[n++] = fb->height;
            a[n++] = EGL_LINUX_DRM_FOURCC_EXT; a[n++] = fb->pixel_format;
            for (int i = 0; i < 4 && fb->handles[i]; i++) {
                if (drmPrimeHandleToFD(dfd, fb->handles[i], DRM_CLOEXEC | O_RDONLY, &dma[i]) < 0) break;
                a[n++] = PL_FD[i];  a[n++] = dma[i];
                a[n++] = PL_OFF[i]; a[n++] = fb->offsets[i];
                a[n++] = PL_PIT[i]; a[n++] = fb->pitches[i];
                if (fb->modifier != DRM_FORMAT_MOD_INVALID && (fb->flags & DRM_MODE_FB_MODIFIERS)) {
                    a[n++] = PL_ML[i]; a[n++] = (EGLint)(fb->modifier & 0xffffffff);
                    a[n++] = PL_MH[i]; a[n++] = (EGLint)(fb->modifier >> 32);
                }
            }
            a[n++] = EGL_NONE;
            img = pCreateImage(dpy, EGL_NO_CONTEXT, EGL_LINUX_DMA_BUF_EXT, NULL, a);
            if (img != EGL_NO_IMAGE_KHR) {
                glActiveTexture(GL_TEXTURE0);
                glBindTexture(GL_TEXTURE_EXTERNAL_OES, itex);
                glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
                glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
                glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
                glTexParameteri(GL_TEXTURE_EXTERNAL_OES, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
                pImageTarget(GL_TEXTURE_EXTERNAL_OES, (GLeglImageOES)img);
                glUniform2f(uTexel, 1.0f / OW, 1.0f / OH);
                glBindFramebuffer(GL_FRAMEBUFFER, fbo);
                glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
                glReadPixels(0, 0, OW, OH, GL_RGBA, GL_UNSIGNED_BYTE, rgba);
                good = glGetError() == GL_NO_ERROR;
            }
        } else if (fb && !fb->handles[0] && frames == 0 && fails == 0) {
            fprintf(stderr, "no framebuffer handle: missing CAP_SYS_ADMIN? run: sudo setcap cap_sys_admin+ep %s\n", argv[0]);
        }

        if (img != EGL_NO_IMAGE_KHR) pDestroyImage(dpy, img);
        if (fb) {
            uint32_t seen[4] = {0};
            for (int i = 0; i < 4; i++) {
                if (dma[i] >= 0) close(dma[i]);
                if (fb->handles[i]) {
                    int dup = 0;
                    for (int k = 0; k < i; k++) if (seen[k] == fb->handles[i]) dup = 1;
                    if (!dup) drmCloseBufferHandle(dfd, fb->handles[i]);
                    seen[i] = fb->handles[i];
                }
            }
            drmModeFreeFB2(fb);
        }
        last_fb = good ? fbid : 0;

        if (good) {
            for (int y = 0; y < OH; y++) {
                int sy = FLIP ? OH - 1 - y : y;
                for (int x = 0; x < OW; x++) {
                    const uint8_t *s = rgba + ((size_t)sy * OW + x) * 4;
                    uint8_t *d = rgb + ((size_t)y * OW + x) * 3;
                    d[0] = s[0]; d[1] = s[1]; d[2] = s[2];
                }
            }
            int diff = 0;                            /* помітна зміна хоч десь */
            for (size_t i = 0; i < npx * 3; i++) { int e = rgb[i] - prev[i]; if (e > 2 || e < -2) { diff = 1; break; } }
            if (diff) { t_change = t0; memcpy(prev, rgb, npx * 3); }
            if (sock < 0 && t0 - t_conn > 1.0) { t_conn = t0; sock = hyp_connect(); t_sent = 0; }
            if (sock >= 0 && (diff || t0 - t_sent > 2.0)) {
                t_sent = t0;
                int h = snprintf(json, 512, "{\"command\":\"image\",\"priority\":%d,\"origin\":\"drm2hyperion\",\"imagewidth\":%d,\"imageheight\":%d,\"imagedata\":\"", PRIO, OW, OH);
                size_t o = h + b64(rgb, npx * 3, json + h);
                json[o++] = '"'; json[o++] = '}'; json[o++] = '\n';
                if (send_all(sock, json, o) < 0) { close(sock); sock = -1; }
                char junk[4096];
                ssize_t jn = 0; while (sock >= 0 && (jn = recv(sock, junk, sizeof junk, MSG_DONTWAIT)) > 0) {}
                if (sock >= 0 && jn == 0) { close(sock); sock = -1; }      /* Hyperion закрився */
            }
            frames++;
        } else {
            fails++;
            if (fails == 1 || fails % 2000 == 0) fprintf(stderr, "grab failed (count %lu): fb=%u\n", fails, fbid);
            nap(0.2);
        }

        nap(interval - (now_s() - t0));
    }
    hyp_clear(sock);
    if (sock >= 0) close(sock);
    return 0;
}
