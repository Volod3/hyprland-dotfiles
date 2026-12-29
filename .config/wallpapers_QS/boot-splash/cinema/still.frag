#version 310 es
#define STILL
precision highp float;
// Кіно завантаження. T < 0 — заставка Plymouth (запалюється чорна діра, далі коло на 3 с), T ≥ 0 — після входу:
//   0.0–3.4 політ у чорну діру · 3.2–5.0 гіперстрибок · 5.0+ схід сонця над планетою
uniform vec2 R, J; uniform float T, W;
out vec4 O;
const float PI = 3.14159265, LP = 3.0;          // LP — період кола диска
float h1(vec3 p){ p = fract(p * .1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
vec3 h3(vec3 p){ p = fract(p * vec3(.1031, .1030, .0973)); p += dot(p, p.yxz + 33.33); return fract((p.xxy + p.yxx) * p.zyx); }
float ns(vec3 p){ vec3 i = floor(p), f = fract(p); f = f * f * f * (f * (f * 6. - 15.) + 10.);
  return mix(mix(mix(h1(i), h1(i + vec3(1,0,0)), f.x), mix(h1(i + vec3(0,1,0)), h1(i + vec3(1,1,0)), f.x), f.y),
             mix(mix(h1(i + vec3(0,0,1)), h1(i + vec3(1,0,1)), f.x), mix(h1(i + vec3(0,1,1)), h1(i + vec3(1,1,1)), f.x), f.y), f.z); }
float fbm(vec3 p, int n){ float a = .5, s = 0.; for (int i = 0; i < n; i++){ s += a * ns(p); p = p.yzx * 2.03 + 7.1; a *= .5; } return s; }
float sst(float a, float b, float x){ return smoothstep(a, b, x); }
// зорі за напрямком: два шари, різні кольори
vec3 stars(vec3 d){
  vec3 c = vec3(0);
  for (int k = 0; k < 3; k++){
    float s = 90. + 85. * float(k); vec3 q = d * s, i = floor(q), r = h3(i + float(k) * 17.);
    vec3 f = fract(q) - .5 - (r - .5) * .6; float m = pow(h1(i + 3.7), 44.) * (k == 0 ? 11. : 4.5);
    c += m * exp(-dot(f, f) * 60.) * mix(vec3(.62, .78, 1.), vec3(1., .82, .74), r.y);
  }
  return c;
}
vec3 sky(vec3 d){
  float n = fbm(d * 2.1 + 3., 5), m = fbm(d * 4.3 + 11., 4);
  vec3 neb = vec3(.10, .16, .42) * pow(n, 3.) + vec3(.42, .10, .34) * pow(m, 4.) * 1.2;
  return stars(d) * 1.5 + neb * .32;
}
// ── чорна діра: промінь гнеться за Шварцшильдом (rs = 1) ──
float grow;                                              // 0..1 — диск розгортається
vec4 disc(vec3 p, vec3 v, float t){
  float r = length(p.xz); if (r < 2.4 || r > 11.) return vec4(0);
  float a = atan(p.z, p.x), om = 7.5 / pow(r, 1.5), d = 0.;
  for (int k = 0; k < 2; k++){                            // дві фази течії змінюють одна одну: коло замикається рівно за LP секунд
    float f = fract(t / LP + float(k) * .5), b = a + om * (f - .5) * LP; 
    vec3 q = vec3(cos(b) * r * .42, sin(b) * r * .42, r * 1.9 + float(k) * 19.);
    float s = fbm(q * vec3(1., 1., 2.1), 5); s = s * .62 + .5 * ns(vec3(r * 9., b * 1.5 * step(0., 1.), float(k)) * vec3(1., 0., 1.));
    d += s * (1. - abs(2. * f - 1.));
  }
  float edge = sst(2.4, 3.1, r) * (1. - sst(5.5, 11., r));
  d = max(0., pow(max(d, 0.), 3.0) * 4.6 - .13) * edge;
  float ro = mix(2.4, 12., grow); d *= 1. - sst(ro - 2.4, ro, r);          // розгоряється зсередини назовні
  float hot = pow(2.6 / r, 1.25);
  vec3 c = mix(vec3(.16, .26, 1.0), vec3(1.0, .30, .55), sst(.16, .42, hot));
  c = mix(c, vec3(1.0, .62, .30), sst(.36, .72, hot)); c = mix(c, vec3(1.0, .93, .84), sst(.66, 1.02, hot));
  vec3 u = normalize(vec3(-p.z, 0., p.x)) * sqrt(.5 / max(r - 1., .6)) * -1.;
  float dop = 1. / (1. + dot(u, v)); dop = pow(clamp(dop, .45, 1.9), 2.5);   // бік, що летить на нас, яскравіший
  return vec4(c * (.22 + 2.7 * hot * hot) * dop, clamp(d * 1.5, 0., 1.));
}
vec3 hole(vec2 uv, float t0){
#ifdef STILL
  float t = 0.;                                                             // заставка: камера стоїть, рухається лише диск
#else
  float t = t0;
#endif
  float w = clamp(t / 3.4, 0., 1.), z = w * w * w;
  float dist = mix(33., 2.1, z * (1.15 - .15 * z)), inc = mix(.155, .34, sst(0., .8, w)) * (1. - z * .75), az = .5 + .9 * z + .015 * max(t, 0.);
  vec3 ro = dist * vec3(cos(inc) * sin(az), sin(inc), -cos(inc) * cos(az)), f = normalize(-ro), r = normalize(cross(vec3(0,1,0), f)), u = cross(f, r);
  float rl = -.20 + .75 * z; uv = mat2(cos(rl), -sin(rl), sin(rl), cos(rl)) * uv;
  vec3 v = normalize(f * mix(1.55, .85, z) + uv.x * r + uv.y * u), p = ro;
  vec3 col = vec3(0); float tr = 1.; float h2 = dot(cross(p, v), cross(p, v)); bool in_ = false;
  for (int i = 0; i < 190; i++){
    float q = length(p); if (q < 1.02){ in_ = true; break; } if (q > 34. && dot(p, v) > 0.) break;
    float dt = clamp(.075 * q * (q < 3. ? .6 : 1.), .03, 1.4);
    if (p.y * v.y < 0.) dt = min(dt, max(abs(p.y / v.y) + .002, .012));
    vec3 n = p + v * dt; v += -1.5 * h2 * p / pow(q, 5.) * dt;
    if (p.y * n.y <= 0.){ vec3 c = mix(p, n, p.y / (p.y - n.y + 1e-6)); vec4 d = disc(c, normalize(v), t0); col += tr * d.rgb * d.a; tr *= 1. - d.a * .82; }
    float rr = length(n.xz); col += tr * vec3(1., .55, .45) * .010 * grow * dt * exp(-abs(n.y) * 3.2) * sst(2.2, 3.4, rr) * exp(-(rr - 3.) * .42);
    p = n; if (tr < .02) break;
  }
  #ifndef GLOWONLY
  if (!in_) col += tr * sky(normalize(v));
#endif
  return col;
}
// ── гіперстрибок ──
vec3 warp(vec2 uv, float t){
  float sp = sst(0., 1.0, t) , a = atan(uv.y, uv.x), r = length(uv) + 1e-4; vec3 c = vec3(0);
  for (int k = 0; k < 7; k++){
    float fk = float(k), n = 44. + 31. * fk, aa = (a / (2. * PI) + .5 + .013 * fk) * n, id = floor(aa); vec3 h = h3(vec3(id, fk * 7., 2.));
    float z = fract(h.x + t * (1.1 + 2.4 * h.y) * (.55 + 1.6 * sp)), d = pow(z, 3.2) * 1.7, len = (.03 + .55 * sp) * (d + .02);
    float w = abs(fract(aa) - .5) / n * 2. * PI * r;                                   // ширина в просторі екрана
    float s = sst(d - len, d, r) * (1. - sst(d, d + .012 + d * .03, r)) * exp(-w * w / (1.1e-6 + 6e-6 * d));
    c += s * z * mix(mix(vec3(.45, .68, 1.), vec3(1., .55, .85), step(.55, h.z)), vec3(1.), .18) * 2.0 * h.z;
  }
  float tw = fbm(vec3(cos(a + t * .7) * 1.6, sin(a + t * .7) * 1.6, 1.4 / (r + .12) + t * 5.), 5);
  c += mix(vec3(.10, .22, .75), vec3(.75, .20, .62), sst(.35, .7, tw)) * pow(tw, 2.4) * 2.3 * sst(.02, .55, r) * sp;
  return c + vec3(.8, .9, 1.) * .035 / (r * r * 9. + .03) * sst(.35, 1.5, t);
}
// ── планета і схід сонця ──
vec3 planet(vec2 uv, float t){
  float k = 1. - exp(-t * .75);
  vec3 ro = vec3(0., 1.30 - .045 * k, -.62 - .30 * (1. - k)); float pit = -.205 + .035 * k;
  vec3 f = vec3(0., sin(pit), cos(pit)), r = vec3(1,0,0), u = cross(f, r);
  float rl = .055 * (1. - k) - .02; uv = mat2(cos(rl), -sin(rl), sin(rl), cos(rl)) * uv;
  vec3 d = normalize(f * 1.35 + uv.x * r + uv.y * u);
  // напрям на видимий край планети в площині x = 0
  float lo = length(ro), al = asin(1. / lo), dn = atan(ro.z, ro.y);                     // кут місцевого горизонту
  float hz = -(PI * .5 - al); vec3 up = ro / lo, fw = normalize(vec3(0,0,1) - up * up.z);
  float el = hz + mix(-.075, .034, sst(.1, 3.2, t));
  vec3 sun = normalize(fw * cos(el) + up * sin(el));
  float b = dot(ro, d), c0 = dot(ro, ro) - 1., ds = b * b - c0, md = sqrt(max(dot(ro, ro) - b * b, 0.));
  bool hit = ds > 0. && b < 0.; vec3 col = vec3(0); float sd = dot(d, sun), near_ = pow(max(sd, 0.), 9.), rise = sst(.25, 2.4, t);
  if (hit){
    vec3 p = ro + d * (-b - sqrt(ds)), n = p; float l = dot(n, sun); 
    vec3 q = n * 3.2; q.x += .012 * t; float land = sst(.47, .56, fbm(q, 6)), cl = sst(.46, .80, fbm(q * vec3(2.6, 2.6, 2.6) + vec3(.02 * t, 3., 1.), 6));
    float web = pow(1. - abs(2. * fbm(n * 26., 4) - .96), 14.) + pow(1. - abs(2. * fbm(n * 58. + 4., 3) - .90), 18.) * .6;      // нитки доріг між містами
    float city = (web * .35 + pow(max(0., fbm(n * 34. + 9., 4) - .52) * 5.5, 2.)) * pow(ns(n * 420.), 2.2) * sst(.40, .62, fbm(n * 7. + 2., 3));
    vec3 night = vec3(1., .66, .30) * city * land * 3.0 * (1. - cl * .9) + vec3(.006, .012, .030) * (1. + 2. * cl);
    vec3 day = mix(mix(vec3(.010, .035, .10), vec3(.05, .06, .05), land), vec3(.62, .70, .85), cl) * vec3(1., .72, .58) * 2.4 * sst(-.02, .16, l);
    vec3 hv = normalize(sun - d); float sp = pow(max(dot(n, hv), 0.), 260.) * (1. - land) * (1. - cl) * 5. * sst(-.03, .02, l);
    float rimf = pow(1. - max(dot(n, -d), 0.), 5.);
    col = night * (1. - sst(-.06, .05, l)) + day + vec3(1., .7, .45) * sp + (vec3(.10, .28, .80) * .30 + vec3(1.3, .52, .26) * near_ * 1.6) * rimf * (.25 + rise);
  } else col = sky(d) * (1. - .55 * rise * near_);
  // атмосфера: шар над краєм, при сонці — золото, далі — блакить і фіалковий верх
  float alt = (md - 1.); if (!hit && b < 0.){
    float lay = exp(-max(alt, 0.) / .0085), hi = exp(-max(alt, 0.) / .030);
    vec3 at = vec3(.12, .38, 1.) * lay * 1.5 + vec3(.20, .24, .85) * hi * .34;
    at += vec3(1.6, .62, .24) * lay * near_ * 4.2 + vec3(1.1, .30, .52) * hi * pow(max(sd, 0.), 22.) * 1.3;
    col += at * (.16 + .95 * rise * (.30 + .9 * pow(max(sd, 0.), 3.)));
  }
  float vis = sst(-.010, .012, el - hz), g = acos(clamp(sd, -1., 1.));
  float occ = hit ? 0. : 1.; col += vec3(1., .93, .82) * (occ * 60. * sst(.0125, .0095, g)) * vis;
  col += vec3(1., .72, .50) * (.018 / (g * g * 30. + .010)) * (vis * 1.1 + rise * .16) + vec3(1., .55, .42) * .10 * exp(-g * 5.) * rise;
  // промені
  vec2 su = vec2(dot(sun, r), dot(sun, u)) / max(dot(sun, f), .01) * 1.35, dd = uv - su; float an = atan(dd.y, dd.x), rl2 = length(dd);
  col += vec3(1., .66, .74) * vis * .11 * exp(-rl2 * 3.4) * (pow(.5 + .5 * sin(an * 9. + .3), 5.) * .5 + pow(.5 + .5 * sin(an * 14. + 1.9), 7.) * .35 + pow(.5 + .5 * sin(an * 23. + 4.1), 5.) * .25);
  col += vec3(.55, .72, 1.) * vis * .34 * exp(-abs(dd.y) * 130.) * exp(-abs(dd.x) * 1.7);
  return col;
}
void main(){
  vec2 uv = (gl_FragCoord.xy + J - .5 * R) / R.y; vec3 c = vec3(0);
  grow = T < 0. ? sst(-3.0, -.4, T) : 1.;
#ifdef STILL
  if (T < -50.) grow = 0.;                                                 // саме лише зоряне небо — нерухоме тло заставки
  O = vec4(hole(uv, T) * W, W);
  if (T < 0. && T > -50.){ float s = sst(-3.0, -2.7, T) * (1. - sst(-2.75, -2.4, T)); O.rgb += W * vec3(1., .8, .75) * s * (.0012 / (dot(uv, uv) + .00004) * .05 + .5 * exp(-abs(uv.y) * 240.) * exp(-abs(uv.x) * mix(26., 5., sst(-2.8, -1.9, T)))); }
  return;
#endif
  if (T < 3.75){ float k = 1. - sst(3.3, 3.75, T); c += hole(uv, T) * k; }
  if (T > 3.1 && T < 5.3) c += warp(uv * mat2(cos(T * .5), -sin(T * .5), sin(T * .5), cos(T * .5)), T - 3.2) * sst(3.1, 3.6, T) * (1. - sst(4.85, 5.2, T));
  if (T > 4.8) c += planet(uv, T - 5.0) * sst(4.85, 5.7, T);
  // спалахи: вхід у діру і вихід зі стрибка
  c += vec3(.62, .38, 1.) * .42 * exp(-pow((T - 3.45) / .13, 2.)) * exp(-dot(uv, uv) * 1.2);
  c += vec3(.62, .50, 1.) * .85 * exp(-pow((T - 5.0) / .17, 2.)) * (.45 + 1.6 * exp(-dot(uv, uv) * 5.));   // м'яко: сліпити не має
  // іскра, з якої все починається
  if (T < 0.){ float s = sst(-3.0, -2.7, T) * (1. - sst(-2.75, -2.4, T)); c += vec3(1., .8, .75) * s * (.0012 / (dot(uv, uv) + .00004) * .05 + .5 * exp(-abs(uv.y) * 240.) * exp(-abs(uv.x) * mix(26., 5., sst(-2.8, -1.9, T)))); }
  O = vec4(min(c, vec3(60.)) * W, W);
}
