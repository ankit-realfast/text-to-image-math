// camera: {"softness": 0.12, "glow": 0.03, "fringe": 0.3, "vignette": 0.14, "saturation": 0.95, "grain": 2}
const vec3 KEYDIR = vec3(0.898, 0.355, -0.261);

// ---------- sky ----------
vec3 skyBase(vec3 rd) {
    float y = max(rd.y, 0.0);
    vec2 az = rd.xz / max(length(rd.xz), 1e-4);
    float a = 0.5 + 0.5 * dot(az, normalize(vec2(0.898, 0.15)));
    vec3 c = mix(vec3(0.050, 0.105, 0.245), vec3(0.32, 0.425, 0.59), exp(-y * 2.7));
    c += vec3(0.38, 0.200, 0.135) * exp(-y * 4.2) * a * a;
    c *= 0.80 + 0.30 * a;
    return c;
}

vec3 skyCol(vec3 rd) {
    vec3 c = skyBase(rd);
    float y = max(rd.y, 0.0);
    vec2 q = rd.xz / (y + 0.14);
    q = rot(0.35) * q;
    float w = fbm(q * 0.6 + 3.7, 3);
    float f = fbm(q * vec2(0.55, 1.9) + w * 1.6 + 11.0, 6);
    float m = smoothstep(0.47, 0.80, f) * smoothstep(0.03, 0.2, y);
    vec3 cc = skyBase(normalize(vec3(rd.x, y * 0.35 + 0.02, rd.z))) * vec3(0.92, 0.84, 0.88);
    return mix(c, cc, m * 0.50);
}

// ---------- terrain ----------
vec3 noiseD(vec2 x) {
    vec2 i = floor(x);
    vec2 f = x - i;
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    vec2 du = 30.0 * f * f * (f * (f - 2.0) + 1.0);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    float k = a - b - c + d;
    return vec3(a + (b - a) * u.x + (c - a) * u.y + k * u.x * u.y,
                du * (vec2(b - a, c - a) + k * u.yx));
}

// The first octave is smooth (large forms); later octaves are folded into sharp crests.
float erosion(vec2 p, int oct) {
    float a = 0.0;
    float b = 1.0;
    vec2 d = vec2(0.0);
    for (int i = 0; i < 11; i++) {
        if (i >= oct) break;
        vec3 n = noiseD(p);
        d += n.yz;
        float r = 1.0 - abs(2.0 * n.x - 1.0);
        float v = i == 0 ? n.x : mix(n.x, r * r, 0.58);
        a += b * v / (1.0 + dot(d, d));
        b *= 0.49;
        p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.3;
    }
    return a;
}

float shoreZ(float x) {
    return 625.0 - 70.0 * smoothstep(0.0, 480.0, abs(x - 40.0))
         + 80.0 * (noise(vec2(x / 210.0, 3.3)) - 0.5)
         + 9.0 * (noise(vec2(x / 28.0, 8.1)) - 0.5);
}

float lowland(vec2 p, float d) {
    float m = min(d, 900.0);
    return 1.3 * (1.0 - exp(-d / 4.0)) + 0.055 * m + noise(p / 95.0) * m * 0.07;
}

float pointH(vec2 p) {
    float e = length((p - vec2(-335.0, 262.0)) / vec2(230.0, 26.0));
    e += 0.22 * (noise(p / 17.0) - 0.5);
    return max(5.0 * (1.0 - e), -60.0);
}

float cone4(vec2 p, vec2 c, float H, float R) {
    float v = H * max(0.0, 1.0 - length(p - c) / R);
    v *= v;
    return v * v;
}

float terr(vec2 p, int oct) {
    float d = p.y - shoreZ(p.x);
    float h = d > 0.0 ? lowland(p, d) : max(d * 0.8, -200.0);
    if (d > 200.0) {
        vec2 q = p + 520.0 * (vec2(noise(p / 1100.0), noise(p / 1100.0 + 17.0)) - 0.5);
        float s = cone4(q, vec2(-560.0, 5200.0), 2150.0, 3000.0);
        s += cone4(q, vec2(2650.0, 4700.0), 1400.0, 2500.0);
        s += cone4(q, vec2(-2650.0, 3700.0), 1120.0, 2100.0);
        s += cone4(q, vec2(1150.0, 7800.0), 2150.0, 3400.0);
        s += cone4(q, vec2(1550.0, 2700.0), 470.0, 1300.0);
        float E = sqrt(sqrt(s)) + 70.0;
        h += smoothstep(200.0, 1700.0, d) * E * (0.56 + 0.56 * erosion(p / 1750.0 + 4.6, oct));
    }
    if (p.y < 400.0) h = max(h, pointH(p));
    return h;
}

