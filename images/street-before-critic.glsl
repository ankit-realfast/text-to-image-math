// camera: {"exposure": 0.35, "warmth": -0.08, "saturation": 0.9, "shadow_warmth": -0.12, "highlight_warmth": 0.05, "contrast": 0.08, "faded_blacks": 0.008, "sharpening": 0.15, "clarity": 0.08, "top_brightness": 0, "bottom_brightness": 0, "spot_brightness": 0, "spot_x": 0, "spot_y": 0, "spot_size": 0.5, "vignette": 0.16, "softness": 0.2, "glow": 0.14, "flare": 0.05, "fringe": 0.4, "grain": 4}
float gM; vec3 gQ; float gI;
const float LOT = 13.0;
const vec3 FOGC = vec3(0.040, 0.031, 0.027);

float box3(vec3 p, vec3 b, float r){
  vec3 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
float caps(vec3 p, vec3 a, vec3 b, float r){
  vec3 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
  return length(pa - ba * h) - r;
}
float sminK(float a, float b, float k){
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * k * 0.25;
}
float smaxK(float a, float b, float k){ return -sminK(-a, -b, k); }

// car: front is +z, origin on the ground
float carSD(vec3 p){
  p.x = abs(p.x);
  float d0 = box3(p - vec3(0.0, 0.75, 0.0), vec3(1.1, 0.8, 2.35), 0.0);
  if (d0 > 0.6) return d0 + 0.02;
  vec3 q = p;
  q.x += 0.10 * smoothstep(1.1, 2.3, abs(p.z)) + 0.05 * smoothstep(0.6, 0.95, p.y);
  q.y += 0.13 * smoothstep(0.8, 2.2, p.z);
  float body = box3(q - vec3(0.0, 0.60, 0.0), vec3(0.90, 0.35, 2.2), 0.15);
  float cab = smaxK(p.y - 1.43, dot(p.zy - vec2(1.05, 0.9), vec2(0.596, 0.803)), 0.12);
  cab = smaxK(cab, dot(p.zy - vec2(-1.80, 0.9), vec2(-0.570, 0.821)), 0.12);
  cab = smaxK(cab, dot(p.xy - vec2(0.80, 0.9), vec2(0.945, 0.327)), 0.10);
  cab = max(cab, 0.6 - p.y);
  float d = sminK(body, cab, 0.07);
  float wz = abs(p.z) - 1.35;
  float wr = length(vec2(wz, p.y - 0.33));
  d = max(d, -max(wr - 0.39, 0.62 - p.x));
  float wh = max(wr - 0.33, abs(p.x - 0.76) - 0.11);
  d = min(d, wh);
  d = min(d, box3(p - vec3(0.97, 0.98, 0.62), vec3(0.10, 0.07, 0.05), 0.04));
  return d * 0.92;
}

// person with umbrella; gI = 0 clothing, 1 canopy, 2 skin
float personSD(vec3 p, out float part){
  part = 0.0;
  float b = length(p - vec3(0.0, 1.15, 0.0)) - 1.35;
  if (b > 0.5) return b + 0.05;
  float d = caps(p, vec3(0.03, 0.85, 0.07), vec3(0.17, 0.45, 0.07), 0.075);
  d = min(d, caps(p, vec3(0.17, 0.45, 0.07), vec3(0.24, 0.08, 0.07), 0.055));
  d = min(d, caps(p, vec3(-0.02, 0.85, -0.07), vec3(-0.06, 0.46, -0.07), 0.075));
  d = min(d, caps(p, vec3(-0.06, 0.46, -0.07), vec3(-0.27, 0.12, -0.07), 0.055));
  d = min(d, caps(p, vec3(0.23, 0.05, 0.07), vec3(0.35, 0.05, 0.07), 0.045));
  d = min(d, caps(p, vec3(-0.28, 0.09, -0.07), vec3(-0.19, 0.04, -0.07), 0.045));
  float R = mix(0.245, 0.165, smoothstep(0.55, 1.35, p.y)) + 0.012 * sin(p.y * 17.0 + p.x * 9.0);
  float coat = length(vec2(p.x * 1.1, p.z * 0.92)) - R;
  coat = smaxK(coat, abs(p.y - 1.02) - 0.44, 0.16);
  d = sminK(d, coat, 0.04);
  d = sminK(d, caps(p, vec3(0.02, 1.36, -0.17), vec3(0.10, 1.10, -0.24), 0.058), 0.05);
  d = min(d, caps(p, vec3(0.10, 1.10, -0.24), vec3(0.20, 1.27, -0.14), 0.048));
  d = min(d, caps(p, vec3(0.0, 1.35, 0.17), vec3(-0.08, 0.88, 0.22), 0.055));
  float hd = length((p - vec3(0.03, 1.60, 0.0)) * vec3(1.0, 0.85, 1.05)) - 0.10;
  if (hd < d) { d = hd; part = 2.0; }
  d = min(d, caps(p, vec3(0.20, 1.18, -0.14), vec3(0.11, 2.28, -0.04), 0.010));
  vec3 u = p - vec3(0.12, 1.56, -0.04);
  u.xy = rot(0.10) * u.xy;
  float an = atan(u.z, u.x);
  float can = abs(length(u) - 0.72) - 0.010;
  can = max(can, 0.33 + 0.035 * abs(cos(an * 4.0)) - u.y);
  if (can < d) { d = can; part = 1.0; }
  return d * 0.9;
}

float map(vec3 p){
  float s = p.x < 0.0 ? -1.0 : 1.0;
  float ax = abs(p.x);
  float zl = (p.z + s * 4.0 + 6.0) / LOT;
  float id = floor(zl), f = fract(zl) * LOT;
  float h1 = hash12(vec2(id + 3.0, s * 7.0 + 20.0));
  float h2 = hash12(vec2(id + 11.0, s * 5.0 + 40.0));
  float h3 = hash12(vec2(id + 23.0, s * 9.0 + 60.0));
  float h4 = hash12(vec2(id + 37.0, s * 3.0 + 80.0));

  float fac = 9.0 + 0.5 * h2 - ax;
  float H = 13.0 + 19.0 * h1;
  float fy = mod(p.y - 4.2, 3.4);
  float led = (1.0 - smoothstep(0.10, 0.16, abs(fy - 0.12))) * 0.13 * step(4.0, p.y);
  led = max(led, 0.13 * smoothstep(H - 0.7, H - 0.6, p.y));
  float d = max(fac - led, p.y - H);
  float bd = min(f, LOT - f);
  d = min(d, max(bd + 0.3, 8.8 - ax));
  gM = 2.0; gI = 0.0; gQ = p;
  float e;

  // sidewalk with curb
  e = max(p.y - 0.15, 6.2 - ax);
  if (e < d) { d = e; gM = 1.0; }

  // awnings
  if (h3 > 0.45) {
    vec3 q = vec3(ax - 8.45, p.y - 3.15 - (ax - 8.45) * 0.35, f - 6.7);
    e = box3(q, vec3(0.75, 0.05, 4.4), 0.01) * 0.92;
    e = min(e, box3(q - vec3(-0.74, -0.11, 0.0), vec3(0.015, 0.14, 4.4), 0.005) * 0.92);
    if (e < d) { d = e; gM = 8.0; gI = h3; }
  }
  // blade signs
  if (h4 > 0.30) {
    vec3 q = vec3(ax - 8.35, p.y - 5.3 - 1.6 * h2, f - 3.0);
    e = box3(q, vec3(0.42, 0.9 + 0.9 * h1, 0.10), 0.03);
    if (e < d) { d = e; gM = 7.0; gI = h4; gQ = vec3(q.x * s, q.y, q.z); }
  }
  // lamp posts
  {
    float lz = mod(p.z - (s > 0.0 ? 9.0 : 21.0) + 12.0, 24.0) - 12.0;
    vec3 q = vec3(ax, p.y, lz);
    e = max(length(q.xz - vec2(6.7, 0.0)) - 0.065 - 0.05 * (1.0 - smoothstep(0.5, 1.0, p.y)), p.y - 6.9);
    e = min(e, caps(q, vec3(6.7, 6.75, 0.0), vec3(4.8, 6.95, 0.0), 0.04));
    e = min(e, box3(q - vec3(4.5, 6.93, 0.0), vec3(0.38, 0.06, 0.14), 0.05));
    // traffic signal
    vec3 g = p - vec3(0.0, 0.0, 36.0);
    e = min(e, max(length(g.xz - vec2(6.6, 0.0)) - 0.09, p.y - 5.9));
    e = min(e, caps(g, vec3(6.6, 5.75, 0.0), vec3(3.2, 5.95, 0.0), 0.05));
    e = min(e, box3(g - vec3(3.5, 5.45, 0.0), vec3(0.18, 0.52, 0.13), 0.03));
    if (e < d) { d = e; gM = 4.0; }
  }
  // cars
  if (p.y > 2.4) {
    d = min(d, p.y - 1.6);
  } else {
    float off = s > 0.0 ? 0.1 : 0.55;
    float cz = p.z / 6.4 + off;
    float ic = floor(cz);
    float qz = (fract(cz) - 0.5) * 6.4;
    float hs = hash12(vec2(ic + 5.0, s * 3.0 + 9.0));
    float first = s > 0.0 ? 2.0 : 3.0;
    if (ic < first || (hs < 0.18 && ic > first)) {
      d = min(d, 3.2 - abs(qz) + 0.45);
    } else {
      vec3 q = vec3(ax - 5.12 - 0.12 * (hs - 0.5), p.y, (qz + (hs - 0.5) * 0.8) * s);
      e = carSD(q);
      if (e < d) { d = e; gM = 3.0; gQ = q; gI = hs; }
    }
    vec3 q2; float ci;
    if (p.z < 27.0) { q2 = p - vec3(1.95, 0.0, 19.0); ci = 2.0; }
    else { q2 = p - vec3(-2.0, 0.0, 34.0); q2.z = -q2.z; ci = 3.0; }
    e = carSD(q2);
    if (e < d) { d = e; gM = 3.0; gQ = q2; gI = ci; }

    vec3 pp; float who = 0.0;
    if (p.x > 2.0) { pp = p - vec3(7.5, 0.15, 22.0); pp.xz = rot(1.3) * pp.xz; who = 1.0; }
    else if (p.x < -5.2) { pp = p - vec3(-7.3, 0.15, 25.0); pp.xz = rot(-1.2) * pp.xz; who = 2.0; }
    else { pp = p - vec3(-2.55, 0.0, 12.3); pp.xz = rot(0.15) * pp.xz; }
    float part;
    e = personSD(pp, part);
    if (e < d) { d = e; gM = part > 0.5 && part < 1.5 ? 5.0 : 6.0; gQ = pp; gI = part + 10.0 * who; }
  }
  return d;
}

const int NL = 17;
void getLight(int i, out vec3 pos, out vec3 col, out float rad, out float kind){
  float fi = float(i);
  if (i < 8) {
    float s = (i % 2 == 0) ? 1.0 : -1.0;
    pos = vec3(s * 4.5, 6.80, 9.0 + 12.0 * fi);
    col = vec3(1.0, 0.63, 0.33) * (36.0 + 10.0 * hash12(vec2(fi, 3.0)));
    rad = 0.15; kind = 0.0;
  } else if (i < 10) {
    pos = vec3(i == 8 ? -2.64 : -1.36, 0.68, 31.7);
    col = vec3(1.0, 0.92, 0.78) * 34.0; rad = 0.085; kind = 1.0;
  } else if (i < 12) {
    pos = vec3(i == 10 ? 1.31 : 2.59, 0.77, 16.72);
    col = vec3(1.0, 0.045, 0.02) * 3.2; rad = 0.05; kind = 2.0;
  } else if (i == 12) {
    pos = vec3(3.5, 5.12, 35.84);
    col = vec3(0.10, 1.0, 0.60) * 9.0; rad = 0.10; kind = 2.0;
  } else if (i < 15) {
    pos = vec3(i == 13 ? -2.3 : -1.7, 0.7, i == 13 ? 63.0 : 98.0);
    col = vec3(1.0, 0.92, 0.80) * 55.0; rad = 0.13; kind = 1.0;
  } else {
    pos = vec3(i == 15 ? 1.7 : 2.3, 0.8, i == 15 ? 52.0 : 86.0);
    col = vec3(1.0, 0.05, 0.02) * 9.0; rad = 0.10; kind = 2.0;
  }
}

vec3 shopColor(float id, float s){
  float h = hash12(vec2(id + 51.0, s * 4.0 + 15.0));
  float o = hash12(vec2(id + 71.0, s * 6.0 + 25.0));
  vec3 c = vec3(1.0, 0.70, 0.42);
  if (h > 0.45) c = vec3(0.86, 0.95, 1.0);
  if (h > 0.68) c = vec3(1.0, 0.84, 0.62);
  if (h > 0.90) c = vec3(1.0, 0.45, 0.50);
  return c * (o < 0.20 ? 0.04 : 0.65 + 0.6 * o);
}

vec3 spill(vec3 p){
  vec3 r = vec3(0.0);
  for (int i = 0; i < 2; i++) {
    float s = i == 0 ? -1.0 : 1.0;
    float zl = (p.z + s * 4.0 + 6.0) / LOT;
    float f = fract(zl) * LOT;
    float w = smoothstep(-1.0, 3.5, min(f, LOT - f));
    r += shopColor(floor(zl), s) * w * exp(-max(9.2 - s * p.x, 0.0) * 0.42);
  }
  return r * 0.55 * exp(-max(p.y - 2.5, 0.0) * 0.5);
}

float glyph(vec2 q, float seed){
  float d = 1.0;
  for (int j = 0; j < 3; j++) {
    float fj = float(j);
    vec2 a = hash22(vec2(seed + fj * 3.1, 7.7));
    vec2 b = hash22(vec2(seed + fj * 5.3, 19.1));
    float y = 0.2 + 0.3 * fj;
    if (a.x > 0.25) {
      float x0 = 0.12 + 0.3 * step(0.6, a.y), x1 = 0.88 - 0.3 * step(0.7, b.x);
      d = min(d, length(vec2(q.x - clamp(q.x, x0, x1), q.y - y)));
    }
    if (b.y > 0.35) {
      float y0 = 0.12 + 0.35 * step(0.6, b.x), y1 = 0.88 - 0.3 * step(0.65, a.y);
      d = min(d, length(vec2(q.x - y, q.y - clamp(q.y, y0, y1))));
    }
  }
  return 1.0 - smoothstep(0.035, 0.075, d);
}

vec3 shopInside(vec3 p, vec3 rd, float f, float id, float s, vec3 sc){
  float tb = 4.0 / max(abs(rd.x), 0.02);
  float tv = rd.y > 0.0 ? (3.25 - p.y) / max(rd.y, 1e-3) : (p.y - 0.15) / max(-rd.y, 1e-3);
  float tz = rd.z > 0.0 ? (LOT - 0.3 - f) / max(rd.z, 1e-3) : (f - 0.3) / max(-rd.z, 1e-3);
  float t = max(min(tb, min(tv, tz)), 0.0);
  vec3 q = p + rd * t;
  vec3 c;
  if (t >= tv - 1e-4) {
    if (rd.y > 0.0) {
      float l = abs(fract(q.z * 0.42) - 0.5);
      c = vec3(0.45) + 2.6 * (1.0 - smoothstep(0.07, 0.12, l));
    } else c = vec3(0.28, 0.25, 0.22);
  } else {
    float along = (t >= tz - 1e-4) ? q.x : q.z;
    vec2 g = vec2(along * 3.1, q.y * 2.4);
    vec2 ig = floor(g), fg = fract(g);
    float a = hash12(ig + id * 7.0), b = hash12(ig + 31.0 + id);
    vec3 it = mix(vec3(0.75, 0.62, 0.48), mix(vec3(0.55, 0.22, 0.16), vec3(0.25, 0.38, 0.48), b), 0.6 * a);
    c = it * (0.30 + 0.75 * a) * smoothstep(0.0, 0.12, fg.y) * (0.6 + 0.4 * smoothstep(0.0, 0.1, fg.x));
    c = mix(c, vec3(0.70, 0.64, 0.56), smoothstep(2.3, 2.45, q.y));
  }
  // things standing just inside the window
  vec3 w = p + rd * min(0.6 / max(abs(rd.x), 0.05), t);
  float hh = 0.55 + 1.3 * noise(vec2(w.z * 2.1, id * 9.0)) * noise(vec2(w.z * 0.7, id * 3.0));
  c *= mix(0.22, 1.0, smoothstep(hh - 0.05, hh + 0.08, w.y));
  return c * sc * 1.15;
}

vec2 ripples(vec2 p){
  vec2 s = vec2(0.0);
  for (int j = 0; j < 3; j++) {
    float fj = float(j);
    vec2 q = rot(fj * 0.7) * p * (2.3 + 1.5 * fj) + fj * 7.3;
    vec2 ic = floor(q);
    vec2 c = ic + 0.35 + 0.3 * hash22(ic + 3.0);
    float age = hash12(ic + 17.0 * fj);
    vec2 v = q - c;
    float r = length(v), R = 0.03 + age * 0.30;
    float x = (r - R) * 20.0;
    s += rot(-fj * 0.7) * (v / max(r, 0.01)) * cos((r - R) * 70.0) * exp(-x * x) * (1.0 - age);
  }
  return s;
}

vec3 skyCol(vec3 rd){
  float c = fbm(rd.xz / max(rd.y + 0.15, 0.05) * 1.5, 3);
  return mix(FOGC, vec3(0.014, 0.013, 0.017) * (0.7 + 0.7 * c), smoothstep(0.0, 0.45, rd.y));
}

// returns emitted + diffuse + direct highlights; F, rg, n describe the mirror part
vec3 shade(vec3 p, vec3 rd, float t, float m, vec3 q, float gi, inout vec3 n, out vec3 F, out float rg){
  vec3 alb = vec3(0.1), em = vec3(0.0);
  float f0 = 0.04, wet = 0.0, ao = 1.0, trans = 0.0;
  rg = 0.05;
  float s = p.x < 0.0 ? -1.0 : 1.0, ax = abs(p.x);

  if (m < 1.5) {
    vec2 g = p.xz;
    float fade = 1.0 / (1.0 + t * t * 0.006);
    float big = fbm(g * vec2(0.42, 0.26) + 4.0, 4);
    float grit = noise(g * 38.0), grit2 = noise(g * 95.0);
    float pud;
    if (m < 0.5) {
      float gutter = smoothstep(4.6, 6.1, ax) * 0.16;
      pud = smoothstep(0.50, 0.60, big + gutter + (grit - 0.5) * 0.05 * fade);
      alb = vec3(0.036, 0.036, 0.038) * (0.6 + 0.8 * mix(0.5, grit2, fade)) * (0.75 + 0.5 * noise(g * 0.9));
      // tar repairs
      float crack = abs(fbm(g * 0.55 + 9.0, 4) - 0.5);
      alb *= mix(0.55, 1.0, smoothstep(0.002, 0.012, crack));
      float wear = smoothstep(0.28, 0.55, fbm(g * 5.0, 4) + 0.12 * (grit - 0.5));
      float sx = abs(fract(p.x / 1.15 + 0.2) - 0.5) * 1.15;
      float cw = (1.0 - smoothstep(0.27, 0.30, sx)) * smoothstep(10.5, 10.56, p.z) * (1.0 - smoothstep(13.6, 13.66, p.z)) * step(ax, 5.7);
      float yl = (1.0 - smoothstep(0.05, 0.065, abs(ax - 0.13))) * step(15.5, p.z);
      float st = smoothstep(14.6, 14.65, p.z) * (1.0 - smoothstep(14.95, 15.0, p.z)) * step(0.3, p.x) * step(p.x, 6.0);
      alb = mix(alb, vec3(0.36, 0.35, 0.33), max(cw, st) * wear * 0.85);
      alb = mix(alb, vec3(0.38, 0.23, 0.05), yl * wear * 0.8);
      // manhole
      float mh = length(g - vec2(1.5, 7.9));
      if (mh < 0.36) {
        vec2 mg = abs(fract((g - vec2(1.5, 7.9)) * 11.0) - 0.5);
        alb = vec3(0.045, 0.042, 0.040) * (0.5 + step(0.18, min(mg.x, mg.y)));
        pud *= 0.3;
        if (mh > 0.32) alb *= 0.35;
      }
    } else {
      pud = smoothstep(0.54, 0.64, big) * 0.8;
      alb = vec3(0.13, 0.125, 0.12) * (0.7 + 0.5 * noise(g * 3.0));
      vec2 sl = abs(fract(g / vec2(1.4, 1.5)) - 0.5);
      alb *= 1.0 - 0.6 * smoothstep(0.488, 0.494, max(sl.x, sl.y));
    }
    if (n.y > 0.7) {
      vec2 sp = (vec2(grit, noise(g * 38.0 + 41.0)) - 0.5) * 0.17 + (vec2(grit2, noise(g * 95.0 + 23.0)) - 0.5) * 0.13;
      sp *= fade * (1.0 - 0.96 * pud);
      sp += (vec2(noise(g * 1.7), noise(g * 1.7 + 30.0)) - 0.5) * 0.012;
      if (t < 25.0) sp += ripples(g) * 0.05 * (0.25 + 0.75 * pud) * (1.0 - smoothstep(10.0, 25.0, t));
      n = normalize(vec3(sp.x, 1.0, sp.y));
    }
    alb *= mix(1.0, 0.45, pud);
    rg = mix(m < 0.5 ? 0.075 : 0.065, 0.007, pud);
    wet = mix(0.62, 1.0, pud);
    // contact shade beneath the cars
    vec2 a1 = max(abs(p.xz - vec2(1.95, 19.0)) - vec2(0.75, 2.05), 0.0);
    vec2 a2 = max(abs(p.xz - vec2(-2.0, 34.0)) - vec2(0.75, 2.05), 0.0);
    ao = smoothstep(-0.1, 0.7, min(length(a1), length(a2)));
    if (p.z > 13.0) ao *= mix(0.35, 1.0, smoothstep(0.7, 1.35, abs(ax - 5.12)));
    ao = max(ao, 0.08);
  } else if (m < 2.5) {
    float zl = (p.z + s * 4.0 + 6.0) / LOT;
    float id = floor(zl), f = fract(zl) * LOT;
    float h1 = hash12(vec2(id + 3.0, s * 7.0 + 20.0));
    float h5 = hash12(vec2(id + 91.0, s * 2.0 + 33.0));
    float h6 = hash12(vec2(id + 97.0, s * 2.0 + 53.0));
    alb = mix(vec3(0.20, 0.12, 0.085), vec3(0.24, 0.22, 0.20), step(0.45, h5)) * (0.65 + 0.6 * h6);
    alb *= 0.65 + 0.6 * fbm(vec2(p.z * 0.9, p.y * 0.35), 4);
    if (h5 < 0.45 && t < 60.0) {
      vec2 bk = vec2(p.z / 0.24, p.y / 0.08);
      bk.x += 0.5 * mod(floor(bk.y), 2.0);
      vec2 fb = abs(fract(bk) - 0.5);
      alb *= mix(1.0, 0.55, max(step(0.45, fb.x), step(0.40, fb.y)) * (1.0 - smoothstep(20.0, 60.0, t)));
      alb *= 0.85 + 0.3 * hash12(floor(bk));
    }
    wet = 0.12;
    if (abs(n.x) > 0.7) {
      float dx = max(abs(rd.x), 0.03);
      if (p.y < 3.05) {
        vec3 sc = shopColor(id, s);
        float pw = 1.9 + 0.8 * h6;
        float fx = abs(fract(f / pw) - 0.5) * pw;
        bool frame = fx > pw * 0.5 - 0.05 || p.y < 0.55 || p.y > 2.95 || f < 0.45 || f > LOT - 0.45 || abs(p.y - 2.45) < 0.03;
        if (!frame) {
          alb = vec3(0.01);
          if (sc.r + sc.b > 0.3) em = shopInside(p, rd, f, id, s, sc);
          else {
            alb = vec3(0.16, 0.16, 0.165) * (0.6 + 0.4 * smoothstep(0.1, 0.5, abs(fract(p.y * 9.0) - 0.5)));
          }
          wet = 1.0; rg = 0.004;
        } else { alb = mix(alb, vec3(0.05), 0.7); }
      } else if (p.y < 3.95 && f > 1.0 && f < LOT - 1.0) {
        // fascia sign
        vec3 sc = shopColor(id + 40.0, s) + 0.05;
        alb = vec3(0.05);
        vec2 gq = vec2(f * s * 1.7, (p.y - 3.2) / 0.6);
        float inr = step(2.6, f) * step(f, 8.6 + 2.0 * h1);
        if (gq.y > 0.0 && gq.y < 1.0 && inr > 0.5) em = sc * 2.4 * glyph(vec2(fract(gq.x), gq.y), floor(gq.x) + id * 13.0);
        em += sc * 0.035;
      } else if (p.y > 4.4) {
        float cw = 1.9 + 1.1 * h6;
        float fl = floor((p.y - 4.2) / 3.4), wy = mod(p.y - 4.2, 3.4);
        float cx = f / cw, ci = floor(cx), wx = (fract(cx) - 0.5) * cw;
        float hw = cw * (0.27 + 0.13 * h5);
        float hy = 0.85 + 0.25 * h1;
        vec2 w = vec2(wx, wy - 1.85);
        if (abs(w.x) < hw && abs(w.y) < hy) {
          vec2 w2 = w + rd.zy * (0.13 / dx);
          if (abs(w2.x) < hw && abs(w2.y) < hy) {
            float r1 = hash12(vec2(ci + id * 17.0, fl + s * 31.0 + 50.0));
            float r2 = hash12(vec2(ci + id * 29.0, fl + s * 11.0 + 90.0));
            float fr = min(min(hw - abs(w2.x), hy - abs(w2.y)), min(abs(w2.x), 10.0));
            alb = vec3(0.012);
            wet = 1.0; rg = 0.006;
            if (fr < 0.035) { alb = vec3(0.12); wet = 0.1; }
            else if (r1 < 0.30 + 0.2 * h5) {
              vec3 tint = mix(vec3(1.0, 0.62, 0.30), vec3(0.90, 0.92, 0.88), step(0.6, r2));
              float blind = step(hy * (0.2 + 1.1 * r2) - 0.3, w2.y);
              float curt = 0.7 + 0.3 * sin(w2.x * 28.0 + r1 * 40.0);
              float g = 0.45 + 0.55 * smoothstep(-hy, hy, w2.y);
              g *= 0.55 + 0.6 * noise(vec2(w2.x * 2.5 + r1 * 90.0, w2.y * 2.0));
              em = tint * g * mix(1.0, 0.55 * curt, blind) * (0.12 + 0.75 * r2 * r2);
            }
          } else alb *= 0.6;
        }
      }
    }
  } else if (m < 3.5) {
    float r = fract(gi * 7.31);
    vec3 paint = vec3(0.012, 0.012, 0.014);
    if (r > 0.35) paint = vec3(0.22, 0.225, 0.23);
    if (r > 0.60) paint = vec3(0.015, 0.03, 0.065);
    if (r > 0.80) paint = vec3(0.38, 0.37, 0.35);
    if (gi > 1.5) paint = gi < 2.5 ? vec3(0.05, 0.052, 0.058) : vec3(0.03);
    alb = paint; wet = 1.0; rg = 0.02; f0 = 0.05;
    float qx = abs(q.x);
    float wr = length(vec2(abs(q.z) - 1.35, q.y - 0.33));
    vec3 ln = n;
    if (wr < 0.345 && qx > 0.55) {
      float a = atan(q.y - 0.33, abs(q.z) - 1.35);
      alb = wr < 0.22 ? vec3(0.20) * (0.25 + 0.75 * smoothstep(-0.2, 0.3, cos(a * 5.0))) : vec3(0.012);
      wet = 0.4;
    } else if (q.y > 0.93 && q.y < 1.37 && (abs(ln.z) > 0.35 ? qx < 0.70 - (q.y - 0.9) * 0.3 : abs(q.z + 0.35) > 0.05) && ln.y < 0.92) {
      alb = vec3(0.006); rg = 0.008;
      if (gi > 1.5) em = vec3(0.012, 0.010, 0.008);
    } else {
      if (q.y < 0.36) { alb = vec3(0.012); wet = 0.3; }
      if (abs(ln.x) > 0.6 && (abs(q.z - 0.72) < 0.008 || abs(q.z + 0.40) < 0.008)) { alb *= 0.15; wet = 0.2; }
      if (q.z < -1.98) {
        if (qx > 0.44 && qx < 0.84 && q.y > 0.69 && q.y < 0.85) {
          alb = vec3(0.13, 0.008, 0.006);
          if (gi > 1.5) {
            float rib = 0.55 + 0.45 * smoothstep(0.1, 0.4, abs(fract(qx * 16.0) - 0.5));
            em = vec3(1.9, 0.055, 0.025) * rib * (0.6 + 0.9 * smoothstep(0.5, 0.65, qx));
          }
        }
        if (qx < 0.26 && abs(q.y - 0.60) < 0.065) {
          float ch = glyph(vec2(fract(q.x * 13.0), (q.y - 0.55) / 0.10), floor(q.x * 13.0) + gi * 60.0);
          alb = mix(vec3(0.5), vec3(0.05, 0.06, 0.15), ch * step(qx, 0.22)); wet = 0.2;
          if (gi > 1.5) em = alb * 0.35;
        }
        if (abs(q.y - 0.46) < 0.012) alb *= 0.2;
      }
      if (q.z > 1.95) {
        if (qx > 0.46 && qx < 0.80 && q.y > 0.60 && q.y < 0.75) {
          alb = vec3(0.30); rg = 0.03;
          if (gi > 1.5) em = vec3(5.0, 4.6, 3.9);
        } else if (qx < 0.42 && q.y > 0.45 && q.y < 0.72) alb = vec3(0.012) + 0.05 * step(0.3, abs(fract(q.y * 18.0) - 0.5));
      }
    }
    // rain beads
    if (t < 30.0) {
      vec3 b = vec3(noise(q * 55.0), noise(q * 55.0 + 20.0), noise(q * 55.0 + 40.0)) - 0.5;
      n = normalize(n + b * 0.16 * (1.0 - smoothstep(12.0, 30.0, t)));
    }
    ao = 0.35 + 0.65 * smoothstep(0.1, 0.7, q.y);
  } else if (m < 4.5) {
    alb = vec3(0.045, 0.048, 0.045); wet = 0.5; rg = 0.06;
  } else if (m < 5.5) {
    alb = gi > 5.0 ? (gi > 15.0 ? vec3(0.16, 0.03, 0.03) : vec3(0.10, 0.11, 0.12)) : vec3(0.030, 0.036, 0.052);
    float an = atan(q.z + 0.04, q.x - 0.12);
    alb *= 0.65 + 0.35 * smoothstep(0.0, 0.12, abs(sin(an * 4.0)));
    trans = 0.6; wet = 0.45; rg = 0.05;
  } else if (m < 6.5) {
    float part = mod(gi, 10.0);
    alb = q.y > 0.62 ? vec3(0.085, 0.070, 0.055) : vec3(0.022, 0.024, 0.032);
    if (gi > 5.0) alb = vec3(0.04, 0.042, 0.05);
    alb *= 0.7 + 0.6 * noise(q * 14.0);
    if (part > 1.5) alb = q.y > 1.62 ? vec3(0.03, 0.02, 0.015) : vec3(0.28, 0.17, 0.12);
    wet = 0.12; rg = 0.12;
  } else if (m < 7.5) {
    float r = fract(gi * 13.7);
    vec3 c = vec3(1.0, 0.16, 0.10);
    if (r > 0.25) c = vec3(0.20, 0.62, 1.0);
    if (r > 0.45) c = vec3(1.0, 0.80, 0.52);
    if (r > 0.72) c = vec3(0.18, 0.85, 0.50);
    if (r > 0.86) c = vec3(1.0, 0.25, 0.48);
    alb = vec3(0.05);
    if (abs(n.z) > 0.6) {
      vec2 g = vec2(q.x / 0.72 + 0.5, q.y / 0.72 + 20.0);
      float k = 0.0;
      if (g.x > 0.0 && g.x < 1.0) k = glyph(vec2(g.x, fract(g.y)), floor(g.y) + gi * 91.0);
      float inv = step(0.5, fract(gi * 37.0));
      em = inv > 0.5 ? mix(c * 1.25, vec3(0.05), k * 0.9) : c * (0.05 + 3.0 * k) + k * 0.5;
      em *= 0.8 + 0.3 * noise(q.xy * 3.0);
      if (abs(q.x) > 0.385) em *= 0.1;
    } else em = c * 0.05;
    wet = 0.3;
  } else {
    alb = mix(vec3(0.12, 0.03, 0.025), vec3(0.03, 0.06, 0.05), step(0.7, gi));
    alb *= 0.8 + 0.3 * noise(p * 3.0);
    if (n.y < 0.0) em = alb * shopColor(floor((p.z + s * 4.0 + 6.0) / LOT), s) * 0.7;
    wet = 0.3; rg = 0.08;
  }

  float nv = clamp(dot(n, -rd), 0.03, 1.0);
  F = vec3((f0 + (1.0 - f0) * pow(1.0 - nv, 5.0)) * wet);
  if (m < 1.5) F *= mix(0.55, 1.0, ao);

  // light: city glow, shop spill, lamps and cars
  vec3 E = vec3(0.034, 0.030, 0.032) * (0.6 + 0.4 * n.y) * ao;
  E += spill(p) * ao * (m < 1.5 ? 0.8 : 0.65);
  vec3 sp = vec3(0.0);
  float a = max(rg * 1.5, 0.028), a2 = a * a;
  for (int i = 0; i < NL; i++) {
    vec3 lp, lc; float lr, k;
    getLight(i, lp, lc, lr, k);
    vec3 L = lp - p;
    float d2 = dot(L, L) + 0.15;
    L /= sqrt(d2);
    float dirf = k < 0.5 ? smoothstep(-0.10, 0.45, L.y) : max(L.z, 0.0);
    float wide = dirf;
    if (k > 0.5 && k < 1.5) wide = pow(dirf, 14.0);
    float nl = dot(n, L);
    float df = mix(max(nl, 0.0), abs(nl) * 0.5 + 0.2, trans);
    E += lc * wide * df / d2 * mix(ao, 1.0, 0.3);
    if (nl > 0.0) {
      vec3 h = normalize(L - rd + 1e-5);
      float nh = clamp(dot(n, h), 0.0, 1.0);
      float dd = nh * nh * (a2 - 1.0) + 1.0;
      float D = a2 / max(PI * dd * dd, 1e-7);
      float G = 1.0 / (4.0 * max(nv, 0.08) + 0.12);
      sp += min(lc * dirf / d2 * D * G * 0.55, lc * 0.35);
    }
  }
  return em + alb * E + F * sp * ao;
}

vec3 render(vec2 uv){
  vec3 ro = vec3(0.4, 1.5, 0.0);
  vec2 su = rot(0.006) * uv;
  vec3 rd = normalize(vec3(su * 0.30, 1.0));
  rd.yz = vec2(rd.y * cos(0.026) - rd.z * sin(0.026), rd.z * cos(0.026) + rd.y * sin(0.026));
  rd.xz = vec2(rd.x * cos(0.012) + rd.z * sin(0.012), rd.z * cos(0.012) - rd.x * sin(0.012));

  vec3 o = ro, d = rd;
  vec3 col = vec3(0.0), acc = vec3(0.0), F0 = vec3(0.0), N0 = vec3(0.0, 1.0, 0.0), P0 = ro;
  float T0 = 230.0, R0 = 0.0, cnt = 0.0;

  for (int k = 0; k < 5; k++) {
    float tmax = 230.0;
    float tg = d.y < -1e-4 ? o.y / -d.y : 1e5;
    float lim = min(tmax, tg);
    float t = k == 0 ? 1.0 : 0.03;
    float m = -1.0, gi = 0.0; vec3 q = vec3(0.0);
    int maxS = k == 0 ? 170 : 75;
    for (int i = 0; i < 170; i++) {
      if (i >= maxS) break;
      float h = map(o + d * t);
      if (h < 0.001 + 0.0006 * t) { m = gM; gi = gI; q = gQ; break; }
      t += h;
      if (t > lim) break;
    }
    vec3 c;
    vec3 F = vec3(0.0); float rg = 0.0;
    vec3 n = vec3(0.0, 1.0, 0.0);
    vec3 p = o + d * t;
    bool sky = false;
    if (m < 0.0) {
      if (tg < tmax && t > lim) { t = tg; p = o + d * t; p.y = 0.0; m = 0.0; }
      else sky = true;
    } else {
      vec3 nn = vec3(0.0);
      float e = 0.002 + 0.0006 * t;
      for (int i = 0; i < 4; i++) {
        vec3 s = vec3(i == 0 || i == 3 ? 1.0 : -1.0, i == 2 || i == 3 ? 1.0 : -1.0, i == 1 || i == 3 ? 1.0 : -1.0);
        nn += s * map(p + s * e);
      }
      n = nn / max(length(nn), 1e-6);
      if (dot(n, d) > 0.0) n = normalize(n - d * dot(n, d) * 1.02);
    }
    if (sky) { c = skyCol(d); t = tmax; }
    else {
      c = shade(p, d, t, m, q, gi, n, F, rg);
      float tr = exp(-t * 0.0085);
      c = c * tr + FOGC * (1.0 - tr);
      F *= tr;
    }
    if (k == 0) {
      col = c; F0 = F; N0 = n; P0 = p; R0 = rg; T0 = t;
      if (sky || max(F.x, max(F.y, F.z)) < 0.012) break;
    } else {
      acc += min(c, vec3(3.5)); cnt += 1.0;
    }
    vec2 r1 = hash22(uv * 1371.7 + float(k) * 17.31);
    vec2 r2 = hash22(uv * 917.3 + float(k) * 41.77 + 5.0);
    vec3 j = vec3(r1.x + r2.x - 1.0, r1.y + r2.y - 1.0, r1.x - r2.y);
    vec3 nj = normalize(N0 + j * R0 * 1.3);
    d = reflect(rd, nj);
    float dn = dot(d, N0);
    if (dn < 0.01) d = normalize(d + N0 * (0.02 - dn));
    if (N0.y > 0.8 && d.y < 0.004) d = normalize(vec3(d.x, 0.004 + abs(d.y), d.z));
    o = P0 + N0 * (0.01 + 0.001 * T0);
  }
  if (cnt > 0.5) col += F0 * acc / cnt;

  // light scattered by the wet air, plus the lamps themselves
  vec3 sc = vec3(0.0);
  for (int i = 0; i < NL; i++) {
    vec3 lp, lc; float lr, kd;
    getLight(i, lp, lc, lr, kd);
    vec3 b = lp - ro;
    float tc = dot(b, rd);
    float h2 = max(dot(b, b) - tc * tc, 0.0);
    float h = sqrt(h2 + 0.03);
    float I = (atan((T0 - tc) / h) + atan(tc / h)) / h;
    float att = exp(-tc * 0.010);
    sc += lc * max(I, 0.0) * att * (kd < 0.5 ? 0.0011 : 0.0008);
    if (T0 > tc - 0.45) {
      float rr = max(lr, 0.0014 * tc);
      vec3 e = lc * (kd < 0.5 ? 0.28 : (kd < 1.5 ? 0.35 : 0.5));
      col += e * exp(-h2 * h2 / (rr * rr * rr * rr)) * att * (lr * lr) / (rr * rr);
    }
  }
  col += sc * (0.85 + 0.3 * noise(uv * 2.3 + 8.0));

  // falling rain, seen mostly where it crosses light
  float rain = 0.0;
  for (int i = 0; i < 5; i++) {
    float fi = float(i);
    float dl = 2.2 * pow(1.65, fi);
    if (dl > T0) break;
    vec3 p = ro + rd * dl / max(rd.z, 0.1);
    float x = p.x + p.y * (0.07 + 0.012 * sin(fi * 2.4));
    float w = 0.055 + 0.012 * fi;
    float ix = floor(x / w);
    float hx = hash12(vec2(ix, fi * 13.0 + 2.0));
    float yy = p.y / 1.3 + hx * 17.0;
    float iy = floor(yy);
    vec2 r = hash22(vec2(ix + 0.5, iy + fi * 31.0));
    if (r.x > 0.55) continue;
    float cx = (fract(x / w) - 0.2 - 0.6 * r.y) * w;
    float wd = 0.0011 + 0.00035 * dl;
    float len = 0.10 + 0.10 * r.y;
    float fy = abs(fract(yy) - 0.5) / len;
    rain += exp(-cx * cx / (wd * wd)) * (1.0 - smoothstep(0.4, 1.0, fy)) * (0.4 + r.y) * 0.6;
  }
  col += rain * (vec3(0.010, 0.0095, 0.009) + sc * 0.45);
  return max(col, vec3(0.0));
}
