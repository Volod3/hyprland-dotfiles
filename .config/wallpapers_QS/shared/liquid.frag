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
};
layout(binding = 1) uniform sampler2D src;
float dist(vec2 p) { vec2 b = sz * 0.5 - 0.5; float k = min(r, min(b.x, b.y)); vec2 q = abs(p - sz * 0.5) - b + k; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - k; }
vec3 bg(vec2 p, float lod) { return textureLod(src, clamp((pos + p) / scr, vec2(0.001), vec2(0.999)), lod).rgb; }
// матове тло картки: 9 проб дрібного рівня знімка — рівно й без «кубиків». Розмиває сам шейдер, а не Hyprland на кожному кадрі
vec3 frost(vec2 p) {
    vec3 s = bg(p, 4.4) * 2.0;
    for (int i = 0; i < 8; i++) { float w = float(i) * 0.785398, q = (i & 1) == 0 ? 17.0 : 30.0; s += bg(p + vec2(cos(w), sin(w)) * q, 4.4); }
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
    c += add; al = clamp(al + (1.0 - al) * max(add.r, max(add.g, add.b)), 0.0, 1.0);
    c += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * al;
    fragColor = vec4(min(c, vec3(al)), al) * cover * qt_Opacity;
}