// ---------- light ----------
vec3 ambient(vec3 n) {
    vec3 a = mix(vec3(0.080, 0.115, 0.182), vec3(0.190, 0.272, 0.420), 0.5 + 0.5 * n.y);
    return a + vec3(0.050, 0.034, 0.030) * (0.5 + 0.5 * n.x);
}
const vec3 KEYCOL = vec3(0.39, 0.262, 0.245);

vec3 airCol(vec3 rd) {
    return skyBase(normalize(vec3(rd.x, 0.10, rd.z))) * vec3(0.66, 0.73, 0.80);
}

vec3 addAir(vec3 c, vec3 rd, float t, float y) {
    vec3 hz = airCol(rd);
    vec3 ext = exp(-t * vec3(0.000070, 0.000085, 0.000110));
    c = c * ext + hz * (1.0 - ext);
    float mist = 0.40 * exp(-max(y, 0.0) / 75.0) * smoothstep(420.0, 1700.0, t);
    return mix(c, hz, mist);
}

// Distant forest: pointed crowns stamped on the slope, stretched in z because
// a standing tree hides a long strip of the ground behind it.
float crowns(vec2 p, float dens) {
    float miss = 1.0;
    for (int i = 0; i < 3; i++) {
        float k = float(i);
        vec2 q = p / vec2(6.5 + 1.7 * k, 27.0 + 8.0 * k) + k * 13.7;
        q.y += 5.0 * hash12(vec2(floor(q.x), 3.0 + k));
        vec2 id = floor(q);
        vec2 f = q - id;
        vec2 h = hash22(id + 71.0 * k);
        if (h.x > dens) continue;
        float w = 0.44 * (1.0 - f.y) * (0.7 + 0.5 * h.y);
        float x = abs(f.x - 0.5 - 0.25 * (h.y - 0.5));
        miss *= smoothstep(w - 0.10, w + 0.12, x);
    }
    return 1.0 - miss;
}

