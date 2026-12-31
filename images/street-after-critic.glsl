// camera: {"exposure": 0.38, "warmth": -0.12, "saturation": 0.92, "shadow_warmth": -0.12, "highlight_warmth": 0.04, "contrast": 0.13, "faded_blacks": 0.008, "sharpening": 0.15, "clarity": 0.06, "top_brightness": 0, "bottom_brightness": 0, "spot_brightness": 0, "spot_x": 0, "spot_y": 0, "spot_size": 0.5, "vignette": 0.16, "softness": 0.24, "glow": 0.14, "flare": 0.04, "fringe": 0.4, "grain": 4}
float gM; vec3 gQ; float gI;
const float LOT = 13.0;
const vec3 FOGC = vec3(0.036, 0.030, 0.028);

float box3(vec3 p, vec3 b, float r){
  vec3 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, max(q.y, q.z)), 0.0) - r;
}
float rbox2(vec2 p, vec2 b, float r){
  vec2 q = abs(p) - b + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}
float caps(vec3 p, vec3 a, vec3 b, float r){
  vec3 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
  return length(pa - ba * h) - r;
}
float capt(vec3 p, vec3 a, vec3 b, float ra, float rb){
  vec3 pa = p - a, ba = b - a;
  float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
  return length(pa - ba * h) - mix(ra, rb, h);
}
float sminK(float a, float b, float k){
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * k * 0.25;
}
float smaxK(float a, float b, float k){ return -sminK(-a, -b, k); }

// 1 for tall hatchbacks and SUVs, 0 for sedans
float carKind(float g){ return step(0.55, fract(g * 5.7)); }

// car: front is +z, origin on the ground
float carSD(vec3 p, float kind){
  p.x = abs(p.x);
  float d0 = box3(p - vec3(0.0, 0.85, 0.0), vec3(1.1, 0.9, 2.35), 0.0);
  if (d0 > 0.5) return d0 + 0.02;
  float az = abs(p.z), e = az / 2.2, e4 = e * e * e * e;
  float x2 = p.x * p.x;
  float yy = p.y - 0.58;
  // lower body: curved in plan, bulging at the sides, falling bonnet
  float W = 0.91 - 0.12 * e4 - 0.30 * yy * yy + 0.012 * (1.0 - smoothstep(0.75, 0.79, p.y));
  float top = 1.00 - 0.21 * smoothstep(0.6, 2.4, p.z) - 0.05 * x2 + 0.03 * smoothstep(1.2, 2.2, -p.z);
  float en = az - (2.27 - 0.20 * x2 - 0.32 * yy * yy + 0.035 * (1.0 - smoothstep(0.50, 0.54, p.y)));
  float body = smaxK(p.x - W, p.y - top, 0.18);
  body = smaxK(body, en, 0.26);
  body = smaxK(body, 0.21 - p.y, 0.10);
  // cabin
  float zc = p.z + 0.35;
  float cab = p.y - (1.47 + 0.17 * kind - 0.045 * zc * zc - 0.08 * x2);
  cab = smaxK(cab, dot(p.zy - vec2(1.08, 0.92), vec2(0.560, 0.828)) + 0.05 * x2, 0.17);
  vec2 rn = kind > 0.5 ? vec2(-0.880, 0.475) : vec2(-0.570, 0.821);
  cab = smaxK(cab, dot(p.zy - vec2(-1.82 - 0.20 * kind, 0.94), rn) + 0.05 * x2, 0.17);
  cab = smaxK(cab, dot(p.xy - vec2(0.82, 0.92), vec2(0.940, 0.341)), 0.13);
  cab = max(cab, 0.6 - p.y);
  float d = sminK(body, cab, 0.05);
  float wz = az - 1.35;
  float wr = length(vec2(wz, p.y - 0.33));
  d = max(d, -max(wr - 0.385, 0.62 - p.x));
  float wh = smaxK(wr - 0.33, abs(p.x - 0.755) - 0.11, 0.04);
  d = min(d, wh);
  d = min(d, box3(p - vec3(0.96, 1.02, 0.66), vec3(0.10, 0.065, 0.06), 0.05));
  return d * 0.86;
}

