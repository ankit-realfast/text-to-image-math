const vec3 KEYDIR = vec3(0.898, 0.355, -0.261);

// ---------- sky ----------
vec3 skyBase(vec3 rd) {
    float y = max(rd.y, 0.0);
    vec2 az = rd.xz / max(length(rd.xz), 1e-4);
    float a = 0.5 + 0.5 * dot(az, normalize(vec2(0.898, 0.15)));
    vec3 c = mix(vec3(0.050, 0.105, 0.245), vec3(0.33, 0.43, 0.59), exp(-y * 2.7));
    c += vec3(0.40, 0.205, 0.13) * exp(-y * 4.2) * a * a;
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

float erosion(vec2 p, int oct) {
    float a = 0.0;
    float b = 1.0;
    vec2 d = vec2(0.0);
    for (int i = 0; i < 11; i++) {
        if (i >= oct) break;
        vec3 n = noiseD(p);
        d += n.yz;
        a += b * n.x / (1.0 + dot(d, d));
        b *= 0.5;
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
    vec3 a = mix(vec3(0.085, 0.120, 0.185), vec3(0.195, 0.275, 0.420), 0.5 + 0.5 * n.y);
    return a + vec3(0.050, 0.034, 0.030) * (0.5 + 0.5 * n.x);
}
const vec3 KEYCOL = vec3(0.40, 0.265, 0.245);

vec3 airCol(vec3 rd) {
    return skyBase(normalize(vec3(rd.x, 0.10, rd.z))) * vec3(0.66, 0.73, 0.80);
}

vec3 addAir(vec3 c, vec3 rd, float t, float y) {
    vec3 hz = airCol(rd);
    vec3 ext = exp(-t * vec3(0.000070, 0.000085, 0.000110));
    c = c * ext + hz * (1.0 - ext);
    float mist = 0.42 * exp(-max(y, 0.0) / 75.0) * smoothstep(420.0, 1700.0, t);
    return mix(c, hz, mist);
}

vec3 shadeTerrain(vec3 p, vec3 rd, float t) {
    float e = max(0.7, t * 0.0011);
    float h0 = 0.0;
    float hx = 0.0;
    float hz = 0.0;
    for (int i = 0; i < 3; i++) {
        vec2 o = i == 1 ? vec2(e, 0.0) : (i == 2 ? vec2(0.0, e) : vec2(0.0));
        float h = terr(p.xz + o, 10);
        if (i == 0) h0 = h;
        else if (i == 1) hx = h;
        else hz = h;
    }
    vec3 n = normalize(vec3(h0 - hx, e, h0 - hz));

    // very broad afterglow: wide penumbra
    float open = 1.0;
    float s = 35.0;
    for (int i = 0; i < 22; i++) {
        vec3 q = p + KEYDIR * s;
        if (q.y > 2700.0) break;
        open = min(open, (q.y - terr(q.xz, 5)) / s);
        s *= 1.26;
    }
    float sh = smoothstep(-0.16, 0.20, open);

    float br = fbm(p.xz / 60.0, 4);
    float fine = noise(vec2(p.x + p.z, p.y * 2.2) / 13.0);
    float snow = smoothstep(0.50, 0.66, n.y + (br - 0.5) * 0.30 + (fine - 0.5) * 0.10);
    vec3 rock = mix(vec3(0.060, 0.062, 0.070), vec3(0.150, 0.142, 0.140), fbm(p * vec3(0.012, 0.035, 0.012), 4));
    rock = mix(rock, vec3(0.6), 0.16 * smoothstep(0.45, 0.75, fine));
    vec3 alb = mix(rock, vec3(0.83, 0.85, 0.88) * (0.93 + 0.1 * br), snow);

    // forest on the lower slopes
    float line = 330.0 + 260.0 * (fbm(p.xz / 420.0, 4) - 0.5);
    float fo = 1.0 - smoothstep(line - 90.0, line + 90.0, p.y + 120.0 * (br - 0.5));
    fo *= smoothstep(0.42, 0.62, n.y);
    fo *= smoothstep(0.30, 0.46, fbm(p.xz / 230.0 + 9.0, 4));
    fo *= smoothstep(90.0, 300.0, p.z - 625.0);
    float tr = noise(vec2(p.x / 5.0, p.y / 7.0 + p.z / 21.0));
    float tr2 = noise(vec2(p.x / 11.0 + 5.0, p.y / 15.0 + p.z / 40.0));
    vec3 fcol = mix(vec3(0.030, 0.042, 0.045), vec3(0.24, 0.27, 0.29), smoothstep(0.45, 0.95, 0.6 * tr + 0.5 * tr2));
    alb = mix(alb, fcol, fo * (0.70 + 0.28 * smoothstep(0.25, 0.6, tr2)));

    float dif = max(dot(n, KEYDIR), 0.0);
    vec3 c = alb * (ambient(n) * (0.62 + 0.38 * sh) + KEYCOL * dif * sh);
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
            off = 5.0 + 2.0 * k + 2.9 * k * k;
            t = (600.0 + off - ro.z) / rd.z;
            for (int j = 0; j < 4; j++) {
                float tn = (shoreZ(ro.x + rd.x * t) + off - ro.z) / rd.z;
                t = mix(t, tn, 0.8);
            }
        }
        if (t < 1.0 || t > tmax) continue;
        vec3 p = ro + rd * t;
        if (p.y > 75.0 || p.y < 0.0) continue;
        float w = i < 3 ? 5.2 : 6.0;
        float id0 = floor(p.x / w);
        float px = t * 0.0006;
        for (int j = -1; j <= 1; j++) {
            float id = id0 + float(j);
            vec2 h = hash22(vec2(id + 311.0, row * 17.0 + 5.0));
            float h3 = hash12(vec2(id + 97.0, row * 7.0 + 41.0));
            float cx = (id + 0.5 + (h.x - 0.5) * 0.85) * w;
            float dens = noise(vec2(cx * 0.016 + 40.0, row * 0.63));
            if (dens + 0.55 * h.y < 0.48) continue;
            float g;
            if (i < 3) {
                g = pointH(vec2(cx, 253.0 + 8.0 * row));
                if (g < 0.45) continue;
            } else {
                g = lowland(vec2(cx, p.z), off);
            }
            float H = mix(6.0, 23.0, pow(h3, 0.8)) * (0.72 + 0.5 * dens);
            float v = (p.y - g + 0.3) / H;
            if (v < 0.0 || v > 1.0) continue;
            float dx = p.x - cx - (h.y - 0.5) * 0.05 * H * v;
            float side = dx > 0.0 ? 0.37 : 0.0;
            float n1 = noise(vec2(dx * 1.7 + id * 13.0, p.y * 1.9 + row * 9.0));
            float tier = fract(v * (8.0 + 6.0 * h.x) + side + 0.5 * n1);
            float R = H * (0.125 + 0.06 * h.y);
            float wd = R * pow(max(1.0 - v, 0.0), 0.85) * (1.0 - 0.42 * tier) * (0.62 + 0.62 * n1) + 0.05;
            if (v < 0.05) wd = 0.22;
            float al = smoothstep(px, -px, abs(dx) - wd);
            if (al <= 0.0) continue;
            float n2 = noise(vec2(dx * 1.1 + id * 5.0, p.y * 1.5 + 31.0));
            float sn = smoothstep(0.52, 0.95, n2 * 0.75 + 0.38 * tier + 0.10 * v);
            float lit = 0.75 + 0.35 * clamp(dx / max(wd, 0.1), -1.0, 1.0);
            vec3 c = mix(vec3(0.0085, 0.0135, 0.0180), vec3(0.135, 0.180, 0.265), sn * 0.72);
            c *= lit * (0.55 + 0.55 * smoothstep(0.0, 0.6, v));
            c = addAir(c, rd, t, p.y);
            acc += tra * al * c;
            tra *= 1.0 - al;
        }
        if (tra < 0.01) break;
    }
    return vec4(acc, 1.0 - tra);
}

