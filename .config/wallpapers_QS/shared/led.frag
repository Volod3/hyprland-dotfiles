#version 440
// Світлодіодне табло (Nothing): стрічка src (1 піксель = 1 діод) їде плавно — діоди перетікають один в одного.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 grid; vec2 tex; float off; float hov; vec2 mouse; vec4 mark; };
layout(binding = 1) uniform sampler2D src;
void main() {
    vec2 g = qt_TexCoord0 * grid, k = floor(g), f = (fract(g) - 0.5) * 2.0; float X = k.x + off, a = floor(X), w = X - a;
    vec4 A = texture(src, (vec2(a, k.y) + 0.5) / tex), B = texture(src, (vec2(a + 1.0, k.y) + 0.5) / tex);
    if (a < 0.0 || a >= tex.x) A = vec4(0.0); if (a + 1.0 < 0.0 || a + 1.0 >= tex.x) B = vec4(0.0);
    vec4 v = mix(A, B, w); float l = length(f), dot_ = 1.0 - smoothstep(0.62, 0.86, l), nr = exp(-dot(k + 0.5 - mouse, k + 0.5 - mouse) / 14.0) * hov;
    vec3 c = max(vec3(0.085 + 0.20 * nr), v.rgb); fragColor = vec4(c * dot_ + v.rgb * 0.16 * exp(-l * 1.4), 1.0) * qt_Opacity;
}