// person with umbrella, walking toward +x
// part: 0 clothing, 1 canopy, 2 head, 3 hand, 4 backpack
float personSD(vec3 p, out float part){
  part = 0.0;
  float b = length(p - vec3(0.0, 1.15, 0.0)) - 1.35;
  if (b > 0.5) return b + 0.05;
  float y = p.y;
  // legs and shoes
  float d = capt(p, vec3(0.02, 0.86, 0.075), vec3(0.16, 0.48, 0.07), 0.090, 0.064);
  d = min(d, capt(p, vec3(0.16, 0.48, 0.07), vec3(0.27, 0.11, 0.07), 0.064, 0.050));
  d = min(d, capt(p, vec3(-0.01, 0.86, -0.075), vec3(-0.05, 0.47, -0.07), 0.090, 0.064));
  d = min(d, capt(p, vec3(-0.05, 0.47, -0.07), vec3(-0.30, 0.19, -0.07), 0.064, 0.048));
  d = min(d, capt(p, vec3(0.27, 0.055, 0.07), vec3(0.43, 0.050, 0.08), 0.050, 0.036));
  d = min(d, capt(p, vec3(-0.33, 0.15, -0.07), vec3(-0.21, 0.035, -0.075), 0.047, 0.034));
  // coat: deeper across the shoulders than front to back
  float R = mix(0.205, 0.155, smoothstep(0.55, 1.02, y));
  R = mix(R, 0.188, smoothstep(1.02, 1.36, y));
  R += 0.007 * sin(p.z * 36.0 + y * 6.0) * (1.0 - smoothstep(0.75, 1.15, y));
  float cx = p.x - 0.06 * (y - 0.9) + 0.05 * (1.0 - smoothstep(0.6, 0.95, y));
  float coat = length(vec2(cx * 1.28, p.z * 0.95)) - R;
  coat = smaxK(coat, abs(y - 1.05) - 0.43 - 0.02 * p.x, 0.17);
  d = sminK(d, coat, 0.03);
  d = sminK(d, capt(p, vec3(0.01, 1.41, 0.0), vec3(0.045, 1.50, 0.0), 0.085, 0.066), 0.04);
  // arms
  d = sminK(d, capt(p, vec3(0.02, 1.37, -0.165), vec3(0.07, 1.10, -0.225), 0.066, 0.054), 0.04);
  d = min(d, capt(p, vec3(0.07, 1.10, -0.225), vec3(0.20, 1.25, -0.145), 0.054, 0.042));
  d = sminK(d, capt(p, vec3(0.02, 1.37, 0.165), vec3(-0.05, 1.10, 0.215), 0.066, 0.052), 0.04);
  d = min(d, capt(p, vec3(-0.05, 1.10, 0.215), vec3(0.03, 0.86, 0.21), 0.052, 0.040));
  // head with a hint of nose and chin
  float hd = length((p - vec3(0.065, 1.625, 0.0)) * vec3(1.0, 0.82, 1.16)) - 0.100;
  hd = sminK(hd, length(p - vec3(0.115, 1.555, 0.0)) - 0.042, 0.05);
  hd = sminK(hd, length(p - vec3(0.166, 1.605, 0.0)) - 0.012, 0.03);
  if (hd < d) { d = hd; part = 2.0; }
  float ha = length(p - vec3(0.205, 1.285, -0.135)) - 0.044;
  if (ha < d) { d = ha; part = 3.0; }
  float bp = box3(p - vec3(-0.185, 1.20, 0.0), vec3(0.085, 0.215, 0.145), 0.075);
  if (bp < d) { d = bp; part = 4.0; }
  float sh = caps(p, vec3(0.215, 1.19, -0.135), vec3(0.115, 2.17, -0.04), 0.009);
  if (sh < d) { d = sh; part = 4.0; }
  // canopy: eight panels, pulled flat between the ribs
  vec3 u = p - vec3(0.12, 1.33, -0.04);
  u.xy = rot(0.10) * u.xy;
  float an = atan(u.z, u.x);
  float pan = abs(cos(an * 4.0));
  float lr = length(u.xz);
  float can = abs(length(u) - 0.80 + 0.030 * pan * smoothstep(0.05, 0.6, lr)) - 0.008;
  can = max(can, 0.40 + 0.040 * pan - u.y);
  if (can < d) { d = can; part = 1.0; }
  return d * 0.78;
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

  // air conditioners under some windows
  if (p.y > 4.3 && p.y < H - 1.0) {
    float hf = hash12(vec2(floor((p.y - 4.2) / 3.4) + 5.0, id * 3.0 + s));
    if (hf > 0.45) {
      e = box3(vec3(ax - 8.78 - 0.5 * h2, fy - 0.52, f - 2.2 - 8.5 * fract(hf * 13.0)), vec3(0.23, 0.27, 0.40), 0.03);
      if (e < d) { d = e; gM = 4.0; }
    }
  }
  // awnings
  if (h3 > 0.45) {
    float al = 2.7 + 1.5 * h1;
    vec3 q = vec3(ax - 8.45, p.y - 2.98 - (ax - 8.45) * 0.38, f - 6.7);
    q.y += 0.018 * sin(q.z * 4.2) * smoothstep(0.7, -0.7, -q.x);
    e = box3(q, vec3(0.75, 0.025, al), 0.01) * 0.90;
    float sc = 0.030 * abs(sin(q.z * 7.0));
    e = min(e, box3(q - vec3(-0.74, -0.10 + sc, 0.0), vec3(0.012, 0.11, al), 0.005) * 0.85);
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
    e = max(length(q.xz - vec2(6.7, 0.0)) - 0.060 - 0.05 * (1.0 - smoothstep(0.5, 1.0, p.y)), p.y - 6.9);
    e = min(e, caps(q, vec3(6.7, 6.70, 0.0), vec3(4.8, 6.97, 0.0), 0.035));
    e = min(e, box3(q - vec3(4.5, 6.96, 0.0), vec3(0.38, 0.05, 0.14), 0.045));
    // traffic signal
    vec3 g = p - vec3(0.0, 0.0, 36.0);
    e = min(e, max(length(g.xz - vec2(6.6, 0.0)) - 0.09, p.y - 5.9));
    e = min(e, caps(g, vec3(6.6, 5.75, 0.0), vec3(3.2, 5.95, 0.0), 0.05));
    e = min(e, box3(g - vec3(3.5, 5.45, 0.0), vec3(0.18, 0.52, 0.13), 0.03));
    if (e < d) { d = e; gM = 4.0; }
  }
  // cars
  if (p.y > 2.4) {
    d = min(d, p.y - 1.9);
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
      e = carSD(q, carKind(hs));
      if (e < d) { d = e; gM = 3.0; gQ = q; gI = hs; }
    }
    vec3 q2; float ci;
    if (p.z < 27.0) { q2 = p - vec3(1.95, 0.0, 19.0); ci = 2.0; }
    else { q2 = p - vec3(-2.0, 0.0, 34.0); q2.z = -q2.z; ci = 3.0; }
    e = carSD(q2, 0.0);
    if (e < d) { d = e; gM = 3.0; gQ = q2; gI = ci; }

    vec3 pp; float who = 0.0;
    if (p.x > 2.0) { pp = p - vec3(7.5, 0.15, 22.0); pp.xz = rot(1.3) * pp.xz; who = 1.0; }
    else if (p.x < -5.2) { pp = p - vec3(-7.3, 0.15, 25.0); pp.xz = rot(-1.2) * pp.xz; who = 2.0; }
    else { pp = p - vec3(-2.55, 0.0, 12.3); pp.xz = rot(0.22) * pp.xz; }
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
    pos = vec3(s * 4.5, 6.82, 9.0 + 12.0 * fi);
    vec3 tint = s > 0.0 ? vec3(1.0, 0.76, 0.52) : vec3(1.0, 0.64, 0.35);
    col = tint * (34.0 + 12.0 * hash12(vec2(fi, 3.0)));
    rad = 0.13; kind = 0.0;
  } else if (i < 10) {
    pos = vec3(i == 8 ? -2.65 : -1.35, 0.66, 31.7);
    col = vec3(1.0, 0.92, 0.78) * 34.0; rad = 0.085; kind = 1.0;
  } else if (i < 12) {
    pos = vec3(i == 10 ? 1.27 : 2.63, 0.78, 16.72);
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
  if (h > 0.90) c = vec3(1.0, 0.55, 0.52);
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

// ---- stroke alphabet for the signs ----
float seg2(vec2 p, vec2 a, vec2 b){
  vec2 pa = p - a, ba = b - a;
  return length(pa - ba * clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0));
}
// 0H 1O 2T 3E 4L 5C 6A 7F 8R 9N 10P 11M 12I 13B; p.x 0..0.56, p.y 0..1
float letterD(vec2 p, int c){
  float w = 0.56;
  float st = seg2(p, vec2(0.0), vec2(0.0, 1.0));
  float rt = seg2(p, vec2(w, 0.0), vec2(w, 1.0));
  float tp = seg2(p, vec2(0.0, 1.0), vec2(w, 1.0));
  float md = seg2(p, vec2(0.0, 0.5), vec2(w * 0.88, 0.5));
  float bt = seg2(p, vec2(0.0), vec2(w, 0.0));
  float ov = abs(rbox2(p - vec2(0.28, 0.5), vec2(0.28, 0.5), 0.27));
  float bu = abs(rbox2(p - vec2(0.24, 0.75), vec2(0.27, 0.25), 0.20));
  if (c == 0) return min(min(st, rt), seg2(p, vec2(0.0, 0.5), vec2(w, 0.5)));
  if (c == 1) return ov;
  if (c == 2) return min(tp, seg2(p, vec2(0.28, 0.0), vec2(0.28, 1.0)));
  if (c == 3) return min(min(st, tp), min(md, bt));
  if (c == 4) return min(st, bt);
  if (c == 5) {
    if (p.x > 0.30 && abs(p.y - 0.5) < 0.22) return length(vec2(p.x - w, abs(p.y - 0.5) - 0.22));
    return ov;
  }
  if (c == 6) {
    float a = min(seg2(p, vec2(0.0), vec2(0.28, 1.0)), seg2(p, vec2(w, 0.0), vec2(0.28, 1.0)));
    return min(a, seg2(p, vec2(0.10, 0.34), vec2(0.46, 0.34)));
  }
  if (c == 7) return min(min(st, tp), md);
  if (c == 8) return min(min(st, bu), seg2(p, vec2(0.24, 0.5), vec2(w, 0.0)));
  if (c == 9) return min(min(st, rt), seg2(p, vec2(0.0, 1.0), vec2(w, 0.0)));
  if (c == 10) return min(st, bu);
  if (c == 11) return min(min(st, rt), min(seg2(p, vec2(0.0, 1.0), vec2(0.28, 0.4)), seg2(p, vec2(w, 1.0), vec2(0.28, 0.4))));
  if (c == 12) return seg2(p, vec2(0.28, 0.0), vec2(0.28, 1.0));
  if (c == 13) return min(min(st, bu), abs(rbox2(p - vec2(0.26, 0.25), vec2(0.30, 0.25), 0.20)));
  return 1.0;
}
uint wordBits(float h, out float len){
  if (h < 0.12) { len = 5.0; return 0xFFF43210u; }  // HOTEL
  if (h < 0.24) { len = 4.0; return 0xFFFF3765u; }  // CAFE
  if (h < 0.36) { len = 3.0; return 0xFFFFF86Du; }  // BAR
  if (h < 0.50) { len = 5.0; return 0xFFF93B68u; }  // RAMEN
  if (h < 0.60) { len = 6.0; return 0xFF6B39C5u; }  // CINEMA
  if (h < 0.70) { len = 5.0; return 0xFFF29C8Au; }  // PRINT
  if (h < 0.80) { len = 7.0; return 0xF465C2A1u; }  // OPTICAL
  if (h < 0.90) { len = 6.0; return 0xFF337715u; }  // COFFEE
  len = 6.0; return 0xFF83D86Du;                    // BARBER
}
int letterOf(uint w, float i){
  int k = int(clamp(i, 0.0, 7.0));
  return int((w >> uint(4 * k)) & 15u);
}