// ---------- foreground boulders and snow bank ----------
const vec4 STONES[8] = vec4[8](
    vec4(-3.25, 6.3, 0.72, 0.3), vec4(-4.75, 7.9, 1.10, 1.4),
    vec4(-2.15, 8.3, 0.36, 2.2), vec4(-6.40, 11.0, 1.35, 0.8),
    vec4(3.75, 5.9, 0.42, 2.7), vec4(5.00, 7.1, 0.74, 0.5),
    vec4(1.50, 12.2, 0.33, 1.1), vec4(-2.62, 5.5, 0.24, 1.9));

float bankK(vec2 p) {
    return -p.x * 0.6 - p.y * 0.75 + 2.1 + 0.75 * (noise(p * 0.9) - 0.5) + 0.22 * (noise(p * 2.7) - 0.5);
}

// x: distance, y: 0 rock / 1 snow
vec2 nearMap(vec3 p) {
    float k = bankK(p.xz);
    float hb = k > 0.0 ? 0.42 * (1.0 - exp(-1.9 * k)) : 0.8 * k;
    float snow = (p.y - hb) * 0.72;
    float rock = 1e3;
    float n = fbm(p * 1.9 + 4.0, 4) - 0.5;
    float r2 = abs(noise(p * 3.1 + 20.0) - 0.5);
    float soft = noise(p * 2.3 + 9.0) - 0.5;
    for (int i = 0; i < 8; i++) {
        vec4 s = STONES[i];
        vec3 q = p - vec3(s.x, 0.0, s.y);
        if (dot(q, q) > 9.0 * s.z * s.z + 4.0) {
            rock = min(rock, length(q) - 1.4 * s.z);
            continue;
        }
        q.xz = rot(s.w) * q.xz;
        vec3 ra = vec3(1.0, 0.68, 0.78) * s.z;
        float d = (length((q + vec3(0.0, 0.10 * s.z, 0.0)) / ra) - 1.0) * ra.y;
        d += s.z * (0.55 * n + 0.22 * r2);
        rock = min(rock, d);
        vec3 rs = vec3(0.80, 0.31, 0.62) * s.z;
        vec3 qs = q - vec3(0.04, 0.47, -0.02) * s.z;
        float ds = (length(qs / rs) - 1.0) * rs.y + s.z * (0.16 * soft + 0.12 * n);
        float hh = clamp(0.5 + 0.5 * (snow - ds) / 0.07, 0.0, 1.0);
        snow = mix(snow, ds, hh) - 0.07 * hh * (1.0 - hh);
    }
    return snow < rock ? vec2(snow, 1.0) : vec2(rock, 0.0);
}