vec3 shadeTerrain(vec3 p, vec3 rd, float t) {
    float e = max(0.7, t * 0.0011);
    float E = max(20.0, t * 0.006);
    float h0 = 0.0;
    float hx = 0.0;
    float hz = 0.0;
    float sum = 0.0;
    vec2 g = vec2(0.0);
    for (int i = 0; i < 7; i++) {
        vec2 o = vec2(0.0);
        if (i == 1) o = vec2(e, 0.0);
        else if (i == 2) o = vec2(0.0, e);
        else if (i == 3) o = vec2(E, 0.0);
        else if (i == 4) o = vec2(-E, 0.0);
        else if (i == 5) o = vec2(0.0, E);
        else if (i == 6) o = vec2(0.0, -E);
        float h = terr(p.xz + o, 10);
        if (i == 0) h0 = h;
        else if (i == 1) hx = h;
        else if (i == 2) hz = h;
        else {
            sum += h;
            g -= h * o / E;
        }
    }
    vec3 n = normalize(vec3(h0 - hx, e, h0 - hz));
    vec3 nc = normalize(vec3(g.x, 2.0 * E, g.y));
    // positive in gullies, negative on ribs
    float conc = clamp((0.25 * sum - h0) / E, -0.35, 0.35);
    float d = p.z - shoreZ(p.x);

    // very broad afterglow: wide penumbra
    float open = 1.0;
    float s = 35.0;
    for (int i = 0; i < 22; i++) {
        vec3 q = p + KEYDIR * s;
        if (q.y > 2900.0) break;
        open = min(open, (q.y - terr(q.xz, 5)) / s);
        s *= 1.26;
    }
    float sh = smoothstep(-0.16, 0.20, open);

    float br = fbm(p.xz / 60.0, 4);
    // tilted rock beds, long sideways and thin vertically
    float bed = p.y + 0.28 * p.x + 0.12 * p.z;
    float strat = 0.6 * noise(vec2(bed / 21.0, (p.x - p.z) / 130.0))
                + 0.4 * noise(vec2(bed / 9.0 + 7.0, (p.x + p.z) / 48.0));

    // snow lies by slope and collects in gullies; ribs and steep faces stay bare
    float hold = mix(n.y, nc.y, 0.42) + 0.60 * conc + 0.13 * (br - 0.5) + 0.15 * (strat - 0.5);
    float th = mix(0.49, 0.60, smoothstep(500.0, 2100.0, p.y));
    float snow = smoothstep(th - 0.045, th + 0.055, hold);
    snow = max(snow, 1.0 - smoothstep(150.0, 380.0, d));

    vec3 rock = mix(vec3(0.050, 0.053, 0.062), vec3(0.150, 0.146, 0.148), smoothstep(0.25, 0.78, strat));
    rock *= 0.75 + 0.5 * br;
    // powder caught on small ledges
    rock = mix(rock, vec3(0.62, 0.64, 0.67), 0.42 * smoothstep(th - 0.24, th, hold) * smoothstep(0.42, 0.68, strat));
    vec3 alb = mix(rock, vec3(0.83, 0.85, 0.88) * (0.94 + 0.08 * br), snow);

    // forest on the lower slopes, thinning into single trees at its edge
    float line = 330.0 + 280.0 * (fbm(p.xz / 420.0, 4) - 0.5);
    float fo = 1.0 - smoothstep(line - 130.0, line + 110.0, p.y + 90.0 * (br - 0.5) - 160.0 * conc);
    fo *= smoothstep(0.50, 0.70, nc.y);
    fo *= smoothstep(0.30, 0.50, fbm(p.xz * vec2(1.0, 0.45) / 170.0 + 9.0, 4));
    fo *= smoothstep(60.0, 200.0, d);
    float cr = 0.0;
    if (fo > 0.01) {
        cr = mix(crowns(p.xz, fo * 0.92), fo * 0.80, smoothstep(2200.0, 4600.0, t));
    }
    float tint = noise(p.xz / vec2(5.0, 23.0));
    vec3 fcol = mix(vec3(0.026, 0.036, 0.040), vec3(0.135, 0.155, 0.170), smoothstep(0.45, 1.0, tint));
    alb = mix(alb, fcol, cr * 0.94);

    float dif = max(dot(n, KEYDIR), 0.0);
    float cav = clamp(1.0 - 0.9 * max(conc, 0.0), 0.6, 1.0);
    // trees block most of the sky from the ground they stand on
    float under = smoothstep(2.0, 11.0, d) * (1.0 - smoothstep(260.0, 420.0, d));
    under *= 0.55 + 0.45 * smoothstep(0.25, 0.6, noise(p.xz / vec2(14.0, 30.0)));
    if (p.z < 400.0) under = 0.65 * smoothstep(0.4, 1.8, p.y);
    float block = 1.0 - 0.66 * under;
    // snow between the trunks is darkened by its neighbours
    block *= 1.0 - 0.35 * fo * (1.0 - cr);
    vec3 c = alb * block * (ambient(n) * (0.60 + 0.40 * sh) * cav + KEYCOL * dif * sh);
    return addAir(c, rd, t, p.y);
}

