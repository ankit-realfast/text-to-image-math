// camera: {"softness": 0.16, "glow": 0.05, "fringe": 0.35, "vignette": 0.17, "saturation": 0.93, "grain": 2.4}
const float CAMH = 1.7;

float sat1(float x){ return clamp(x, 0.0, 1.0); }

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
  vec3 c = mix(vec3(0.075, 0.115, 0.20), vec3(0.19, 0.30, 0.55), up);
  float w = sat1(dot(n, normalize(vec3(0.78, 0.42, 0.10))) * 0.6 + 0.4);
  return c + vec3(0.33, 0.25, 0.25) * w * w;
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
    float sg = v < 0.0 ? 1.0 : -1.0;
    dd += sg * n.yz * 0.8;
    m += b * (1.0 - abs(v)) / (1.0 + 0.55 * dot(dd, dd));
    b *= 0.47;
    q = mat2(1.64, 1.25, -1.25, 1.64) * q + 3.17;
  }
  float e = smoothstep(120.0, 3100.0, s);
  float pk = 980.0 * exp(-length((p - vec2(-950.0, 4700.0)) * vec2(1.0, 0.8)) / 1150.0);
  pk += 720.0 * exp(-length((p - vec2(2450.0, 5500.0)) * vec2(0.85, 0.8)) / 1250.0);
  pk += 380.0 * exp(-length(p - vec2(-3300.0, 4300.0)) / 1000.0);
  float h = 3.0 * (1.0 - exp(-s / 10.0)) + 0.07 * min(s, 1500.0);
  h += e * (850.0 * (0.12 + 1.35 * m) + pk * (0.62 + 0.75 * m));
  return h;
}

