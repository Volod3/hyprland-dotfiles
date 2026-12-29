#version 440
// Бар Пандемоніуму — сторінки приладу теми «Drunken Goddess Reflux» (nshell/Reflux.qml).
// mode: 0 — гра в чарки (панель малює QML) · 1 — келих (заряд) · 2 — карта · 3 — монета · 4 — пляшки (музика) · 5 — останнє замовлення (таймер)
// ex: сторона монети звідки / куди, номер пляшки, яку вдарили
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix; float qt_Opacity;
    vec2 sz; vec2 mouse; float t; float mode; float prev; float k; float hov; float act; float seed; float bat; float chg; float hm; float sec; float tim; float ph;
    float tilt; float swirl; float spin; vec2 off; vec4 b0; vec4 b1; vec4 b2; vec4 b3; vec4 ex; vec4 c1; vec4 c2;
};
layout(binding = 1) uniform sampler2D tex;                                               // монета гри
const float PI = 3.14159265, FL = 212.0;                                                 // край стійки
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 3.7; a *= 0.5; } return s; }
float box(vec2 p, vec2 b, float r) { vec2 d = abs(p) - b + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }
float smin(float a, float b, float q) { float h = clamp(0.5 + 0.5 * (b - a) / q, 0.0, 1.0); return mix(b, a, h) - q * h * (1.0 - h); }
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float band(float i) { i = clamp(i, 0.0, 15.0); vec4 v = i < 4.0 ? b0 : i < 8.0 ? b1 : i < 12.0 ? b2 : b3; float j = mod(floor(i), 4.0); return j < 1.0 ? v.x : j < 2.0 ? v.y : j < 3.0 ? v.z : v.w; }
float ell(vec2 p, vec2 b) { vec2 n = p / b; float l = max(length(n), 1e-3); return (l - 1.0) * l / max(length(n / b), 1e-4); }      // відстань до еліпса
float aa(float d) { return clamp(0.5 - d, 0.0, 1.0); }
vec3 pal(float i) { i = mod(i, 6.0); return i < 1.0 ? vec3(1.0, 0.24, 0.58) : i < 2.0 ? vec3(0.62, 0.24, 1.0) : i < 3.0 ? vec3(1.0, 0.55, 0.22) : i < 4.0 ? vec3(0.95, 0.12, 0.26) : i < 5.0 ? vec3(0.95, 0.42, 0.85) : vec3(0.38, 0.42, 1.0); }

vec3 bokeh(vec2 q, float soft) {
    vec3 c = vec3(0.0); float be = (band(0.0) + band(1.0) + band(2.0)) / 3.0;
    for (int i = 0; i < 15; i++) { float n = float(i), r = 7.0 + 17.0 * h1(n + 3.0); vec2 o = vec2((h1(n) - 0.5) * 390.0 + 9.0 * sin(t * 0.13 + n * 2.0), 14.0 + 175.0 * h1(n + 11.0) + 5.0 * sin(t * 0.17 + n)); float d = length(q - o) - r;
        c += pal(floor(h1(n + 5.0) * 5.99)) * (0.65 + 0.35 * sin(t * (0.3 + 0.5 * h1(n + 8.0)) + n * 4.0) + be * 0.9) * (smoothstep(soft, -soft, d) * 0.13 + 0.10 * exp(-pow(d / (1.6 + soft * 0.6), 2.0))); }
    return c;
}
vec3 bar(vec2 q) {
    vec3 c;
    if (q.y < FL) { c = mix(vec3(0.050, 0.016, 0.050), vec3(0.145, 0.034, 0.105), smoothstep(0.0, FL, q.y)) * (0.8 + 0.35 * fbm(q * 0.020)); c += bokeh(q, 1.6); c += c1.rgb * 0.16 * exp(-abs(q.y - 3.0) / 26.0); }
    else { float d = q.y - FL, X = q.x / (1.0 + d * 0.006); vec3 w = mix(vec3(0.150, 0.056, 0.066), vec3(0.235, 0.095, 0.095), fbm(vec2(X * 0.018 + 3.0, d * 0.30 + X * 0.004))); c = w * (0.62 - 0.35 * d / 54.0) + bokeh(vec2(q.x, 2.0 * FL - q.y * 1.0 - d * 1.8), 7.0) * 0.42; c += vec3(1.0, 0.62, 0.78) * 0.55 * exp(-pow((d - 1.0) / 0.9, 2.0)); }
    return c;
}
vec3 over(vec3 c, vec3 k, float a) { return mix(c, k, clamp(a, 0.0, 1.0)); }
vec3 liquid(vec2 q, float y0, float y1, vec3 a, vec3 b, vec3 d) { float v = clamp((q.y - y0) / max(y1 - y0, 1.0), 0.0, 1.0); vec3 c = mix(a, b, smoothstep(0.0, 0.42, v)); c = mix(c, d, smoothstep(0.35, 1.0, v)); return c * (0.86 + 0.34 * fbm(vec2(q.x * 0.045 + t * 0.12, q.y * 0.055 - t * 0.20))); }
float bubbles(vec2 q, float top, float bot, float w, float dens) { float o = 0.0; for (int i = 0; i < 16; i++) { float n = float(i); if (h1(n + 41.0) > dens) continue; float sp = 0.10 + 0.20 * h1(n), l = fract(t * sp + h1(n + 2.0)), r = 0.9 + 1.9 * h1(n + 4.0); vec2 s = vec2((h1(n + 6.0) - 0.5) * 2.0 * w + 3.0 * sin(t * 2.0 + n + l * 8.0), mix(bot, top, l)); float d = length(q - s); o += exp(-pow((d - r) / 0.7, 2.0)) * 0.7 + 0.18 * smoothstep(r, r - 1.0, d); } return o; }

