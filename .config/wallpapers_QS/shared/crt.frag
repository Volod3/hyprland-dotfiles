#version 440
// Кінескопний телевізор теми «Синтвейв» (nshell/Tv.qml). mode: 0 — нічна траса (гра) · 1 — годинник · 2 — батарея · 3 — еквалайзер · 4 — таймер
// tex — написи екрана; ex: авто x, швидкість, удар, —; ex2: два зустрічні: смуга, глибина
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 sz; vec2 mouse; float t; float mode; float prev; float k; float hov; float act; float seed; float bat; float chg; float hm; float sec; float tim; float ph;
    float tilt; float swirl; float spin; vec2 off; vec4 b0; vec4 b1; vec4 b2; vec4 b3; vec4 ex; vec4 c1; vec4 c2; vec4 ex2;
};
layout(binding = 1) uniform sampler2D tex;
const float PI = 3.14159265;
const vec3 PK = vec3(1.0, 0.20, 0.62), CY = vec3(0.16, 0.92, 1.0), PU = vec3(0.50, 0.16, 0.95), OR = vec3(1.0, 0.62, 0.22);
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(h1(i), h1(i + 1.0), f); }
float box(vec2 p, vec2 b, float r) { vec2 d = abs(p) - b + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float aa(float d) { return clamp(0.5 - d, 0.0, 1.0); }
float band(float i) { i = clamp(i, 0.0, 15.0); vec4 v = i < 4.0 ? b0 : i < 8.0 ? b1 : i < 12.0 ? b2 : b3; float j = mod(floor(i), 4.0); return j < 1.0 ? v.x : j < 2.0 ? v.y : j < 3.0 ? v.z : v.w; }
vec3 sky(vec2 u, float hz, float sy, float be) {                                     // u: x −1.25…1.25, y −1…1 (вниз)
    float v = clamp((u.y + 1.0) / (hz + 1.0), 0.0, 1.0); vec3 c = mix(vec3(0.035, 0.008, 0.13), vec3(0.42, 0.05, 0.42), pow(v, 1.6)); vec2 g = floor(u * 34.0); float h = h2(g); c += step(0.965, h) * (1.0 - v) * (0.4 + 0.6 * sin(t * 2.0 + h * 90.0)) * exp(-pow(length(fract(u * 34.0) - 0.5) / 0.22, 2.0));
    vec2 s = u - vec2(0.0, sy); float R = 0.50 + 0.03 * be, l = length(s); c += PK * 0.55 * exp(-max(l - R, 0.0) * 4.5); float gy = (s.y + R) / (2.0 * R), cut = step(0.42, gy) * step(fract(gy * 9.0 - t * 0.12), 0.08 + 0.55 * (gy - 0.42)); vec3 sc = mix(vec3(1.0, 0.90, 0.34), vec3(1.0, 0.13, 0.56), clamp(gy * 1.12, 0.0, 1.0)); c = mix(c, sc, smoothstep(0.012, -0.012, l - R) * (1.0 - cut));
    float mt = hz - 0.05 - 0.17 * vn(u.x * 4.0 + 20.0) * smoothstep(0.15, 0.9, abs(u.x)) - 0.05 * vn(u.x * 13.0); c = mix(c, vec3(0.05, 0.010, 0.14), smoothstep(-0.008, 0.008, u.y - mt)); c += CY * 0.42 * exp(-abs(u.y - mt) * 70.0) * step(u.y, hz); return c;
}
float bend(float z) { return sin(ex.w * 0.35) * 0.9; }
vec3 road(vec2 u) {
    float hz = -0.06, be = (band(0.0) + band(1.0)) * 0.5; if (u.y < hz) return sky(u, hz, -0.36, be); float d = u.y - hz, z = 0.13 / max(d, 0.002), tr = ex.w * 1.0, cv = sin(ex.w * 0.13) * 0.16 * z * z * 0.10, X = u.x - cv - ex.x * 0.0, w = d * 1.18, sx = X / w; vec3 c = mix(vec3(0.10, 0.012, 0.20), vec3(0.045, 0.008, 0.12), clamp(d * 1.4, 0.0, 1.0));
    float gx = abs(fract(X / d * 1.15 + 0.5) - 0.5) * d, gz = abs(fract(z * 2.4 + tr * 2.4) - 0.5), lw = 0.012 + 0.012 * d; c += PK * (exp(-pow(gx / lw * 0.8, 2.0)) + exp(-pow(gz / (0.05 + 0.10 * z * 0.5), 2.0)) * 0.8) * (0.75 + 0.6 * be) * smoothstep(0.0, 0.16, d);
    float rd = smoothstep(0.02, -0.02, abs(sx) - 1.0); c = mix(c, vec3(0.055, 0.030, 0.105) + PU * 0.10 * step(0.5, fract(z * 1.2 + tr * 1.2)), rd); c += CY * 1.1 * exp(-pow((abs(sx) - 1.0) / 0.035, 2.0)); c += vec3(1.0, 0.85, 0.5) * step(0.45, fract(z * 1.8 + tr * 1.8)) * exp(-pow((abs(sx) - 0.33) / 0.022, 2.0)) * rd * smoothstep(0.02, 0.10, d);
    return c + PK * 0.45 * exp(-d * 13.0);
}
vec3 cars(vec3 c, vec2 u) {
    float hz = -0.06;
    for (int i = 0; i < 2; i++) { vec2 o = i == 0 ? ex2.xy : ex2.zw; if (o.y < 0.02 || o.y > 1.0) continue; float d = 0.02 + 0.95 * o.y * o.y, z = 0.13 / d, w = d * 1.18; vec2 p = (u - vec2(o.x * 0.66 * w + sin(ex.w * 0.13) * 0.16 * z * z * 0.10, hz + d)) / w; float b = max(abs(p.x) - 0.23 + 0.10 * max(0.0, -p.y - 0.14), abs(p.y + 0.14) - 0.13); c = mix(c, vec3(0.10, 0.02, 0.16), smoothstep(0.02, -0.02, b)); c += OR * 1.3 * (exp(-pow(length((vec2(abs(p.x) - 0.16, p.y + 0.10)) / vec2(0.055, 0.035)), 2.0)) + 0.25 * exp(-length(vec2(abs(p.x) - 0.16, p.y + 0.10)) * 7.0)); c += PK * 0.8 * exp(-pow(b / 0.018, 2.0)); }
    vec2 p = (u - vec2(ex.x * 0.63, 0.80)) / vec2(0.30, 0.30); p.x += 0.0; float lean = ex.z; float low = max(abs(p.x) - 0.92 + 0.10 * abs(p.y), abs(p.y - 0.10) - 0.24), cab = max(abs(p.x) - 0.62 - 0.55 * (p.y + 0.36), abs(p.y + 0.32) - 0.20), wh = max(abs(abs(p.x) - 0.68) - 0.17, abs(p.y - 0.36) - 0.13), body = min(low, cab);
    c = mix(c, vec3(0.02, 0.01, 0.05), smoothstep(0.03, -0.03, wh)); c = mix(c, mix(vec3(0.60, 0.10, 0.50), vec3(0.13, 0.03, 0.26), smoothstep(-0.4, 0.3, p.y)), smoothstep(0.03, -0.03, body)); c = mix(c, vec3(0.05, 0.02, 0.14) + CY * 0.28 * smoothstep(-0.12, -0.5, p.y), smoothstep(0.03, -0.03, cab + 0.09)); c += CY * 0.85 * exp(-pow(body / 0.035, 2.0)); c += vec3(1.0, 0.12, 0.30) * 1.5 * smoothstep(0.03, -0.03, max(abs(p.x) - 0.80, abs(p.y - 0.06) - 0.055)) * step(0.10, fract(p.x * 5.0)); c += vec3(1.0, 0.12, 0.35) * 0.30 * exp(-length((p - vec2(0.0, 0.10)) * vec2(0.8, 1.6)) * 2.2);
    return c;
}
vec3 channel(float m, vec2 u) {
    vec3 c; float be = (band(0.0) + band(1.0) + band(2.0)) / 3.0;
    if (m < 0.5) { c = cars(road(u), u); return mix(c, vec3(1.0, 0.15, 0.3), 0.55 * act); }
    if (m < 1.5) { c = sky(u, 0.42, 0.02, be) * 0.62; if (u.y > 0.42) { float d = u.y - 0.42, z = 0.10 / max(d, 0.002); c = vec3(0.05, 0.01, 0.13); c += PK * (exp(-pow(abs(fract(u.x / d * 0.8 + 0.5) - 0.5) * d / 0.010, 2.0)) + exp(-pow(abs(fract(z * 1.6 + t * 0.35) - 0.5) / (0.05 + 0.10 * z), 2.0)) * 0.7) * smoothstep(0.0, 0.10, d); } return c; }
    if (m < 2.5) { c = vec3(0.030, 0.008, 0.10) + PU * 0.12 * step(0.94, max(fract(u.x * 7.0), fract(u.y * 7.0))); float b = abs(box(u - vec2(-0.04, 0.02), vec2(0.86, 0.40), 0.09)) - 0.018; c += CY * (smoothstep(0.012, 0.0, b) + 0.35 * exp(-max(b, 0.0) * 15.0)); c += CY * smoothstep(0.012, 0.0, box(u - vec2(0.92, 0.02), vec2(0.055, 0.15), 0.03)); float i = floor((u.x + 0.80) / 0.152), f = fract((u.x + 0.80) / 0.152), on = step(i, bat * 10.0 - 0.5) * step(0.0, i) * step(i, 9.0); if (chg > 0.5) on *= 0.55 + 0.45 * sin(t * 6.0 - i * 0.8); float cl = max(abs(f - 0.5) - 0.36, (abs(u.y - 0.02) - 0.30) * 6.0); vec3 k2 = bat < 0.2 ? vec3(1.0, 0.15, 0.25) : mix(PK, CY, i / 9.0); c += k2 * on * (smoothstep(0.06, 0.0, cl) + 0.25 * exp(-max(cl, 0.0) * 5.0)); return c + k2 * 0.10 * on; }
    if (m < 3.5) { c = vec3(0.028, 0.008, 0.09) + PU * 0.10 * exp(-abs(u.y - 0.45) * 6.0); float n = 13.0, i = floor((u.x + 1.12) / 2.24 * n), f = fract((u.x + 1.12) / 2.24 * n), any = clamp((b0.x + b1.x + b2.x) * 3.0, 0.0, 1.0), v = mix(0.10 + 0.09 * sin(t * 1.4 + i * 0.7), band(i), any), y = (0.45 - u.y) / 1.15; if (abs(u.x) < 1.12) { float s = step(abs(f - 0.5), 0.36), r = floor(y * 16.0), rf = step(0.22, fract(y * 16.0)); vec3 k2 = mix(CY, PK, clamp(y * 1.3, 0.0, 1.0)); if (y > 0.0) { c += k2 * s * rf * (step(r / 16.0, v) + 0.05); c += k2 * s * 0.8 * step(abs(r - floor(v * 16.0) - 1.0), 0.1) * rf; } else c += mix(CY, PU, 0.4) * s * step(-y * 2.2, v) * 0.30 * exp(y * 5.0) * step(0.3, fract(-y * 26.0)); } c += CY * 0.5 * exp(-pow((u.y - 0.45) / 0.012, 2.0)); return c; }
    float v = tim < 0.0 ? 0.0 : tim; c = sky(u, 0.34, mix(-0.42, 0.95, v), 0.0) * mix(1.0, 0.55, v); if (u.y > 0.34) { float d = u.y - 0.34; vec3 w = mix(vec3(0.16, 0.02, 0.26), vec3(0.03, 0.008, 0.10), clamp(d * 1.6, 0.0, 1.0)); float rf = exp(-pow(u.x / (0.20 + d * 0.55), 2.0)) * step(0.35, fract(d * 15.0 - t * 0.4 + 0.12 * sin(u.x * 9.0 + t))); c = w + mix(OR, PK, clamp(d * 2.0, 0.0, 1.0)) * rf * (1.0 - v) * 0.95; } c += OR * act * 0.7; return c;
}
void main() {
    vec2 p = qt_TexCoord0 * sz; vec4 o = vec4(0.0); const vec2 B = vec2(158.0, 138.0);          // корпус 300×196, центр
    float sh = exp(-pow(length((p - vec2(158.0, 242.0)) / vec2(140.0, 9.0)), 2.0) * 1.5); o = vec4(0.0, 0.0, 0.02, 0.6) * sh; o.rgb *= o.a;
    // антена
    for (int i = 0; i < 2; i++) { float s = i == 0 ? -1.0 : 1.0; vec2 a = vec2(150.0 + s * 7.0, 42.0), b = vec2(150.0 + s * (52.0 + 8.0 * float(i)) + tilt * 40.0, 8.0 + 4.0 * float(i)); float d = seg(p, a, b) - 1.1; o = mix(o, vec4(mix(vec3(0.42, 0.40, 0.52), vec3(0.95, 0.85, 1.0), 0.5 + 0.5 * s), 1.0), aa(d)); float e = length(p - b) - 3.0; o = mix(o, vec4(PK * 1.0, 1.0), aa(e)); float gw = 0.35 * exp(-max(e, 0.0) / 5.0) * (0.6 + 0.4 * sin(t * 2.0 + s)); o += vec4(PK * gw, gw * 0.4); }
    float ft = box(vec2(abs(p.x - 158.0) - 98.0, p.y - 236.0), vec2(13.0, 7.0), 3.0); o = mix(o, vec4(0.045, 0.035, 0.070, 1.0), aa(ft));
    float d = box(p - B, vec2(150.0, 97.0), 17.0), a = aa(d);
    if (a > 0.0) {
        float v = (p.y - 41.0) / 194.0; vec3 w = mix(vec3(0.165, 0.125, 0.235), vec3(0.058, 0.040, 0.095), smoothstep(0.0, 1.0, v)); w += 0.012 * (h2(floor(p)) - 0.5); w += vec3(0.95, 0.65, 1.0) * 0.55 * exp(-pow((d + 1.0) / 0.9, 2.0)) * smoothstep(0.55, 0.0, v); w += PK * 0.10 * exp(-(-d) / 10.0) * smoothstep(0.4, 1.0, v);
        // права панель: ручки, решітка, лампочка
        vec2 r = p - vec2(273.0, 0.0); for (int i = 0; i < 2; i++) { vec2 c = r - vec2(0.0, 76.0 + 35.0 * float(i)); float l = length(c), an = i == 0 ? mode * 1.05 - 2.1 + (1.0 - k) * (prev - mode) * 1.05 : 0.6 + 2.0 * band(1.0); w = mix(w, vec3(0.020, 0.014, 0.035), aa(l - 13.5)); w = mix(w, mix(vec3(0.44, 0.36, 0.56), vec3(0.10, 0.07, 0.15), smoothstep(-11.0, 11.0, c.y + c.x * 0.4)), aa(l - 11.0)); vec2 e = vec2(sin(an), -cos(an)); w = mix(w, i == 0 ? CY : PK, aa(seg(c, e * 3.0, e * 9.0) - 1.2)); }
        for (int i = 0; i < 7; i++) { float y = 146.0 + 8.0 * float(i); w = mix(w, vec3(0.012, 0.008, 0.024), aa(box(r - vec2(0.0, y), vec2(14.0, 2.0), 2.0))); } float ld = length(r - vec2(0.0, 212.0)); w = mix(w, PK * 1.2, aa(ld - 2.8)); w += PK * 0.55 * exp(-max(ld - 2.8, 0.0) / 5.0) * (0.75 + 0.25 * sin(t * 2.0));
        // екран
        vec2 S = p - vec2(134.0, 138.0); const vec2 H = vec2(110.0, 82.0); float sd = box(S, H, 20.0); w = mix(w, vec3(0.010, 0.006, 0.020), aa(sd - 6.0)); w += vec3(0.8, 0.6, 1.0) * 0.14 * exp(-pow((sd - 6.0) / 0.9, 2.0)); vec2 n = S / H; vec2 u = n * (1.0 + 0.060 * dot(n.yx, n.yx)); 
        if (sd < 1.0) {
            float rl = exp(-pow((fract(t * 0.085) * 2.6 - 1.3 - u.y) / 0.07, 2.0)), nz = sin(PI * k) * step(k, 0.999); u.x += (0.006 * rl + 0.10 * nz) * (h1(floor(u.y * 40.0) + floor(t * 30.0)) - 0.5) + 0.02 * act * sin(u.y * 40.0 + t * 60.0) * step(mode, 0.5); float m = k < 0.5 ? prev : mode; vec2 q = u * vec2(1.25, 1.0); vec3 c = channel(m, q);
            vec2 tu = u * 0.5 + 0.5; vec4 T = texture(tex, tu); float tr = texture(tex, tu + vec2(0.0036, 0.0)).a, tb = texture(tex, tu - vec2(0.0036, 0.0)).a; float tg = 0.0; for (int i = 0; i < 8; i++) { float f = float(i) * 0.785; tg += texture(tex, tu + vec2(cos(f), sin(f) * 1.3) * 0.022).a; } c *= 1.0 - 0.45 * clamp(tg / 8.0 + T.a, 0.0, 1.0); c += PK * tg / 8.0 * 0.45 + vec3(1.0, 0.25, 0.7) * max(tr - T.a, 0.0) + vec3(0.1, 0.9, 1.0) * max(tb - T.a, 0.0); c = mix(c, T.rgb / max(T.a, 0.01), T.a);
            float txt = T.a; float st = h2(floor(S * 0.6) + floor(t * 40.0) * 7.0); c = mix(c, vec3(st) * vec3(0.85, 0.80, 1.0), clamp(nz * 1.25, 0.0, 0.92)); c += 0.05 * (st - 0.5); c *= 1.0 - (0.20 - 0.14 * txt) * (1.0 - sin(S.y * PI)); c *= mix(vec3(1.0), 0.80 + 0.45 * vec3(step(fract(S.x / 3.0), 0.33), step(0.33, fract(S.x / 3.0)) * step(fract(S.x / 3.0), 0.67), step(0.67, fract(S.x / 3.0))), 0.42 - 0.34 * txt); c += 0.05 * rl; c *= 1.0 - 0.34 * dot(n, n) * 0.7; c *= 1.12;
            c += vec3(0.75, 0.80, 1.0) * 0.12 * smoothstep(0.25, -1.4, n.y + n.x * 0.6 + 0.35) + vec3(1.0) * 0.16 * exp(-pow(length((n - vec2(-0.72, -0.72)) / vec2(0.26, 0.09)), 2.0)); vec2 md = (p - mouse) / 60.0; c += CY * 0.05 * hov * exp(-dot(md, md)); w = mix(w, clamp(c, 0.0, 1.0), aa(sd)); }
        else w += channel(mode, clamp(n, -0.95, 0.95) * vec2(1.25, 1.0)) * 0.20 * exp(-sd / 7.0) * step(sd, 26.0);
        o = mix(o, vec4(w, 1.0), a);
    }
    fragColor = o * qt_Opacity;
}
