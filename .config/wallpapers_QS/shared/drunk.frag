#version 440
// Сп'яніння в грі на чарки (nshell/Reflux.qml): двоїться в очах, картинка м'яко пливе. d — 0…1.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; float d; float t; };
layout(binding = 1) uniform sampler2D source;
void main() {
    vec2 u = qt_TexCoord0;
    u += d * 0.007 * vec2(sin(u.y * 9.0 + t * 1.5), cos(u.x * 7.0 + t * 1.1));
    vec2 o = d * vec2(0.010 * sin(t * 0.8), 0.005 * cos(t * 0.6));
    vec4 a = texture(source, u + o), b = texture(source, u - o * 1.4), m = texture(source, u);
    vec4 c = mix(m, a * 0.70 + b * 0.30, smoothstep(0.0, 0.25, d));
    fragColor = vec4(mix(c.rgb, c.rgb * vec3(1.10, 0.94, 1.06), d), c.a) * qt_Opacity;
}