vec3 shopInside(vec3 p, vec3 rd, float f, float id, float s, vec3 sc, float dist){
  float tb = 4.0 / max(abs(rd.x), 0.02);
  float tv = rd.y > 0.0 ? (3.25 - p.y) / max(rd.y, 1e-3) : (p.y - 0.15) / max(-rd.y, 1e-3);
  float tz = rd.z > 0.0 ? (LOT - 0.3 - f) / max(rd.z, 1e-3) : (f - 0.3) / max(-rd.z, 1e-3);
  float t = max(min(tb, min(tv, tz)), 0.0);
  vec3 q = p + rd * t;
  vec3 c;
  vec3 wall = vec3(0.60, 0.54, 0.46);
  if (t >= tv - 1e-4) {
    if (rd.y > 0.0) {
      vec2 l = abs(fract(vec2(q.z * 0.42, q.x * 0.55)) - 0.5);
      c = vec3(0.40) + 2.8 * (1.0 - smoothstep(0.05, 0.12, l.x)) * (1.0 - smoothstep(0.30, 0.36, l.y));
    } else c = vec3(0.24, 0.21, 0.18) * (0.7 + 0.6 * noise(q.xz * 1.3));
  } else {
    float along = (t >= tz - 1e-4) ? q.x : q.z;
    float se = floor(along / 2.6), sf = fract(along / 2.6);
    float r = hash12(vec2(se + 3.0, id * 3.1 + s));
    c = wall * (0.62 + 0.20 * q.y);
    if (r > 0.38) {
      // shelving with goods of uneven width and height
      float row = q.y / 0.44, ir = floor(row), fr = fract(row);
      float iw = along * (4.5 + 5.0 * hash12(vec2(ir, se + id)));
      iw += 0.35 * sin(iw * 1.7);
      float a = hash12(vec2(floor(iw), ir + id * 7.0));
      float b = hash12(vec2(floor(iw) + 31.0, ir + id * 5.0));
      vec3 it = mix(vec3(0.50, 0.40, 0.30), mix(vec3(0.40, 0.20, 0.15), vec3(0.24, 0.31, 0.36), b), 0.75 * a);
      it *= 0.45 + 0.7 * b;
      float hi = 0.40 + 0.42 * b;
      float occ = (1.0 - smoothstep(hi - 0.05, hi + 0.05, fr)) * step(0.14, a);
      float fx = fract(iw);
      occ *= smoothstep(0.0, 0.10, fx) * (1.0 - smoothstep(0.90, 1.0, fx));
      vec3 sh = mix(wall * 0.26 * (0.7 + 0.6 * fr), it, occ);
      sh = mix(sh, wall * 0.75, smoothstep(0.91, 0.94, fr));
      sh = mix(sh, wall * 0.5, step(0.97, abs(sf - 0.5) * 2.0));
      c = mix(sh, c, step(2.2, q.y));
    } else if (r > 0.16) {
      float po = rbox2(vec2((sf - 0.5) * 2.6, q.y - 1.65), vec2(0.62, 0.45), 0.01);
      vec3 pic = mix(vec3(0.16, 0.18, 0.20), vec3(0.62, 0.45, 0.32), noise(vec2(along * 2.4, q.y * 2.1 + r * 50.0)));
      c = mix(pic, c, smoothstep(-0.01, 0.01, po));
    } else if (abs(sf - 0.5) < 0.19 && q.y < 2.15) c = vec3(0.07, 0.06, 0.05);
    c *= 0.65 + 0.6 * noise(vec2(along * 0.9, id * 4.0));
    c = mix(c, vec3(0.33, 0.28, 0.23), 0.6 * smoothstep(25.0, 65.0, dist));
  }
  // display plinths and dressed figures behind the glass
  vec3 w = p + rd * min(0.7 / max(abs(rd.x), 0.05), t);
  float cz = w.z / 1.35, ic = floor(cz);
  float hz = hash12(vec2(ic, id * 9.0 + s));
  float zz = (fract(cz) - 0.5 - 0.3 * (hz - 0.5)) * 1.35;
  float sil = 1.0;
  if (hz > 0.60) {
    float wd = 0.17 + 0.05 * smoothstep(1.5, 1.3, w.y) * smoothstep(1.1, 1.35, w.y);
    sil = length(vec2(zz, max(abs(w.y - 0.95) - 0.42, 0.0))) - wd;
    sil = min(sil, length(vec2(zz + 0.02, (w.y - 1.72) * 0.8)) - 0.095);
  } else if (hz < 0.35) sil = rbox2(vec2(zz, w.y - 0.45), vec2(0.42, 0.35 + 0.5 * hz), 0.03);
  vec3 cloth = mix(vec3(0.05, 0.045, 0.04), vec3(0.16, 0.12, 0.09), fract(hz * 9.0));
  c = mix(cloth, c, smoothstep(-0.02, 0.03, sil));
  return c * sc * 1.10;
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
    float grit = noise(g * 52.0), grit2 = noise(g * 118.0);
    float pud;
    if (m < 0.5) {
      float gutter = smoothstep(4.6, 6.1, ax) * 0.16;
      pud = smoothstep(0.50, 0.60, big + gutter + (grit - 0.5) * 0.05 * fade);
      alb = vec3(0.036, 0.036, 0.038) * (0.6 + 0.8 * mix(0.5, grit2, fade)) * (0.75 + 0.5 * noise(g * 0.9));
      float crack = abs(fbm(g * 0.55 + 9.0, 4) - 0.5);
      alb *= mix(0.55, 1.0, smoothstep(0.002, 0.012, crack));
      // paint worn off the tops of the stones, more so in the wheel tracks
      float fine = mix(0.5, 0.55 * grit + 0.45 * grit2, sqrt(fade));
      float track = exp(-pow(abs(abs(ax - 1.95) - 0.75) * 3.0, 2.0));
      float worn = fine * 0.60 + fbm(g * 1.4 + 3.0, 3) * 0.42 + 0.09 * track;
      float wear = 1.0 - 0.80 * smoothstep(0.52, 0.76, worn);
      wear *= 0.45 + 0.55 * smoothstep(0.004, 0.018, crack);
      float rag = (fine - 0.5) * 0.045 + (noise(g * 7.0) - 0.5) * 0.02;
      float sx = abs(fract(p.x / 1.15 + 0.2) - 0.5) * 1.15 + rag;
      float pz = p.z + rag;
      float cw = (1.0 - smoothstep(0.27, 0.295, sx)) * smoothstep(10.5, 10.55, pz) * (1.0 - smoothstep(13.6, 13.65, pz)) * step(ax, 5.7);
      float yl = (1.0 - smoothstep(0.05, 0.065, abs(ax - 0.13) + rag * 0.5)) * step(15.5, p.z);
      float st = smoothstep(14.6, 14.65, pz) * (1.0 - smoothstep(14.95, 15.0, pz)) * step(0.3, p.x) * step(p.x, 6.0);
      vec3 pc = vec3(0.30, 0.295, 0.28) * (0.78 + 0.35 * noise(g * 2.3 + 6.0));
      alb = mix(alb, pc, max(cw, st) * wear * 0.85);
      alb = mix(alb, vec3(0.32, 0.20, 0.05), yl * wear * 0.8);
      pud *= 1.0 - 0.25 * max(cw, st);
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
      alb = vec3(0.13, 0.125, 0.12) * (0.6 + 0.45 * noise(g * 3.0) + 0.25 * mix(0.5, grit, fade));
      vec2 cl = floor(g / vec2(1.4, 1.5));
      alb *= 0.85 + 0.3 * hash12(cl + 9.0);
      vec2 sl = abs(fract(g / vec2(1.4, 1.5)) - 0.5);
      alb *= 1.0 - 0.6 * smoothstep(0.488, 0.494, max(sl.x, sl.y));
    }
    if (n.y > 0.7) {
      vec2 sp = (vec2(grit, noise(g * 52.0 + 41.0)) - 0.5) * 0.15 + (vec2(grit2, noise(g * 118.0 + 23.0)) - 0.5) * 0.14;
      sp *= fade * (1.0 - 0.96 * pud);
      sp += (vec2(noise(g * 1.7), noise(g * 1.7 + 30.0)) - 0.5) * 0.012;
      if (t < 25.0) sp += ripples(g) * 0.05 * (0.25 + 0.75 * pud) * (1.0 - smoothstep(10.0, 25.0, t));
      n = normalize(vec3(sp.x, 1.0, sp.y));
    }
    alb *= mix(1.0, 0.45, pud);
    rg = mix(m < 0.5 ? 0.075 : 0.065, 0.007, pud);
    wet = mix(0.62, 1.0, pud);
    // contact shade beneath the cars and the walker
    vec2 a1 = max(abs(p.xz - vec2(1.95, 19.0)) - vec2(0.75, 2.05), 0.0);
    vec2 a2 = max(abs(p.xz - vec2(-2.0, 34.0)) - vec2(0.75, 2.05), 0.0);
    ao = smoothstep(-0.1, 0.7, min(length(a1), length(a2)));
    if (p.z > 13.0) ao *= mix(0.35, 1.0, smoothstep(0.7, 1.35, abs(ax - 5.12)));
    ao *= mix(0.45, 1.0, smoothstep(0.05, 0.55, length((p.xz - vec2(-2.5, 12.3)) * vec2(0.8, 1.3))));
    ao = max(ao, 0.08);
  } else if (m < 2.5) {
    float zl = (p.z + s * 4.0 + 6.0) / LOT;
    float id = floor(zl), f = fract(zl) * LOT;
    float h1 = hash12(vec2(id + 3.0, s * 7.0 + 20.0));
    float h5 = hash12(vec2(id + 91.0, s * 2.0 + 33.0));
    float h6 = hash12(vec2(id + 97.0, s * 2.0 + 53.0));
    alb = mix(vec3(0.17, 0.115, 0.088), vec3(0.22, 0.205, 0.185), step(0.45, h5)) * (0.65 + 0.6 * h6);
    alb *= 0.65 + 0.6 * fbm(vec2(p.z * 0.9, p.y * 0.35), 4);
    // water running down and soot under the ledges
    float fy0 = mod(p.y - 4.2, 3.4);
    float run = noise(vec2(p.z * 7.0, p.y * 0.25)) * noise(vec2(p.z * 2.1 + 9.0, p.y * 0.15));
    alb *= 1.0 - 0.75 * smoothstep(0.18, 0.55, run);
    alb *= mix(0.60, 1.0, smoothstep(0.0, 0.9, 3.4 - fy0));
    if (h5 < 0.45 && t < 60.0) {
      vec2 bk = vec2(p.z / 0.24, p.y / 0.08);
      bk.x += 0.5 * mod(floor(bk.y), 2.0);
      vec2 fb = abs(fract(bk) - 0.5);
      float bf = 1.0 - smoothstep(15.0, 45.0, t);
      alb *= mix(1.0, 0.65, max(step(0.45, fb.x), step(0.40, fb.y)) * bf);
      alb *= mix(1.0, 0.70 + 0.6 * hash12(floor(bk)), bf);
    }
    wet = 0.12;
    if (abs(n.x) > 0.7) {
      float dx = max(abs(rd.x), 0.03);
      if (p.y < 3.05) {
        vec3 sc = shopColor(id, s);
        float pw = 1.9 + 0.8 * h6;
        float fx = abs(fract(f / pw) - 0.5) * pw;
        bool frame = fx > pw * 0.5 - 0.04 || p.y < 0.55 || p.y > 2.95 || f < 0.45 || f > LOT - 0.45 || abs(p.y - 2.45) < 0.03;
        if (!frame) {
          alb = vec3(0.01);
          if (sc.r + sc.b > 0.3) {
            em = shopInside(p, rd, f, id, s, sc, t);
            // mist and drips on the glass
            float mist = 0.10 + 0.25 * smoothstep(1.4, 0.5, p.y) * noise(vec2(p.z * 3.0, p.y * 2.0));
            em = mix(em, sc * 0.30, mist);
          } else {
            alb = vec3(0.15, 0.15, 0.155) * (0.5 + 0.5 * smoothstep(0.1, 0.5, abs(fract(p.y * 9.0) - 0.5)));
            alb *= 0.6 + 0.7 * fbm(vec2(p.z * 1.5, p.y * 0.8), 3);
          }
          wet = 1.0; rg = 0.004;
        } else { alb = mix(alb, vec3(0.05), 0.7); }
      } else if (p.y < 3.95 && f > 1.0 && f < LOT - 1.0) {
        // fascia sign with a readable name
        vec3 sc = shopColor(id + 40.0, s) + 0.05;
        alb = mix(vec3(0.05), vec3(0.06, 0.035, 0.03), step(0.5, h6)) * (0.7 + 0.5 * noise(vec2(p.z, p.y * 3.0)));
        float len;
        uint wb = wordBits(hash12(vec2(id + 7.0, s * 8.0 + 11.0)), len);
        float u = (s > 0.0 ? LOT - f : f) - 2.4 - 4.5 * h1;
        float cap = 0.46, pit = 0.42;
        float il = floor(u / pit);
        if (il >= 0.0 && il < len) {
          vec2 lp = vec2((u - il * pit) / cap - 0.17, (p.y - 3.27) / cap);
          float ld = letterD(lp, letterOf(wb, il));
          float aa = 0.015 + 0.0006 * t;
          em = sc * (1.7 * (1.0 - smoothstep(0.065 - aa, 0.065 + aa, ld)) + 0.10 * exp(-max(ld, 0.0) * 7.0));
        }
        alb *= 1.0 - 0.6 * step(3.89, p.y);
      } else if (p.y > 4.4) {
        float cw = 1.9 + 1.1 * h6;
        float fl = floor((p.y - 4.2) / 3.4), wy = fy0;
        float cx = f / cw, ci = floor(cx), wx = (fract(cx) - 0.5) * cw;
        float hw = cw * (0.27 + 0.13 * h5);
        float hy = 0.85 + 0.25 * h1;
        vec2 w = vec2(wx, wy - 1.85);
        if (abs(w.x) < hw && abs(w.y) < hy) {
          vec2 w2 = w + rd.zy * (0.13 / dx);
          if (abs(w2.x) < hw && abs(w2.y) < hy) {
            float r1 = hash12(vec2(ci + id * 17.0, fl + s * 31.0 + 50.0));
            float r2 = hash12(vec2(ci + id * 29.0, fl + s * 11.0 + 90.0));
            float fr = min(min(hw - abs(w2.x), hy - abs(w2.y)), min(abs(w2.x), abs(w2.y - 0.1)));
            alb = vec3(0.012);
            wet = 1.0; rg = 0.006;
            if (fr < 0.032) { alb = vec3(0.12); wet = 0.1; }
            else if (r1 < 0.30 + 0.2 * h5) {
              vec3 tint = mix(vec3(1.0, 0.62, 0.30), vec3(0.90, 0.92, 0.88), step(0.6, r2));
              float blind = step(hy * (0.2 + 1.1 * r2) - 0.3, w2.y);
              float curt = 0.7 + 0.3 * sin(w2.x * 28.0 + r1 * 40.0);
              float g = 0.45 + 0.55 * smoothstep(-hy, hy, w2.y);
              g *= 0.55 + 0.6 * noise(vec2(w2.x * 2.5 + r1 * 90.0, w2.y * 2.0));
              g *= mix(0.35, 1.0, smoothstep(0.55, 0.75, abs(w2.x) / max(hw, 0.1) + 0.6 * r1));
              em = tint * g * mix(1.0, 0.55 * curt, blind) * (0.12 + 0.75 * r2 * r2);
            }
          } else alb *= 0.6;
        } else if (abs(w.x) < hw + 0.13 && w.y > -hy - 0.14 && w.y < hy + 0.24) {
          // stone lintel, jambs and sill
          alb = vec3(0.21, 0.195, 0.175) * (0.55 + 0.6 * noise(vec2(p.z * 5.0, p.y * 3.0)));
          if (w.y < -hy - 0.10) alb *= 0.4;
        }
      }
    }
  } else if (m < 3.5) {
    float r = fract(gi * 7.31);
    float kd = carKind(gi), up = 0.17 * kd;
    vec3 paint = vec3(0.012, 0.012, 0.014);
    if (r > 0.35) paint = vec3(0.16, 0.165, 0.17);
    if (r > 0.60) paint = vec3(0.015, 0.03, 0.065);
    if (r > 0.80) paint = vec3(0.27, 0.27, 0.265);
    if (gi > 1.5) paint = gi < 2.5 ? vec3(0.045, 0.048, 0.056) : vec3(0.03);
    // road film thrown up the lower panels
    paint = mix(vec3(0.045, 0.040, 0.034), paint, smoothstep(0.25, 0.75, q.y + 0.25 * noise(q * 6.0)));
    alb = paint; wet = 1.0; rg = 0.012; f0 = 0.05;
    vec3 rl = rd;
    if (gi < 1.5) { rl.x *= s; rl.z *= s; }
    else if (gi > 2.5) rl.z = -rl.z;
    vec3 ln = n;
    if (gi < 1.5) { ln.x *= s; ln.z *= s; }
    else if (gi > 2.5) ln.z = -ln.z;
    float qx = abs(q.x);
    float tx = gi < 1.5 ? q.x * s : q.x;
    float wr = length(vec2(abs(q.z) - 1.35, q.y - 0.33));
    vec2 rn = kd > 0.5 ? vec2(-0.880, 0.475) : vec2(-0.570, 0.821);
    float dw = dot(q.zy - vec2(1.08, 0.92), vec2(0.560, 0.828));
    float dr = dot(q.zy - vec2(-1.82 - 0.20 * kd, 0.94), rn);
    bool endGlass = abs(ln.z) > 0.33 && ln.y < 0.94 && qx < 0.71 - (q.y - 0.92) * 0.33 && q.y > 1.03 && q.y < 1.375 + up && abs(q.z) < 1.95;
    bool sideGlass = abs(ln.x) > 0.6 && q.y > 1.025 && q.y < 1.345 + up && dw < -0.10 && dr < -0.13 && abs(q.z + 0.38) > 0.045 && qx < 0.86;
    if (wr < 0.345 && qx > 0.55) {
      float a = atan(q.y - 0.33, abs(q.z) - 1.35);
      float sp = smoothstep(-0.2, 0.3, cos(a * 5.0));
      alb = wr < 0.225 ? vec3(0.20) * (0.12 + 0.88 * max(sp, step(0.200, wr))) : vec3(0.012);
      if (wr < 0.05) alb = vec3(0.12);
      wet = wr < 0.225 ? 0.6 : 0.25; rg = 0.06;
    } else if (endGlass || sideGlass) {
      alb = vec3(0.005); rg = 0.006;
      // look through the cabin to the glass on the other side
      float through = 0.0;
      if (abs(rl.z) > 0.15) {
        float tt = ((rl.z > 0.0 ? 0.70 : -1.45) - q.z) / rl.z;
        vec3 ex = q + rl * max(tt, 0.0);
        through = 1.0 - smoothstep(-0.02, 0.02, rbox2(ex.xy - vec2(0.0, 1.19 + 0.5 * up), vec2(0.60, 0.17 + 0.5 * up), 0.07));
        for (int k = 0; k < 2; k++) {
          float ts = ((k == 0 ? -0.15 : -1.0) - q.z) / rl.z;
          if (ts > 0.0) {
            vec3 hp = q + rl * ts;
            float hr = rbox2(vec2(abs(hp.x) - 0.36, hp.y - (k == 0 ? 1.12 : 1.05)), vec2(0.13, 0.09), 0.05);
            hr = min(hr, rbox2(vec2(abs(hp.x) - 0.36, hp.y - 0.80), vec2(0.25, 0.20), 0.08));
            if (gi > 1.5 && k == 0) hr = min(hr, length(vec2(hp.x + 0.36, (hp.y - 1.20) * 0.85)) - 0.105);
            through *= smoothstep(-0.01, 0.02, hr);
          }
        }
      }
      em = vec3(0.060, 0.050, 0.042) * through + vec3(0.004);
      if (gi > 1.5 && gi < 2.5 && q.z < 0.0 && q.y > 1.335 && qx < 0.17) em = vec3(1.7, 0.05, 0.025);
    } else {
      if (q.y < 0.30) { alb = vec3(0.012); wet = 0.3; }
      if (q.y > 1.0 && abs(ln.x) > 0.6 && qx < 0.86) { alb = vec3(0.010); }
      if (abs(ln.x) > 0.6 && q.y < 1.02 && q.y > 0.32) {
        if (abs(q.z - 0.74) < 0.007 || abs(q.z + 0.38) < 0.007 || abs(q.z + 1.22) < 0.007) { alb *= 0.12; wet = 0.2; }
        float hn = rbox2(vec2(min(abs(q.z + 0.22), abs(q.z + 1.06)), q.y - 0.86), vec2(0.09, 0.014), 0.012);
        if (hn < 0.0) alb = vec3(0.16);
        else if (hn < 0.012) alb *= 0.3;
      }
      if (q.z < -1.80) {
        // tail lamps: slanted clusters wrapping the corner
        float tl = rbox2(vec2(qx - 0.70, q.y - 0.785 - (qx - 0.70) * 0.12), vec2(0.20, 0.080 + 0.02 * (qx - 0.7)), 0.035);
        if (tl < 0.0) {
          alb = vec3(0.10, 0.008, 0.006); rg = 0.02;
          float inner = 1.0 - smoothstep(0.555, 0.565, qx);
          alb = mix(alb, vec3(0.20, 0.18, 0.17), inner);
          if (gi > 1.5) {
            float core = exp(-pow(length(vec2(qx - 0.71, (q.y - 0.785) * 1.8)) * 7.0, 2.0));
            float rib = 0.75 + 0.25 * smoothstep(0.1, 0.4, abs(fract(qx * 30.0) - 0.5));
            em = vec3(1.5, 0.045, 0.02) * rib * (0.35 + 0.65 * smoothstep(0.0, 0.03, -tl)) + vec3(2.6, 0.35, 0.16) * core;
            em *= mix(1.0, 0.12, inner);
          }
        } else if (tl < 0.012) alb *= 0.2;
        float pr = rbox2(vec2(q.x, q.y - 0.655), vec2(0.33, 0.085), 0.03);
        if (pr < 0.0 && qx < 0.34) alb *= 0.35;
        if (abs(q.y - 0.535) < 0.007) { alb *= 0.12; wet = 0.2; }
        if (abs(qx - 0.52) < 0.006 && q.y > 0.54 && q.y < 0.98) alb *= 0.15;
        if (q.y < 0.36) alb = vec3(0.014);
        if (abs(q.y - 0.44) < 0.018 && abs(qx - 0.68) < 0.09) alb = vec3(0.14, 0.012, 0.01);
      }
      if (q.z > 1.75) {
        float hl = rbox2(vec2(qx - 0.66, q.y - 0.665 - (qx - 0.66) * 0.16), vec2(0.18, 0.068), 0.045);
        if (hl < 0.0) {
          // chrome bowls behind clear plastic
          float bw = min(length(vec2(qx - 0.72, q.y - 0.672)), length(vec2(qx - 0.58, q.y - 0.652)));
          alb = mix(vec3(0.34, 0.34, 0.33), vec3(0.035), smoothstep(0.045, 0.060, bw));
          alb *= 0.5 + 0.7 * smoothstep(0.0, 0.03, bw);
          f0 = 0.12; rg = 0.02;
          if (gi > 1.5) em = vec3(5.0, 4.6, 3.9) * (0.25 + 0.75 * exp(-bw * bw * 500.0));
        } else if (hl < 0.010) alb *= 0.2;
        float gr = rbox2(vec2(q.x, q.y - 0.655), vec2(0.40, 0.055), 0.03);
        if (gr < 0.0) {
          alb = vec3(0.008) + 0.05 * step(0.32, abs(fract(q.y * 34.0) - 0.5));
          if (gr > -0.010) { alb = vec3(0.24); f0 = 0.3; }
          if (length(vec2(q.x, q.y - 0.655)) < 0.042) { alb = vec3(0.30); f0 = 0.3; }
        }
        if (rbox2(vec2(q.x, q.y - 0.345), vec2(0.56, 0.055), 0.03) < 0.0) { alb = vec3(0.008); wet = 0.2; }
        if (length(vec2(qx - 0.70, q.y - 0.37)) < 0.045) alb = vec3(0.16);
        if (abs(q.y - 0.565) < 0.005) alb *= 0.2;
      }
      // number plates
      float py = q.z < 0.0 ? 0.655 : 0.475;
      if (abs(ln.z) > 0.5 && abs(q.z) > 1.9 && qx < 0.25 && abs(q.y - py) < 0.055) {
        float pu = (tx + 0.21) / 0.06, ip = floor(pu);
        alb = vec3(0.42, 0.42, 0.40);
        if (ip >= 0.0 && ip < 7.0 && ip != 3.0) {
          int lc = int(hash12(vec2(ip + 2.0, gi * 91.0)) * 13.9);
          float ld = letterD(vec2(fract(pu) * 0.06 / 0.066 - 0.17, (q.y - py + 0.033) / 0.066), lc);
          alb = mix(vec3(0.05, 0.055, 0.07), alb, smoothstep(0.05, 0.12, ld));
        }
        wet = 0.3;
        if (gi > 1.5) em = alb * 0.22;
      }
    }
    // small water beads, only where they could be resolved
    if (t < 14.0) {
      vec3 b = vec3(noise(q * 85.0), noise(q * 85.0 + 20.0), noise(q * 85.0 + 40.0)) - 0.5;
      n = normalize(n + b * 0.07 * (1.0 - smoothstep(6.0, 14.0, t)));
    }
    ao = 0.30 + 0.70 * smoothstep(0.1, 0.7, q.y);
  } else if (m < 4.5) {
    alb = vec3(0.050, 0.052, 0.050) * (0.7 + 0.6 * noise(p * 5.0)); wet = 0.5; rg = 0.06;
  } else if (m < 5.5) {
    alb = gi > 5.0 ? (gi > 15.0 ? vec3(0.12, 0.028, 0.028) : vec3(0.08, 0.088, 0.095)) : vec3(0.022, 0.025, 0.034);
    float an = atan(q.z + 0.04, q.x - 0.12);
    alb *= 0.55 + 0.45 * smoothstep(0.0, 0.10, abs(cos(an * 4.0)));
    alb *= 0.8 + 0.4 * noise(q * 6.0);
    vec3 wr = vec3(noise(q * 11.0), noise(q * 11.0 + 9.0), noise(q * 11.0 + 21.0)) - 0.5;
    n = normalize(n + wr * 0.22);
    trans = 0.6; wet = 0.55; rg = 0.05;
  } else if (m < 6.5) {
    float part = mod(gi, 10.0);
    vec3 fo = vec3(noise(q * vec3(13.0, 4.0, 13.0)), noise(q * vec3(9.0, 11.0, 9.0) + 7.0), noise(q * vec3(13.0, 4.0, 13.0) + 31.0)) - 0.5;
    alb = q.y > 0.64 ? vec3(0.060, 0.056, 0.050) : vec3(0.020, 0.023, 0.032);
    if (gi > 5.0) alb = vec3(0.04, 0.042, 0.05);
    wet = 0.15; rg = 0.12;
    if (q.y < 0.085) { alb = vec3(0.022, 0.018, 0.015); wet = 0.5; rg = 0.06; }
    if (part > 3.5) { alb = vec3(0.020, 0.024, 0.027); wet = 0.3; if (abs(q.y - 1.24) < 0.006) alb *= 0.3; }
    else if (part > 2.5) alb = vec3(0.22, 0.14, 0.10);
    else if (part > 1.5) {
      // hair covers the crown, back and side; only the face shows
      float hair = q.x - 0.085 - 0.10 * smoothstep(1.66, 1.72, q.y) + 0.03 * smoothstep(1.60, 1.54, q.y) + 0.02 * (noise(q * 40.0) - 0.5);
      alb = mix(vec3(0.016, 0.012, 0.010) * (0.6 + 0.9 * noise(q * vec3(70.0, 14.0, 70.0))), vec3(0.22, 0.14, 0.10), smoothstep(-0.006, 0.006, hair));
      fo *= 0.3;
    }
    alb *= 0.75 + 0.5 * noise(q * 14.0);
    n = normalize(n + fo * 0.55);
    // shade below the canopy and between the legs
    ao = mix(0.55, 1.0, smoothstep(0.0, 0.35, q.y)) * mix(1.0, 0.65, smoothstep(1.35, 1.7, q.y));
  } else if (m < 7.5) {
    float zl = (p.z + s * 4.0 + 6.0) / LOT;
    float hh = 0.9 + 0.9 * hash12(vec2(floor(zl) + 3.0, s * 7.0 + 20.0));
    float r = fract(gi * 13.7);
    vec3 c = vec3(1.0, 0.22, 0.14);
    if (r > 0.25) c = vec3(0.34, 0.68, 1.0);
    if (r > 0.45) c = vec3(1.0, 0.82, 0.58);
    if (r > 0.72) c = vec3(0.30, 0.85, 0.58);
    if (r > 0.86) c = vec3(1.0, 0.34, 0.50);
    alb = vec3(0.05);
    if (abs(n.z) > 0.6) {
      float len;
      uint wb = wordBits(fract(gi * 23.3), len);
      float use = hh * 0.90;
      float pit = 2.0 * use / len;
      float yy = use - q.y;
      float il = floor(yy / pit);
      float cap = min(pit * 0.76, 0.74);
      float ld = 1.0;
      if (il >= 0.0 && il < len)
        ld = letterD(vec2(q.x / cap + 0.28, 0.5 - (yy - (il + 0.5) * pit) / cap), letterOf(wb, il));
      float aa = 0.015 + 0.0006 * t;
      float edge = rbox2(q.xy, vec2(0.42, hh), 0.04);
      float inv = step(0.5, fract(gi * 37.0));
      if (inv > 0.5) {
        // back-lit acrylic: tubes make it brighter in the middle
        float k = 1.0 - smoothstep(0.075 - aa, 0.075 + aa, ld);
        float tube = 0.65 + 0.35 * cos(q.x * 6.0) + 0.10 * sin(q.y * 9.0);
        em = mix(mix(c, vec3(1.0), 0.35) * 0.95 * tube, c * 0.07, k);
        em *= 0.85 + 0.25 * noise(q.xy * vec2(9.0, 1.5));
      } else {
        float k = 1.0 - smoothstep(0.050 - aa, 0.050 + aa, ld);
        em = c * 2.3 * k + vec3(0.5) * k + c * 0.22 * exp(-ld * 8.0);
        em += c * 1.0 * (1.0 - smoothstep(0.008, 0.016, abs(edge + 0.055)));
      }
      if (edge > -0.030) { em *= 0.05; alb = vec3(0.07); }
    } else em = c * 0.02;
    wet = 0.3;
  } else {
    vec3 ca = mix(vec3(0.085, 0.026, 0.022), vec3(0.025, 0.045, 0.038), step(0.7, gi));
    float stripe = step(0.5, fract(p.z * 1.55)) * step(0.5, fract(gi * 17.0));
    alb = mix(ca, vec3(0.17, 0.16, 0.14), stripe);
    alb *= 0.55 + 0.7 * fbm(vec2(p.z * 2.0, ax * 3.0), 3);
    if (n.y < 0.0) em = alb * shopColor(floor((p.z + s * 4.0 + 6.0) / LOT), s) * 0.7;
    wet = 0.3; rg = 0.08;
  }

  float nv = clamp(dot(n, -rd), 0.03, 1.0);
  F = vec3((f0 + (1.0 - f0) * pow(1.0 - nv, 5.0)) * wet);
  if (m < 1.5) F *= mix(0.55, 1.0, ao);

  // light: city glow, shop spill, lamps and cars
  vec3 E = vec3(0.034, 0.031, 0.034) * (0.6 + 0.4 * n.y) * ao;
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
    if (k > 0.5 && k < 1.5) wide = pow(max(dirf, 0.0), 14.0);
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
    int maxS = k == 0 ? 180 : 75;
    for (int i = 0; i < 180; i++) {
      if (i >= maxS) break;
      float h = map(o + d * t);
      if (h < 0.001 + 0.0005 * t) { m = gM; gi = gI; q = gQ; break; }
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
    sc += lc * max(I, 0.0) * att * (kd < 0.5 ? 0.00092 : 0.0008);
    if (T0 > tc - 0.45) {
      float rr = max(lr, 0.0014 * tc);
      vec3 e = lc * (kd < 0.5 ? 0.28 : (kd < 1.5 ? 0.35 : (i == 10 || i == 11 ? 0.15 : 0.5)));
      col += e * exp(-h2 * h2 / (rr * rr * rr * rr)) * att * (lr * lr) / (rr * rr);
    }
  }
  // drifting sheets of rain make the haze uneven
  col += sc * (0.72 + 0.56 * fbm(uv * vec2(1.6, 0.9) + vec2(8.0 + uv.y * 0.3, 3.0), 3));

  // falling rain, seen mostly where it crosses light
  float rain = 0.0;
  for (int i = 0; i < 5; i++) {
    float fi = float(i);
    float dl = 2.2 * pow(1.65, fi);
    if (dl > T0) break;
    vec3 p = ro + rd * dl / max(rd.z, 0.1);
    float x = p.x + p.y * (0.07 + 0.022 * sin(fi * 2.4));
    float w = 0.055 + 0.012 * fi;
    float ix = floor(x / w);
    float hx = hash12(vec2(ix, fi * 13.0 + 2.0));
    float yy = p.y / 1.3 + hx * 17.0;
    float iy = floor(yy);
    vec2 r = hash22(vec2(ix + 0.5, iy + fi * 31.0));
    if (r.x > 0.55) continue;
    float cx = (fract(x / w) - 0.2 - 0.6 * r.y) * w;
    float wd = 0.0010 + 0.00033 * dl;
    float len = 0.07 + 0.13 * r.y;
    float fy = abs(fract(yy) - 0.5) / len;
    rain += exp(-cx * cx / (wd * wd)) * (1.0 - smoothstep(0.3, 1.0, fy)) * (0.25 + r.y) * 0.6;
  }
  col += rain * (vec3(0.009, 0.0088, 0.0086) + sc * 0.42);
  return max(col, vec3(0.0));
}
