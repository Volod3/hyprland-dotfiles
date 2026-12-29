#version 440
// Голографічна карта: портрет + райдужна плівка, що грає від нахилу. ax, ay — нахил (−1…1), back — видно сорочку карти
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 sz; float t; float ax; float ay; float back; float glow; vec4 c1; vec4 c2; };
layout(binding = 1) uniform sampler2D tex;
layout(binding = 2) uniform sampler2D coin;
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float box(vec2 p, vec2 b, float r) { vec2 d = abs(p) - b + r; return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r; }
vec3 hue(float x) { return clamp(abs(fract(x + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void main() {
    vec2 p = (qt_TexCoord0 - 0.5) * sz, H = sz * 0.5; float d = box(p, H - 0.6, 11.0), a = clamp(0.5 - d, 0.0, 1.0), e = -d; vec3 c;
    float sh = (p.x / H.x) * 0.55 + (p.y / H.y) * 0.75, gl = sh + ax * 1.5 + ay * 1.2, foil = 0.5 + 0.5 * sin(gl * 9.0 + sin(p.y * 0.05) * 1.5); vec3 rb = hue(gl * 0.55 + 0.1 * sin(p.x * 0.03)); vec2 cell = floor((p + 200.0) / 5.0); float sp = h2(cell), tw = pow(max(0.0, sin(sp * 60.0 + gl * 12.0 + t * 0.6)), 24.0) * step(0.72, sp) * exp(-pow(length(fract((p + 200.0) / 5.0) - 0.5) / 0.28, 2.0));
    if (back < 0.5) {
        float fr = 7.0; vec2 uv = (p - vec2(ax, ay) * 5.0) / (sz * 1.07) + 0.5; vec3 im = texture(tex, clamp(uv, 0.002, 0.998)).rgb; float lum = dot(im, vec3(0.3, 0.6, 0.1));
        c = im + rb * foil * (0.10 + 0.13 * glow) * (0.35 + 0.65 * lum) + vec3(1.0, 0.9, 0.97) * tw * (0.35 + 0.5 * glow);
        float pl = smoothstep(H.y - 50.0, H.y - 34.0, p.y); c = mix(c, vec3(0.06, 0.015, 0.045), pl * 0.80);
        vec3 fm = mix(vec3(0.95, 0.60, 0.76), vec3(1.0, 0.92, 0.96), foil) * (0.55 + 0.5 * rb); c = mix(fm, c, smoothstep(fr - 1.0, fr, e)); c = mix(c, vec3(0.08, 0.01, 0.05), exp(-pow((e - fr) / 0.9, 2.0)) * 0.8);
    } else {
        c = mix(vec3(0.105, 0.022, 0.070), vec3(0.055, 0.012, 0.045), length(p) / H.y); vec2 g = p / 15.0; g = vec2(g.x + g.y, g.x - g.y); vec2 f = abs(fract(g) - 0.5); c += c1.rgb * 0.17 * smoothstep(0.46, 0.50, max(f.x, f.y)); c += rb * foil * 0.09 * (0.4 + glow) + vec3(1.0, 0.8, 0.9) * tw * 0.25;
        float r = length(p - vec2(0.0, -H.y + 50.0)); vec4 cn = texture(coin, (p - vec2(0.0, -H.y + 50.0)) / 58.0 + 0.5); c = mix(c, cn.rgb, smoothstep(28.5, 27.5, r)); c += c1.rgb * 0.35 * exp(-pow((r - 31.5) / 1.0, 2.0));
        vec3 fm = mix(c1.rgb, vec3(1.0, 0.85, 0.93), foil * 0.6); c = mix(c, fm, exp(-pow((e - 5.0) / 1.1, 2.0))); c = mix(c, fm, exp(-pow((e - 8.6) / 0.6, 2.0)) * 0.7);
    }
    c += vec3(1.0) * (0.09 + 0.15 * glow) * exp(-pow((sh * 0.8 - ax * 1.9 - ay * 1.3) / 0.16, 2.0));
    fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * a * qt_Opacity;
}
