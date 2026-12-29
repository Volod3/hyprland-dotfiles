#version 440
// Кучугура: висоти приходять рівномірними матрицями (без текстур і Canvas), край — кубічний сплайн.
// Зібрати: /usr/lib/qt6/bin/qsb --qt6 -o snow.frag.qsb snow.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 sz;
    float line;       // де проходить верхній край вікна, px від верху
    float r;          // радіус кута вікна
    float cw;         // ширина стовпчика, px
    float n;          // скільки стовпчиків
    float lip;        // наскільки сніг звисає на вікно, px (0 — замет унизу екрана)
    float seed;
    vec4 tint;        // колір тіні снігу
    mat4 h0; mat4 h1; mat4 h2; mat4 h3; mat4 h4; mat4 h5; mat4 h6; mat4 h7; mat4 h8; mat4 h9; mat4 h10; mat4 h11;
};
float hv(int j) {                                            // без побітових дій: драйвер NVIDIA їх у GLSL 120 не приймає
    float f = clamp(float(j), 0.0, n - 1.0);
    int i = int(f + 0.5), q = i / 16, k = i - q * 16;
    mat4 m = q < 6 ? (q < 3 ? (q == 0 ? h0 : q == 1 ? h1 : h2) : (q == 3 ? h3 : q == 4 ? h4 : h5))
                   : (q < 9 ? (q == 6 ? h6 : q == 7 ? h7 : h8) : (q == 9 ? h9 : q == 10 ? h10 : h11));
    int col = k / 4;
    return m[k - col * 4][col];
}
float hash(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vn(float x) { float i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(hash(vec2(i, seed)), hash(vec2(i + 1.0, seed)), f); }
void main() {
    vec2 p = qt_TexCoord0 * sz;
    float u = p.x / cw - 0.5, fi = floor(u), t = u - fi; int i = int(fi);
    float a = hv(i - 1), b = hv(i), c = hv(i + 1), d = hv(i + 2), t2 = t * t, t3 = t2 * t;
    float h = (a * (1.0 - 3.0 * t + 3.0 * t2 - t3) + b * (4.0 - 6.0 * t2 + 3.0 * t3) + c * (1.0 + 3.0 * t + 3.0 * t2 - 3.0 * t3) + d * t3) / 6.0;
    float s = (a * (-1.0 + 2.0 * t - t2) + b * (-4.0 * t + 3.0 * t2) + c * (1.0 + 2.0 * t - 3.0 * t2) + d * t2) / (2.0 * cw);
    float e = min(p.x, sz.x - p.x), arc = e < r ? r - sqrt(max(0.0, r * r - (r - e) * (r - e))) : 0.0;
    float base = line + arc, top = base - h;
    float body = smoothstep(0.4, 3.0, h);
    // нижній край: м'які «язики» різної довжини й де-не-де крапля, без дрібної рваності
    float hang = lip > 0.0 ? min(lip, 1.0 + h * 0.62) * (0.24 + 0.62 * vn(p.x / 41.0) + 0.20 * vn(p.x / 97.0 + 31.0) + 0.42 * pow(vn(p.x / 15.0 + 57.0), 5.0)) * body : sz.y;
    float bot = base + hang, k = 1.0 / sqrt(1.0 + s * s);
    float dt = (p.y - top) * k, db = bot - p.y;
    float cov = smoothstep(-0.55, 0.65, dt) * (lip > 0.0 ? smoothstep(-0.55, 0.65, db) : 1.0) * body;
    // м'яка тінь на вікно під снігом
    float sh = lip > 0.0 ? 0.34 * body * exp(-max(0.0, p.y - bot) / 3.2) * step(top, p.y) * smoothstep(sz.y, sz.y - 5.0, p.y) : 0.0;
    float dep = clamp(dt / max(6.0, min(h + hang, 46.0)), 0.0, 1.0);
    float side = s * k;                                                       // світло зліва-згори: правий бік горбика в тіні
    vec3 col = mix(vec3(1.0), tint.rgb, 0.80 * pow(dep, 1.35));
    col *= 1.0 - 0.055 * smoothstep(0.35, 0.8, vn(p.x / 23.0 + p.y / 9.0)) * smoothstep(1.0, 7.0, dt);      // ледь помітні грудки
    col *= 1.0 - 0.13 * clamp(-side * 1.6, 0.0, 1.0) * exp(-dt / 9.0);
    col += 0.10 * exp(-dt / 1.6) * (0.6 + 0.4 * side);
    if (lip > 0.0) col = mix(col, vec3(0.90, 0.95, 1.0), 0.45 * exp(-max(db, 0.0) / 1.5));      // нижній край просвічує
    float g = hash(floor(p) + seed); col += (g - 0.5) * 0.018;
    vec2 cell = floor(p / 6.0), q = fract(p / 6.0) - 0.5; float rnd = hash(cell + seed * 3.1);
    col += step(0.965, rnd) * smoothstep(0.24, 0.0, length(q)) * 0.35 * smoothstep(1.5, 4.0, dt);   // іскорки
    fragColor = vec4(min(col, 1.0) * cov + tint.rgb * 0.0, cov + sh * (1.0 - cov)) * qt_Opacity;
}
