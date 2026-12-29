#version 440
// Скляна куля теми «Зоряні гори» (nshell/Globe.qml). mode: 0 — засніжена долина · 1 — багаття (заряд) · 2 — місяць · 3 — зоряні сліди (годинник)
// 4 — світанок (таймер) · 5 — падуча зоря над озером · 6 — хребти-хвилі (музика)
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o globe.frag.qsb globe.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 sz; vec2 mouse; float t; float mode; float prev; float k; float hov; float act; float seed; float bat; float chg; float hm; float sec; float tim; float ph;
    float tilt; float swirl; float spin; vec2 off; vec4 b0; vec4 b1; vec4 b2; vec4 b3; vec4 ex; vec4 c1; vec4 c2;
};
layout(binding = 1) uniform sampler2D tex;                                               // moon.png: яскравість і рельєф видимого боку, карта NASA CGI Moon Kit (суспільне надбання)
const float PI = 3.14159265;
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 3.7; a *= 0.5; } return s; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float band(float i) { i = clamp(i, 0.0, 15.0); vec4 v = i < 4.0 ? b0 : i < 8.0 ? b1 : i < 12.0 ? b2 : b3; float j = mod(floor(i), 4.0); return j < 1.0 ? v.x : j < 2.0 ? v.y : j < 3.0 ? v.z : v.w; }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
const float PX = 0.0085;                                                              // один піксель у світі кулі

vec3 stars(vec2 p, float g, float dens) { vec2 c = floor(p / g); float h = h2(c + 2.0); vec2 o = (vec2(h2(c + 3.1), h2(c + 7.7)) - 0.5) * g * 0.7; float d = length(p - (c + 0.5) * g - o);
    float b = step(1.0 - dens, h) * (0.55 + 0.45 * sin(t * (0.8 + 2.2 * h2(c + 9.0)) + h * 60.0)), r = PX * (0.55 + 0.9 * h2(c + 5.0)); return mix(vec3(0.70, 0.82, 1.0), vec3(1.0, 0.92, 0.82), h2(c + 4.0)) * b * (exp(-d * d / (r * r)) + 0.10 * exp(-d / (r * 3.0))); }
