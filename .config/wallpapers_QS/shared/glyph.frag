#version 440
// Світло Glyph біля краю екрана: півкільце, довга смуга із сегментів, крапка й коротка риска — з м'яким сяйвом на стіл.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o glyph.frag.qsb glyph.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;          // px
    vec4 zone;        // яскравість: риска згори, смуга, півкільце, крапка
    float level;      // 0…1 — смуга показує рівень; -1 — світиться вся
    float flip;       // 1 — правий край
    vec4 tint;        // колір світла
    vec4 mark;        // колір крапки
};
float cap(vec2 p, vec2 a, vec2 b, float r) { vec2 q = p - a, d = b - a; return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0)) - r; }
vec2 lamp(float d, float k) { return k * vec2(1.0 - smoothstep(-0.7, 0.7, d), exp(-max(d, 0.0) / 9.0) * 0.30 + exp(-max(d, 0.0) / 30.0) * 0.12); }
void main() {
    vec2 p = qt_TexCoord0 * sz;
    if (flip > 0.5) p.x = sz.x - p.x;
    float h = sz.y, x0 = 9.0, w = 3.2;
    vec2 s = lamp(cap(p, vec2(x0, h * 0.09), vec2(x0, h * 0.15), w), zone.x);
    vec2 c = p - vec2(x0 - 1.0, h * 0.27);                                           // півкільце, що виходить з краю
    float ring = max(abs(length(c) - h * 0.066) - w, -p.x - 2.0);
    s = max(s, lamp(ring, zone.z));
    float a = h * 0.40, b = h * 0.80;      // смуга: 20 сегментів по 5 %, рахуючи знизу
    float bar = cap(p, vec2(x0, a), vec2(x0, b), w), n = 20.0, seg = (b - a) / n, f = abs(fract((b - p.y) / seg) - 0.5) * seg;
    float full = level < 0.0 ? 1.0 : floor(level * n + 0.5) / n;                      // сяйво — лише від запаленої частини, без різкої межі
    vec2 lit = full > 0.0 ? lamp(cap(p, vec2(x0, b - full * (b - a)), vec2(x0, b), w), zone.y) : vec2(0.0);
    vec2 l = vec2(max(lit.x, lamp(bar, zone.y).x * 0.10 * step(0.0, level)), lit.y); l.x *= 1.0 - smoothstep(seg * 0.5 - 2.2, seg * 0.5 - 1.2, f) * step(0.0, level); s = max(s, l);
    vec2 dot_ = lamp(length(p - vec2(x0, h * 0.86)) - w * 1.35, zone.w);
    float al = clamp(max(s.x, s.y), 0.0, 1.0), ad = clamp(max(dot_.x, dot_.y), 0.0, 1.0);
    vec4 o = vec4(tint.rgb * al, al), q = vec4(mark.rgb * ad, ad);
    o = o * (1.0 - q.a) + q;
    float edge = smoothstep(sz.x, sz.x * 0.55, p.x);                                  // сяйво не обривається на межі вікна
    fragColor = o * edge * qt_Opacity;
}