vec3 shadeNear(vec3 p, float t) {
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
    for (int i = 0; i < 6; i++) {
        if (i == 0) {
            id = nearMap(p).y;
        } else if (i < 3) {
            float s = i == 1 ? 0.10 : 0.35;
            ao *= clamp(0.35 + 0.65 * nearMap(p + n * s).x / s, 0.2, 1.0);
        } else {
            float s = 0.12 * pow(2.3, float(i - 3));
            sh = min(sh, 0.5 + 1.6 * nearMap(p + n * 0.02 + KEYDIR * s).x / s);
        }
    }
    sh = clamp(sh, 0.0, 1.0);
    vec3 alb;
    if (id > 0.5) {
        vec3 g = vec3(noise(p * 38.0), noise(p * 38.0 + 7.0), noise(p * 38.0 + 19.0)) - 0.5;
        n = normalize(n + 0.16 * g);
        alb = vec3(0.84, 0.86, 0.89) * (0.94 + 0.10 * noise(p * 9.0));
    } else {
        vec3 g = vec3(noise(p * 21.0), noise(p * 21.0 + 7.0), noise(p * 21.0 + 19.0)) - 0.5;
        n = normalize(n + 0.55 * g);
        float m = fbm(p * 6.0, 5);
        alb = mix(vec3(0.045, 0.046, 0.050), vec3(0.17, 0.16, 0.152), smoothstep(0.25, 0.75, m));
        alb = mix(alb, vec3(0.7), 0.55 * smoothstep(0.62, 0.85, n.y + 0.5 * (m - 0.5)));
        // dark wet band above the waterline
        alb *= mix(0.32, 1.0, smoothstep(0.03, 0.11, p.y + 0.05 * (m - 0.5)));
    }
    float dif = max(dot(n, KEYDIR), 0.0);
    return alb * (ambient(n) * ao + KEYCOL * dif * sh * 0.9);
}

