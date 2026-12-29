#version 440
// Снігова хмара лавини: з накопиченої густини частинок робить об'єм — світло згори зліва, тіні сині
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 sz; };
layout(binding = 1) uniform sampler2D source;
float D(vec2 u) { return texture(source, u).a; }
void main() {
    vec2 u = qt_TexCoord0, e = vec2(1.0) / sz; float a = D(u); if (a < 0.004) { fragColor = vec4(0.0); return; } vec2 L = normalize(vec2(-0.6, -0.8));
    float s = 0.0, w = 0.0; for (int i = 1; i <= 6; i++) { float f = float(i) * 5.0; s += (a - D(u + L * f * e)) / sqrt(float(i)); w += D(u + L * f * 2.2 * e); }
    float li = clamp(0.62 + s * 0.55 - (w / 6.0 - 0.5) * 0.42, 0.0, 1.0); vec3 c = mix(vec3(0.27, 0.39, 0.66), vec3(0.88, 0.94, 1.0), li); float al = smoothstep(0.0, 0.75, a) * 0.95; fragColor = vec4(c, 1.0) * al * qt_Opacity;
}
