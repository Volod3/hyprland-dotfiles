#version 440
// Табір під горою: намет, що світиться зсередини, і вогонь (висота — заряд). on — горить, act — підкинули дров
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf { mat4 qt_Matrix; float qt_Opacity; vec2 sz; float t; float on; float act; float bat; float hov; float beat; };
float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }
float h2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { s += a * vn(p); p = mat2(1.6, 1.2, -1.2, 1.6) * p + 3.7; a *= 0.5; } return s; }
float seg(vec2 p, vec2 a, vec2 b) { vec2 d = b - a; return length(p - a - d * clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0)); }
float tri(vec2 p, vec2 a, vec2 b, vec2 c) { vec2 e0 = b - a, e1 = c - b, e2 = a - c; float s = sign(e0.x * e2.y - e0.y * e2.x); vec2 v0 = p - a, v1 = p - b, v2 = p - c; float in_ = min(min(s * (v0.x * e0.y - v0.y * e0.x), s * (v1.x * e1.y - v1.y * e1.x)), s * (v2.x * e2.y - v2.y * e2.x)); float d = min(min(seg(p, a, b), seg(p, b, c)), seg(p, c, a)); return in_ > 0.0 ? -d : d; }
void main() {
    vec2 p = qt_TexCoord0 * sz - vec2(130.0, 168.0); vec3 c = vec3(0.0); float a = 0.0, fl = 0.90 + 0.10 * sin(t * 9.0) * sin(t * 5.3) + 0.22 * beat, L = on * fl;       // (0,0) — земля посередині
    // світло на землі й у повітрі (лише додає)
    c += vec3(1.0, 0.45, 0.13) * L * (0.36 * exp(-length((p - vec2(34.0, 2.0)) / vec2(62.0, 15.0))) + 0.17 * exp(-length(p - vec2(34.0, -14.0)) / 34.0)) * (0.7 + 0.5 * bat + 0.5 * act);
    vec2 q = p - vec2(-26.0, 0.0); // намет
    float body = tri(q, vec2(-34.0, 3.0), vec2(0.0, -36.0), vec2(30.0, 3.0)), side = tri(q, vec2(-34.0, 3.0), vec2(-54.0, 1.0), vec2(0.0, -36.0)), door = tri(q, vec2(-9.0, 3.0), vec2(0.0, -29.0), vec2(9.0, 3.0)); vec3 k = mix(vec3(0.17, 0.20, 0.32), vec3(1.0, 0.56, 0.20) * (0.75 + 0.35 * smoothstep(-34.0, 0.0, q.y)), 0.90 * on * (0.90 + 0.10 * fl));
    float s1 = clamp(0.5 - side, 0.0, 1.0); c = mix(c, k * 0.55, s1); a = max(a, s1); float s2 = clamp(0.5 - body, 0.0, 1.0); c = mix(c, k * (0.80 + 0.26 * smoothstep(-20.0, 24.0, q.x)), s2); a = max(a, s2);
    float s3 = clamp(0.5 - door, 0.0, 1.0); vec3 dk = mix(vec3(0.05, 0.06, 0.11), vec3(1.0, 0.82, 0.48), on); vec2 man = q - vec2(1.5, -8.0); float mn = min(length(man + vec2(0.0, 5.0)) - 3.2, max(abs(man.x) - 4.2 + 0.1 * man.y, max(-man.y - 2.0, man.y - 11.0))); dk = mix(dk, vec3(0.30, 0.13, 0.07), clamp(0.5 - mn, 0.0, 1.0) * on); c = mix(c, dk, s3); 
    float ed = min(seg(q, vec2(-34.0, 3.0), vec2(1.2, -38.0)), seg(q, vec2(30.0, 3.0), vec2(-1.2, -38.0))) - 0.5; float s4 = clamp(0.5 - ed, 0.0, 1.0); c = mix(c, vec3(1.0, 0.86, 0.68) * mix(0.35, 1.0, on), s4 * 0.8); a = max(a, s4 * 0.8);
    float sn = clamp(0.5 - tri(q, vec2(-16.0, -17.5), vec2(0.0, -38.5), vec2(3.0, -31.0)), 0.0, 1.0); c = mix(c, vec3(0.70, 0.80, 1.0) * 0.8, sn * 0.85);
    vec2 f = p - vec2(34.0, 0.0); float lg = min(seg(f, vec2(-9.0, 1.5), vec2(8.0, -2.0)), seg(f, vec2(9.0, 1.5), vec2(-8.0, -2.0))) - 1.7; float s5 = clamp(0.5 - lg, 0.0, 1.0); c = mix(c, vec3(0.16, 0.08, 0.05) + vec3(0.9, 0.3, 0.06) * L * 0.5, s5); a = max(a, s5);
    float H = (15.0 + 26.0 * bat) * (1.0 + 0.30 * beat + 0.55 * act) * max(on, 0.02), y = -f.y / H; if (y > -0.1 && y < 1.5 && on > 0.02) { float X = f.x + (vn(vec2(f.x * 0.16 + 3.0, f.y * 0.11 + t * 2.7)) - 0.5) * 9.0 * smoothstep(0.0, 0.8, y), w = 9.5 * smoothstep(-0.2, 0.1, y) * pow(max(0.0, 1.0 - y * 0.68), 0.75), v = 1.0 - abs(X) / max(w, 0.05) + (fbm(vec2(X * 0.19, f.y * 0.085 + t * 2.3)) - 0.5) * 1.5 * smoothstep(0.0, 0.6, y) - 0.3 * y * y, al = smoothstep(0.02, 0.35, v) * smoothstep(1.5, 1.0, y) * on; vec3 fc = mix(vec3(0.95, 0.20, 0.03), vec3(1.0, 0.60, 0.13), smoothstep(0.05, 0.5, v)); fc = mix(fc, vec3(1.0, 0.94, 0.66), smoothstep(0.45, 0.95, v)); c = mix(c, fc * 1.1, al); a = max(a, al); }
    for (int i = 0; i < 16; i++) { float n = float(i), l = fract(t * (0.20 + 0.25 * h1(n)) + h1(n + 3.0)); vec2 s = vec2(34.0 + (h1(n + 7.0) - 0.5) * 10.0 + 12.0 * sin(t * 1.3 + n * 2.0 + l * 4.0) * l, -8.0 - l * (70.0 + 50.0 * h1(n + 1.0))); c += vec3(1.0, 0.56, 0.16) * on * step(h1(n + 9.0), 0.35 + act + 0.4 * hov) * exp(-pow(length(p - s) / 1.15, 2.0)) * (1.0 - l) * 1.4; }
    float up = -(p.y + 22.0); if (up > 0.0) { float X = p.x - 34.0 - 0.16 * up - 5.0 * sin(up * 0.045 - t * 0.9); c += vec3(0.45, 0.52, 0.68) * 0.17 * on * exp(-pow(X / (3.0 + 0.13 * up), 2.0)) * smoothstep(135.0, 20.0, up) * (0.4 + vn(vec2(X * 0.14, up * 0.07 - t * 1.1))); }
    fragColor = vec4(min(c, vec3(1.0)), a) * qt_Opacity;
}
