// camera: {"softness": 0.18, "glow": 0.04, "fringe": 0.35, "vignette": 0.17, "saturation": 0.9, "grain": 2.2}
const float CAMH = 1.7;

float sat1(float x){ return clamp(x, 0.0, 1.0); }

float smax(float a, float b, float k){
  float h = max(k - abs(a - b), 0.0) / k;
  return max(a, b) + h * h * k * 0.25;
}

// ---------- light ----------
vec3 skyBase(vec3 d){
  float e = max(d.y, 0.0);
  float h = exp(-e * 4.2);
  vec3 c = mix(vec3(0.050, 0.112, 0.285), vec3(0.33, 0.44, 0.65), h);
  vec2 az = d.xz / max(length(d.xz), 1e-4);
  float g = max(dot(az, vec2(0.70, 0.714)), 0.0);
  c += vec3(0.40, 0.19, 0.075) * g * g * g * g * exp(-e * 8.0);
  return c;
}

vec3 skyFull(vec3 d){
  vec3 c = skyBase(d);
  float e = max(d.y, 0.0);
  vec2 p = d.xz / (e + 0.14);
  p = rot(0.25) * p;
  p += 0.7 * vec2(noise(p * 0.8 + 3.0), noise(p * 0.8 + 19.0));
  float f = fbm(p * vec2(0.55, 1.7) + 7.3, 6);
  float m = smoothstep(0.46, 0.85, f) * smoothstep(0.03, 0.2, e);
  vec3 cc = c * 0.8 + vec3(0.095, 0.078, 0.095);
  return mix(c, cc, m * 0.75);
}

vec3 irr(vec3 n){
  float up = 0.5 + 0.5 * n.y;
  vec3 c = mix(vec3(0.060, 0.095, 0.17), vec3(0.17, 0.275, 0.51), up);
  float w = sat1(dot(n, normalize(vec3(0.78, 0.42, 0.10))) * 0.72 + 0.30);
  return c + vec3(0.37, 0.28, 0.28) * w * w;
}

// ---------- far terrain ----------
float shoreR(float a){
  float r = 1380.0;
  r -= 560.0 * smoothstep(0.22, 0.62, a);
  r -= 330.0 * smoothstep(0.25, 0.75, -a);
  r += 260.0 * (noise(vec2(a * 4.0 + 5.0, 2.5)) - 0.5);
  r += 60.0 * (noise(vec2(a * 23.0 + 11.0, 7.5)) - 0.5);
  return r;
}

vec3 nd(vec2 p){
  vec2 i = floor(p), f = p - i;
  vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
  vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
  float a = hash12(i);
  float b = hash12(i + vec2(1.0, 0.0));
  float c = hash12(i + vec2(0.0, 1.0));
  float d = hash12(i + vec2(1.0, 1.0));
  float k = a - b - c + d;
  return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
              du * vec2(b - a + k * u.y, c - a + k * u.x));
}

float terr(vec2 p, int oct){
  float s = length(p) - shoreR(atan(p.x, max(p.y, 1.0)));
  if (s < 0.0) return s * 0.05;
  vec2 q = p / 1450.0 + vec2(13.7, 41.3);
  q += 0.16 * vec2(sin(q.y * 2.3 + 1.0), sin(q.x * 2.9));
  float m = 0.0, b = 0.5;
  vec2 dd = vec2(0.0);
  for (int i = 0; i < 10; i++){
    if (i >= oct) break;
    vec3 n = nd(q);
    float v = 2.0 * n.x - 1.0;
    // slope passes smoothly through zero at each crest, so height stays continuous
    float sg = -v / sqrt(v * v + 0.06);
    dd += sg * n.yz * 0.8;
    float ridge = 1.04 - sqrt(v * v + 0.004);
    m += b * ridge / (1.0 + 0.55 * dot(dd, dd));
    b *= 0.47;
    q = mat2(1.64, 1.25, -1.25, 1.64) * q + 3.17;
  }
  float e = smoothstep(120.0, 3100.0, s);
  float l1 = length((p - vec2(-950.0, 4700.0)) * vec2(1.0, 0.8)) / 1150.0;
  float l2 = length((p - vec2(2450.0, 5500.0)) * vec2(0.85, 0.8)) / 1250.0;
  float l3 = length(p - vec2(-3300.0, 4300.0)) / 1000.0;
  float pk = 1040.0 * exp(-sqrt(l1 * l1 + 0.02));
  pk += 760.0 * exp(-sqrt(l2 * l2 + 0.03));
  pk += 400.0 * exp(-sqrt(l3 * l3 + 0.03));
  float h = 3.0 * (1.0 - exp(-s / 10.0)) + 0.07 * min(s, 1500.0);
  h += e * (850.0 * (0.12 + 1.35 * m) + pk * (0.62 + 0.75 * m));
  return h;
}