// ---------- conifers: rows of cut-outs following the shore ----------
vec4 trees(vec3 ro, vec3 rd, float tmax) {
    vec3 acc = vec3(0.0);
    float tra = 1.0;
    if (rd.z < 0.05) return vec4(0.0);
    for (int i = 0; i < 14; i++) {
        float row = float(i);
        float off = 0.0;
        float t;
        if (i < 3) {
            t = (253.0 + 8.0 * row - ro.z) / rd.z;
        } else {
            float k = row - 3.0;
            off = 4.0 + 2.6 * k + 2.7 * k * k;
            t = (600.0 + off - ro.z) / rd.z;
            for (int j = 0; j < 4; j++) {
                float tn = (shoreZ(ro.x + rd.x * t) + off - ro.z) / rd.z;
                t = mix(t, tn, 0.8);
            }
        }
        if (t < 1.0 || t > tmax) continue;
        vec3 p = ro + rd * t;
        if (p.y > 80.0 || p.y < 0.0) continue;
        float w = i < 3 ? 5.2 : 5.4;
        float id0 = floor(p.x / w);
        float px = t * 0.0006;
        for (int j = -1; j <= 1; j++) {
            float id = id0 + float(j);
            vec2 h = hash22(vec2(id + 311.0, row * 17.0 + 5.0));
            float h3 = hash12(vec2(id + 97.0, row * 7.0 + 41.0));
            float cx = (id + 0.5 + (h.x - 0.5) * 0.95) * w;
            // stands of trees and openings on two scales
            float dens = 0.62 * noise(vec2(cx * 0.013 + 40.0, row * 0.45))
                       + 0.38 * noise(vec2(cx * 0.047 + 11.0, row * 0.8 + 5.0));
            if (dens + 0.50 * h.y < (i < 3 ? 0.46 : 0.44)) continue;
            float gy;
            if (i < 3) {
                gy = pointH(vec2(cx, 253.0 + 8.0 * row));
                if (gy < 0.45) continue;
            } else {
                gy = lowland(vec2(cx, p.z), off);
            }
            float H = mix(3.5, 25.0, pow(h3, 1.25)) * (0.50 + 1.0 * dens);
            if (i < 3) H = mix(5.0, 23.0, pow(h3, 0.9)) * (0.68 + 0.55 * dens);
            float v = (p.y - gy + 0.3) / H;
            if (v < 0.0 || v > 1.0) continue;
            float dx = p.x - cx - (h.y - 0.5) * 0.06 * H * v;
            float side = dx > 0.0 ? 0.37 : 0.0;
            float n1 = noise(vec2(dx * 1.7 + id * 13.0, p.y * 1.9 + row * 9.0));
            // branches droop outward, so whorls bend down away from the trunk
            float tier = fract(v * (9.0 + 8.0 * h.x) + side + 0.55 * n1 + 0.16 * abs(dx));
            float R = H * (0.095 + 0.075 * h.y);
            float shape = pow(max(1.0 - v, 0.0), 0.70 + 0.5 * h.x) * smoothstep(-0.10, 0.16, v);
            float wd = R * shape * (1.0 - 0.45 * tier) * (0.50 + 0.85 * n1) + 0.05;
            if (v < 0.035) wd = 0.22;
            float al = 1.0 - smoothstep(-px, px, abs(dx) - wd);
            if (al <= 0.0) continue;
            float n2 = noise(vec2(dx * 1.1 + id * 5.0, p.y * 1.5 + 31.0));
            float sn = smoothstep(0.55, 0.98, n2 * 0.75 + 0.36 * tier + 0.12 * v);
            float lit = 0.75 + 0.35 * clamp(dx / max(wd, 0.1), -1.0, 1.0);
            vec3 c = mix(vec3(0.0085, 0.0135, 0.0175), vec3(0.130, 0.172, 0.250), sn * (0.35 + 0.45 * h.x));
            c *= lit * (0.42 + 0.68 * smoothstep(0.0, 0.65, v));
            c = addAir(c, rd, t, p.y);
            acc += tra * al * c;
            tra *= 1.0 - al;
        }
        if (tra < 0.01) break;
    }
    return vec4(acc, 1.0 - tra);
}

// ---------- foreground boulders and snow bank ----------
const vec4 STONES[10] = vec4[10](
    vec4(-3.15, 6.4, 0.70, 0.3), vec4(-4.85, 7.9, 1.12, 1.4),
    vec4(-2.05, 8.5, 0.30, 2.2), vec4(-6.30, 11.2, 1.45, 0.8),
    vec4(3.70, 5.9, 0.44, 2.7), vec4(5.00, 7.1, 0.86, 0.5),
    vec4(1.50, 12.2, 0.36, 1.1), vec4(-2.50, 5.5, 0.23, 1.9),
    vec4(4.05, 7.7, 0.20, 3.6), vec4(-3.75, 9.6, 0.42, 4.3));

const vec3 CUTS[7] = vec3[7](
    vec3(0.80, 0.35, 0.49), vec3(-0.72, 0.42, 0.55), vec3(0.25, 0.90, -0.36),
    vec3(-0.35, 0.80, -0.49), vec3(0.60, 0.15, -0.79), vec3(-0.90, 0.10, -0.42),
    vec3(0.05, 0.55, 0.83));

