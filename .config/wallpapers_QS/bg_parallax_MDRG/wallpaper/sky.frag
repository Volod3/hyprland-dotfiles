#version 440
// Небо-платівка (SkyDisc.qml). spin_stars.png — накопичена вздовж кута яскравість зір (полярні координати), тож слід витримки — це різниця двох сум.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float k;            // px екрана на px картинки
    vec2 sz;
    vec2 org;           // px картинки в лівому верхньому куті
    vec2 pole;
    float head;         // оберт зараз і де починається слід, в обертах
    float tail;
    float spin;         // 0…1 — крутиться: блиск, як на вінілі
    float unit;         // яскравість × px на одиницю накопиченої суми
};
layout(binding = 1) uniform sampler2D stars;
layout(binding = 2) uniform sampler2D glow;
const float TAU = 6.28318530718, A = 4096.0, R = 1200.0;

float at(float i, float row) { vec2 c = texture(stars, vec2((i + 0.5) / A, (row + 0.5) / R)).rg; return floor(c.r * 255.0 + 0.5) * 256.0 + floor(c.g * 255.0 + 0.5); }
float cum(float th, float row, float full) {      // сума від 0 до th обертів (th — будь-яке дійсне)
    float w = floor(th), e = (th - w) * A, i = floor(e);
    float a = i < 0.5 ? 0.0 : at(i - 1.0, row), b = at(min(i, A - 1.0), row);
    return w * full + mix(a, b, e - i);
}
float ring(float th, float row, float w, float lo, float hi) {
    float full = at(A - 1.0, row), L = hi - lo;
    float a = cum(th - hi - w, row, full), d = cum(th - lo + w, row, full);
    if (L < 0.0005) return d - a;
    float m = cum(th - hi + L * 0.45 + w, row, full);   // хвіст сліду тьмяніший за голову
    return (m - a) + 0.55 * (d - m);
}
float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
vec3 neb(vec2 v, float t) { float c = cos(t * TAU), s = sin(t * TAU); return texture(glow, vec2(c * v.x + s * v.y, -s * v.x + c * v.y) / 2400.0 + 0.5).rgb; }

void main() {
    vec2 v = org + qt_TexCoord0 * sz / k - pole;
    float r = length(v), th = atan(v.y, v.x) / TAU, L = abs(head - tail);
    float lo = min(head, tail), hi = max(head, tail);
    // Чумацький Шлях обертається разом із зорями й розмивається витримкою
    float q = min(L, 0.16) * sign(head - tail);
    vec3 col = (neb(v, head) * 0.4 + neb(v, head - q * 0.33) * 0.3 + neb(v, head - q * 0.66) * 0.2 + neb(v, head - q) * 0.1);
    float w = 1.1 / (TAU * max(r, 3.0)), row = floor(r), f = r - row;
    if (r < R - 2.0) {
        float s = mix(ring(th, row, w, lo, hi), ring(th, row + 1.0, w, lo, hi), f) * unit / (2.2 * 255.0);
        float h = hash(floor(r * 0.5)), tr = smoothstep(0.0, 0.02, L);
        vec3 tint = h < 0.45 ? vec3(0.70, 0.84, 1.0) : h < 0.78 ? vec3(1.0, 0.98, 0.95) : vec3(1.0, 0.82, 0.62);
        s = 1.0 - exp(-s * mix(1.25, 0.90, tr) / (1.0 + 7.0 * L));                 // довша витримка — темніша діафрагма: годинник видно
        s *= mix(1.0, 0.72, smoothstep(0.02, 0.25, L));
        col += s * mix(vec3(0.86, 0.94, 1.0), tint, 0.35 + 0.5 * tr);
    }
    // відблиск вінілу: два клини світла на доріжках, стоять, поки диск крутиться
    float g = pow(abs(cos((th - 0.13) * TAU)), 26.0) * smoothstep(40.0, 260.0, r) * (0.75 + 0.25 * hash(floor(r * 0.8)));
    col += g * spin * vec3(0.10, 0.13, 0.19);
    col += (hash(qt_TexCoord0.x * 917.0 + qt_TexCoord0.y * 3571.0) - 0.5) / 255.0;
    vec2 t = org + qt_TexCoord0 * sz / k - vec2(1878.0, 849.0), d = vec2(-11.0, 46.0);      // верхівка сухого деревця праворуч стоїть на місці
    fragColor = vec4(col, 1.0) * qt_Opacity * smoothstep(1.5, 6.5, length(t - d * clamp(dot(t, d) / dot(d, d), 0.0, 1.0)));
}
