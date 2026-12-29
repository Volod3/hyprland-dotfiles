#version 440
// Нічний схил для сноубордиста (nshell/Rider.qml). Форма схилу така сама, як у hill() там: змінюєш тут — змінюй і там.
// x0 — світова координата лівого краю, ex — рядок сліду, dip — ex/ey: сніговик; b — музика для дальніх хребтів
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 sz; float x0; float t; float rx; float ry; float gr; float lift; vec4 b0; vec4 b1; vec4 c1; };
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 3; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 3.7; a *= 0.5; } return s; }
float rough(float x) { float s = 0.0, a = 0.5; for (int i = 0; i < 3; i++) { float c = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); s += a * mix(h1(c), h1(c + 1.0), f); x = x * 2.03 + 5.7; a *= 0.5; } return s; }      // лінія хребта
float hill(float x) { return 214.0 + 40.0 * sin(x / 310.0 + 0.4) + 21.0 * sin(x / 143.0 + 1.7) + 6.0 * sin(x / 67.0); }
float band(float i) { i = clamp(i, 0.0, 7.0); vec4 v = i < 4.0 ? b0 : b1; float j = mod(floor(i), 4.0); return j < 1.0 ? v.x : j < 2.0 ? v.y : j < 3.0 ? v.z : v.w; }
float pine(vec2 p, float cell, float lo, float hi, float sd, float dens, float px) {     // p.y — від землі вгору додатний
    float o = 0.0; for (int i = -1; i <= 1; i++) { float c = floor(p.x / cell) + float(i); if (h1(c * 1.7 + sd) > dens) continue; float h = mix(lo, hi, h1(c + sd)), X = p.x - (c + 0.5 + (h1(c + sd + 4.0) - 0.5) * 0.6) * cell, y = 1.0 - p.y / h; if (y < 0.0 || y > 1.12) continue; float tr = fract(y * 5.5), w = h * (0.03 + 0.27 * y) * (0.48 + 0.62 * tr); o = max(o, smoothstep(px, -px, abs(X + 1.5 * sin(t * 0.8 + c) * (1.0 - y)) - (y < 0.92 ? w : h * 0.035))); } return o; }
void main() {
    vec2 p = qt_TexCoord0 * sz; vec4 o = vec4(0.0); vec3 fog = vec3(0.10, 0.19, 0.38);
    float x = p.x + x0, H = hill(x), d = p.y - H, m = hill(x + 1.0) - H, a = clamp(d + 0.5, 0.0, 1.0);
    float tf = pine(vec2(p.x + x0 * 1.35, sz.y + 26.0 - p.y), 330.0, 95.0, 150.0, 17.0, 0.60, 1.2);      // ялинки зовсім близько
    if (a < 1.0 && tf < 1.0) {      // усе, що за схилом: від ближнього хребта до дальнього, поки щось видно
        float tb = d > -84.0 ? pine(vec2(x, 3.0 - d), 74.0, 34.0, 78.0, 5.0, 0.55, 0.9) : 0.0;
        for (int i = 2; i >= 0; i--) { if (o.a > 0.995) break; float f = float(i), k = 0.10 + 0.13 * f, x = p.x + x0 * k + f * 700.0; if (p.y < 112.0 + 36.0 * f - 90.0) continue;      // дальні хребти: під музику дихають
            float bv = mix(band(floor(mod(x / 150.0, 8.0))), band(floor(mod(x / 150.0 + 1.0, 8.0))), smoothstep(0.0, 1.0, fract(x / 150.0)));
            float y0 = 112.0 + 36.0 * f - (34.0 - 5.0 * f) * (rough(x / (150.0 - 22.0 * f) + f * 17.0) * 2.0 - 0.7) - 30.0 * bv * (1.0 - 0.2 * f), d = p.y - y0, tr = i > 0 && d < 0.5 && d > -50.0 ? pine(vec2(x, -d), 15.0 + 6.0 * f, 10.0 + 6.0 * f, 24.0 + 12.0 * f, f * 31.0, 0.85, 0.9) : 0.0, a = max(clamp(d + 0.5, 0.0, 1.0), tr); if (a <= 0.0) continue;
            vec3 c = mix(vec3(0.030, 0.060, 0.135), vec3(0.055, 0.105, 0.215), 0.5 - 0.35 * f); c = mix(c, fog * (0.9 - 0.15 * f), smoothstep(8.0, 95.0, d) * 0.62); c += vec3(0.35, 0.52, 0.85) * 0.22 * exp(-max(d, 0.0) / 3.0) * (1.0 - tr) * step(0.0, d); if (i == 0) a *= 0.88; o += vec4(c * a, a) * (1.0 - o.a); }
        o.rgb /= max(o.a, 0.001);
        if (tb > 0.0) { float sn = smoothstep(0.55, 0.62, vn(vec2(x * 0.22, (p.y - H) * 0.33))); vec3 c = mix(vec3(0.018, 0.045, 0.085), vec3(0.40, 0.55, 0.80), sn * 0.55); o = vec4(mix(o.rgb, c, tb), tb + o.a * (1.0 - tb)); }
    }
    if (a > 0.0 && tf < 1.0) {
        float li = clamp(0.62 - m * 0.95, 0.0, 1.0), n = fbm(vec2(x * 0.011, d * 0.05 + x * 0.002)), v = smoothstep(0.0, 105.0, d); vec3 c = mix(vec3(0.62, 0.77, 1.0), vec3(0.88, 0.95, 1.0), li) * 0.92; c = mix(c, vec3(0.15, 0.27, 0.55), pow(v, 0.62)); c *= 0.86 + 0.30 * n; c += vec3(1.0) * 0.22 * exp(-d / 1.8);
        c -= vec3(0.075, 0.055, 0.03) * smoothstep(0.46, 0.72, fbm(vec2(x * 0.0085, d * 0.085 - m * 6.0))) * smoothstep(4.0, 26.0, d); vec2 g = floor(vec2(x, p.y) / 3.0); c += vec3(0.9, 0.95, 1.0) * step(0.985, h2(g)) * pow(max(0.0, sin(t * 2.2 + h2(g + 3.0) * 60.0 + x0 * 0.02)), 6.0) * 0.75 * (1.0 - v);
        // слід дошки й світло налобного ліхтаря
        if (p.x < rx - 6.0) c -= 0.20 * gr * smoothstep(2.2, 0.6, abs(d - 3.2)) * smoothstep(0.0, 120.0, p.x) ; vec2 q = p - vec2(rx, ry); float lp = exp(-pow((q.x - 95.0) / 85.0, 2.0)) * exp(-abs(d) / 26.0) * smoothstep(0.0, 30.0, q.x) * exp(-lift / 120.0); c += vec3(1.0, 0.82, 0.55) * 0.34 * lp; c *= 1.0 - 0.34 * exp(-pow(q.x / (24.0 + lift * 0.12), 2.0)) * exp(-pow((d - 3.0) / 5.0, 2.0)) * exp(-lift / 90.0);
        o = vec4(mix(o.rgb, c, a), a + o.a * (1.0 - a)); }
    if (tf > 0.0) o = vec4(mix(o.rgb, vec3(0.010, 0.022, 0.050), tf), tf + o.a * (1.0 - tf));      // ялинки зовсім близько
    o.rgb = clamp(o.rgb, 0.0, 1.0) * o.a; o *= smoothstep(0.0, 60.0, p.y); fragColor = o * qt_Opacity;
}