// unit boulder: a ball split by fracture planes
float stoneF(vec3 u, float seed, float k) {
    float f = length(u) - 1.0;
    for (int j = 0; j < 7; j++) {
        float off = 0.56 + 0.32 * fract(seed * (1.7 + 2.31 * float(j)));
        float c = dot(u, CUTS[j]) - off;
        float h = max(k - abs(f - c), 0.0) / k;
        f = max(f, c) + h * h * k * 0.25;
    }
    return f;
}

float bankK(vec2 p) {
    return -p.x * 0.6 - p.y * 0.75 + 2.1 + 0.75 * (noise(p * 0.9) - 0.5) + 0.22 * (noise(p * 2.7) - 0.5);
}

// x: distance, y: 0 rock / 1 snow
vec2 nearMap(vec3 p) {
    float k = bankK(p.xz);
    float hb = k > 0.0 ? 0.42 * (1.0 - exp(-1.9 * k)) : 0.8 * k;
    hb += smoothstep(0.0, 0.8, k) * (0.13 * (noise(p.xz * 1.4 + 5.0) - 0.5) + 0.035 * (noise(p.xz * vec2(4.0, 6.5)) - 0.5));
    float snow = (p.y - hb) * 0.72;
    float rock = 1e3;
    float n = fbm(p * 2.3 + 4.0, 4) - 0.5;
    float r2 = abs(noise(p * vec3(2.6, 4.2, 2.6) + 20.0) - 0.5);
    float crack = 1.0 - smoothstep(0.0, 0.13, r2);
    float soft = noise(p * 2.3 + 9.0) - 0.5;
    for (int i = 0; i < 10; i++) {
        vec4 s = STONES[i];
        vec3 q = p - vec3(s.x, 0.0, s.y);
        float bound = 1.45 * s.z + 0.55;
        if (dot(q, q) > bound * bound) {
            rock = min(rock, length(q) - 1.3 * s.z - 0.12);
            continue;
        }
        q.xz = rot(s.w) * q.xz;
        vec3 ra = vec3(1.0, 0.84, 0.80) * s.z;
        float d = stoneF(q / ra, s.w + 0.37, 0.05) * ra.z;
        d += s.z * (0.26 * n + 0.028 * crack);
        rock = min(rock, d);
        // settled snow: the same boulder lifted straight up and drawn in a little,
        // so depth follows the ledges and steep faces stay bare
        float lift = 0.07 + 0.17 * s.z;
        vec3 qs = q - vec3(0.0, lift, 0.0);
        float inset = 0.022 + 0.045 * s.z;
        float melt = 0.16 * (1.0 - smoothstep(0.02, 0.17, p.y));
        float ds = stoneF(qs / ra, s.w + 0.37, 0.20) * ra.z + inset + melt;
        ds += s.z * (0.13 * n + 0.10 * soft);
        float hh = clamp(0.5 + 0.5 * (snow - ds) / 0.05, 0.0, 1.0);
        snow = mix(snow, ds, hh) - 0.05 * hh * (1.0 - hh);
    }
    return snow < rock ? vec2(snow, 1.0) : vec2(rock, 0.0);
}

