#version 440
// Жива сценка теми в боковій панелі (Scene.qml): небо за справжнім часом, неонове місто, нічні гори, траса, бар.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o scene.frag.qsb scene.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;
    vec2 mouse;      // px
    float style;
    float r;
    float t;         // час, с (у трасі — пройдений шлях)
    float hov;
    float act;       // 1 → 0 після кліку
    float alt;       // висота сонця −1…1
    float az;        // де воно між сходом і заходом 0…1
    float ph;        // фаза місяця 0…1
    float seed;
    vec4 c1;
    vec4 c2;
};
float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return 0.5 * vn(p) + 0.27 * vn(p * 2.1 + 7.0) + 0.14 * vn(p * 4.3 + 3.0) + 0.09 * vn(p * 8.9); }
float box(vec2 p, vec2 b, float q) { vec2 d = abs(p) - b + q; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - q; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 v = b - a, w = p - a; return length(w - v * clamp(dot(w, v) / dot(v, v), 0.0, 1.0)); }
vec3 stars(vec2 p, float g) { vec2 k = floor(p / g); float h = h2(k + 2.0); vec2 o = (vec2(h2(k + 3.1), h2(k + 7.7)) - 0.5) * g * 0.7; return vec3(step(0.70, h) * exp(-pow(length(fract(p / g) * g - g * 0.5 - o) / (0.6 + 0.5 * h), 2.0)) * (0.55 + 0.45 * sin(t * (1.0 + 2.0 * h) + h * 60.0))); }
void main() {
    vec2 p = qt_TexCoord0 * sz; float H = sz.y, x = p.x / sz.x, y = p.y / H, e = sz.x / H; vec2 u = vec2(x * e, y);
    vec2 M = mouse; vec3 c;
    if (style < 0.5) {                                                                // небо
        float day = smoothstep(-0.10, 0.28, alt), dusk = exp(-pow((alt - 0.03) / 0.16, 2.0));
        c = mix(mix(vec3(0.05, 0.08, 0.20), vec3(0.16, 0.21, 0.42), y), mix(vec3(0.28, 0.56, 0.93), vec3(0.72, 0.88, 1.0), y), day);
        c = mix(c, mix(vec3(0.42, 0.40, 0.72), vec3(1.0, 0.66, 0.48), smoothstep(0.1, 0.95, y)), dusk * 0.85);
        c += stars(p, 21.0) * (1.0 - day) * (1.0 - dusk * 0.7);
        vec2 s = vec2(mix(0.36, 0.84, az) * e, alt > -0.05 ? 0.95 - 0.72 * clamp(alt * 1.5, 0.0, 1.0) : 0.34); float l = length(u - s);
        if (alt > -0.05) c = mix(c, vec3(1.0, 0.96, 0.82), 1.0 - smoothstep(0.125, 0.14, l)) + vec3(1.0, 0.72, 0.42) * 0.42 * exp(-l * 3.4);
        else { float L = length(u - s), k = smoothstep(0.0, 0.012, length(u - s - vec2(cos(6.2832 * ph) * 0.13 * sign(0.5 - ph), 0.0)) - 0.13); c = mix(c, vec3(0.94, 0.95, 1.0), (1.0 - smoothstep(0.125, 0.14, L)) * k) + vec3(0.5, 0.6, 0.9) * 0.16 * exp(-L * 4.0); }
        float gust = t * 0.10 + (1.0 - act) * 0.0; vec3 lit = mix(vec3(0.50, 0.56, 0.78), vec3(1.0), day); lit = mix(lit, vec3(1.0, 0.80, 0.74), dusk * 0.7);
        for (int i = 0; i < 3; i++) { float f = float(i), k = 1.0 - f * 0.22; vec2 q = vec2(u.x * k + gust * (0.6 + f * 0.5) + f * 5.3 + seed - (M.x / sz.x - 0.5) * 0.10 * hov * (f + 1.0), u.y * (1.7 + f * 0.3) + f * 2.0);
            float n = fbm(q * 1.5), m = smoothstep(0.50, 0.68, n + (y - 0.55) * (0.24 + 0.12 * f)); c = mix(c, mix(lit * 0.80, lit, smoothstep(0.42, 0.80, fbm(q * 1.5 + vec2(0.0, 0.22)) + 0.12)), m * (0.50 + 0.18 * f)); }
    } else if (style < 2.5) {                                                         // неонове місто під дощем
        c = mix(vec3(0.05, 0.02, 0.13), mix(c2.rgb, c1.rgb, 0.2) * 0.42, pow(y, 1.6)); c += vec3(0.55, 0.62, 1.0) * act * act * (0.5 + 0.5 * step(0.5, h1(floor(t * 30.0)))) * 0.75;
        float gr = H - 13.0; vec2 P = p; bool wet = p.y > gr; if (wet) P = vec2(p.x + 1.6 * sin(p.y * 1.7 + t * 3.0), 2.0 * gr - p.y);
        vec3 b = c;
        for (int i = 0; i < 2; i++) { float f = float(i), w = i == 0 ? 25.0 : 37.0, X = P.x + f * 11.0, k = floor(X / w), hh = (i == 0 ? 0.42 : 0.18) * H + h1(k + 5.0 + f * 9.0) * H * (i == 0 ? 0.44 : 0.40), top = gr - hh, fx = fract(X / w) * w;
            float in_ = step(top, P.y) * step(1.0, fx) * step(fx, w - 1.0);
            vec3 wall = i == 0 ? vec3(0.10, 0.05, 0.20) : vec3(0.045, 0.02, 0.10); vec2 g = vec2(fx - 4.0, P.y - top - 5.0) / vec2(6.0, 7.0), wi = floor(g), wf = fract(g);
            float ok = step(0.0, g.x) * step(g.x, (w - 7.0) / 6.0) * step(0.0, g.y) * step(wf.x, 0.55) * step(wf.y, 0.55), h = h2(wi + k * 3.7 + f + floor(seed)), nr = exp(-dot(P - M, P - M) / 900.0) * hov;
            vec3 wc = mix(mix(c1.rgb, c2.rgb, step(0.5, h1(k + wi.y))), vec3(1.0, 0.84, 0.55), step(0.72, h));
            wall += wc * ok * (step(0.62, h) * (0.75 + 0.25 * sin(t * (0.5 + h) * 2.0 + h * 50.0)) + nr) * (i == 0 ? 0.55 : 1.0);
            if (i == 1 && h1(k + 2.0) > 0.45) wall += mix(c1.rgb, c2.rgb, h1(k)) * (exp(-abs(P.y - top) / 1.0) + 0.35 * exp(-abs(P.y - top) / 5.0)) * step(0.06, h1(floor(t * 9.0) + k));
            b = mix(b, wall, in_); }
        c = wet ? b * 0.52 + mix(c1.rgb, c2.rgb, x) * 0.05 : b;
        for (int i = 0; i < 2; i++) { float f = float(i); vec2 q = vec2(p.x + p.y * 0.16, p.y - t * (300.0 + 130.0 * f)); float k = floor(q.x / (5.0 + 4.0 * f)); q.y += h1(k + f * 31.0) * 400.0; c += vec3(0.65, 0.75, 1.0) * step(0.93, fract(q.y / (84.0 + 60.0 * h1(k)))) * (1.0 - smoothstep(0.25, 0.9, abs(fract(q.x / (5.0 + 4.0 * f)) - 0.5) * (5.0 + 4.0 * f))) * (0.20 + 0.14 * f); }
        if (act > 0.35) { float X = seed * 37.0; X = mix(0.15, 0.85, fract(X)) * sz.x; float j = p.y / 11.0, a = (h1(floor(j) + seed) - 0.5) * 22.0, bb = (h1(floor(j) + 1.0 + seed) - 0.5) * 22.0, dx = abs(p.x - X - mix(a, bb, fract(j))); c += vec3(0.85, 0.92, 1.0) * (exp(-dx / 0.8) + 0.35 * exp(-dx / 7.0)) * step(y, 0.62) * act; }
    } else if (style < 3.5) {                                                         // гори вночі
        c = mix(vec3(0.02, 0.035, 0.10), vec3(0.13, 0.19, 0.40), pow(y, 1.3)); float mw = fbm(vec2(u.x * 1.1 + u.y * 1.4, u.y * 2.2 - u.x * 0.8) + 3.0); c += c2.rgb * 0.20 * smoothstep(0.42, 0.78, mw) * (1.0 - y);
        c += stars(p, 13.0) * 0.8 + stars(p + 5.0, 24.0) * (1.0 + 0.8 * hov);
        vec2 s = vec2(e - 1.05, 0.36); float R = 0.185, L = length(u - s); vec2 q = (u - s) / R;
        if (L < R + 0.01) { float w = sqrt(max(0.0, 1.0 - q.y * q.y)), k = cos(6.2832 * ph), lm = ph < 0.5 ? smoothstep(-0.06, 0.06, q.x - k * w) : smoothstep(-0.06, 0.06, -k * w - q.x), cr = 0.80 + 0.24 * vn(q * 2.6 + 9.0) - 0.16 * smoothstep(0.55, 0.75, vn(q * 3.1 + 1.0)); c = mix(c, vec3(0.93, 0.94, 1.0) * mix(0.26, cr, lm), (1.0 - smoothstep(R - 0.012, R + 0.004, L)) * mix(0.42, 1.0, lm)); }
        c += c1.rgb * 0.20 * exp(-max(L - R, 0.0) * 5.0) * abs(sin(3.1416 * ph)) * step(R, L);
        if (act > 0.0) { float k = 1.0 - act; vec2 A = vec2(mix(0.15, 0.55, fract(seed * 13.0)) * e, 0.04) + vec2(1.9, 0.62) * k * 1.3, B = A - vec2(0.75, 0.245) * min(k * 3.0, 1.0); float dd = seg(u, A, B), al = clamp(dot(u - B, A - B) / max(dot(A - B, A - B), 1e-4), 0.0, 1.0); c += vec3(0.9, 0.95, 1.0) * exp(-dd * 95.0) * al * al * smoothstep(0.0, 0.25, act) * 1.6; }
        float mx = (M.x / sz.x - 0.5) * hov;
        for (int i = 0; i < 3; i++) { float f = float(i), X = u.x * (1.5 + f * 0.8) + f * 4.7 + mx * 0.10 * (f + 1.0), n = 0.0, a = 0.5, w = 1.0; for (int k = 0; k < 4; k++) { n += a * abs(vn(vec2(X * w, f * 9.0)) * 2.0 - 1.0); w *= 2.1; a *= 0.48; }
            float top = 0.92 - (0.58 - 0.17 * f) * (1.05 - n) + 0.04 * f, m = smoothstep(-0.008, 0.008, y - top); vec3 g = mix(vec3(0.17, 0.24, 0.44), vec3(0.025, 0.045, 0.10), f / 2.0); float snow = i < 2 ? smoothstep(0.10, 0.0, y - top) * smoothstep(0.62, 0.40, top) : 0.0;
            c = mix(c, g + vec3(0.55, 0.65, 0.90) * snow * 0.75 + c1.rgb * 0.10 * smoothstep(0.30, 0.0, y - top) * (1.0 - f * 0.4), m); c = mix(c, vec3(0.22, 0.30, 0.52), 0.18 * (1.0 - f * 0.45) * smoothstep(0.72, 1.0, y) * vn(vec2(u.x * 2.0 - t * 0.09 * (f + 1.0), y * 5.0))); }
    } else if (style < 4.5) {                                                         // нічна траса
        float hz = 0.50; c = mix(vec3(0.07, 0.02, 0.17), mix(c1.rgb, vec3(0.35, 0.05, 0.40), 0.55), pow(y / hz, 1.7)); c += stars(p, 17.0) * (1.0 - y / hz) * step(y, hz);
        vec2 s = vec2(0.5 * e, hz - 0.03); float l = length(u - s); vec3 sun = mix(c2.rgb, c1.rgb, smoothstep(hz - 0.42, hz, y)); float cutl = step(0.5 - 0.40 * clamp((y - hz + 0.32) / 0.32, 0.0, 1.0), abs(fract((y - hz) * 15.0) - 0.5) + 0.0); cutl = y < hz - 0.30 ? 1.0 : 1.0 - step(abs(fract((y - hz) * 15.0) - 0.5), 0.30 * (y - hz + 0.30) / 0.30);
        c += c1.rgb * 0.42 * exp(-max(l - 0.40, 0.0) * 4.2) * step(y, hz); c = mix(c, sun, (1.0 - smoothstep(0.392, 0.404, l)) * cutl * step(y, hz));
        float mt = hz - 0.20 * abs(vn(vec2(u.x * 2.6, 3.0)) * 0.7 + 0.5 * vn(vec2(u.x * 6.1, 8.0))) * smoothstep(0.30, 1.0, abs(x - 0.5) * 2.0); c = mix(c, vec3(0.09, 0.03, 0.20) + c1.rgb * 0.5 * exp(-(y - mt) * H / 1.2), step(mt, y) * step(y, hz));
        if (y > hz) { float z = 0.10 / (y - hz + 0.012), st = (M.x / sz.x - 0.5) * hov, X = (x - 0.5 + st * 0.10 * (z - 0.3)) * e * z * 6.0; vec3 g = vec3(0.055, 0.015, 0.12);
            float road = 1.0 - smoothstep(1.50, 1.56, abs(X)), aa = z * 0.05 + 0.02, gx = 1.0 - smoothstep(0.0, aa * 1.8, abs(fract(X * 0.62 + 0.5) - 0.5)), gy = 1.0 - smoothstep(0.0, 0.05 + z * 0.10, abs(fract(z * 5.0 + t * 2.0) - 0.5) - 0.0);
            c = g + mix(c1.rgb, c2.rgb, x) * (max(gx, gy) * 0.75) * (1.0 - road) * clamp((y - hz) * 7.0, 0.0, 1.0) + c1.rgb * 0.45 * exp(-(y - hz) * 16.0);
            c = mix(c, vec3(0.045, 0.02, 0.09), road * 0.9); c += vec3(1.0, 0.9, 0.95) * road * (1.0 - smoothstep(0.045, 0.07, abs(X))) * step(0.5, fract(z * 2.5 + t)) * 0.8 * smoothstep(0.10, 0.24, y - hz); c += vec3(0.25, 0.9, 1.0) * exp(-pow((abs(X) - 1.53) / 0.06, 2.0)); }
        vec2 k = p - vec2(mix(0.5 * sz.x, clamp(M.x, sz.x * 0.36, sz.x * 0.64), hov), H - 17.0 + 0.5 * sin(t * 9.0)); float bd = min(box(k, vec2(21.0, 6.5), 3.0), box(k + vec2(0.0, 9.0), vec2(14.0 - 0.25 * (k.y + 9.0) * -1.0, 5.0), 3.5));       // авто ззаду
        c = mix(c, vec3(0.0), 0.6 * exp(-pow(length((k - vec2(0.0, 9.0)) / vec2(24.0, 4.0)), 4.0)));
        c = mix(c, vec3(0.055, 0.03, 0.10) + mix(c1.rgb, c2.rgb, 0.4) * 0.60 * exp(-pow((bd + 0.8) / 0.8, 2.0)) + vec3(0.30, 0.16, 0.42) * step(box(k + vec2(0.0, 9.5), vec2(11.0, 3.0), 2.0), 0.0), clamp(0.5 - bd, 0.0, 1.0));
        float tl = min(box(k - vec2(-13.0, -1.0), vec2(5.5, 1.5), 1.0), box(k - vec2(13.0, -1.0), vec2(5.5, 1.5), 1.0)); c += vec3(1.0, 0.10, 0.22) * (clamp(0.5 - tl, 0.0, 1.0) + (0.40 + 0.5 * act) * exp(-max(tl, 0.0) / 4.5));
        c *= 0.94 + 0.06 * cos(p.y * 2.0944);
    } else {                                                                          // бар «Пандемоніум»
        float fl = 0.90 + 0.06 * sin(t * 2.1) + 0.04 * sin(t * 5.7); c = mix(c1.rgb, c2.rgb, x) * (0.34 + 0.26 * exp(-pow((x - 0.42) * 2.3, 2.0))) * fl;
        for (int i = 0; i < 2; i++) { float f = float(i), base = H * (0.40 + 0.38 * f), w = 15.0; float X = p.x + f * 6.0 + (M.x / sz.x - 0.5) * 5.0 * hov, k = floor(X / w), h = h1(k + f * 17.0 + 3.0); vec2 q = vec2(fract(X / w) * w - w * 0.5, base - p.y); float bh = 13.0 + 9.0 * h, bw = 4.3 + 1.6 * h1(k + 8.0);
            float bd = min(box(q - vec2(0.0, bh * 0.5), vec2(bw, bh * 0.5), 2.0), box(q - vec2(0.0, bh + 4.0), vec2(1.6, 5.0), 0.8)); float on = step(0.16, h1(k + 21.0 + f)); float nr = exp(-dot(p - M, p - M) / 1000.0) * hov;
            vec3 gl = mix(vec3(0.10, 0.02, 0.09), mix(c1.rgb, h > 0.66 ? vec3(0.45, 0.95, 0.60) : c2.rgb, h1(k + 4.0)) * (0.42 + 0.5 * nr), smoothstep(-3.2, 0.0, -abs(q.x - 1.0))); c = mix(c, gl, clamp(0.5 - bd, 0.0, 1.0) * on);
            c = mix(c, vec3(0.055, 0.01, 0.05), 1.0 - smoothstep(1.5, 2.2, abs(p.y - base - 1.8))); }
        if (y > 0.82) { float z = (y - 0.82) / 0.18, X = (x - 0.5) / (0.55 + z * 0.75); float ck = mod(floor(X * 26.0) + floor(2.2 / (z + 0.55)), 2.0); c = mix(vec3(0.07, 0.015, 0.06), mix(c1.rgb, vec3(1.0), 0.25) * 0.55, ck * 0.75); }
        c *= 1.0 - 0.55 * pow(abs(x - 0.45) * 1.7, 2.0); vec2 b = floor(p / 46.0); float hb = h2(b + 4.0); vec2 o = (vec2(h2(b), h2(b + 9.0)) - 0.5) * 26.0; o.y += 5.0 * sin(t * 0.7 + hb * 9.0); c += mix(c1.rgb, vec3(1.0), 0.3) * step(0.55, hb) * (1.0 - smoothstep(4.0 + 3.0 * hb, 6.0 + 3.0 * hb, length(fract(p / 46.0) * 46.0 - 23.0 - o))) * 0.12;
    }
    float d = box(p - sz * 0.5, sz * 0.5 - 0.5, r), m = clamp(0.5 - d, 0.0, 1.0);
    c += vec3(1.0) * 0.14 * exp(-pow((d + 1.0) / 0.8, 2.0));
    fragColor = vec4(clamp(c, 0.0, 1.0) * m, m) * qt_Opacity;
}