// shared by the trees and the ground beneath them
float forestD(vec2 p, float y){
  float n = noise(p * 0.0035 + 4.0) * 0.6 + noise(p * 0.013 + 9.0) * 0.4;
  float line = 215.0 + 330.0 * (n - 0.5);
  return smoothstep(0.27, 0.47, n) * (1.0 - smoothstep(line - 100.0, line + 70.0, y));
}

vec3 farScene(vec3 ro, vec3 d){
  float hl = max(length(d.xz), 1e-3);
  float a = atan(d.x, max(d.z, 1e-3));
  float R = shoreR(a);
  float te = d.y / hl;
  vec3 hazeC = skyBase(normalize(vec3(d.x, 0.045 * hl, d.z))) * vec3(0.80, 0.84, 0.90);

  float t = R * 0.985 / hl, tp = t;
  bool hit = false;
  for (int i = 0; i < 190; i++){
    vec3 p = ro + d * t;
    if (p.y > 2700.0 || t > 13000.0) break;
    float dh = p.y - terr(p.xz, 7);
    if (dh < 0.0){ hit = true; break; }
    tp = t;
    t += max(dh * 0.42, 0.0011 * t);
  }
  vec3 col;
  float tHor = 1e9;
  if (hit){
    float lo = tp, hi = t;
    for (int i = 0; i < 7; i++){
      float mi = 0.5 * (lo + hi);
      vec3 p = ro + d * mi;
      if (p.y < terr(p.xz, 7)) hi = mi; else lo = mi;
    }
    t = hi;
    tHor = t * hl;
    vec3 p = ro + d * t;
    float ep = max(2.5, t * 0.0011);
    vec3 hs = vec3(0.0);
    for (int i = 0; i < 3; i++){
      vec2 o = i == 1 ? vec2(ep, 0.0) : (i == 2 ? vec2(0.0, ep) : vec2(0.0));
      hs[i] = terr(p.xz + o, 9);
    }
    vec3 n = normalize(vec3(hs.x - hs.y, ep, hs.x - hs.z));
    float smoothH = terr(p.xz, 3);
    float ao = clamp(0.64 + (hs.x - smoothH) / 170.0, 0.5, 1.1);

    float n1 = noise(p.xz * 0.017);
    float n2 = noise(p * vec3(0.07, 0.11, 0.07));
    float n3 = noise(p.xz * 0.0031 + 31.0);
    float sn = smoothstep(0.53, 0.69, n.y + (n1 - 0.5) * 0.10 + (n2 - 0.5) * 0.16 + (n3 - 0.5) * 0.14);
    float strata = noise(vec2(p.y * 0.055 + n1 * 3.0, n1 * 4.0));
    vec3 rock = mix(vec3(0.060, 0.062, 0.070), vec3(0.175, 0.165, 0.165), 0.55 * strata + 0.45 * n2);
    // thin snow caught on ledges
    rock = mix(rock, vec3(0.62, 0.65, 0.70), 0.35 * smoothstep(0.55, 0.85, n2 * 0.6 + strata * 0.4));
    vec3 alb = mix(rock, vec3(0.80, 0.83, 0.87) * (0.92 + 0.12 * n1), sn * 0.96);

    // forest floor and distant canopy; texture lives in view angle so it never shears
    float s = tHor - R;
    float fo = forestD(p.xz, p.y) * smoothstep(8.0, 45.0, s);
    float spk = 0.65 * noise(vec2(a * 430.0, te * 170.0)) + 0.35 * noise(vec2(a * 190.0 + 7.0, te * 95.0));
    vec3 canopy = vec3(0.022, 0.031, 0.034) + vec3(0.30, 0.32, 0.35) * smoothstep(0.52, 0.9, spk);
    alb = mix(alb, canopy, fo * 0.90);

    // stones and shadow along the far waterline
    float edge = smoothstep(2.0, 26.0, s + 22.0 * (noise(vec2(a * 140.0, 3.0)) - 0.35));
    alb *= mix(0.22, 1.0, edge);

    col = alb * irr(n) * ao;
    float hz = 1.0 - exp(-t / 14000.0 * (0.55 + 0.80 * exp(-p.y / 500.0)));
    col = mix(col, hazeC, hz);
  } else {
    col = skyFull(d);
  }

  // conifers, layered front to back from the shoreline
  float trans = 1.0;
  vec3 acc = vec3(0.0);
  vec2 dir = d.xz / hl;
  if (te < 0.24){
    for (int i = 0; i < 22; i++){
      float fi = float(i);
      float D = R + 6.0 + 8.0 * fi + 2.0 * fi * fi;
      if (D > tHor + 6.0 || trans < 0.02) break;
      float y = ro.y + te * D;
      float g = terr(dir * D, 7) - 0.6;
      if (y < g || y > g + 30.0) continue;
      float W = 5.0;
      float Dr = 1180.0 + fi * 37.0;      // constant per layer: trees cannot stretch
      float off = fi * 17.37;
      float u = a * Dr / W + off;
      float ms = W * D / Dr;
      float px = 0.0011 * D;
      float id0 = floor(u);
      for (int k = -1; k <= 1; k++){
        float id = id0 + float(k);
        vec2 r = hash22(vec2(id, fi * 7.0 + 3.0));
        float r3 = hash12(vec2(id * 1.7 + 0.5, fi + 51.0));
        float cx = id + 0.5 + (r.y - 0.5) * 0.9;
        float at = (cx - off) * W / Dr;
        float dens = forestD(vec2(sin(at), cos(at)) * D, g);
        if (r3 > dens * 0.88 + 0.03) continue;
        float h = mix(6.0, 27.0, pow(r.x, 1.4) * (0.55 + 0.45 * dens));
        float v = (y - g) / h;
        if (v > 1.0) continue;
        float dx = (u - cx) * ms;
        float saw = fract(v * (6.0 + 5.0 * r3) + r.y * 5.0 + 0.13 * abs(dx));
        float jag = noise(vec2(dx * 1.1 + id * 9.0, y * 1.2));
        float hw = (0.105 + 0.06 * fract(r3 * 13.0)) * h * pow(max(1.0 - v, 0.0), 0.9);
        hw *= 0.50 + 0.28 * (1.0 - saw) + 0.62 * jag;
        hw = max(hw, 0.16) * smoothstep(0.0, 0.07, v + 0.02);
        float al = 1.0 - smoothstep(-0.55 * px, 0.55 * px, abs(dx) - hw);
        if (al <= 0.0) continue;
        float sc = smoothstep(0.45, 0.85, 0.55 * jag + 0.40 * (1.0 - saw) + 0.22 * (r3 - 0.4));
        vec3 tc = mix(vec3(0.0070, 0.0115, 0.0150), vec3(0.095, 0.130, 0.200), sc * 0.55);
        tc *= 0.55 + 0.6 * v + 0.12 * dx / max(hw, 0.5);
        float mist = 0.22 * exp(-max(y, 0.0) / 9.0) * noise(vec2(a * 6.0, fi * 0.1 + 1.0));
        tc = mix(tc, hazeC, sat1(1.0 - exp(-D / 14000.0) + mist));
        acc += trans * al * tc;
        trans *= 1.0 - al;
      }
    }
  }
  return acc + trans * col;
}