vec3 shadeNear(vec3 p, vec3 rd, float t) {
    float e = 0.0025 + 0.0008 * t;
    vec3 n = vec3(0.0);
    for (int i = 0; i < 4; i++) {
        vec3 o = i == 0 ? vec3(1.0, -1.0, -1.0) : (i == 1 ? vec3(-1.0, -1.0, 1.0) : (i == 2 ? vec3(-1.0, 1.0, -1.0) : vec3(1.0)));
        n += o * nearMap(p + o * e).x;
    }
    n = n / max(length(n), 1e-6);
    float ao = 1.0;
    float sh = 1.0;
    float id = 0.0;
    for (int i = 0; i < 7; i++) {
        if (i == 0) {
            id = nearMap(p).y;
        } else if (i < 4) {
            float s = i == 1 ? 0.05 : (i == 2 ? 0.16 : 0.45);
            ao *= clamp(0.42 + 0.58 * nearMap(p + n * s).x / s, 0.25, 1.0);
        } else {
            float s = 0.12 * pow(2.3, float(i - 4));
            sh = min(sh, 0.5 + 1.6 * nearMap(p + n * 0.02 + KEYDIR * s).x / s);
        }
    }
    sh = clamp(sh, 0.0, 1.0);
    vec3 alb;
    vec3 spec = vec3(0.0);
    if (id > 0.5) {
        vec3 g = vec3(noise(p * 47.0), noise(p * 47.0 + 7.0), noise(p * 47.0 + 19.0)) - 0.5;
        vec3 g2 = vec3(noise(p * 11.0), noise(p * 11.0 + 7.0), noise(p * 11.0 + 19.0)) - 0.5;
        n = normalize(n + 0.24 * g + 0.17 * g2);
        alb = vec3(0.82, 0.845, 0.88) * (0.90 + 0.10 * noise(p * 9.0) + 0.09 * noise(p * 70.0));
        // light scattered inside the snow lifts the deepest creases
        ao = mix(ao, 1.0, 0.18);
    } else {
        vec3 g = vec3(noise(p * 26.0), noise(p * 26.0 + 7.0), noise(p * 26.0 + 19.0)) - 0.5;
        vec3 n0 = n;
        n = normalize(n + 0.60 * g);
        float m = fbm(p * 5.0, 5);
        float speck = noise(p * 75.0);
        alb = mix(vec3(0.060, 0.064, 0.072), vec3(0.190, 0.192, 0.198), smoothstep(0.28, 0.72, m));
        alb *= 0.70 + 0.60 * speck;
        // pale lichen
        float li = smoothstep(0.60, 0.68, fbm(p * 7.0 + 31.0, 4));
        alb = mix(alb, vec3(0.200, 0.205, 0.180), 0.55 * li);
        // dark joints
        float r2 = abs(noise(p * vec3(2.6, 4.2, 2.6) + 20.0) - 0.5);
        alb *= 0.45 + 0.55 * smoothstep(0.0, 0.05, r2);
        // powder on small ledges, broken by the grain of the stone
        float led = smoothstep(0.60, 0.74, n0.y + 0.45 * (m - 0.5) + 0.30 * (noise(p * 30.0) - 0.5));
        led *= smoothstep(0.08, 0.20, p.y);
        alb = mix(alb, vec3(0.72, 0.74, 0.77), 0.85 * led);
        // dark wet band above the waterline
        float wet = 1.0 - smoothstep(0.03, 0.10, p.y + 0.06 * (m - 0.5));
        alb *= mix(1.0, 0.34, wet);
        float fr = 0.03 + 0.97 * pow(clamp(1.0 + dot(n, rd), 0.0, 1.0), 5.0);
        vec3 r = reflect(rd, n);
        spec = skyBase(r) * fr * ao * mix(0.12, 0.75, wet) * smoothstep(-0.3, 0.3, r.y);
    }
    float dif = max(dot(n, KEYDIR), 0.0);
    // snow and water around the stones return some cool light from below
    vec3 bounce = vec3(0.030, 0.042, 0.062) * (0.5 - 0.5 * n.y);
    return alb * (ambient(n) * ao + bounce + KEYCOL * dif * sh * 0.9) + spec;
}

// ---------- lake bed ----------
// rounded stones scattered in silt: x = coverage, y = tone
vec2 cobbles(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    float cov = 0.0;
    float tone = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 o = vec2(float(x), float(y));
            vec2 h = hash22(i + o + 57.0);
            vec2 q = o + 0.15 + 0.7 * h - f;
            q = rot(h.x * 6.0) * q;
            q.y *= 1.35;
            float r = 0.16 + 0.36 * h.y * h.y;
            float c = 1.0 - smoothstep(r * 0.55, r, length(q));
            if (c > cov) {
                cov = c;
                tone = fract(h.x * 7.3 + h.y);
            }
        }
    }
    return vec2(cov, tone);
}

