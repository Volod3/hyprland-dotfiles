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
    float style;      // матеріал теми
    vec4 c1;
    vec4 c2;
    float ox;         // лівий край поверхні на екрані, px: візерунок матеріалу стоїть на місці, коли край їде
};
// ── матеріал теми (shared/Skin.qml): st 1 — діоди Nothing, 2 — неон, 3 — зорі, 4 — екран касетника, 5 — рожевий напій ──
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
vec3 skin(float st, vec2 p, vec2 w, vec2 size, float d, float near, vec3 a, vec3 b) {
    float line = exp(-pow((d + 1.0) / 0.8, 2.0)), y = p.y / size.y, x = p.x / size.x;
    if (st < 0.5) return vec3(0.0);
    if (st < 1.5) {                                                            // сітка діодів: світяться лише біля курсора
        vec2 g = (fract(w / 5.0) - 0.5) * 5.0; float dt = 1.0 - smoothstep(0.75, 1.45, length(g));
        return vec3(1.0) * dt * step(d, -4.0) * (0.035 + 0.55 * near);
    }
    if (st < 2.5) {                                                            // трубка: ядро й ореол, колір перетікає вздовж
        vec3 c = mix(a, b, smoothstep(0.1, 0.9, x));
        return c * (0.55 * line + 0.16 * exp(d / 7.0) + 0.10 * near);
    }
    if (st < 3.5) {                                                            // дрібні зорі, що яскравішають під курсором
        vec2 c = floor(w / 13.0); float r = h21(c); vec2 o = (vec2(h21(c + 3.1), h21(c + 7.7)) - 0.5) * 8.0;
        float s = step(0.80, r) * exp(-pow(length(fract(w / 13.0) * 13.0 - 6.5 - o) / 0.85, 2.0));
        return mix(vec3(1.0), a, 0.4) * s * step(d, -3.0) * (0.13 + 0.25 * r * r + 0.7 * near) + a * 0.06 * exp(d / 14.0);
    }
    if (st < 4.5) {                                                            // рядки екрана й розшарований край
        float sc = 0.5 + 0.5 * cos(p.y * 2.0944); vec3 c = mix(b, a, smoothstep(0.0, 1.0, y));
        return c * (0.030 * sc + 0.10 * exp((p.y - size.y) / 16.0) + 0.10 * near * sc) + 0.45 * line * mix(c, vec3(0.18, 0.82, 1.0), step(0.5, x) * 0.75);
    }
    vec3 c = mix(a, b, y); float v = 0.0;                                      // напій: густішає донизу, у ньому бульбашки
    vec2 q = floor(w / 17.0); float r = h21(q); vec2 o = (vec2(h21(q + 1.7), h21(q + 5.3)) - 0.5) * 9.0; float l = length(fract(w / 17.0) * 17.0 - 8.5 - o), R = 1.0 + 2.2 * h21(q + 9.0);
    v = step(0.70, r) * (exp(-pow((l - R) / 0.55, 2.0)) * 0.55 + 0.12 * step(l, R)) * smoothstep(0.10, 0.9, y) * step(d, -4.0);
    return c * (0.16 * pow(y, 2.2) * exp((p.y - size.y) / max(size.y * 0.5, 26.0)) * 1.6 + 0.42 * line * (0.35 + 0.65 * y) + 0.12 * near) + mix(vec3(1.0), a, 0.55) * v * (0.16 + 0.6 * near);
}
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
    if (style > 0.5 && style < 1.5) {                                          // Nothing: матова поверхня, тонка рівна лінія, жодних лінз
        float side = hang > 0.5 ? smoothstep(0.0, 0.35, y) : 1.0, m = length(p - mouse);
        float hl = exp(-pow((d + 0.8) / 0.62, 2.0)) * side;
        vec3 ad = vec3(1.0) * hl * (hang > 0.5 ? 0.30 : 0.26 * min(rim, 1.0)) + (hang > 0.5 ? skin(1.0, p, p + vec2(ox, 0.0), sz, d, exp(-m * m / 1500.0) * lit, c1.rgb, c2.rgb) : vec3(0.0));
        float ta = tint.a > 0.0 ? max(tint.a, hang > 0.5 ? 0.90 : tint.a) : 0.0, aa = clamp(ta + (1.0 - ta) * ad.r, 0.0, 1.0);
        fragColor = vec4(min(tint.rgb * ta + ad, vec3(aa)), aa) * cover * qt_Opacity; return;
    }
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
    if (style > 1.5 && hang > 0.5) { float m = length(p - mouse); add = add * 0.72 + skin(style, p, p + vec2(ox, 0.0), sz, d, exp(-m * m / 1500.0) * lit, c1.rgb, c2.rgb) * smoothstep(0.02, 0.5, y); }
    float a = tint.a;
    vec3 c = tint.rgb * a + add;                                               // попередньо помножений колір
    float al = clamp(max(a, 0.0) + (1.0 - a) * max(add.r, max(add.g, add.b)), 0.0, 1.0);
    c += (fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0 * al;
    fragColor = vec4(min(c, vec3(al)), al) * cover * qt_Opacity;
}
