#version 440
// Glyph Matrix: 25×25 круглих світлодіодів у колі. src — картинка 25×25, один піксель = один діод.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o matrix.frag.qsb matrix.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float px;         // сторона, px
    float hov;        // курсор над матрицею
    vec4 tint;
};
layout(binding = 1) uniform sampler2D src;
const float N = 25.0;
bool inside(vec2 c) { vec2 q = c - 12.0; return dot(q, q) < 156.0; }
float led(vec2 c) { if (!inside(c)) return 0.0; return texture(src, (c + 0.5) / N).r; }
void main() {
    vec2 uv = qt_TexCoord0 - 0.5; float r = length(uv) * px, R = px * 0.5;
    float disc = 1.0 - smoothstep(R - 1.6, R - 0.4, r);
    if (disc <= 0.0) { fragColor = vec4(0.0); return; }
    vec2 g = (uv / 0.90 + 0.5) * N, c = floor(g), f = fract(g) - 0.5;
    float cell = px * 0.90 / N, d = length(f) * cell, v = led(c), aa = 0.6;
    float body = inside(c) ? 1.0 - smoothstep(cell * 0.38 - aa, cell * 0.38 + aa, d) : 0.0;
    float glow = 0.0;
    for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) { vec2 o = vec2(i, j); float k = led(c + o); glow += k * exp(-dot(f - o, f - o) * 3.2); }
    float ring = exp(-pow((r - R + 1.6) / 0.9, 2.0)) * (0.20 + 0.14 * hov - 0.12 * uv.y);
    vec3 col = vec3(0.022) + tint.rgb * (body * (0.060 + 0.018 * hov + 0.94 * v) + glow * 0.10 * (1.0 - body * v)) + vec3(ring);
    float al = 0.90; col = min(col, vec3(1.0)); al = max(al, max(col.r, max(col.g, col.b)));
    fragColor = vec4(col, al) * disc * qt_Opacity;
}
