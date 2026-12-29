#version 440
// «Рідке скло» із заломленням. По краю картки — опукла фаска: вона справді викривляє те, що під вікном
// (знімок тла в момент відкриття, Backdrop.qml), з розкладом кольору. Середину розмиває наживо Hyprland.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o liquid.frag.qsb liquid.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;          // розмір картки, px
    vec2 pos;         // її місце на екрані, px
    vec2 scr;         // розмір екрана, px
    vec2 mouse;       // курсор усередині картки, px
    vec4 tint;        // колір скла; альфа — густина на темному тлі (на світлому шейдер додає сам)
    vec4 glow;        // колір грані; альфа — сила
    float r;          // радіус кутів
    float rim;        // сила відблиску грані
    float band;       // ширина фаски, px
    float bend;       // сила заломлення, px
    float lit;        // 0..1 — світло під курсором
    float sheen;      // 0..1 — відблиск, що пробігає при відкритті
    float ready;      // 0..1 — знімок тла є
    float gain;       // яскравість заломленого тла (менше — якщо під карткою затемнення)
    float style;      // матеріал теми
    vec4 c1;
    vec4 c2;
};
layout(binding = 1) uniform sampler2D src;
// ── матеріал теми (shared/Skin.qml): st 1 — діоди Nothing, 2 — неон, 3 — зорі, 4 — екран касетника, 5 — рожевий напій ──
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 skin(float st, vec2 p, vec2 size, float d, float near, vec3 a, vec3 b) {
    float line = exp(-pow((d + 1.0) / 0.8, 2.0)), y = p.y / size.y, x = p.x / size.x;
    if (st < 0.5) return vec3(0.0);
    if (st < 1.5) {                                                            // сітка діодів: світяться лише біля курсора
        vec2 g = (fract(p / 5.0) - 0.5) * 5.0; float dt = 1.0 - smoothstep(0.75, 1.45, length(g));
        return vec3(1.0) * dt * step(d, -4.0) * (0.035 + 0.55 * near);
    }
    if (st < 2.5) {                                                            // трубка: ядро й ореол, колір перетікає вздовж
        vec3 c = mix(a, b, smoothstep(0.1, 0.9, x));
        return c * (0.55 * line + 0.16 * exp(d / 7.0) + 0.10 * near);
    }
    if (st < 3.5) {                                                            // дрібні зорі, що яскравішають під курсором
        vec2 c = floor(p / 13.0); float r = h21(c); vec2 o = (vec2(h21(c + 3.1), h21(c + 7.7)) - 0.5) * 8.0;
        float s = step(0.80, r) * exp(-pow(length(fract(p / 13.0) * 13.0 - 6.5 - o) / 0.85, 2.0));
        return mix(vec3(1.0), a, 0.4) * s * step(d, -3.0) * (0.13 + 0.25 * r * r + 0.7 * near) + a * 0.06 * exp(d / 14.0);
    }
    if (st < 4.5) {                                                            // рядки екрана й розшарований край
        float sc = 0.5 + 0.5 * cos(p.y * 2.0944); vec3 c = mix(b, a, smoothstep(0.0, 1.0, y));
        return c * (0.030 * sc + 0.10 * exp((p.y - size.y) / 16.0) + 0.10 * near * sc) + 0.45 * line * mix(c, vec3(0.18, 0.82, 1.0), step(0.5, x) * 0.75);
    }
    vec3 c = mix(a, b, y); float v = 0.0;                                      // напій: густішає донизу, у ньому бульбашки
    vec2 q = floor(p / 17.0); float r = h21(q); vec2 o = (vec2(h21(q + 1.7), h21(q + 5.3)) - 0.5) * 9.0; float l = length(fract(p / 17.0) * 17.0 - 8.5 - o), R = 1.0 + 2.2 * h21(q + 9.0);
    v = step(0.70, r) * (exp(-pow((l - R) / 0.55, 2.0)) * 0.55 + 0.12 * step(l, R)) * smoothstep(0.10, 0.9, y) * step(d, -4.0);
    return c * (0.16 * pow(y, 2.2) * exp((p.y - size.y) / max(size.y * 0.5, 26.0)) * 1.6 + 0.42 * line * (0.35 + 0.65 * y) + 0.12 * near) + mix(vec3(1.0), a, 0.55) * v * (0.16 + 0.6 * near);
}
float dist(vec2 p) { vec2 b = sz * 0.5 - 0.5; float k = min(r, min(b.x, b.y)); vec2 q = abs(p - sz * 0.5) - b + k; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - k; }
vec3 bg(vec2 p, float lod) { return textureLod(src, clamp((pos + p) / scr, vec2(0.001), vec2(0.999)), lod).rgb; }
// матове тло картки: 9 проб дрібного рівня знімка — рівно й без «кубиків». Розмиває сам шейдер, а не Hyprland на кожному кадрі
vec3 frost(vec2 p) {
    vec3 s = bg(p, 4.4) * 2.0;
    for (int i = 0; i < 8; i++) { float w = float(i) * 0.785398, q = mod(float(i), 2.0) < 0.5 ? 17.0 : 30.0; s += bg(p + vec2(cos(w), sin(w)) * q, 4.4); }
    s *= 0.1; float l = dot(s, vec3(0.299, 0.587, 0.114));
    return min(mix(vec3(l), s, 1.22) * gain, vec3(0.94));
}
void main() {
    vec2 p = qt_TexCoord0 * sz;
    float d = dist(p), e = 0.75;
    float cover = 1.0 - smoothstep(-e, e, d);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 n = vec2(dist(p + vec2(e, 0.0)) - dist(p - vec2(e, 0.0)), dist(p + vec2(0.0, e)) - dist(p - vec2(0.0, e)));
    n /= max(length(n), 1e-4);
    if (style > 0.5 && style < 1.5 && tint.a < 0.99) {                         // Nothing: матовий чорний, тонка лінія, діоди під курсором і в кутку
        float nr = exp(-dot(p - mouse, p - mouse) / 5200.0) * lit;
        float s0 = (p.x + p.y) / (sz.x + sz.y), sw0 = sheen * 1.5 - 0.25, run = exp(-pow((s0 - sw0) / 0.07, 2.0)) * step(0.001, sheen) * step(sheen, 0.999);
        float corner = exp(-length(p - vec2(sz.x, 0.0)) / 90.0) * 0.35;
        vec3 ad = vec3(1.0) * exp(-pow((d + 0.9) / 0.7, 2.0)) * (0.22 + 0.5 * nr) + skin(1.0, p, sz, d, nr * 0.55 + corner + run * 0.8, c1.rgb, c2.rgb);
        vec3 base = ready > 0.5 ? mix(frost(p), tint.rgb, 0.93) : tint.rgb;
        fragColor = vec4(min(base + ad, vec3(1.0)), 1.0) * cover * qt_Opacity; return;
    }
    // густина: на світлому тлі скло темніше — текст завжди читається
    float lum = dot(bg(p, 5.0), vec3(0.299, 0.587, 0.114)) * ready;
    float a = tint.a >= 0.99 ? 1.0 : clamp(tint.a + 0.34 * smoothstep(0.30, 0.85, lum), 0.0, 0.92);
    if (ready < 0.5 && tint.a < 0.99) a = max(a, 0.93);                            // знімка нема — майже суцільна картка
    vec3 c = tint.rgb * a; float al = a;
    if (ready > 0.5 && tint.a < 0.99) { c = mix(frost(p), tint.rgb, a); al = 1.0; }
    // фаска
    float t = clamp(1.0 + d / band, 0.0, 1.0);
    float k = smoothstep(0.0, 0.7, t) * ready * step(tint.a, 0.989);
    if (k > 0.0) {
        float f = 1.0 - sqrt(max(1.0 - t * t, 0.0));                           // профіль чверті кола: край гне найсильніше
        float lod = mix(3.6, 1.9, t);
        vec2 o = -n * bend * f;
        vec3 q = vec3(bg(p + o * 0.93, lod).r, bg(p + o, lod).g, bg(p + o * 1.07, lod).b);
        q /= 1.0 + 1.5 * max(dot(q, vec3(0.299, 0.587, 0.114)) - 0.40, 0.0);     // дуже світле (цифри годинника, сніг) не лишає на краю білої смуги
        q = min(q * gain, vec3(0.92));
        float at = a * mix(1.0, 0.50, t);                                    // фаска прозоріша за середину
        vec3 edge = mix(q, tint.rgb, at);
        c = mix(c, edge, k); al = mix(al, 1.0, k);
    }
    // світло на грані
    vec2 L = normalize(vec2(-0.55, -0.83));
    float li = dot(n, L);
    float line = exp(-pow((d + 1.0) / 0.8, 2.0));
    float near = exp(-dot(p - mouse, p - mouse) / 16000.0) * lit;
    float spec = line * (0.14 + 0.86 * pow(abs(li), 1.5) * (li > 0.0 ? 1.0 : 0.6) + 0.9 * near);
    float inner = exp(-pow((d + band * 0.55) / (band * 0.30), 2.0)) * 0.05 * max(li, 0.0);
    float gloss = 0.05 * pow(1.0 - p.y / sz.y, 2.4);
    vec3 add = mix(vec3(1.0), glow.rgb, glow.a) * rim * spec + rim * (inner + gloss);
    add += vec3(1.0) * near * 0.045;
    float s = (p.x + p.y * 0.55) / (sz.x + sz.y * 0.55), sw = sheen * 1.5 - 0.25;
    add += vec3(1.0) * 0.12 * exp(-pow((s - sw) / 0.10, 2.0)) * step(0.001, sheen) * step(sheen, 0.999);
    if (style > 1.5) add = add * 0.8 + skin(style, p, sz, d, near * 0.5, c1.rgb, c2.rgb) * (0.75 + 0.6 * exp(-pow((s - sw) / 0.10, 2.0)) * step(0.001, sheen) * step(sheen, 0.999));
    c += add; al = clamp(al + (1.0 - al) * max(add.r, max(add.g, add.b)), 0.0, 1.0);
    c += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * al;
    fragColor = vec4(min(c, vec3(al)), al) * cover * qt_Opacity;
}
