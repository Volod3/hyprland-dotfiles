#version 440
// Тло під «бульбашкою» верхньої панелі: шматок шпалер, розмитий один раз (маленька картинка, бікубічно розтягнута).
// Раніше його щокадру розмивав Hyprland — це коштувало половину відеочіпа. Форма така сама, як bubble() у glass.frag.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 sz; vec2 scr; vec2 tex; float x0; };
layout(binding = 1) uniform sampler2D src;
float bubble(vec2 p) {
    const float f = 8.0, A = 20.0, n = 1.7;
    float px = sz.x * 0.5 - abs(p.x - sz.x * 0.5), h = sz.y - f - 1.0;
    if (p.y < f) return f - length(vec2(max(px, 0.0), f - p.y));
    float u = max((f + A - px) / A, 1e-4), v = max((p.y - f) / h, 1e-4), s = pow(u, n) + pow(v, n), k = pow(s, 1.0 / n);
    vec2 g = pow(s, 1.0 / n - 1.0) * vec2(pow(u, n - 1.0) / A, pow(v, n - 1.0) / h);
    return (k - 1.0) / max(length(g), 1e-4);
}
vec3 cubic(vec2 u) {      // B-сплайн чотирма вибірками — без видимих квадратів
    vec2 q = u * tex - 0.5, i = floor(q), f = q - i, f2 = f * f, f3 = f2 * f;
    vec2 w0 = (1.0 - 3.0 * f + 3.0 * f2 - f3) / 6.0, w1 = (4.0 - 6.0 * f2 + 3.0 * f3) / 6.0, w3 = f3 / 6.0, w2 = 1.0 - w0 - w1 - w3;
    vec2 a = w0 + w1, b = w2 + w3, pa = (i - 0.5 + w1 / a) / tex, pb = (i + 1.5 + w3 / b) / tex;
    return (texture(src, pa).rgb * a.x + texture(src, vec2(pb.x, pa.y)).rgb * b.x) * a.y + (texture(src, vec2(pa.x, pb.y)).rgb * a.x + texture(src, pb).rgb * b.x) * b.y;
}
void main() {
    vec2 p = qt_TexCoord0 * sz; float a = 1.0 - smoothstep(-0.75, 0.75, bubble(p));
    vec3 c = cubic(vec2((x0 + p.x) / scr.x, (p.y * 1.6 + 6.0) / scr.y)); float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); c = clamp(mix(vec3(l), c, 1.22), 0.0, 1.0);
    fragColor = vec4(c, 1.0) * a * qt_Opacity;
}