// ---------- foreground: snowbank and boulders, in metres ----------
vec2 nearMap(vec3 p){
  float n1 = noise(p * 2.3 + 5.0) - 0.5;
  float n2 = noise(p * 6.5) - 0.5;
  float w = noise(p.xz * 0.9 + 2.0) - 0.5;
  float w2 = noise(p.xz * 2.7 + 8.0) - 0.5;
  float q = -(p.x + 1.5 + 1.1 * (p.z - 4.0)) + w * 1.3 + w2 * 0.45;
  float snow, rock = 1e3;
  if (q > -1.5){
    float c = noise(p.xz * 4.3 + 3.0) - 0.5;
    // stony waterline, with the snow starting a little further inland
    float hr = min(q * 0.5, 0.06) + 0.24 * c + 0.13 * n2;
    rock = (p.y - hr) * 0.5;
    float qs = q - 0.17 - 0.45 * c;
    float hb = qs * 1.4;
    if (qs > 0.0){
      float in1 = sat1(qs * 1.3);
      hb = 0.38 * (1.0 - exp(-qs * 1.9)) + 0.06 * smoothstep(0.0, 0.10, qs)
         + in1 * (0.20 * w2 + 0.085 * c + 0.03 * n2);
    }
    snow = (p.y - hb) * 0.5;
  } else {
    snow = (p.y - q * 0.8) * 0.5;
  }

  vec4 B[8] = vec4[8](
    vec4(2.25, 6.3, 0.58, 0.3), vec4(3.75, 7.7, 0.98, 1.2),
    vec4(1.30, 8.5, 0.36, 2.1), vec4(5.9, 10.6, 0.85, 0.7),
    vec4(0.72, 9.1, 0.21, 2.8), vec4(-3.75, 14.9, 0.27, 1.7),
    vec4(3.05, 5.2, 0.23, 0.9), vec4(-4.5, 14.2, 0.52, 2.4));
  for (int i = 0; i < 8; i++){
    vec4 b = B[i];
    float fi = float(i);
    float r = b.z;
    vec2 hh = hash22(vec2(fi * 3.1 + 1.0, 4.7));
    vec3 c = p - vec3(b.x, (0.02 + 0.18 * hh.x) * r, b.y);
    float bd = length(c) - 1.7 * r;
    if (bd > 0.5){ rock = min(rock, bd); continue; }
    c.xz = rot(b.w) * c.xz;
    vec3 s = vec3(1.12 + 0.25 * hh.y, 0.62 + 0.20 * hh.x, 0.86 + 0.12 * hh.x) * r;
    vec3 cs = c / s;
    float len = max(length(cs), 1e-3);
    float dr = (len - 1.0) * s.y;
    // cleaved faces, different on every boulder
    for (int k = 0; k < 5; k++){
      vec2 h = hash22(vec2(fi * 5.3 + 2.0, float(k) * 2.9 + 1.0));
      float an = (float(k) + 0.8 * h.x) * 1.2566;
      vec3 fn = normalize(vec3(cos(an), 0.10 + 0.75 * h.y, sin(an)));
      dr = smax(dr, dot(c, fn) - r * (0.56 + 0.20 * h.x), 0.09 * r);
    }
    float ledge = abs(fract((c.y + 0.25 * c.x) / r * 2.6 + n1 * 1.2) - 0.5);
    float drk = dr + r * (0.26 * n1 + 0.17 * n2 + 0.07 * (ledge - 0.25));
    rock = min(rock, drk * 0.8);
    // snow drapes over the stone itself: thick on top, gone on the sides
    float ny = cs.y / len;
    float th = 0.045 + 0.14 * r;
    float cov = smoothstep(0.36, 0.72, ny + 0.75 * n1 + 0.45 * n2);
    float ds = dr + r * (0.23 * n1 + 0.05 * n2) + 0.05 * r - (th + 0.05 * r) * cov;
    snow = min(snow, ds * 0.65);
  }
  return snow < rock ? vec2(snow, 1.0) : vec2(rock, 0.0);
}