vec3 night(vec2 p) {
    vec3 c = mix(vec3(0.012, 0.022, 0.075), vec3(0.055, 0.135, 0.29), smoothstep(-1.0, 0.45, p.y));
    vec2 q = rot(0.62) * p; float m = exp(-pow((q.x - 0.10) / 0.34, 2.0)), n = fbm(q * vec2(3.2, 1.7) + 4.0), d = fbm(q * vec2(5.5, 2.6) + 11.0);
    c += m * (vec3(0.16, 0.26, 0.48) * smoothstep(0.30, 0.85, n) + vec3(0.42, 0.26, 0.40) * smoothstep(0.52, 0.95, n) * 0.55) * (1.0 - 0.65 * smoothstep(0.45, 0.75, d));
    return c + stars(p, 0.105, 0.75) + stars(p + 0.31, 0.062, 0.42) * 0.75 + stars(q + 1.7, 0.036, 0.55) * m * 0.6;
}
float peak(float x) { return 0.16 - 0.62 * exp(-abs(x - 0.06) * 2.5) - 0.13 * exp(-pow((x + 0.55) / 0.20, 2.0)) - 0.07 * exp(-pow((x - 0.66) / 0.2, 2.0)) + 0.085 * (fbm(vec2(x * 5.0, 2.0)) - 0.5) * 2.0 * smoothstep(0.0, 0.12, abs(x - 0.06) + 0.05); }
vec3 mount(vec3 c, vec2 p, vec3 lit, vec3 shade, float snow) {
    float y0 = peak(p.x), d = p.y - y0; if (d < -PX) return c;
    float X = p.x - 0.06, zz = 0.055 * sin(d * 23.0) * smoothstep(0.0, 0.25, d) + 0.05 * (vn(vec2(d * 14.0, 3.0)) - 0.5) + 0.10 * d, rt = smoothstep(-0.012, 0.012, X + zz);   // хребет зигзагом униз від вершини
    float d2 = max(0.0, p.y - peak(-0.55)); rt = max(rt, smoothstep(-0.012, 0.012, p.x + 0.55 + 0.04 * sin(d2 * 27.0) * smoothstep(0.0, 0.2, d2) + 0.12 * d2) * smoothstep(0.10, -0.06, p.x + 0.40 - 0.35 * d2) * smoothstep(0.40, 0.12, d2)); vec2 a = rot(0.95) * p, b = rot(-0.95) * p;
    float n1 = mix(fbm(a * vec2(4.2, 15.0) + 3.0), fbm(b * vec2(4.2, 15.0) + 9.0), rt), n2 = mix(fbm(a * vec2(11.0, 26.0)), fbm(b * vec2(11.0, 26.0)), rt);      // складки йдуть уздовж схилів
    float face = clamp(0.20 + 0.72 * rt + (n1 - 0.5) * 0.95, 0.0, 1.0);
    vec3 rock = mix(shade * 0.45, shade * 1.35, face) * (0.70 + 0.55 * n2);
    float s = smoothstep(-0.02, 0.07, 0.40 * snow - d * 0.92 + (n1 - 0.5) * 1.15 + (n2 - 0.5) * 0.45);
    vec3 g = mix(rock, mix(lit * 0.36, lit, face) * (0.86 + 0.26 * n2), s); g = mix(g, vec3(0.10, 0.20, 0.38), smoothstep(0.30, 0.85, d) * 0.50); return mix(c, g, smoothstep(-PX, PX, d));
}
float pine(vec2 p, float cell, float hmin, float hmax, float base, float sd) {        // смуга ялинок; повертає покриття
    float o = 0.0;
    for (int i = -1; i <= 1; i++) { float c = floor(p.x / cell) + float(i), h = mix(hmin, hmax, h1(c + sd)), X = p.x - (c + 0.5 + (h1(c + sd + 4.0) - 0.5) * 0.6) * cell, y = (p.y - base + h) / h;
        if (y > 0.0 && y < 1.15) { float tier = fract(y * 5.5), w = h * (0.05 + 0.30 * y) * (0.50 + 0.62 * tier); o = max(o, smoothstep(PX, -PX, abs(X) - (y < 0.93 ? w : h * 0.035))); } }
    return o;
}
vec3 flakes(vec2 p, float dens) {
    vec3 s = vec3(0.0); p += 0.10 * swirl * vec2(sin(p.y * 5.0 + t * 3.1), cos(p.x * 5.5 - t * 2.7)); p = rot(0.9 * swirl * sin(spin * 0.8) * (1.0 - dot(p, p) * 0.5)) * p;
    for (int i = 0; i < 4; i++) { float f = float(i), g = 0.085 + 0.045 * f; vec2 q = p * (1.0) + vec2(-off.x * (1.0 + f * 0.4) + 0.035 * sin(t * 0.7 + f * 2.0 + p.y * 3.0), -off.y * (1.0 + 0.45 * f)) + f * 1.71, c = floor(q / g); float h = h2(c + f * 7.0);
        vec2 o = (vec2(h2(c + 1.3), h2(c + 8.8)) - 0.5) * 0.62; float r = PX * (0.55 + 0.42 * f) * (0.7 + 0.6 * h2(c + 2.2)), d = length((fract(q / g) - 0.5 - o) * g); s += vec3(0.86, 0.92, 1.0) * step(1.0 - dens, h) * (smoothstep(r + PX * 0.7, r - PX * 0.7, d) * (0.55 + 0.12 * f) + 0.10 * exp(-d / (r * 2.2))); }
    return s;
}
float ground(float x) { return 0.50 + 0.045 * sin(x * 3.1 + 0.6) + 0.02 * sin(x * 8.0); }
vec3 moonDisc(vec2 q, float R, float full) {                                          // q — від центра
    float r = length(q) / R; if (r > 1.0) return vec3(0.0);
    vec2 e = q / R; float z = sqrt(max(0.0, 1.0 - r * r)); vec3 N = vec3(e, z), L = normalize(vec3(sin(ph * 2.0 * PI), -0.06, -cos(ph * 2.0 * PI)));
    vec3 m = textureLod(tex, vec2(atan(e.x, z) / PI + 0.5, asin(clamp(e.y, -1.0, 1.0)) / PI + 0.5), 0.0).rgb; N = normalize(N + vec3(m.yz - 0.502, 0.0) * 1.9 * full);
    float lt = dot(N, L), g = dot(vec3(e, z), L); lt = smoothstep(-0.03, 0.42, lt) * smoothstep(-0.14, 0.05, g) * (0.70 + 0.30 * clamp(lt, 0.0, 1.0));
    vec3 al = vec3(1.04, 1.0, 0.94) * (0.30 + 0.86 * m.x); return al * (lt * 1.06 + 0.030) + vec3(0.012, 0.020, 0.040);
}
vec3 world(float m, vec2 p) {
    vec3 c;
    if (m < 0.5) {                                                                    // засніжена долина з хатинкою
        c = night(p); vec2 mo = p - vec2(-0.52, -0.52); float R = 0.105; if (length(mo) < R * 1.02) c = mix(c, moonDisc(mo, R, 0.0), smoothstep(R + PX, R - PX, length(mo))); c += vec3(0.45, 0.58, 0.9) * 0.22 * exp(-max(length(mo) - R, 0.0) * 6.0) * abs(sin(PI * ph));
        c = mount(c, p, vec3(0.80, 0.90, 1.05), vec3(0.17, 0.24, 0.42), 1.0);
        c = mix(c, vec3(0.045, 0.095, 0.17), pine(p, 0.075, 0.10, 0.19, 0.47, 3.0) * 0.92);
        float gy = ground(p.x), gd = p.y - gy; float lamp = 1.0 - ex.x; vec2 w = p - vec2(-0.27, 0.51); float fl = 0.93 + 0.07 * sin(t * 7.0) * sin(t * 3.3);
        if (gd > -PX) { float n = fbm(vec2(p.x * 6.0, p.y * 14.0)); vec3 s = mix(vec3(0.50, 0.66, 0.92), vec3(0.20, 0.31, 0.55), smoothstep(0.0, 0.5, gd)) * (0.80 + 0.35 * n); s += vec3(1.0, 0.62, 0.25) * lamp * fl * 0.85 * exp(-pow((p.x + 0.23) / 0.17, 2.0)) * exp(-gd * 7.0); s += vec3(1.0) * step(0.965, h2(floor(p / 0.011))) * 0.35 * (0.5 + 0.5 * sin(t * 2.0 + p.x * 90.0)); c = mix(c, s, smoothstep(-PX, PX, gd)); }
        // дим
        vec2 sm = p - vec2(-0.19, 0.285); if (sm.y < 0.0) { float up = -sm.y, X = sm.x - 0.10 * up - 0.05 * sin(up * 9.0 - t * 1.1) * up * 2.0; c += vec3(0.55, 0.62, 0.78) * lamp * 0.42 * exp(-pow(X / (0.014 + 0.11 * up), 2.0)) * smoothstep(0.55, 0.05, up) * vn(vec2(X * 20.0, up * 12.0 - t * 1.3)); }
        // хатинка: стіни, вікна, дах зі снігом
        float wall = max(abs(w.x) - 0.115, abs(w.y + 0.045) - 0.055), logs = 0.82 + 0.18 * smoothstep(0.1, 0.5, abs(fract(w.y * 44.0) - 0.5)); c = mix(c, vec3(0.17, 0.095, 0.065) * logs * (0.75 + 0.5 * lamp), smoothstep(PX, -PX, wall));
        float win = min(max(abs(w.x + 0.052) - 0.024, abs(w.y + 0.050) - 0.021), max(abs(w.x - 0.062) - 0.024, abs(w.y + 0.050) - 0.021)), cross_ = min(abs(abs(w.x - 0.005) - 0.057), abs(w.y + 0.050)); c = mix(c, mix(vec3(0.05, 0.07, 0.12), vec3(1.0, 0.76, 0.36) * fl * 1.1, lamp) * mix(0.45, 1.0, smoothstep(0.002, 0.007, cross_)), smoothstep(PX, -PX, win)); c += vec3(1.0, 0.55, 0.18) * lamp * fl * 0.40 * exp(-max(win, 0.0) * 22.0);
        c = mix(c, vec3(0.13, 0.09, 0.09), smoothstep(PX, -PX, max(abs(w.x - 0.075) - 0.016, abs(w.y + 0.185) - 0.045)));
        float roof = max(-(w.y + 0.205), max(w.y + 0.092, abs(w.x) - 0.008 - (w.y + 0.205) * 1.32)), cap = (w.y + 0.205) * 1.32 - abs(w.x); c = mix(c, mix(vec3(0.88, 0.95, 1.06), vec3(0.42, 0.56, 0.82), smoothstep(-0.05, 0.14, w.x)), smoothstep(PX, -PX, roof));
        c = mix(c, vec3(0.022, 0.055, 0.095), pine(p - vec2(0.0, 0.0), 0.21, 0.20, 0.40, 0.76, 11.0) * step(0.03, abs(p.x + 0.02) - 0.16)); c += flakes(p, 0.16 + 0.05 * sin(t * 0.2) + 0.74 * swirl);
    } else if (m < 1.5) {                                                             // багаття: полум'я — заряд батареї
        c = night(p) * 0.85; float be = (band(0.0) + band(1.0) + band(2.0)) * 0.33, Hh = (0.20 + 0.72 * bat) * (1.0 + 0.30 * be + 0.45 * act), gl = (0.35 + 0.65 * bat) * (0.86 + 0.10 * sin(t * 9.0) * sin(t * 5.3) + 0.25 * be + 0.5 * act), by = 0.60; vec2 f = p - vec2(0.0, by);
        float tr = pine(p, 0.19, 0.42, 0.80, 0.52, 5.0); c = mix(c, vec3(0.020, 0.045, 0.080) + vec3(0.42, 0.17, 0.05) * gl * exp(-abs(p.x) * 2.6) * smoothstep(-0.3, 0.5, p.y) * 0.55, tr);
        float gd = p.y - 0.49 - 0.02 * sin(p.x * 5.0); vec3 gr = vec3(0.10, 0.15, 0.25) * (0.7 + 0.5 * fbm(p * vec2(7.0, 16.0))) + vec3(1.0, 0.44, 0.13) * gl * 0.75 * exp(-pow(p.x / 0.52, 2.0)) * exp(-abs(f.y) * 3.2) * (0.6 + 0.6 * fbm(p * vec2(9.0, 22.0))); c = mix(c, gr, smoothstep(-PX, PX, gd));
        for (int i = 0; i < 9; i++) { float a = float(i) / 9.0 * 2.0 * PI + 0.2; vec2 s = f - vec2(cos(a) * 0.30, 0.045 + sin(a) * 0.085); float d = length(s / vec2(0.062, 0.042)) - 1.0 + 0.12 * (h1(float(i)) - 0.5); c = mix(c, vec3(0.13, 0.13, 0.16) * (1.1 - s.y * 7.0) + vec3(0.95, 0.38, 0.10) * gl * clamp(-dot(normalize(s + 1e-4), vec2(cos(a), sin(a) * 0.4)), 0.0, 1.0) * 0.65, smoothstep(0.12, -0.12, d)); }
        for (int i = 0; i < 3; i++) { float a = 0.32 - float(i) * 0.32; vec2 l = rot(a) * (f - vec2(0.0, 0.025)); float d = max(abs(l.x) - 0.23, abs(l.y) - 0.030); c = mix(c, vec3(0.13, 0.065, 0.04) + vec3(1.0, 0.33, 0.07) * gl * (0.25 + 0.75 * smoothstep(0.2, 0.0, abs(l.x))) * smoothstep(0.42, 0.75, vn(l * vec2(18.0, 50.0) + t * 0.25)), smoothstep(PX, -PX, d)); }
        float y = -f.y / Hh, X = f.x + 0.05 * sin(t * 2.1) * y * y - tilt * 0.7 * max(y, 0.0);
        if (y > -0.12 && y < 1.6) { X += (vn(vec2(X * 6.0 + 3.0, f.y * 4.2 + t * 2.6)) - 0.5) * 0.24 * smoothstep(-0.05, 0.7, y);
            float lob = 0.50 + 0.50 * cos(X * 30.0 + sin(t * 1.3) * 1.2 + 0.6) * smoothstep(0.1, 0.5, y), w = 0.36 * (0.55 + 0.45 * bat) * (1.0 + 0.25 * act) * smoothstep(-0.20, 0.10, y) * pow(max(0.0, 1.0 - y * 0.66), 0.7), n = fbm(vec2(X * 7.0, f.y * 3.0 + t * 2.3)), v = (1.0 - abs(X) / max(w, 1e-3)) * mix(1.0, lob, 0.60) + (n - 0.50) * 1.7 * smoothstep(0.0, 0.6, y) - 0.30 * y * y;
            float al = smoothstep(0.02, 0.34, v); vec3 fc = mix(vec3(0.90, 0.13, 0.02), vec3(1.0, 0.47, 0.07), smoothstep(0.05, 0.45, v)); fc = mix(fc, vec3(1.0, 0.80, 0.34), smoothstep(0.35, 0.75, v)); fc = mix(fc, vec3(1.0, 0.97, 0.80), smoothstep(0.70, 1.05, v)); c = mix(c, fc * 1.10, al * smoothstep(1.6, 1.0, y)); }
        c += vec3(1.0, 0.40, 0.10) * gl * 0.42 * exp(-length((f + vec2(0.0, 0.25)) * vec2(1.0, 0.72)) * 3.4);
        float em = clamp(0.10 + 0.55 * chg + act + be * 0.6 + swirl, 0.0, 1.0); for (int i = 0; i < 22; i++) { float n = float(i), sp = 0.22 + 0.30 * h1(n), l = fract(t * sp + h1(n + 3.0)); vec2 s = vec2((h1(n + 7.0) - 0.5) * 0.22 + 0.10 * sin(t * 1.7 + n * 2.0 + l * 5.0) * l + tilt * l * 0.6, by - 0.10 - l * (0.65 + 0.6 * h1(n + 1.0))); c += vec3(1.0, 0.56, 0.16) * step(h1(n + 9.0), em) * exp(-pow(length(p - s) / (PX * 1.25), 2.0)) * (1.0 - l) * 1.5; }
    } else if (m < 2.5) {                                                             // місяць зблизька
        c = night(p * 1.25) * 0.55; float R = 0.70, l = length(p); c += vec3(0.42, 0.55, 0.90) * 0.42 * exp(-max(l - R, 0.0) * 7.5) * (0.12 + 0.88 * abs(sin(PI * ph))); if (l < R + PX) c = mix(c, moonDisc(p, R, 1.0), smoothstep(R + PX, R - PX, l));
    } else if (m < 3.5) {                                                             // зоряні сліди: дуга = хвилини години
        c = mix(vec3(0.015, 0.022, 0.075), vec3(0.06, 0.12, 0.27), smoothstep(-1.0, 0.6, p.y)); vec2 P = p - vec2(0.0, -0.10); float r = length(P), a = atan(P.y, P.x) / (2.0 * PI) + 0.5, mn = fract(hm) , ln = 0.03 + 0.97 * mn;
        float N = 46.0, i = floor(r * N), w = fract(r * N) - 0.5; for (int j = 0; j < 2; j++) { float jf = float(j), sd = i + jf * 71.0, st = h1(sd + 1.0) + spin * 0.55 + t * 0.0016, f = fract(a - st), hh = h1(sd + 5.0); float on = smoothstep(0.0, 0.004 / max(r, 0.05), f) * smoothstep(ln + 0.004 / max(r, 0.05), ln, f); vec3 col = mix(vec3(0.55, 0.74, 1.0), vec3(1.0, 0.86, 0.70), step(0.62, h1(sd + 8.0))); col = mix(col, c2.rgb, 0.25 * h1(sd + 2.0));
            c += col * on * (0.10 + 0.80 * hh * hh) * (0.35 + 0.65 * f / ln) * exp(-pow(w / (0.16 + 0.12 * hh), 2.0)); vec2 hd = P - r * vec2(cos((st + ln - 0.5) * 2.0 * PI), sin((st + ln - 0.5) * 2.0 * PI)); }
        c += vec3(0.8, 0.9, 1.0) * 1.2 * exp(-pow(r / (PX * 1.6), 2.0)); float dim = 1.0 - 0.62 * exp(-pow(p.x / 0.62, 2.0) - pow((p.y + 0.06) / 0.21, 2.0)); c *= dim;
        vec2 R2 = p; float y0 = peak(p.x * 0.8 - 0.05) * 0.55 + 0.56; c = mix(c, vec3(0.018, 0.030, 0.062) + vec3(0.07, 0.11, 0.20) * smoothstep(0.12, 0.0, p.y - y0), smoothstep(-PX, PX, p.y - y0)); c = mix(c, vec3(0.008, 0.016, 0.034), pine(p, 0.11, 0.12, 0.25, 0.96, 21.0));
        float sa = sec / 60.0 * 2.0 * PI - PI * 0.5; for (int j = 0; j < 7; j++) { float f = float(j), q = sa - f * 0.035; c += vec3(1.0, 0.95, 0.85) * (1.0 - f / 7.0) * 0.9 * exp(-pow(length(p - 0.915 * vec2(cos(q), sin(q))) / (PX * (1.9 - 0.18 * f)), 2.0)); }
    } else if (m < 4.5) {                                                             // світанок над горою — таймер
        float v = tim < 0.0 ? 0.06 : tim, sy = mix(0.16, -0.50, smoothstep(0.35, 1.0, v)) + 0.05; vec2 s = vec2(0.36 - 0.26 * v, sy); float l = length(p - s), dw = smoothstep(0.0, 0.85, v);
        vec3 n = night(p), d = mix(vec3(0.16, 0.27, 0.58), vec3(1.0, 0.62, 0.42), smoothstep(-0.95, 0.30, p.y)); d = mix(d, vec3(0.42, 0.66, 0.96), smoothstep(0.75, 1.0, v) * 0.45 * smoothstep(0.3, -0.8, p.y)); c = mix(n, d, dw * 0.94);
        c += vec3(1.0, 0.45, 0.32) * 0.55 * smoothstep(0.0, 0.45, v) * exp(-abs(p.y - 0.12) * 3.2) * (1.0 - 0.5 * dw); float ra = atan(p.y - s.y, p.x - s.x); c += vec3(1.0, 0.70, 0.40) * dw * (0.60 * exp(-l * 3.0) + 0.16 * (0.5 + 0.5 * sin(ra * 14.0 + t * 0.35)) * exp(-l * 1.7)); c = mix(c, vec3(1.0, 0.95, 0.80), smoothstep(0.125 + PX, 0.125 - PX, l) * smoothstep(0.02, 0.3, v));
        float cl = fbm(vec2(p.x * 2.2 + t * 0.03, p.y * 7.0)); c = mix(c, mix(vec3(0.09, 0.13, 0.26), vec3(1.0, 0.70, 0.62), dw), smoothstep(0.52, 0.75, cl) * 0.55 * smoothstep(-0.75, -0.2, p.y));
        c = mount(c, p, mix(vec3(0.62, 0.72, 0.95), vec3(1.12, 0.78, 0.66), dw), mix(vec3(0.12, 0.17, 0.32), vec3(0.36, 0.27, 0.42), dw), 1.0); c = mix(c, mix(vec3(0.03, 0.06, 0.12), vec3(0.12, 0.13, 0.20), dw), pine(p, 0.10, 0.12, 0.26, 0.62, 8.0)); float gd = p.y - 0.58; c = mix(c, mix(vec3(0.05, 0.09, 0.17), vec3(0.20, 0.19, 0.27), dw) * (0.7 + 0.6 * fbm(p * vec2(6.0, 18.0))), smoothstep(-PX, PX, gd));
        c += vec3(1.0, 0.85, 0.6) * act * 0.55 * exp(-l * 1.6);
    } else if (m < 5.5) {                                                             // озеро бажань
        float hz = 0.28; vec2 q = p; bool wt = p.y > hz; if (wt) { float dp = p.y - hz; q = vec2(p.x + 0.022 * sin(p.y * 58.0 + t * 1.7) * smoothstep(0.0, 0.4, dp) + 0.010 * sin(p.y * 130.0 - t * 2.6), 2.0 * hz - p.y - dp * 0.15); }
        c = night(q); float y0 = 0.20 - 0.34 * exp(-pow((q.x + 0.42) / 0.30, 2.0)) - 0.27 * exp(-pow((q.x - 0.50) / 0.34, 2.0)) + 0.07 * (fbm(vec2(q.x * 6.0, 1.0)) - 0.5); c = mix(c, mix(vec3(0.05, 0.10, 0.20), vec3(0.09, 0.16, 0.29), smoothstep(0.0, 0.35, q.y - y0)), smoothstep(-PX, PX, q.y - y0)); c = mix(c, vec3(0.014, 0.032, 0.062), pine(q, 0.085, 0.08, 0.17, hz + 0.004, 31.0));
        vec2 A = vec2(mix(-0.75, -0.25, h1(seed * 91.0)), -0.80), B = A + vec2(1.05, 0.62); float v = 1.0 - act; if (act > 0.0) { vec2 hd = mix(A, B, min(v * 2.3, 1.0)), tl = mix(A, B, max(0.0, min(v * 2.3, 1.0) - 0.45)); float al = clamp(dot(q - tl, hd - tl) / max(dot(hd - tl, hd - tl), 1e-4), 0.0, 1.0), fd = smoothstep(0.62, 0.42, v); c += vec3(0.90, 0.96, 1.0) * fd * (al * al * exp(-seg(q, tl, hd) * 95.0) * 1.7 + 0.9 * exp(-length(q - hd) * 34.0)); c += vec3(0.35, 0.50, 0.85) * 0.35 * act * exp(-abs(v - 0.42) * 7.0); }
        if (wt) { c = c * vec3(0.62, 0.72, 0.85) + vec3(0.01, 0.03, 0.06); float rp = length((p - vec2(0.0, 0.62)) * vec2(1.0, 2.6)); c += vec3(0.5, 0.65, 0.95) * 0.30 * act * exp(-pow((rp - (1.0 - act) * 1.5) / 0.035, 2.0)); }
        vec2 M = (mouse - vec2(150.0, 128.0)) / 118.0; for (int i = 0; i < 12; i++) { float n = float(i); vec2 s = M + 0.16 * vec2(sin(t * (0.9 + 0.2 * n) + n * 2.4), cos(t * (1.1 + 0.13 * n) + n * 1.7)) * (0.35 + 0.65 * h1(n)); c += mix(c1.rgb, vec3(1.0), 0.6) * hov * 0.55 * (0.5 + 0.5 * sin(t * 5.0 + n * 3.0)) * exp(-pow(length(p - s) / (PX * 1.1), 2.0)); }
    } else {                                                                          // музика: хребти, як хвилі
        c = mix(vec3(0.012, 0.016, 0.055), vec3(0.03, 0.05, 0.14), p.y * 0.5 + 0.5) + stars(p, 0.11, 0.5) * 0.6; float any = clamp((band(0.0) + band(3.0) + band(6.0)) * 3.0, 0.0, 1.0);
        for (int i = 0; i < 13; i++) { float f = float(i), y0 = -0.46 + f * 0.098, sw = f * 0.37, X = p.x, en = exp(-pow(X / 0.40, 2.0)), j = (X + 0.62) / 1.24 * 11.0, bv = mix(band(floor(j)), band(floor(j) + 1.0), smoothstep(0.0, 1.0, fract(j)));
            float n = vn(vec2(X * 9.0 + sw * 5.0, t * 0.55 + f * 1.9)) * 0.62 + vn(vec2(X * 23.0 + f * 7.0, t * 0.9 + f)) * 0.38, amp = mix(0.13 + 0.05 * sin(t * 0.5 + f), 0.05 + 0.50 * bv, any), Y = y0 - en * amp * (0.25 + n) * 1.25 - 0.012 * n; float d = p.y - Y;
            c = mix(c, mix(vec3(0.010, 0.014, 0.045), vec3(0.03, 0.05, 0.13), exp(-max(d, 0.0) * 9.0)), smoothstep(0.0, PX, d)); vec3 lc = mix(mix(c1.rgb, c2.rgb, f / 12.0), vec3(1.0), 0.35 + 0.35 * en); c += lc * (0.55 + 0.45 * en) * (exp(-pow(d / (PX * 0.85), 2.0)) + 0.16 * exp(-abs(d) / (PX * 3.5))) * smoothstep(0.98, 0.72, abs(X)); }
    }
    return c;
}
void main() {
    vec2 p = qt_TexCoord0 * sz; const vec2 C = vec2(150.0, 128.0), PV = vec2(150.0, 268.0); const float R = 118.0;
    vec4 o = vec4(0.0);
    float sh = exp(-pow(length((p - vec2(150.0, 298.0)) / vec2(104.0, 11.0)), 2.0) * 1.6); o = vec4(0.0, 0.0, 0.02, 0.62) * sh; o.rgb *= o.a;
    p = PV + rot(tilt * 0.55) * (p - PV);                                             // уся річ хитається на підставці
    // підставка: темне дерево, латунне кільце
    float yy = clamp((p.y - 226.0) / 68.0, 0.0, 1.0), hw = mix(70.0, 97.0, smoothstep(0.0, 1.0, yy)) + 3.0 * smoothstep(0.80, 0.86, yy), bd = max(abs(p.x - 150.0) - hw, abs(p.y - 260.0) - 34.0);
    float a = clamp(0.5 - bd, 0.0, 1.0);
    if (a > 0.0) { float X = (p.x - 150.0) / hw, li = 0.32 + 0.68 * pow(max(0.0, 1.0 - pow(X + 0.38, 2.0) * 0.85), 1.6), g = fbm(vec2(p.x * 0.028, p.y * 0.30)); vec3 w = mix(vec3(0.085, 0.045, 0.038), vec3(0.235, 0.130, 0.090), g) * li * 1.15; w *= 0.72 + 0.28 * smoothstep(0.80, 0.83, yy) + 0.28 * smoothstep(0.80, 0.77, yy); w += c1.rgb * 0.10 * exp(-yy * 7.0);
        float br = smoothstep(4.6, 3.6, abs(p.y - 233.0)), mt = 0.35 + 0.65 * pow(0.5 + 0.5 * cos(X * 7.5 + 1.1), 2.0); w = mix(w, vec3(0.86, 0.69, 0.40) * mt * (1.15 - 0.10 * abs(p.y - 232.0)), br); w += vec3(0.95, 0.85, 0.7) * 0.20 * exp(-pow((p.y - 282.5) / 0.9, 2.0)) * li; o = mix(o, vec4(w, 1.0), a); }
    // куля
    vec2 q = (p - C) / R; float r = length(q), ga = clamp((1.0 - r) * R + 0.5, 0.0, 1.0);
    if (ga > 0.0) {
        float z = sqrt(max(0.0, 1.0 - r * r)); vec2 u = q * mix(0.86, 1.04, r * r * r); u = rot(-tilt * 0.9) * u;
        float th = vn(u * 4.0 + seed * 9.0) * 0.55 + (u.y * 0.5 + 0.5) * 0.45, kk = k * 1.25 - 0.12, mm = th < kk ? mode : prev; vec3 c = world(mm, u);
        if (k < 1.0) { c += vec3(0.80, 0.90, 1.0) * 0.85 * exp(-abs(th - kk) * 14.0) * sin(PI * k); c += flakes(u, 0.85) * sin(PI * k); }
        c *= 1.0 - 0.42 * pow(r, 7.0);                                                // товща скла
        float fr = pow(r, 9.0); c = mix(c, mix(c1.rgb, vec3(1.0), 0.45) * (0.34 + 0.30 * smoothstep(0.4, -0.9, q.y)), fr * 0.62);
        c += vec3(1.0) * 0.30 * exp(-pow((r - 0.985) / 0.012, 2.0)) * (0.45 + 0.75 * smoothstep(0.3, -1.0, q.y + q.x * 0.4));
        vec2 s = rot(0.62) * (q - vec2(-0.50, -0.56)); float hl = exp(-pow(s.x / 0.19, 4.0) - pow((s.y + s.x * s.x * 0.9) / 0.055, 2.0)); c += vec3(0.92, 0.97, 1.0) * hl * 0.50; c += vec3(0.9, 0.95, 1.0) * 0.22 * exp(-pow(length((q - vec2(-0.72, -0.22)) / vec2(0.035, 0.085)), 2.0));
        c += mix(c1.rgb, vec3(1.0), 0.3) * 0.30 * exp(-pow((r - 0.90) / 0.045, 2.0)) * smoothstep(0.35, 1.0, dot(normalize(q + 1e-4), normalize(vec2(0.55, 0.80)))); vec2 md = (p - mouse) / R; c += vec3(0.75, 0.85, 1.0) * 0.07 * hov * exp(-dot(md, md) * 7.0);
        c = c / (1.0 + max(vec3(0.0), c - 0.85) * 0.55); o = mix(o, vec4(clamp(c, 0.0, 1.0), 1.0), ga);
    }
    fragColor = o * qt_Opacity;
}
