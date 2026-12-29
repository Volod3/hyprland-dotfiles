#version 440
// «Рідке скло»: форма, тонування, світна грань і лінза по краю. Розмиття під ним робить Hyprland.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o glass.frag.qsb glass.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;          // розмір у px
    float r;          // радіус кутів
    float hang;       // 1 — «бульбашка», що звисає від верхнього краю екрана
    vec4 tint;        // колір скла (альфа — густина)
    vec4 glow;        // колір грані; альфа — сила
    float rim;        // сила білої грані
    float lens;       // ширина лінзи по краю, px
    vec2 mouse;       // курсор, px
    float lit;        // світло від курсора 0…1
};
float box(vec2 p, vec2 b, float rr) { vec2 q = abs(p) - b + rr; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rr; }
float bubble(vec2 p) {
    const float f = 8.0, A = 20.0, n = 1.7;
    float px = sz.x * 0.5 - abs(p.x - sz.x * 0.5), h = sz.y - f - 1.0;
    if (p.y < f) return f - length(vec2(max(px, 0.0), f - p.y));
    float u = max((f + A - px) / A, 1e-4), v = max((p.y - f) / h, 1e-4);
    float s = pow(u, n) + pow(v, n), k = pow(s, 1.0 / n);
    vec2 g = pow(s, 1.0 / n - 1.0) * vec2(pow(u, n - 1.0) / A, pow(v, n - 1.0) / h);
    return (k - 1.0) / max(length(g), 1e-4);
}
float dist(vec2 p) { return hang > 0.5 ? bubble(p) : box(p - sz * 0.5, sz * 0.5 - 0.5, min(r, min(sz.x, sz.y) * 0.5 - 0.5)); }
void main() {
    vec2 p = qt_TexCoord0 * sz;
    float d = dist(p), e = 0.75;
    float cover = 1.0 - smoothstep(-e, e, d);
    if (cover <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 n = vec2(dist(p + vec2(e, 0.0)) - dist(p - vec2(e, 0.0)), dist(p + vec2(0.0, e)) - dist(p - vec2(0.0, e)));
    n /= max(length(n), 1e-4);
    float y = p.y / sz.y;
    // грань: світло зліва-згори й відбиток справа-знизу
    float li = dot(n, normalize(vec2(-0.55, -0.83)));
    float line = exp(-pow((d + 0.9) / 0.75, 2.0));
    float edge = line * (0.16 + 0.84 * pow(abs(li), 1.6) * (li > 0.0 ? 1.0 : 0.62));
    // лінза: край ніби товщий, з ледь помітним розкладом кольору
    vec3 band = exp((vec3(d) + vec3(-0.8, 0.0, 0.8)) / max(lens, 0.5)) * 0.13 * (0.35 + 0.65 * abs(li));
    float gloss = 0.055 * pow(1.0 - y, 2.2);
    vec3 add;
    if (hang > 0.5) {
        float up = smoothstep(0.12, 1.0, y);                                   // зверху грань зникає — бульбашка росте з краю екрана
        float ln = exp(-pow((d + 1.0) / 0.9, 2.0));
        add = glow.rgb * glow.a * (ln * up + 0.30 * exp(d / 5.0) * up * up) + vec3(rim) * band * up;
    } else {
        add = mix(vec3(1.0), glow.rgb, glow.a) * rim * edge + band * rim;
    }
    add += gloss * rim;
    if (lit > 0.001) {                                                         // світло курсора: м'яка пляма й яскравіша грань поруч
        float m = length(p - mouse), side = hang > 0.5 ? smoothstep(0.12, 1.0, y) : 1.0;
        add += lit * (exp(-m * m / 1100.0) * 0.13 + exp(-m * m / 2600.0) * line * 0.75 * side) * mix(vec3(1.0), glow.rgb, 0.35 * glow.a);
    }
    float a = tint.a;
    vec3 c = tint.rgb * a + add;                                               // попередньо помножений колір
    float al = clamp(max(a, 0.0) + (1.0 - a) * max(add.r, max(add.g, add.b)), 0.0, 1.0);
    c += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * al;
    fragColor = vec4(min(c, vec3(al)), al) * cover * qt_Opacity;
}