vec3 nearShade(vec3 p, float mat, float t){
  vec3 n = vec3(0.0);
  float ep = 0.004 + 0.0008 * t;
  for (int i = 0; i < 4; i++){
    vec3 e = i == 0 ? vec3(1.0, -1.0, -1.0) : (i == 1 ? vec3(-1.0, -1.0, 1.0) :
             (i == 2 ? vec3(-1.0, 1.0, -1.0) : vec3(1.0)));
    n += e * nearMap(p + e * ep).x;
  }
  n = normalize(n + 1e-6);
  float ao = 0.0, wt = 0.5;
  for (int i = 1; i <= 4; i++){
    float h = 0.09 * float(i);
    ao += wt * max(h * 0.55 - nearMap(p + n * h).x, 0.0) / h;
    wt *= 0.65;
  }
  ao = clamp(1.0 - 1.15 * ao, 0.2, 1.0);
  float f1 = noise(p * 28.0), f2 = noise(p * 85.0);
  vec3 b = vec3(f1, noise(p * 28.0 + 31.0), noise(p * 28.0 + 67.0)) - 0.5;
  vec3 b2 = vec3(f2, noise(p * 85.0 + 31.0), noise(p * 85.0 + 67.0)) - 0.5;
  if (mat > 0.5){
    vec3 b0 = vec3(noise(p * 9.0 + 3.0), 0.5, noise(p * 9.0 + 47.0)) - 0.5;
    float fade = 1.0 / (1.0 + 0.10 * t);
    n = normalize(n + 0.22 * b0 + (0.24 * b + 0.30 * b2) * fade);
    vec3 alb = vec3(0.82, 0.85, 0.89) * (0.90 + 0.09 * f2 + 0.07 * f1);
    alb *= mix(0.55, 1.0, smoothstep(0.0, 0.07, p.y + 0.03 * (f1 - 0.5)));
    // light scattered inside the snow lifts its shaded edges toward blue
    return alb * (irr(n) * ao + vec3(0.008, 0.018, 0.038) * (1.0 - ao));
  }
  float g = fbm(p * 9.0, 5);
  float g2 = fbm(p * 3.1 + 17.0, 4);
  n = normalize(n + 0.55 * b + 0.35 * b2);
  vec3 alb = mix(vec3(0.040, 0.041, 0.046), vec3(0.20, 0.187, 0.172), smoothstep(0.28, 0.75, 0.6 * g + 0.4 * g2));
  alb *= 0.65 + 0.7 * f2;
  alb *= mix(0.45, 1.0, smoothstep(0.02, 0.10, abs(g2 - 0.5)));   // dark cracks
  float wet = 1.0 - smoothstep(0.03, 0.10, p.y + 0.05 * (g - 0.5));
  alb *= mix(1.0, 0.36, wet);
  float frost = smoothstep(0.62, 0.86, n.y + 0.5 * (f1 - 0.5)) * smoothstep(0.45, 0.62, f2 * 0.5 + g * 0.5) * (1.0 - wet);
  alb = mix(alb, vec3(0.66, 0.69, 0.74), frost * 0.6);
  return alb * irr(n) * ao + wet * 0.014 * vec3(0.6, 0.8, 1.2) * ao;
}