// ---------- lake bed ----------
vec2 pebbles(vec2 p) {
    vec2 i = floor(p);
    vec2 f = p - i;
    float d1 = 9.0;
    float d2 = 9.0;
    float id = 0.0;
    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 o = vec2(float(x), float(y));
            vec2 h = hash22(i + o + 57.0);
            float d = length(o + 0.15 + 0.7 * h - f);
            if (d < d1) { d2 = d1; d1 = d; id = h.x; }
            else if (d < d2) { d2 = d; }
        }
    }
    return vec2(d2 - d1, id);
}

vec3 waterBody(vec3 p, vec3 rd) {
    vec3 deep = vec3(0.0065, 0.0150, 0.0230);
    if (p.z > 30.0) return deep;
    vec3 r = refract(rd, vec3(0.0, 1.0, 0.0), 0.75);
    float dep = clamp(-bankK(p.xz) * 0.33 + 0.04, 0.04, 5.0);
    float len = dep / max(-r.y, 0.2);
    vec2 q = p.xz + r.xz * len;
    q += 0.12 * (vec2(noise(q * 3.0), noise(q * 3.0 + 9.0)) - 0.5);
    vec2 a = pebbles(q * 2.6);
    vec2 b = pebbles(q * 7.5 + 3.0);
    float big = step(0.45, a.y);
    float edge = mix(smoothstep(0.0, 0.35, b.x), smoothstep(0.0, 0.25, a.x), big);
    float tone = mix(b.y, a.y, big);
    vec3 bed = mix(vec3(0.050, 0.050, 0.047), vec3(0.165, 0.155, 0.135), tone * tone);
    bed *= (0.25 + 0.75 * edge) * (0.7 + 0.6 * noise(q * 14.0));
    float rk = nearMap(vec3(p.x, -0.06, p.z)).x;
    bed = mix(bed, vec3(0.030, 0.032, 0.034), exp(-max(rk, 0.0) * 5.0));
    vec3 ext = exp(-(len + dep) * vec3(0.75, 0.38, 0.34));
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
            col += thr * shadeNear(ro + rd * tn, tn);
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
                if (hi < 0.0 && (s > tw || s > 12500.0 || (p.y > 2800.0 && rd.y > 0.0))) break;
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
                    t += max(d * 0.42, 0.0007 * s);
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
            float F = 0.02 + 0.98 * pow(1.0 - c, 3.9);
            col += thr * (1.0 - F) * waterBody(p, rd);
            thr *= F * vec3(0.95, 0.975, 0.985);
            ro = vec3(p.x, 0.0, p.z);
            rd = normalize(vec3(rd.x, max(-rd.y, 1e-4), rd.z));
            continue;
        }

        col += thr * skyCol(rd);
        break;
    }

    // gentle lens falloff
    float v = dot(uv * vec2(0.62, 0.8), uv * vec2(0.62, 0.8));
    col *= 1.0 / (1.0 + 0.16 * v);
    return max(col * 1.25, vec3(0.0));
}
