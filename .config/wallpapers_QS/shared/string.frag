#version 440
// Струна-хребет (nshell/Strings.qml): лінія гори світиться й коливається. ridge.png — висота хребта (R·256+G), h0…h11 — відхилення 192 точок у px.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;
    float topy;       // де починається вікно, частка висоти екрана
    float scrH;
    float px;         // товщина відносно 1080p
    float hx;         // де курсор, px
    float hov;        // 0…1 курсор біля лінії
    vec2 sh;          // зсув паралакса
    vec4 tone;        // колір тембру
    mat4 h0; mat4 h1; mat4 h2; mat4 h3; mat4 h4; mat4 h5; mat4 h6; mat4 h7; mat4 h8; mat4 h9; mat4 h10; mat4 h11;
};
layout(binding = 1) uniform sampler2D tex;
float hv(int i) {
    i = clamp(i, 0, 191);
    int q = i >> 4, k = i & 15;
    mat4 m = q < 6 ? (q < 3 ? (q == 0 ? h0 : q == 1 ? h1 : h2) : (q == 3 ? h3 : q == 4 ? h4 : h5))
                   : (q < 9 ? (q == 6 ? h6 : q == 7 ? h7 : h8) : (q == 9 ? h9 : q == 10 ? h10 : h11));
    return m[k & 3][k >> 2];
}
float rd(float i) { vec3 c = texture(tex, vec2((clamp(i, 0.0, 1023.0) + 0.5) / 1024.0, 0.4)).rgb; return (floor(c.r * 255.0 + 0.5) * 256.0 + floor(c.g * 255.0 + 0.5)) / 65535.0; }
void main() {
    vec2 p = qt_TexCoord0 * sz - sh;
    float a = p.x / sz.x * 1023.0, i = floor(a), f = a - i;
    float y0 = rd(i), y1 = rd(i + 1.0), yr = (mix(y0, y1, f) - topy) * scrH;
    float dy = p.y - yr;
    if (abs(dy) > 125.0 * px) { fragColor = vec4(0.0); return; }
    float u = p.x / sz.x * 192.0 - 0.5, n = floor(u), t = u - n; int k = int(n);
    float A = hv(k - 1), B = hv(k), C = hv(k + 1), D = hv(k + 2), t2 = t * t, t3 = t2 * t;
    float d = (A * (1.0 - 3.0 * t + 3.0 * t2 - t3) + B * (4.0 - 6.0 * t2 + 3.0 * t3) + C * (1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3) + D * t3) / 6.0;
    float ds = (A * (-1.0 + 2.0 * t - t2) + B * (-4.0 * t + 3.0 * t2) + C * (1.0 + 2.0 * t - 3.0 * t2) + D * t2) * 0.5 * 192.0 / sz.x;
    float s = (y1 - y0) * scrH * 1023.0 / sz.x + ds, w = 1.0 / sqrt(1.0 + s * s);
    float amp = clamp((abs(d) + abs(ds) * 26.0 * px) / (15.0 * px), 0.0, 1.0);
    float near = hov * exp(-pow((p.x - hx) / (150.0 * px), 2.0));
    float e = max(amp, near * 0.62);
    float q = abs(dy - d) * w / px;
    float core = smoothstep(1.9, 0.5, q) * e;
    float glow = (exp(-q / 5.0) * 0.50 + exp(-q / 22.0) * 0.27) * e;
    float env = abs(d) * 1.02, fan = smoothstep(env, env * 0.35, abs(dy)) * 0.13 * amp * step(0.6, env);      // розмах струни — слід, як у справжньої
    vec3 col = mix(tone.rgb, vec3(1.0), 0.10 + 0.4 * amp * exp(-q / 2.0));
    float al = clamp(core + glow + fan, 0.0, 1.0) * smoothstep(125.0, 80.0, abs(dy) / px);
    fragColor = vec4(mix(col, vec3(1.0), core * 0.6) * al, al) * qt_Opacity;
}
