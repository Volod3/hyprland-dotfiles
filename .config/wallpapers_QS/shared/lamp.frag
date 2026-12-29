#version 440
// Ліхтарик «Живої гори» (nshell/Alive.qml): тепле світло навколо курсора лягає на рельєф. tex — slopes.png: яскравість, рельєф, дерева спереду
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 at; vec2 scr; vec2 sz; float t; float on; };
layout(binding = 1) uniform sampler2D tex;
void main() {
    vec2 p = at + (qt_TexCoord0 - 0.5) * sz, uv = p / scr; vec3 m = texture(tex, uv).rgb; float r = length(qt_TexCoord0 - 0.5) * 2.0; vec2 e = vec2(1.6) / scr;
    float gx = texture(tex, uv + vec2(e.x, 0.0)).r - texture(tex, uv - vec2(e.x, 0.0)).r, gy = texture(tex, uv + vec2(0.0, e.y)).r - texture(tex, uv - vec2(0.0, e.y)).r; vec2 d = normalize(qt_TexCoord0 - 0.5 + 1e-4);
    float core = exp(-r * r * 7.0), fall = exp(-r * r * 2.6) * smoothstep(1.0, 0.72, r), rel = 1.0 - dot(d, vec2(gx, gy)) * 2.2, fl = 0.97 + 0.03 * sin(t * 7.0) * sin(t * 4.3);
    vec3 c = vec3(1.0, 0.80, 0.52) * (m.r * (1.15 - 0.62 * m.r) + 0.045) * (fall * 0.62 + core * 0.42) * clamp(rel, 0.4, 1.9) * m.g * fl; c += vec3(1.0, 0.72, 0.40) * 0.035 * core * (1.0 - m.g);
    fragColor = vec4(c * on, 0.0) * qt_Opacity;                                           // лише додає світла
}
