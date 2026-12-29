#version 440
// Плитки (kind 0), повзунки (1) і хвиля плеєра (2) у матеріалі теми.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o tile.frag.qsb tile.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;
    vec2 mouse;
    float r;
    float style;
    float kind;
    float on;        // 0…1 — увімкнено (анімується)
    float hov;       // 0…1 — курсор над елементом
    float t;         // час, с
    float frac;      // заповнення повзунка / позиція треку
    float amp;       // висота хвилі плеєра, px
    float seed;
    vec4 c1;
    vec4 c2;
    vec4 base;       // тло вимкненої плитки
    vec4 ink;        // колір тексту теми
};
float h1(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float h2(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float box(vec2 p, vec2 b, float q) { vec2 d = abs(p) - b + q; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - q; }
float ridge(float x, float s) { return 0.5 + 0.30 * sin(x * 0.045 + s) + 0.17 * sin(x * 0.11 + s * 2.3) + 0.08 * abs(sin(x * 0.27 + s * 4.1)); }
vec4 over(vec4 a, vec4 b) { return b + a * (1.0 - b.a); }          // b поверх a (обидва premultiplied)
vec4 pm(vec3 c, float a) { return vec4(c * a, a); }
void main() {
    vec2 p = qt_TexCoord0 * sz;
    float q = min(r, min(sz.x, sz.y) * 0.5), d = box(p - sz * 0.5, sz * 0.5 - 0.5, q), m = clamp(0.5 - d, 0.0, 1.0);
    float x = p.x / sz.x, y = p.y / sz.y, near = exp(-dot(p - mouse, p - mouse) / 1500.0) * hov;
    vec4 c = vec4(0.0);

    if (kind > 1.5) {                                                                 // ── хвиля плеєра
        float X = frac * (sz.x - 8.0) + 3.0, mid = sz.y * 0.5, k = min(1.0, max(p.x - 3.0, 0.0) / 14.0) * clamp((X - p.x) / 10.0 + 0.4, 0.0, 1.0);
        float w = style > 3.5 && style < 4.5 ? (fract((p.x - t * 38.0) / 50.0) < 0.5 ? 1.0 : -1.0) * 0.8 : sin(p.x / 8.0 - t * 4.83);
        float slope = style > 3.5 && style < 4.5 ? 0.0 : cos(p.x / 8.0 - t * 4.83) * amp * k / 8.0;
        float line = abs(p.y - mid - w * amp * k) / sqrt(1.0 + slope * slope);
        float L = 1.0 - smoothstep(1.5, 2.5, line), R = 1.0 - smoothstep(1.5, 2.5, abs(p.y - mid));
        if (style > 0.5 && style < 1.5) { vec2 g = vec2((fract(p.x / 6.0) - 0.5) * 6.0, p.y - mid - floor(w * amp * k / 3.0 + 0.5) * 3.0); L = 1.0 - smoothstep(1.4, 2.2, length(g)); R = 1.0 - smoothstep(0.9, 1.6, length(vec2(g.x, p.y - mid))); }
        c = p.x < X ? pm(mix(c1.rgb, c2.rgb, style > 0.5 && style < 1.5 ? 0.0 : x * 0.8), L) : pm(ink.rgb, 0.18 * R);
        if (style > 1.5 && style < 2.5 && p.x < X) c += pm(c1.rgb, 0.35 * exp(-line / 3.5)) * step(0.5, L + exp(-line / 3.5));
        float kn = 1.0 - smoothstep(-0.5, 0.5, box(p - vec2(X, mid), vec2(2.5, 9.0), 2.0));
        c = over(c, pm(style > 0.5 && style < 1.5 ? vec3(0.843, 0.098, 0.129) : c1.rgb, kn));
        fragColor = c * qt_Opacity; return;
    }

    bool bar = kind > 0.5;
    float X = max(frac * sz.x, sz.y);                                                 // край заповнення повзунка
    float fd = bar ? box(p - vec2(X * 0.5, sz.y * 0.5), vec2(X, sz.y) * 0.5 - 0.5, q) : d, fm = clamp(0.5 - fd, 0.0, 1.0);
    float on_ = bar ? 1.0 : on;
    c = pm(base.rgb, base.a * (1.0 + 0.9 * hov * (bar ? 0.0 : 1.0)));
    vec3 g = mix(c1.rgb, mix(c1.rgb, c2.rgb, 0.62), smoothstep(0.25, 1.0, bar ? p.x / X : x));

    if (style < 0.5) {                                                                // Небо: скло, сонячна пляма за курсором, увімкнене — світанок
        vec4 a = pm(g, 1.0); a.rgb += vec3(1.0) * 0.10 * exp(-pow((x - fract(t * 0.16) * 1.6 + 0.3) * 7.0 + (y - 0.5) * 1.6, 2.0)) * hov;
        c = over(c, a * (bar ? fm : on_)); c += pm(vec3(1.0), 0.13 * near);
    } else if (style < 1.5) {                                                         // Nothing: плоске чорне й біле, край повзунка розсипається на крапки
        c = pm(vec3(mix(0.092, 0.13, hov)), 0.97);
        vec2 u = (fract(p / 6.0) - 0.5) * 6.0; float l = length(u), cell = (floor(p.x / 6.0) + 0.5) * 6.0;
        if (bar) {
            float rr = 2.95 * (1.0 - smoothstep(0.0, 46.0, cell - X + 20.0)), e = 1.0 - smoothstep(rr - 0.6, rr + 0.5, l);
            c = over(c, pm(vec3(0.27), 1.0 - smoothstep(0.7, 1.4, l)));
            c = over(c, pm(vec3(0.957), max(p.x < X - 20.0 ? 1.0 : 0.0, e * step(0.15, rr))));
        } else {
            float wave = length(p - vec2(sz.x * 0.5, sz.y * 0.5)) / length(sz * 0.5), rr = clamp((on * 1.9 - wave) * 4.6, 0.0, 4.4);       // біле розливається крапками від середини
            c = over(c, pm(vec3(0.957), 1.0 - smoothstep(rr - 0.7, rr + 0.4, l)) * step(0.01, on));
            c = over(c, pm(vec3(on > 0.5 ? 0.0 : 1.0), (1.0 - smoothstep(0.6, 1.3, l)) * near * (on > 0.5 ? 0.22 : 0.75)));
        }
    } else if (style < 2.5) {                                                         // Неон: трубка вимкнена / світиться; при вмиканні блимає
        float s = fract(x * 0.7 + y * 0.35 - t * 0.12), fl = on > 0.02 && on < 0.98 && !bar ? step(0.42, h1(floor(t * 24.0) + seed)) : 1.0;
        vec3 n = mix(c1.rgb, c2.rgb, 0.5 - 0.5 * cos(6.2832 * s));
        float P = bar ? on_ : on * fl, core = exp(-pow((d + 2.6) / 0.95, 2.0)), glow = exp((d + 2.6) / 9.0) * step(d, -2.6) + exp(-(d + 2.6) / 2.0) * step(-2.6, d);
        if (bar) {
            float F = exp(-pow((fd + 2.6) / 0.95, 2.0)), G = exp((fd + 2.6) / 10.0) * step(fd, 0.0);
            c = over(pm(vec3(0.03, 0.01, 0.07), 0.55), pm(n * 0.55, 0.30 * core));
            c += pm(n, (0.18 + 0.30 * G) * fm) + pm(mix(n, vec3(1.0), 0.55), 0.95 * F * fm);
        } else {
            c = pm(mix(base.rgb, vec3(0.03, 0.01, 0.07), 0.8), mix(base.a * 1.5, 0.50, P));
            c += pm(n, core * (0.24 + 0.36 * hov) * (1.0 - P)) + pm(n, (0.42 * glow + 0.10) * P) + pm(mix(n, vec3(1.0), 0.6), core * P);
        }
        c.rgb += n * 0.20 * near; c.a = clamp(c.a, 0.0, 1.0); c.rgb = min(c.rgb, vec3(1.0));
    } else if (style < 3.5) {                                                         // Гори: хребти піднімаються, над ними зорі
        float up = bar ? 1.0 : max(on, 0.55 * hov), H = sz.y * (bar ? 0.62 : 0.52);
        float a1 = smoothstep(-1.0, 1.0, p.y - sz.y + H * ridge(p.x + t * 3.0, seed) * up), a2 = smoothstep(-1.0, 1.0, p.y - sz.y + H * 0.62 * ridge(p.x * 1.3 + 40.0 + t * 6.0, seed + 2.0) * up);
        vec4 a = pm(mix(g, vec3(1.0), 0.10 * (1.0 - y)), 1.0);
        a.rgb = mix(a.rgb, mix(g, vec3(0.23, 0.33, 0.62), 0.22), a1 * 0.8); a.rgb = mix(a.rgb, mix(g, vec3(0.20, 0.27, 0.55), 0.36), a2 * 0.8);
        c = over(c, pm(c1.rgb, 0.11) * a1 * (1.0 - on_)); c = over(c, pm(c1.rgb, 0.10) * a2 * (1.0 - on_));
        c = over(c, a * (bar ? fm : on_));
        vec2 k = floor(p / 15.0); float h = h2(k + seed); vec2 o = (vec2(h2(k + 3.1), h2(k + 7.7)) - 0.5) * 9.0;
        c += pm(vec3(1.0), step(0.80, h) * exp(-pow(length(fract(p / 15.0) * 15.0 - 7.5 - o) / 0.85, 2.0)) * (0.25 + 0.55 * hov) * (0.6 + 0.4 * sin(t * 3.0 + h * 40.0)) * (1.0 - on_) * (bar ? 0.0 : 1.0));
    } else if (style < 4.5) {                                                         // Синтвейв: сонце з прорізами; повзунок — індикатор рівня з сегментів
        vec3 sun = mix(c2.rgb, c1.rgb, smoothstep(0.05, 0.95, y));
        if (bar) {
            float k = floor((p.x - 40.0) / 9.0), cx = 40.0 + (k + 0.5) * 9.0, seg = 1.0 - smoothstep(-0.5, 0.5, box(vec2(p.x - cx, p.y - sz.y * 0.5), vec2(3.2, sz.y * 0.5 - 8.0), 1.6));
            vec3 sc = mix(c1.rgb, c2.rgb, clamp((cx - 40.0) / (sz.x - 60.0), 0.0, 1.0)); float lit = step(cx, X), last = smoothstep(26.0, 0.0, X - cx) * lit;
            c = over(pm(vec3(0.05, 0.02, 0.09), 0.60), pm(mix(sc, vec3(1.0), 0.35 * last), step(0.0, k) * step(cx, sz.x - 14.0) * seg * mix(0.15, 1.0, lit)));
            c = over(c, pm(c1.rgb, 1.0 - smoothstep(12.5, 13.5, length(p - vec2(19.0, sz.y * 0.5)))));
        } else {
            float z = max(y - 0.52, 0.0), sl = smoothstep(0.44, 0.52, abs(fract((y - 0.52) * 7.0 - t * 0.35) - 0.5) + 0.5 - z * 0.62 - 0.27) * step(0.52, y);
            vec4 a = pm(sun * (1.0 - 0.16 * sl), 1.0);
            float gx = abs(fract((x - 0.5) / max(y - 0.30, 0.02) * 1.8) - 0.5), gy = abs(fract(0.9 / max(y - 0.30, 0.02) - t * 0.9) - 0.5);
            c = over(c, pm(mix(c1.rgb, c2.rgb, x), 0.55 * hov * step(0.36, y) * (y - 0.30) * (1.0 - smoothstep(0.0, 0.07, min(gx * (y - 0.1), 0.5 - gy)))));
            c = over(c, a * on_);
        }
        c.rgb *= 0.95 + 0.05 * cos(p.y * 2.0944);
        c = over(c, pm(mix(c1.rgb, vec3(0.2, 0.85, 1.0), step(0.5, x)), 0.45 * exp(-pow((d + 1.2) / 0.8, 2.0)) * (1.0 - 0.6 * on_)));
    } else {                                                                          // Reflux: чарка наповнюється рожевим, хвиля й бульбашки
        float lvl = bar ? 1.0 : mix(0.05 + 0.20 * hov, 1.12, on), w = 2.2 * sin(p.x * 0.07 + t * 2.6 + seed) + 1.3 * sin(p.x * 0.13 - t * 3.7);
        float top = sz.y * (1.0 - lvl) + w * (1.0 - smoothstep(0.95, 1.1, lvl)), liq = smoothstep(-0.7, 0.7, p.y - top);
        if (bar) { float e = X + 1.8 * sin(p.y * 0.26 + t * 3.2) + 1.1 * sin(p.y * 0.51 - t * 4.4) - 2.5; liq = min(smoothstep(0.7, -0.7, p.x - e), clamp(0.5 - box(p - vec2(sz.x * 0.5, sz.y * 0.5), sz * 0.5 - 0.5, q), 0.0, 1.0)); }
        vec3 dr = mix(mix(c1.rgb, vec3(1.0), 0.16), mix(c1.rgb, c2.rgb, 0.55), bar ? p.x / X : y);
        dr += 0.22 * exp(-abs(bar ? 99.0 : p.y - top) / 1.6);
        vec2 b = vec2(p.x, p.y + t * 15.0), k = floor(b / 17.0); float h = h2(k + seed); vec2 o = (vec2(h2(k + 1.7), h2(k + 5.3)) - 0.5) * 8.0;
        float l = length(fract(b / 17.0) * 17.0 - 8.5 - o), R = 1.0 + 2.3 * h2(k + 9.0), bub = step(0.62, h) * (exp(-pow((l - R) / 0.55, 2.0)) * 0.55 + 0.16 * step(l, R));
        c = over(c, pm(min(dr + bub * 0.55, 1.0), 1.0) * liq); c += pm(vec3(1.0), 0.10 * near);
    }
    fragColor = c * m * qt_Opacity;
}