vec3 farScene(vec3 ro, vec3 d){
  float hl = max(length(d.xz), 1e-3);
  float a = atan(d.x, max(d.z, 1e-3));
  float R = shoreR(a);
  vec3 hazeC = skyBase(normalize(vec3(d.x, 0.045 * hl, d.z))) * vec3(0.80, 0.84, 0.90);

  // march the height field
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
    float ao = clamp(0.80 + (hs.x - smoothH) / 420.0, 0.48, 1.08);

    float n1 = noise(p.xz * 0.017);
    float n2 = noise(p * vec3(0.07, 0.11, 0.07));
    float sn = smoothstep(0.42, 0.60, n.y + (n1 - 0.5) * 0.22 + (n2 - 0.5) * 0.20);
    float strata = noise(vec2(p.y * 0.055 + n1 * 3.0, n1 * 4.0));
    vec3 rock = mix(vec3(0.085, 0.085, 0.092), vec3(0.19, 0.18, 0.18), 0.6 * strata + 0.4 * n2);
    vec3 alb = mix(rock, vec3(0.80, 0.83, 0.87) * (0.92 + 0.12 * n1), sn * 0.95 + 0.04);

    // forest thinning out up the slopes
    float s = tHor - R;
    float line = 260.0 + 170.0 * (noise(p.xz * 0.004) - 0.5) + 90.0 * (n1 - 0.5);
    float fo = (1.0 - smoothstep(line - 110.0, line + 40.0, p.y)) * smoothstep(200.0, 520.0, s);
    float tex = noise(vec2(a * tHor * 0.16, p.y * 0.12));
    float patchy = smoothstep(0.28, 0.6, noise(p.xz * 0.007 + 4.0) * 0.6 + tex * 0.5);
    alb = mix(alb, vec3(0.035, 0.045, 0.045) + 0.10 * tex * tex, fo * patchy * 0.9);

    col = alb * irr(n) * ao;
    float hz = 1.0 - exp(-t / 15000.0 * (0.55 + 0.75 * exp(-p.y / 550.0)));
    col = mix(col, hazeC, hz);
  } else {
    col = skyFull(d);
  }

  // conifers, layered front to back from the shoreline
  float te = d.y / hl;
  float trans = 1.0;
  vec3 acc = vec3(0.0);
  vec2 dir = d.xz / hl;
  if (te < 0.22){
    for (int i = 0; i < 18; i++){
      float fi = float(i);
      float D = R + 7.0 + 9.0 * fi + 2.1 * fi * fi;
      if (D > tHor + 6.0 || trans < 0.02) break;
      float y = ro.y + te * D;
      float g = terr(dir * D, 7) - 0.6;
      if (y < g || y > g + 30.0) continue;
      float W = 6.5;
      float u = a * D / W + fi * 17.37;
      float id0 = floor(u);
      for (int k = -1; k <= 1; k++){
        float id = id0 + float(k);
        vec2 r = hash22(vec2(id, fi * 7.0 + 3.0));
        float r3 = hash12(vec2(id * 1.7 + 0.5, fi + 51.0));
        float grove = noise(vec2(id * 0.085, fi * 0.35 + 9.0));
        if (r3 > smoothstep(0.16, 0.55, grove) * (1.0 - fi * 0.022)) continue;
        float h = mix(7.0, 25.0, r.x * (0.45 + 0.55 * grove) + 0.15 * r3);
        float v = (y - g) / h;
        if (v > 1.0) continue;
        float dx = (u - id - 0.5 - (r.y - 0.5) * 0.7) * W;
        float saw = fract(v * (7.0 + 4.0 * r3) + r.y * 5.0 + 0.10 * abs(dx));
        float jag = noise(vec2(dx * 1.3 + id * 9.0, y * 1.5));
        float hw = (0.13 + 0.05 * r.y) * h * pow(max(1.0 - v, 0.0), 0.85);
        hw *= (0.62 + 0.28 * (1.0 - saw) + 0.32 * jag);
        hw = max(hw, 0.14) * smoothstep(0.0, 0.07, v + 0.02);
        float al = 1.0 - smoothstep(-0.35, 0.35, abs(dx) - hw);
        if (al <= 0.0) continue;
        float sc = smoothstep(0.45, 0.85, 0.55 * jag + 0.45 * (1.0 - saw) + 0.12 * (r3 - 0.5));
        vec3 tc = mix(vec3(0.0075, 0.0125, 0.0165), vec3(0.105, 0.145, 0.225), sc * 0.62);
        tc *= 0.65 + 0.5 * v + 0.12 * dx / max(hw, 0.5);
        float mist = 0.20 * exp(-max(y, 0.0) / 9.0) * noise(vec2(a * 6.0, fi * 0.1 + 1.0));
        tc = mix(tc, hazeC, sat1(1.0 - exp(-D / 15000.0) + mist));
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
  float q = -(p.x + 1.5 + 1.1 * (p.z - 4.0)) + w * 1.3;
  float hb = q > 0.0 ? 0.42 * (1.0 - exp(-q * 1.9)) + 0.16 * (noise(p.xz * 1.4) - 0.5) * sat1(q) : q * 0.8;
  float snow = (p.y - hb) * 0.62;
  float rock = 1e3;
  vec4 B[8] = vec4[8](
    vec4(2.25, 6.3, 0.58, 0.3), vec4(3.75, 7.7, 0.98, 1.2),
    vec4(1.25, 8.3, 0.36, 2.1), vec4(6.1, 11.2, 0.85, 0.7),
    vec4(0.35, 11.6, 0.29, 2.8), vec4(-0.75, 6.9, 0.25, 1.7),
    vec4(2.95, 5.1, 0.24, 0.9), vec4(-4.3, 14.2, 0.50, 2.4));
  for (int i = 0; i < 8; i++){
    vec4 b = B[i];
    float r = b.z;
    vec3 c = p - vec3(b.x, 0.12 * r, b.y);
    float bd = length(c) - 1.7 * r;
    if (bd > 0.5){ rock = min(rock, bd); continue; }
    c.xz = rot(b.w) * c.xz;
    vec3 s = vec3(1.18, 0.72, 0.90) * r;
    float dr = (length(c / s) - 1.0) * s.y;
    // a couple of cleaved faces
    dr = max(dr, dot(c, normalize(vec3(0.8, 0.35, 0.5))) - 0.72 * r);
    dr = max(dr, dot(c, normalize(vec3(-0.6, 0.2, -0.8))) - 0.74 * r);
    dr += r * (0.30 * n1 + 0.11 * n2);
    rock = min(rock, dr);
    vec3 ss = vec3(0.98, 0.40, 0.78) * r;
    vec3 cs = c - vec3(0.03, 0.50, -0.02) * r;
    float ds = (length(cs / ss) - 1.0) * ss.y + r * 0.17 * n1;
    snow = min(snow, ds);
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
    ao += wt * max(h - nearMap(p + n * h).x, 0.0) / h;
    wt *= 0.65;
  }
  ao = clamp(1.0 - 0.75 * ao, 0.2, 1.0);
  float f1 = noise(p * 28.0), f2 = noise(p * 85.0);
  if (mat > 0.5){
    vec3 b = vec3(f1, noise(p * 28.0 + 31.0), noise(p * 28.0 + 67.0)) - 0.5;
    vec3 b2 = vec3(f2, noise(p * 85.0 + 31.0), noise(p * 85.0 + 67.0)) - 0.5;
    n = normalize(n + 0.13 * b + 0.16 * b2);
    vec3 alb = vec3(0.82, 0.85, 0.89) * (0.95 + 0.07 * f2);
    alb *= mix(0.62, 1.0, smoothstep(0.0, 0.07, p.y + 0.03 * (f1 - 0.5)));
    return alb * irr(n) * ao;
  }
  float g = fbm(p * 9.0, 5);
  vec3 b = vec3(f1, noise(p * 28.0 + 31.0), noise(p * 28.0 + 67.0)) - 0.5;
  n = normalize(n + 0.45 * b);
  vec3 alb = mix(vec3(0.045, 0.045, 0.05), vec3(0.20, 0.19, 0.18), smoothstep(0.25, 0.8, g));
  alb *= 0.75 + 0.5 * f2;
  float wet = 1.0 - smoothstep(0.03, 0.11, p.y + 0.05 * (g - 0.5));
  alb *= mix(1.0, 0.38, wet);
  float frost = smoothstep(0.55, 0.9, n.y + 0.5 * (g - 0.5)) * (1.0 - wet);
  alb = mix(alb, vec3(0.7, 0.73, 0.78), frost * 0.7);
  return alb * irr(n) * ao + wet * 0.018 * vec3(0.6, 0.8, 1.2) * ao;
}

vec3 lakeBed(vec3 p, vec3 rd){
  vec3 rf = refract(rd, vec3(0.0, 1.0, 0.0), 0.75);
  float depth = 0.28 + 0.17 * max(p.z - 3.0, 0.0) + 0.12 * noise(p.xz * 0.7);
  float path = depth / max(-rf.y, 0.2);
  vec3 body = vec3(0.007, 0.019, 0.034);
  if (path > 6.0) return body;
  vec2 q = (p.xz + rf.xz * path) * 5.0;
  q += 0.5 * vec2(noise(q * 0.7), noise(q * 0.7 + 9.0));
  vec2 c = floor(q);
  float d1 = 9.0, d2 = 9.0, id = 0.0;
  for (int j = -1; j <= 1; j++)
  for (int i = -1; i <= 1; i++){
    vec2 o = c + vec2(float(i), float(j));
    float dd = length(o + hash22(o) - q);
    if (dd < d1){ d2 = d1; d1 = dd; id = hash12(o + 3.3); }
    else if (dd < d2) d2 = dd;
  }
  float st = smoothstep(0.02, 0.35, d2 - d1);
  vec3 alb = mix(vec3(0.07, 0.075, 0.07), vec3(0.25, 0.23, 0.20), id * id);
  alb *= (0.25 + 0.75 * st) * (0.7 + 0.6 * noise(q * 5.0));
  return body + alb * vec3(0.22, 0.34, 0.50) * exp(-path * vec3(1.35, 0.85, 0.75));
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
      for (int i = 0; i < 100; i++){
        if (t > tm) break;
        vec3 p = o + d * t;
        if (d.y > 0.0 && p.y > 1.5) break;
        vec2 m = nearMap(p);
        if (m.x < 0.0008 * (1.0 + t)){ hit = true; mat = m.y; hp = p; break; }
        t += max(m.x * 0.75, 0.002);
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
    float F = 0.02 + 0.98 * pow(1.0 - c, 3.6);
    vec3 under = lakeBed(o, rd);
    col = mix(under, col * vec3(0.95, 0.98, 1.0), F);
  }
  return max(col, vec3(0.0)) * 1.15;
}