// silt with loose stones of three sizes, sinking into dark water
vec3 lakeBed(vec3 p, vec3 rd){
  vec3 rf = refract(rd, vec3(0.0, 1.0, 0.0), 0.75);
  float depth = 0.34 + 0.23 * max(p.z - 3.0, 0.0) + 0.22 * noise(p.xz * 0.7);
  float path = depth / max(-rf.y, 0.2);
  vec3 body = vec3(0.006, 0.016, 0.028);
  if (path > 5.0) return body;
  vec2 q0 = p.xz + rf.xz * path;
  float silt = fbm(q0 * 2.5, 5);
  vec3 alb = mix(vec3(0.055, 0.056, 0.050), vec3(0.135, 0.128, 0.110), silt);
  alb *= 0.8 + 0.4 * noise(q0 * 31.0);
  for (int k = 0; k < 3; k++){
    float fk = float(k);
    float sc = k == 0 ? 8.5 : (k == 1 ? 3.7 : 1.45);
    vec2 q = rot(0.6 * fk + 0.3) * q0 * sc + 17.0 * fk;
    q += 0.34 * (vec2(noise(q * 1.9), noise(q * 1.9 + 9.0)) - 0.5);
    vec2 c = floor(q);
    float keep = (k == 2 ? 0.30 : 0.62) * smoothstep(0.2, 0.6, noise(q0 * 1.1 + 5.0 * fk) + 0.1);
    for (int j = -1; j <= 1; j++)
    for (int i = -1; i <= 1; i++){
      vec2 o = c + vec2(float(i), float(j));
      float e = hash12(o + 7.7 + fk * 13.0);
      if (e > keep) continue;
      vec2 h = hash22(o + fk * 31.0);
      float rad = 0.20 + 0.32 * fract(e * 37.0);
      vec2 dv = rot(e * 40.0) * (q - (o + 0.2 + 0.6 * h));
      dv.y *= 1.15 + 0.6 * h.x;
      float l = length(dv) / rad;
      if (l > 1.35) continue;
      alb *= mix(0.5, 1.0, smoothstep(0.85, 1.35, l));
      float m = 1.0 - smoothstep(0.80, 1.0, l);
      float dome = sqrt(max(1.0 - l * l, 0.0));
      vec3 sc2 = mix(vec3(0.050, 0.054, 0.056), vec3(0.20, 0.185, 0.160), h.y * h.y);
      sc2 *= (0.40 + 0.60 * dome) * (0.7 + 0.6 * noise(q * 5.0));
      alb = mix(alb, sc2, m);
    }
  }
  return body + alb * vec3(0.20, 0.31, 0.45) * exp(-path * vec3(1.45, 0.90, 0.82));
}