// ── келих ──
float bowl(float y) { float s = clamp((y - 34.0) / 118.0, 0.0, 1.0); return 57.0 * sqrt(max(0.0, 1.0 - pow(s, 2.6))) * (0.88 + 0.12 * smoothstep(0.0, 0.45, s)); }
float foot(float y) { return max(y > 146.0 ? 3.2 + 5.0 * exp(-(y - 146.0) * 0.16) + 9.0 * exp((y - 202.0) * 0.18) : 0.0, 0.0); }
vec3 goblet(vec3 c, vec2 q, float lv) {
    float be = (band(0.0) + band(1.0)) * 0.5; c += vec3(1.0, 0.22, 0.58) * (0.10 + 0.36 * lv + 0.30 * be) * exp(-length((q - vec2(0.0, 118.0)) * vec2(1.0, 0.85)) / 46.0);
    c += vec3(1.0, 0.30, 0.60) * 0.50 * lv * exp(-pow(q.x / 60.0, 2.0) - pow((q.y - 226.0) / 11.0, 2.0)); c *= 1.0 - 0.55 * exp(-pow(q.x / 46.0, 2.0) - pow((q.y - 214.0) / 5.0, 2.0));
    vec2 P = vec2(0.0, 206.0), g = P + rot(tilt * 0.55) * (q - P); float hw = bowl(g.y), dx = abs(g.x) - hw, inb = g.y < 152.0 ? max(dx, 34.0 - g.y) : 9.0;
    float wv = (1.0 + 6.5 * swirl + 4.0 * act + 1.5 * chg), ys = mix(149.0, 50.0, lv) + tan(tilt * 0.5) * q.x * 0.35 + wv * (0.55 * sin(q.x * 0.075 + t * 3.2) + 0.35 * sin(q.x * 0.13 - t * 4.7)) * smoothstep(60.0, 20.0, abs(q.x) * 0.6), hs = bowl(ys);
    c = over(c, c * 0.72 + vec3(0.10, 0.045, 0.08), aa(inb) * 0.75);                                       // задня стінка скла
    float in2 = max(inb + 3.4, ys - q.y); vec3 lq = liquid(q, ys, 150.0, vec3(1.0, 0.66, 0.84), vec3(1.0, 0.20, 0.56), vec3(0.40, 0.06, 0.52)); lq += vec3(1.0, 0.5, 0.8) * 0.45 * exp(-(hw - abs(g.x)) / 5.0); lq += vec3(1.0, 0.8, 0.95) * bubbles(q, ys, 148.0, 34.0, 0.45 + 0.55 * max(chg, act)); c = over(c, lq, aa(in2) * 0.95);
    float ew = max(hs - 3.0, 1.0); vec2 e = vec2(q.x, q.y - ys) / vec2(ew, ew * 0.12 + 0.6); float el = ell(vec2(q.x, q.y - ys), vec2(ew, ew * 0.12 + 0.6)); c = over(c, mix(vec3(1.0, 0.56, 0.80), vec3(1.0, 0.84, 0.93), 0.5 + 0.5 * e.y), aa(el) * 0.92 * step(abs(g.x), hw));
    for (int i = 0; i < 2; i++) { float s = i == 0 ? -1.0 : 1.0; vec2 ic = vec2(s * min(17.0, hs * 0.36), ys + 5.0 + 2.0 * sin(t * 1.4 + s) + s * 2.0), l = rot(0.42 * s + 0.10 * sin(t * 0.9 + s) + tilt) * (q - ic); float d = box(l, vec2(12.0, 11.0), 4.0); if (lv > 0.18) c = over(c, mix(vec3(1.0, 0.72, 0.88), vec3(1.0), smoothstep(4.0, -10.0, l.y + l.x)) * (0.80 + 0.35 * exp(-pow((d + 2.4) / 1.3, 2.0))), aa(d) * 0.58); }
    if (chg > 0.5) { float X = q.x - 4.0 - 1.4 * sin(q.y * 0.07 + t * 6.0), w = 2.6 + 0.8 * sin(q.y * 0.16 + t * 15.0); if (q.y < ys) c = over(c, mix(vec3(1.0, 0.32, 0.64), vec3(1.0, 0.86, 0.95), exp(-pow((X + 0.8) / 1.0, 2.0))), aa(abs(X) - w)); for (int i = 0; i < 7; i++) { float n = float(i), l = fract(t * 1.7 + h1(n)); vec2 s = vec2(4.0 + (h1(n + 1.0) - 0.5) * 46.0 * l, ys - 26.0 * l * (1.0 - l) * 2.6 * h1(n + 2.0)); c += vec3(1.0, 0.6, 0.82) * exp(-pow(length(q - s) / 1.3, 2.0)); } }
    // скло: стінки, відблиски, ніжка, підніжжя, вінця
    float wall = exp(-pow((dx + 1.0) / 1.25, 2.0)) * step(34.0, g.y) * step(g.y, 153.0); c += vec3(1.0, 0.84, 0.93) * wall * 0.62; float sd = abs(g.x) - foot(g.y); if (g.y > 149.0 && g.y < 206.0) c = over(c, vec3(0.44, 0.17, 0.34) + vec3(1.0, 0.86, 0.95) * (0.75 * exp(-pow((g.x + 1.2) / 1.1, 2.0)) + 0.40 * exp(-pow((sd + 0.8) / 0.9, 2.0))), aa(sd) * 0.85);
    vec2 f = (g - vec2(0.0, 206.0)) / vec2(39.0, 5.6); float fd = ell(g - vec2(0.0, 206.0), vec2(39.0, 5.6)); c = over(c, vec3(0.42, 0.15, 0.32) + vec3(1.0, 0.8, 0.92) * (0.55 * exp(-pow(fd / 1.1, 2.0)) + 0.35 * smoothstep(0.4, -1.0, f.y)), aa(fd) * 0.80);
    vec2 rm = g - vec2(0.0, 34.0); float rd = ell(rm, vec2(bowl(34.0) - 0.5, 6.0)); c += vec3(1.0, 0.90, 0.96) * exp(-pow(rd / 0.85, 2.0)) * (0.45 + 0.45 * step(0.0, rm.y));
    c += vec3(1.0) * 0.55 * exp(-pow((g.x + hw * 0.70) / 2.4, 2.0)) * smoothstep(44.0, 60.0, g.y) * smoothstep(126.0, 96.0, g.y); c += vec3(1.0) * 0.26 * exp(-pow((g.x - hw * 0.76) / 1.4, 2.0)) * smoothstep(50.0, 70.0, g.y) * smoothstep(140.0, 118.0, g.y);
    vec2 ch = g - vec2(45.0, 26.0); float cd = length(ch) - 10.5; float st = abs(ch.x - 0.012 * pow(ch.y + 9.0, 2.0)) - 0.9; if (ch.y < -8.0 && ch.y > -26.0) c = over(c, vec3(0.42, 0.52, 0.20), aa(st)); c = over(c, mix(vec3(0.48, 0.0, 0.07), vec3(1.0, 0.13, 0.22), smoothstep(8.0, -9.0, ch.y + ch.x * 0.5)) + vec3(1.0) * 0.9 * exp(-pow(length(ch + vec2(4.0, 4.5)) / 2.3, 2.0)), aa(cd));   // вишня
    return c;
}
// ── монета ──
vec3 coin(vec3 c, vec2 q) {
    float v = 1.0 - act, fl = v < 1.0 ? 1.0 : 0.0, ev = 1.0 - pow(1.0 - v, 1.6), ang = PI * (ex.x + ev * (8.0 + ex.y - ex.x)) + (1.0 - fl) * 0.30 * sin(t * 0.9), lift = 62.0 * sin(PI * clamp(v * 1.12, 0.0, 1.0)); if (act <= 0.0) { ang = PI * ex.y + 0.26 * sin(t * 0.9) + hov * clamp((mouse.y - 88.0 - 120.0) / 260.0, -0.4, 0.4); lift = 2.5 * sin(t * 1.3); }
    const float R = 55.0; vec2 o = q - vec2(0.0, 134.0 - lift); float yw = act > 0.0 ? 0.0 : hov * clamp((mouse.x - 186.0) / 400.0, -0.4, 0.4); float cs = cos(ang), sn = sin(ang), sq = max(abs(cs), 0.015); o = rot(yw * 0.5 + 0.06 * sin(t * 0.6)) * o;
    c *= 1.0 - 0.62 * exp(-pow(q.x / (54.0 - lift * 0.25), 2.0) - pow((q.y - 216.0) / 5.5, 2.0)); c += vec3(1.0, 0.18, 0.26) * 0.42 * exp(-length(o) / 44.0);
    float th = 11.0 * sn * sign(cs == 0.0 ? 1.0 : cs);
    for (int i = 0; i < 9; i++) { float f = float(i) / 8.0; vec2 l = vec2(o.x, o.y - th * (0.5 - f)); float d = ell(l, vec2(R, R * sq)); vec3 ed = vec3(0.86, 0.70, 0.72) * (0.32 + 0.68 * pow(0.5 + 0.5 * cos(l.x * 0.075 + 0.8), 2.0)) * (0.72 + 0.28 * step(0.5, fract(l.x * 0.33))); c = over(c, ed, aa(d)); }
    vec2 l = vec2(o.x, (o.y + th * 0.5) / sq); float d = (length(l) - R) * mix(1.0, sq, 0.6);
    if (d < 1.0) { vec3 a; if (cs > 0.0) a = texture(tex, l / (2.0 * R) * 0.985 + 0.5).rgb; else { float r = length(l), an = atan(l.y, l.x); vec2 m = rot(0.10) * l; float cr = min(box(m, vec2(3.6, 25.0), 1.5), box(m + vec2(0.0, 0.0), vec2(20.0, 3.6), 1.5)), sp = r - 33.0 - 8.0 * pow(abs(cos(an * 5.0)), 6.0); a = vec3(0.055, 0.020, 0.030); a = mix(a, vec3(0.80, 0.09, 0.12), aa(abs(r - 43.0) - 5.0)); a = mix(a, vec3(0.72, 0.07, 0.11), aa(sp)); a = mix(a, vec3(0.05, 0.015, 0.025), aa(r - 30.0)); a = mix(a, vec3(1.0, 0.95, 0.96), aa(cr)); a = mix(a, vec3(0.95), aa(abs(r - 53.0) - 1.7)); }
        float gl = dot(normalize(vec2(0.8, 0.6)), l) / R - sin(ang * 1.0 + t * 0.35) * 1.5; a = a * (0.80 + 0.28 * abs(cs)) + vec3(1.0, 0.92, 0.94) * (0.40 * exp(-pow(gl / 0.13, 2.0)) + 0.16 * exp(-pow((gl - 0.32) / 0.05, 2.0))); c = over(c, a, aa(d)); }
    float dn = smoothstep(0.72, 0.95, v) * smoothstep(0.0, 0.06, act); for (int i = 0; i < 12; i++) { float n = float(i), a = n / 12.0 * 2.0 * PI + seed * 6.0; vec2 s = vec2(0.0, 134.0) + vec2(cos(a), sin(a)) * (58.0 + 46.0 * (1.0 - act / 0.28)); c += mix(vec3(1.0, 0.3, 0.4), vec3(1.0, 0.85, 0.9), h1(n)) * dn * exp(-pow(length(q - s) / 1.9, 2.0)); }
    return c;
}
// ── пляшки ──
vec3 shelf(vec3 c, vec2 q) {
    c += mix(vec3(0.9, 0.25, 0.6), vec3(0.5, 0.25, 1.0), q.x / 368.0 + 0.5) * 0.34 * exp(-abs(q.y - 206.0) / 34.0) * step(q.y, FL); float mi = floor((mouse.x - 186.0 + 176.0) / 44.0);
    for (int i = 0; i < 8; i++) { float n = float(i), bv = band(n * 1.7 + 0.3), any = clamp((b0.x + b1.x + b2.x) * 3.0, 0.0, 1.0), lv = mix(0.42 + 0.20 * h1(n + 3.0) + 0.05 * sin(t * 0.8 + n), 0.14 + 0.86 * bv, any), hit = (abs(n - ex.z) < 0.5 ? act : 0.0), hv = hov * step(abs(mi - n), 0.1) * step(30.0, mouse.y - 88.0); vec3 cl = pal(n);
        vec2 o = q - vec2(-154.0 + 44.0 * n, FL - 1.0); if (abs(o.x) > 40.0) { c += cl * 0.0; continue; } o = rot(0.10 * hit * sin(t * 34.0)) * o; o.y += 3.0 * hv; float H = 74.0 + 22.0 * h1(n + 1.0), W = 14.5 + 3.0 * h1(n + 7.0), nk = 26.0 + 10.0 * h1(n + 9.0), rd = h1(n + 12.0) > 0.5 ? 4.0 : 9.0;
        float bd = box(o + vec2(0.0, H * 0.5), vec2(W, H * 0.5), rd), nd = box(o + vec2(0.0, H + nk * 0.5 - 4.0), vec2(4.6, nk * 0.5 + 4.0), 1.5), d = smin(bd, nd, 11.0), top = -H * lv * 0.93 - 3.0 + (1.0 + 4.0 * hit) * sin(o.x * 0.25 + t * 5.0 + n) * 0.8;
        c += cl * (0.16 + 0.75 * lv * lv * any + 0.9 * hit + 0.25 * hv) * 0.42 * exp(-max(d, 0.0) / 9.0) * step(q.y, FL + 1.0); if (q.y > FL) { c += cl * lv * 0.28 * exp(-pow(o.x / W, 2.0)) * exp(-(q.y - FL) / 17.0); continue; }
        vec3 gls = c * 0.45 + cl * 0.10; c = over(c, gls, aa(d) * 0.80); float li = max(d + 2.6, top - o.y); vec3 lq = cl * (0.50 + 0.55 * smoothstep(0.0, -H, o.y)) * (0.85 + 0.35 * vn(o * 0.09 + vec2(n * 7.0, t * 0.5))) * (0.85 + 0.75 * bv + 0.9 * hit); lq += vec3(1.0, 0.8, 0.9) * 0.5 * exp(-pow((o.y - top - 1.0) / 1.2, 2.0)); c = over(c, lq, aa(li) * 0.94);
        c += vec3(1.0, 0.88, 0.95) * 0.55 * exp(-pow((d + 1.0) / 1.0, 2.0)); c += vec3(1.0) * 0.42 * exp(-pow((o.x + W * 0.55) / 1.5, 2.0)) * smoothstep(-H + 2.0, -H + 14.0, o.y) * smoothstep(-6.0, -20.0, o.y);
        float lb = box(o + vec2(0.0, H * 0.40), vec2(W - 1.0, 12.0), 1.0); c = over(c, vec3(0.055, 0.018, 0.035), aa(lb) * 0.90); c += cl * 0.75 * exp(-pow((lb + 1.8) / 0.7, 2.0)) * aa(lb); vec2 fc = o + vec2(0.0, H * 0.40 - 1.0); float ey = min(box(vec2(abs(fc.x) - 4.0, fc.y), vec2(1.7, 2.3), 1.6), 9.0), hr = max(box(rot(0.5) * vec2(abs(fc.x) - 7.5, fc.y + 5.5), vec2(1.1, 3.4), 0.8), -9.0); c = over(c, vec3(1.0), aa(ey)); c = over(c, cl, aa(hr));
        float cp = box(o + vec2(0.0, H + nk + 1.0), vec2(5.8, 5.0), 1.6); c = over(c, vec3(0.13, 0.06, 0.16) + vec3(0.7, 0.5, 0.8) * 0.5 * exp(-pow((o.x + 2.6) / 1.2, 2.0)), aa(cp));
        if (hit > 0.0) { float r = length(q - vec2(-154.0 + 44.0 * n, FL - H - nk)); c += cl * hit * exp(-pow((r - (1.0 - act) * 90.0) / 2.6, 2.0)) * 0.9; } }
    return c;
}
// ── останнє замовлення ──
vec3 order(vec3 c, vec2 q) {
    float run = step(0.0, tim), lv = run > 0.5 ? tim : smoothstep(0.0, 0.55, act), gy0 = 62.0, gy1 = 206.0, ys = mix(gy1 - 8.0, gy0 + 9.0, lv); float s = clamp((q.y - gy0) / (gy1 - gy0), 0.0, 1.0), hw = mix(54.0, 42.0, s), dx = abs(q.x) - hw;
    c += vec3(1.0, 0.22, 0.58) * (0.08 + 0.42 * lv) * exp(-length((q - vec2(0.0, 145.0)) * vec2(1.0, 0.7)) / 48.0); c *= 1.0 - 0.6 * exp(-pow(q.x / 50.0, 2.0) - pow((q.y - 212.0) / 5.0, 2.0)); c += vec3(1.0, 0.3, 0.6) * 0.45 * lv * exp(-pow(q.x / 56.0, 2.0) - pow((q.y - 226.0) / 12.0, 2.0));
    float g = max(dx, max(gy0 - q.y, q.y - gy1)); c = over(c, c * 0.70 + vec3(0.09, 0.04, 0.07), aa(g) * 0.8);
    float wv = (0.5 + 1.6 * run + 5.0 * act + 5.0 * swirl); ys += wv * (0.6 * sin(q.x * 0.10 + t * 4.0) + 0.4 * sin(q.x * 0.17 - t * 5.3)); float in2 = max(max(dx + 3.0, q.y - gy1 + 9.0), ys - q.y); vec3 lq = liquid(q, ys, gy1, vec3(1.0, 0.68, 0.85), vec3(1.0, 0.20, 0.56), vec3(0.42, 0.07, 0.54)) + vec3(1.0, 0.82, 0.95) * bubbles(q, ys, gy1 - 10.0, 32.0, 0.3 + 0.6 * run); lq += vec3(1.0, 0.85, 0.95) * 0.6 * exp(-pow((q.y - ys - 1.0) / 1.4, 2.0)); c = over(c, lq, aa(in2) * 0.95);
    float X = q.x - 0.8 * sin(q.y * 0.06 + t * 5.0), w = 1.9 + 0.5 * sin(q.y * 0.15 + t * 14.0); if (run > 0.5 && q.y > 30.0 && q.y < ys) { c = over(c, mix(vec3(1.0, 0.30, 0.62), vec3(1.0, 0.88, 0.96), exp(-pow((X + 0.6) / 0.8, 2.0))), aa(abs(X) - w)); }
    for (int i = 0; i < 6; i++) { float n = float(i), l = fract(t * 1.6 + h1(n)); vec2 p = vec2((h1(n + 1.0) - 0.5) * 54.0 * l, ys - 22.0 * l * (1.0 - l) * 2.4 * h1(n + 2.0)); c += vec3(1.0, 0.6, 0.82) * run * exp(-pow(length(q - p) / 1.2, 2.0)); }
    c += vec3(1.0, 0.88, 0.95) * 0.62 * exp(-pow((dx + 1.2) / 1.3, 2.0)) * step(gy0, q.y) * step(q.y, gy1); float bt = box(q - vec2(0.0, gy1 - 3.5), vec2(hw, 4.6), 3.0); c = over(c, vec3(0.62, 0.32, 0.50) + vec3(1.0, 0.9, 0.95) * 0.5 * exp(-pow((q.y - gy1 + 6.0) / 1.0, 2.0)), aa(bt) * 0.72);
    c += vec3(1.0) * 0.42 * exp(-pow((q.x + hw * 0.76) / 2.6, 2.0)) * smoothstep(gy0 + 6.0, gy0 + 22.0, q.y) * smoothstep(gy1 - 22.0, gy1 - 50.0, q.y); c += vec3(1.0, 0.92, 0.97) * 0.85 * exp(-pow(ell(q - vec2(0.0, gy0), vec2(53.0, 5.0)) / 0.85, 2.0));
    // носик-дозатор
    float sp = box(q - vec2(0.0, 14.0), vec2(9.0, 16.0), 3.0), tp = max(abs(q.x) - mix(6.5, 3.2, clamp((q.y - 28.0) / 9.0, 0.0, 1.0)), max(27.0 - q.y, q.y - 37.0)); vec3 mt = vec3(0.70, 0.58, 0.68) * (0.28 + 0.9 * pow(0.5 + 0.5 * cos(q.x * 0.36 + 0.9), 2.0)); c = over(c, mt, aa(sp)); c = over(c, mt * 0.85, aa(tp));
    return c;
}
vec3 page(float m, vec2 q) { vec3 c = bar(q); if (m < 1.5) return goblet(c, q, clamp(bat, 0.03, 1.0)); if (m < 2.5) { return c + vec3(1.0, 0.24, 0.58) * 0.22 * exp(-length((q - vec2(0.0, 132.0)) / vec2(1.0, 1.3)) / 70.0); } if (m < 3.5) return coin(c, q); if (m < 4.5) return shelf(c, q); return order(c, q); }
void main() {
    vec2 p = qt_TexCoord0 * sz; vec2 q = vec2(p.x - 186.0, p.y - 88.0); float d = box(q - vec2(0.0, 133.0), vec2(184.0, 133.0), 14.0), a = aa(d); vec4 o = vec4(0.0);
    if (a > 0.0) {
        // перехід — косий мазок пензля
        float e = (q.x * 0.9 + (q.y - 133.0) * 0.45) / 440.0 + 0.5 + (vn(vec2(q.y * 0.075 + seed * 40.0, q.x * 0.010)) * 0.7 + vn(vec2(q.y * 0.30 + seed * 9.0, q.x * 0.02)) * 0.3 - 0.5) * 0.30, kk = k * 1.5 - 0.25, m = e < kk ? mode : prev; float al = m < 0.5 ? 0.0 : 1.0; vec3 c = al > 0.5 ? page(m, q) : vec3(0.0);
        float ln = k < 1.0 ? smoothstep(0.10, 0.075, abs(e - kk)) : 0.0; c = mix(c, c1.rgb * (0.85 + 0.35 * vn(vec2(q.y * 0.5, q.x * 0.02))), ln); al = max(al, ln);
        vec2 vg = q / vec2(184.0, 133.0) - vec2(0.0, 1.0); c *= 1.0 - 0.30 * smoothstep(0.75, 1.5, length(vg)) * step(ln, 0.5); c += vec3(1.0, 0.70, 0.84) * 0.42 * exp(-pow((d + 0.8) / 0.8, 2.0)); c = c / (1.0 + max(vec3(0.0), c - 0.85) * 0.6); o = vec4(clamp(c, 0.0, 1.0), 1.0) * a * al;
    }
    fragColor = o * qt_Opacity;
}