vec3 waterBody(vec3 p, vec3 rd) {
    vec3 deep = vec3(0.0060, 0.0145, 0.0225);
    if (p.z > 30.0) return deep;
    vec3 r = refract(rd, vec3(0.0, 1.0, 0.0), 0.75);
    float dep = clamp(-bankK(p.xz) * 0.52 + 0.04, 0.04, 6.0);
    float len = dep / max(-r.y, 0.2);
    vec2 q = p.xz + r.xz * len;
    q += 0.10 * (vec2(noise(q * 3.0), noise(q * 3.0 + 9.0)) - 0.5);
    vec2 a = cobbles(q * 2.3);
    vec2 b = cobbles(q * 6.1 + 3.0);
    vec3 bed = vec3(0.070, 0.068, 0.060) * (0.55 + 0.9 * fbm(q * 3.5, 4));
    bed = mix(bed, mix(vec3(0.050), vec3(0.150, 0.143, 0.128), b.y), 0.75 * b.x);
    bed = mix(bed, mix(vec3(0.045), vec3(0.160, 0.152, 0.135), a.y), 0.85 * a.x);
    bed *= 0.75 + 0.5 * noise(q * 17.0);
    float rk = nearMap(vec3(p.x, -0.06, p.z)).x;
    bed = mix(bed, vec3(0.026, 0.029, 0.032), exp(-max(rk, 0.0) * 5.0));
    vec3 ext = exp(-(len + dep) * vec3(0.95, 0.52, 0.46));
    return deep * (1.0 - ext) + bed * vec3(0.24, 0.32, 0.43) * ext;
}

// ---------- main ----------
vec3 render(vec2 uv) {
    vec3 ro = vec3(0.0, 1.8, 0.0);
    // vertical shift lens: horizon below centre, trees stay upright
    vec3 rd = normalize(vec3(uv.x, uv.y + 0.2, 2.0));
    vec3 col = vec3(0.0);
    vec3 thr = vec3(1.0);

    for (int b = 0; b < 2; b++) {
        float tw = rd.y < -1e-5 ? -ro.y / rd.y : 1e9;

        // foreground
        float tn = -1.0;
        if (ro.z < 15.0) {
            float t = b == 0 ? 2.2 : 0.015;
            for (int i = 0; i < 100; i++) {
                vec3 p = ro + rd * t;
                if (t > tw || p.z > 15.0 || (p.y > 1.9 && rd.y > 0.0)) break;
                float d = nearMap(p).x;
                if (d < 0.0008 + 0.0004 * t) { tn = t; break; }
                t += max(d * 0.72, 0.002);
            }
        }
        if (tn > 0.0) {
            col += thr * shadeNear(ro + rd * tn, rd, tn);
            break;
        }

        // distant land
        float tf = -1.0;
        float reach = max(190.0 - ro.z, 1.0);
        if (tw > reach) {
            float t = reach;
            float lo = t;
            float hi = -1.0;
            int bis = 0;
            for (int i = 0; i < 210; i++) {
                float s = hi > 0.0 ? 0.5 * (lo + hi) : t;
                vec3 p = ro + rd * s;
                if (hi < 0.0 && (s > tw || s > 12500.0 || (p.y > 3000.0 && rd.y > 0.0))) break;
                float d = p.y - terr(p.xz, 8);
                if (hi > 0.0) {
                    if (d < 0.0) hi = s;
                    else lo = s;
                    bis++;
                    if (bis > 7) break;
                } else if (d < 0.0) {
                    hi = s;
                } else {
                    lo = s;
                    t += max(d * 0.40, 0.0008 * s);
                }
            }
            if (hi > 0.0) tf = hi;

            float lim = tf > 0.0 ? tf : min(tw, 1e6);
            vec4 tr = trees(ro, rd, lim);
            col += thr * tr.rgb;
            thr *= 1.0 - tr.a;
        }
        if (tf > 0.0) {
            col += thr * shadeTerrain(ro + rd * tf, rd, tf);
            break;
        }

        // perfectly still water
        if (b == 0 && tw < 1e8) {
            vec3 p = ro + rd * tw;
            float c = clamp(-rd.y, 0.0, 1.0);
            float F = 0.02 + 0.98 * pow(1.0 - c, 4.1);
            col += thr * (1.0 - F) * waterBody(p, rd);
            thr *= F * vec3(0.94, 0.970, 0.985);
            ro = vec3(p.x, 0.0, p.z);
            rd = normalize(vec3(rd.x, max(-rd.y, 1e-4), rd.z));
            continue;
        }

        col += thr * skyCol(rd);
        break;
    }

    return max(col * 1.22, vec3(0.0));
}