vec3 render(vec2 uv){
  vec3 ro = vec3(0.0, CAMH, 0.0);
  vec3 rd = normalize(vec3(uv.x, uv.y + 0.07, 1.9));
  float a = atan(rd.x, rd.z);
  float tw = rd.y < -1e-5 ? -ro.y / rd.y : 1e9;
  bool isWater = tw * length(rd.xz) < shoreR(a);

  vec3 o = ro, d = rd;
  bool hit = false, refl = false;
  float mat = 0.0, tt = 0.0;
  vec3 hp = vec3(0.0);
  for (int j = 0; j < 2; j++){
    float t = j == 0 ? 1.5 : 0.01;
    float tm = j == 0 ? min(tw, 24.0) : 16.0;
    bool skip = (j == 0 && rd.y > 0.0) || o.z > 18.0;
    if (!skip){
      for (int i = 0; i < 120; i++){
        if (t > tm) break;
        vec3 p = o + d * t;
        if (d.y > 0.0 && p.y > 1.5) break;
        vec2 m = nearMap(p);
        if (m.x < 0.0008 * (1.0 + t)){ hit = true; mat = m.y; hp = p; break; }
        t += max(m.x * 0.8, 0.002);
      }
    }
    if (hit){ tt += t; break; }
    if (!isWater || j == 1) break;
    o = ro + rd * tw;
    o.y = 0.0;
    d = vec3(rd.x, -rd.y, rd.z);
    tt = tw;
    refl = true;
  }

  vec3 col;
  if (hit) col = nearShade(hp, mat, tt);
  else col = farScene(vec3(0.0, refl ? -CAMH : CAMH, 0.0), d);

  if (refl){
    float c = sat1(-rd.y);
    float F = 0.02 + 0.98 * pow(1.0 - c, 3.8);
    vec3 under = lakeBed(o, rd);
    col = mix(under, col * vec3(0.95, 0.98, 1.0), F);
  }
  return max(col, vec3(0.0)) * 1.18;
}
