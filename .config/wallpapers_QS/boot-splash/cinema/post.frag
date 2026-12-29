#version 310 es
precision highp float;
uniform sampler2D src; uniform vec2 R; uniform float T;
out vec4 O;
float h(vec2 p){ return fract(sin(dot(p, vec2(12.9898, 78.233)) + T * 3.1) * 43758.5453); }
vec3 bl(vec2 u, float l){ vec2 e = exp2(l) / R * .75; vec3 s = vec3(0);                     // м'яка вибірка дрібного рівня — без квадратів
  for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) s += min(textureLod(src, u + vec2(x, y) * e, l).rgb, vec3(9.)) * (x == 0 ? 2. : 1.) * (y == 0 ? 2. : 1.); return s / 16.; }
void main(){
  vec2 u = gl_FragCoord.xy / R, q = u - .5; float ca = dot(q, q) * .0035;                     // ледь помітний розклад кольору на краях, як в об'єктиві
  vec3 c = vec3(texture(src, u + q * ca).r, texture(src, u).g, texture(src, u - q * ca).b);
  float k = log2(R.y / 1080.);
  vec3 b = bl(u, 2. + k) * .20 + bl(u, 3. + k) * .17 + bl(u, 4. + k) * .14 + bl(u, 5. + k) * .11 + bl(u, 6. + k) * .08 + bl(u, 7. + k) * .05;
  c = c * .86 + b * .62;
  c *= 1. - .55 * dot(q, q) * 1.6;
  c = max(c, 0.); c = (c * (2.51 * c + .03)) / (c * (2.43 * c + .59) + .14);                  // ACES
  c = pow(clamp(c, 0., 1.), vec3(1. / 2.2)); c = max(vec3(0.), c - .012) * 1.012;
  c += (h(gl_FragCoord.xy) + h(gl_FragCoord.xy + 7.) - 1.) / 255.;                           // дизеринг проти смуг
  O = vec4(c, 1.);
}
