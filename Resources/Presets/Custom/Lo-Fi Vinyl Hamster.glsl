// Lo-Fi Vinyl Hamster — Cozy audio-reactive lo-fi desk scene (OpenGL 4.1 GLSL)
// Reacts to: u_bass (head bob, headphone glow & sonic ripples), u_mid (steam swirl, lamp warmth & city glow),
// u_treble (floating musical notes, dust motes, stars & vinyl iridescent sparkle), u_drum (paw tap & beat bounce),
// u_spectrum[24] (24-bar amber-to-cyan turntable amp VU equalizer)

const float PI = 3.14159265;
const float TAU = 6.28318530;

// --- Noise & Hashing (avoiding reserved GLSL noise1..4) ---
float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.53);
    return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// --- 2D SDF Primitives ---
mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

float sdCircle(vec2 p, float r) {
    return length(p) - r;
}

float sdEllipse(vec2 p, vec2 ab) {
    float k0 = length(p / ab);
    float k1 = length(p / (ab * ab));
    return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdRoundBox(vec2 p, vec2 b, float r) {
    return sdBox(p, b - vec2(r)) - r;
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdCapsule(vec2 p, vec2 a, vec2 b, float r) {
    return sdSegment(p, a, b) - r;
}

// Circular arc centered around +Y, sc = vec2(sin(aperture), cos(aperture))
float sdArc(vec2 p, vec2 sc, float ra, float rb) {
    p.x = abs(p.x);
    return ((sc.y * p.x > sc.x * p.y) ? length(p - sc * ra) : abs(length(p) - ra)) - rb;
}

// Isosceles trapezoid: bottom half-width r1 at -he, top half-width r2 at +he
float sdTrapezoid(vec2 p, float r1, float r2, float he) {
    vec2 k1 = vec2(r2, he);
    vec2 k2 = vec2(r2 - r1, 2.0 * he);
    p.x = abs(p.x);
    vec2 ca = vec2(p.x - min(p.x, (p.y < 0.0) ? r1 : r2), abs(p.y) - he);
    vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / max(dot(k2, k2), 1e-6), 0.0, 1.0);
    float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;
    return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}

// Pointed botanical pothos / teardrop leaf oriented along -Y
float sdLeaf(vec2 p, float s) {
    p /= s;
    p.y -= 0.15;
    float taper = clamp(1.0 + p.y * 0.65, 0.25, 1.35);
    float d = sdEllipse(vec2(p.x / taper, p.y), vec2(0.46, 0.72));
    // Gentle heart-like indentation at stem top
    float notch = sdCircle(p - vec2(0.0, 0.72), 0.22);
    return max(d, -notch * 0.55) * s * 0.72;
}

// Crisp eighth musical note SDF
float sdMusicNote(vec2 p, float s) {
    p /= s;
    vec2 np = rot2(-0.34) * (p - vec2(-0.22, -0.35));
    float head = sdEllipse(np, vec2(0.32, 0.23));
    float stem = sdCapsule(p, vec2(0.06, -0.30), vec2(0.06, 0.58), 0.065);
    float flag1 = sdCapsule(p, vec2(0.06, 0.58), vec2(0.42, 0.35), 0.065);
    float flag2 = sdCapsule(p, vec2(0.42, 0.35), vec2(0.32, 0.08), 0.055);
    return min(min(head, stem), min(flag1, flag2)) * s;
}

float cov(float d, float aa) {
    return smoothstep(aa, -aa, d);
}

vec3 paintShape(vec3 bg, float d, vec3 fillCol, vec3 outlineCol, float outlineW, float aa) {
    float outM = cov(d - outlineW, aa);
    float inM = cov(d, aa);
    vec3 res = mix(bg, outlineCol, outM);
    return mix(res, fillCol, inM);
}

// Ensure solid foreground pixels stay opaque under luma-key overlay (u_blendMode == 1)
vec3 ensureLumaOpaque(vec3 c, bool lumaKey) {
    if (!lumaKey) return c;
    float peak = max(c.r, max(c.g, c.b));
    if (peak < 0.295) {
        c += vec3(0.295 - peak) * vec3(0.95, 0.90, 1.0);
    }
    return c;
}

// --- Background: Cozy Dusk Bedroom, Twilight Window, City Bokeh & Bookshelf ---
vec3 renderRoomBackground(vec2 p, float aa) {
    vec3 ink = vec3(0.13, 0.07, 0.13);

    // Warm dusky plum-violet bedroom wall with golden lamp bounce
    float wallGrad = clamp(p.y + 0.5, 0.0, 1.0);
    vec3 wallCol = mix(vec3(0.21, 0.13, 0.23), vec3(0.11, 0.08, 0.18), wallGrad);
    float lampWallGlow = exp(-length((p - vec2(-0.34, 0.05)) * vec2(1.15, 1.35)) * 2.1);
    wallCol += vec3(0.42, 0.24, 0.10) * lampWallGlow * (0.78 + u_mid * 0.22 + u_bass * 0.14);
    // Subtle plaster/paper grain texture
    float plaster = vnoise2(p * 36.0) * 0.022 + vnoise2(p * 98.0) * 0.010;
    wallCol += plaster - 0.016;

    vec3 col = wallCol;

    // --- Left-Center Twilight Window ---
    vec2 winCenter = vec2(-0.32, 0.155);
    vec2 winHalf = vec2(0.355, 0.265);
    float dWinOuter = sdRoundBox(p - winCenter, winHalf + vec2(0.026), 0.014);
    float dWinInner = sdBox(p - winCenter, winHalf);

    // Soft twilight glow framing the window on the wall
    col += vec3(0.18, 0.13, 0.28) * exp(-max(dWinOuter, 0.0) * 7.5) * 0.65;

    if (dWinOuter < 0.03) {
        vec3 frameCol = mix(vec3(0.24, 0.14, 0.16), vec3(0.40, 0.24, 0.19), smoothstep(-0.22, 0.26, -p.y + 0.1));
        col = paintShape(col, dWinOuter, frameCol, ink, 0.004, aa);

        if (dWinInner < aa * 2.0) {
            vec2 wp = (p - winCenter) / winHalf; // [-1, 1] inside window glass
            float sy = clamp(wp.y * 0.5 + 0.5, 0.0, 1.0);

            // Dusk sky: rich indigo -> plum violet -> glowing sunset peach-rose
            vec3 sky = mix(vec3(0.92, 0.48, 0.38), vec3(0.46, 0.22, 0.44), smoothstep(0.0, 0.50, sy));
            sky = mix(sky, vec3(0.09, 0.09, 0.24), smoothstep(0.40, 0.98, sy));
            sky += vec3(0.28, 0.12, 0.15) * exp(-abs(sy - 0.18) * 5.2) * (0.65 + u_mid * 0.45);

            // Soft dusk clouds
            float cl1 = vnoise2(vec2(wp.x * 2.6 - u_time * 0.025, wp.y * 5.0 + 2.1));
            float cl2 = vnoise2(vec2(wp.x * 5.2 - u_time * 0.045, wp.y * 7.8));
            float cloudMask = smoothstep(0.48, 0.78, cl1 * 0.68 + cl2 * 0.32)
                            * smoothstep(-0.15, 0.42, wp.y) * smoothstep(0.95, 0.32, wp.y);
            vec3 cloudCol = mix(vec3(0.92, 0.56, 0.52), vec3(0.56, 0.38, 0.62), smoothstep(0.0, 0.72, wp.y));
            sky = mix(sky, cloudCol, cloudMask * 0.44);

            // Twinkling twilight stars (clear of the crescent moon disc)
            vec2 mp = p - (winCenter + vec2(0.185, 0.145));
            if (wp.y > 0.14 && length(mp) > 0.062) {
                vec2 sg = wp * vec2(12.0, 9.0);
                vec2 si = floor(sg);
                vec2 sf = fract(sg) - 0.5;
                float rnd = hash21(si + vec2(17.3, 9.1));
                if (rnd > 0.78) {
                    vec2 off = (vec2(fract(rnd * 31.7), fract(rnd * 73.1)) - 0.5) * 0.52;
                    float sd = length(sf - off);
                    float tw = 0.55 + 0.45 * sin(u_time * 3.5 + rnd * 50.0);
                    float star = smoothstep(0.11, 0.015, sd) * smoothstep(0.14, 0.48, wp.y);
                    sky += vec3(1.0, 0.95, 0.84) * star * tw * (0.78 + u_treble * 0.85);
                }
            }

            // Clear unobstructed crescent moon in upper-right window pane
            float moonOuter = sdCircle(mp, 0.040);
            float moonCut = sdCircle(mp - vec2(0.016, 0.010), 0.034);
            float moonMask = cov(max(moonOuter, -moonCut), aa);
            sky += vec3(1.0, 0.90, 0.64) * exp(-max(moonOuter, 0.0) * 16.0) * 0.40;
            sky = mix(sky, vec3(1.0, 0.96, 0.82), moonMask);

            // Distant misty city skyline silhouettes (far soft layer + closer layer)
            float bIdxFar = floor((wp.x + 1.0) * 8.2);
            float bHFar = -0.30 + hash21(vec2(bIdxFar, 3.1)) * 0.40;
            float farCity = step(wp.y, bHFar);
            vec3 farCol = mix(vec3(0.24, 0.15, 0.31), vec3(0.36, 0.21, 0.36), smoothstep(-0.2, -0.9, wp.y));
            sky = mix(sky, farCol, farCity * 0.86);

            float bIdxNear = floor((wp.x + 1.0) * 5.8 + 0.35);
            float bHNear = -0.45 + hash21(vec2(bIdxNear, 7.7)) * 0.42;
            float nearCity = step(wp.y, bHNear);
            if (nearCity > 0.5) {
                vec3 bldgCol = mix(vec3(0.11, 0.07, 0.19), vec3(0.17, 0.10, 0.23), smoothstep(-0.3, -1.0, wp.y));
                // Subtle warm lit apartment windows (varied, softer lo-fi feel)
                vec2 wGrid = vec2((wp.x + 1.0) * 24.0, (wp.y + 1.0) * 20.0);
                vec2 wCell = floor(wGrid);
                vec2 wF = fract(wGrid) - 0.5;
                float lit = step(0.68, hash21(wCell + vec2(4.2, 1.9)));
                float inWin = smoothstep(0.28, 0.18, abs(wF.x)) * smoothstep(0.30, 0.20, abs(wF.y)) * step(wp.y, bHNear - 0.045);
                vec3 litHue = mix(vec3(1.0, 0.78, 0.44), vec3(0.60, 0.90, 0.96), step(0.84, hash21(wCell + 11.0)));
                float wBright = 0.45 + 0.55 * hash21(wCell + vec2(19.7, 3.3));
                bldgCol = mix(bldgCol, litHue * wBright * (0.76 + u_mid * 0.30), lit * inWin * 0.85);
                sky = bldgCol;
            }

            // Warm dusk atmospheric haze rising from city streets
            sky += vec3(0.46, 0.22, 0.24) * smoothstep(-0.20, -1.0, wp.y) * (0.35 + u_mid * 0.18);

            // Dreamy out-of-focus city bokeh orbs hovering across the twilight skyline
            for (int i = 0; i < 12; i++) {
                float fi = float(i);
                vec2 bp = vec2(
                    mix(-0.88, 0.88, fract(fi * 0.381966 + 0.17)) + sin(u_time * 0.25 + fi) * 0.03,
                    mix(-0.86, -0.06, hash21(vec2(fi, 43.7)))
                );
                float br = 0.070 + 0.085 * hash21(vec2(fi, 61.1));
                float bd = length((wp - bp) * vec2(1.0, 0.76));
                float disc = smoothstep(br, br * 0.62, bd) * (0.65 + 0.35 * smoothstep(br * 0.45, br * 0.85, bd));
                float pulse = 0.20 + 0.13 * sin(u_time * 1.5 + fi * 2.3);
                vec3 bCol = (mod(fi, 3.0) < 1.0) ? vec3(1.0, 0.74, 0.36) :
                            (mod(fi, 3.0) < 2.0) ? vec3(1.0, 0.50, 0.62) : vec3(0.42, 0.92, 0.96);
                sky += bCol * disc * pulse * (0.82 + u_treble * 0.46);
            }

            // Delicate diagonal window glass reflection
            float glassSheen = smoothstep(0.18, 0.0, abs((wp.x + wp.y * 0.65) - 0.25)) * 0.07
                             + smoothstep(0.08, 0.0, abs((wp.x + wp.y * 0.65) + 0.35)) * 0.04;
            sky += vec3(0.88, 0.90, 1.0) * glassSheen;

            col = mix(col, sky, cov(dWinInner, aa));
        }

        // Window mullions (crossbars)
        float dMulV = sdBox(p - winCenter, vec2(0.011, winHalf.y));
        float dMulH = sdBox(p - (winCenter + vec2(0.0, -0.025)), vec2(winHalf.x, 0.011));
        vec3 mulCol = vec3(0.24, 0.14, 0.16);
        col = paintShape(col, min(dMulV, dMulH), mulCol, ink, 0.0025, aa);

        // Warm wooden window sill ledge
        float dSill = sdRoundBox(p - (winCenter + vec2(0.0, -winHalf.y - 0.022)), vec2(winHalf.x + 0.055, 0.018), 0.007);
        vec3 sillCol = mix(vec3(0.32, 0.19, 0.16), vec3(0.54, 0.35, 0.23), smoothstep(-0.02, 0.02, p.y - (winCenter.y - winHalf.y - 0.022)));
        col = paintShape(col, dSill, sillCol, ink, 0.0035, aa);
    }

    // --- Cozy Wall Shelf (Upper Right) + Vinyl Sleeves + Potted Trailing Pothos ---
    vec2 shelfPos = vec2(0.48, 0.215);

    // Peeking black vinyl disc sticking out behind front record sleeve
    vec2 peekP = p - (shelfPos + vec2(-0.042, 0.105));
    float dPeekVinyl = sdCircle(peekP, 0.048);
    if (dPeekVinyl < 0.005) {
        vec3 pvCol = vec3(0.09, 0.08, 0.12) + vec3(0.14, 0.12, 0.15) * pow(abs(cos(atan(peekP.y, peekP.x) - 0.5)), 8.0);
        float dPeekLbl = sdCircle(peekP, 0.018);
        pvCol = mix(pvCol, vec3(0.92, 0.54, 0.30), cov(dPeekLbl, aa));
        col = paintShape(col, dPeekVinyl, pvCol, ink, 0.0026, aa);
    }

    // Leaning retro vinyl record sleeves on shelf
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        vec2 rp = p - (shelfPos + vec2(-0.185 + fi * 0.058, 0.078));
        rp = rot2(-0.10 + fi * 0.05) * rp;
        vec2 sz = (i == 2) ? vec2(0.046, 0.068) : vec2(0.022, 0.068);
        float dSleeve = sdRoundBox(rp, sz, 0.0035);
        vec3 sCol = (i == 0) ? vec3(0.76, 0.33, 0.32) :
                    (i == 1) ? vec3(0.24, 0.56, 0.58) : vec3(0.86, 0.62, 0.30);
        if (i == 0) {
            // Retro cream stripe on coral spine
            sCol = mix(sCol, vec3(0.95, 0.88, 0.74), cov(abs(rp.y - 0.022) - 0.008, aa) * 0.8);
        } else if (i == 1) {
            // Subtle warm sunset bars on teal spine
            sCol = mix(sCol, vec3(0.92, 0.68, 0.36), cov(abs(rp.y + 0.015) - 0.010, aa) * 0.75);
        } else {
            // Front-facing mini lo-fi cover art (dusk sunset + moon + horizon)
            vec3 art = mix(vec3(0.86, 0.44, 0.36), vec3(0.26, 0.19, 0.38), smoothstep(-0.04, 0.05, rp.y));
            float sun = cov(sdCircle(rp - vec2(0.0, 0.008), 0.020), aa);
            art = mix(art, vec3(0.98, 0.84, 0.48), sun);
            float hill = cov(rp.y + 0.018 - sin(rp.x * 45.0) * 0.007, aa);
            art = mix(art, vec3(0.18, 0.11, 0.22), hill);
            // Cream border frame on album sleeve
            float inner = cov(sdBox(rp, vec2(0.038, 0.058)), aa);
            sCol = mix(vec3(0.92, 0.85, 0.72), art, inner);
        }
        sCol *= 0.80 + 0.20 * smoothstep(-0.04, 0.04, -rp.x);
        col = paintShape(col, dSleeve, sCol, ink, 0.0028, aa);
    }

    // Terracotta plant pot on right end of shelf
    vec2 potBase = shelfPos + vec2(0.145, 0.066);
    float dPotBody = sdTrapezoid(p - potBase, 0.042, 0.056, 0.054);
    float dPotRim = sdRoundBox(p - (potBase + vec2(0.0, 0.050)), vec2(0.063, 0.014), 0.005);
    vec3 potCol = mix(vec3(0.56, 0.25, 0.18), vec3(0.86, 0.46, 0.29), smoothstep(0.052, -0.052, p.x - potBase.x));
    col = paintShape(col, dPotBody, potCol, ink, 0.003, aa);
    col = paintShape(col, dPotRim, potCol * 1.12, ink, 0.003, aa);

    // Floating wooden shelf plank + brackets
    float dShelf = sdRoundBox(p - shelfPos, vec2(0.280, 0.014), 0.005);
    float dBrkL = sdBox(p - (shelfPos + vec2(-0.195, -0.030)), vec2(0.010, 0.022));
    float dBrkR = sdBox(p - (shelfPos + vec2(0.195, -0.030)), vec2(0.010, 0.022));
    col = paintShape(col, min(dBrkL, dBrkR), vec3(0.20, 0.13, 0.15), ink, 0.0025, aa);
    vec3 shelfCol = mix(vec3(0.30, 0.18, 0.15), vec3(0.54, 0.34, 0.22), smoothstep(-0.014, 0.014, p.y - shelfPos.y));
    col = paintShape(col, dShelf, shelfCol, ink, 0.0034, aa);

    // Lush trailing potted pothos plant with heart/teardrop leaves & subtle vein highlights
    float sway = sin(u_time * 1.05 + u_mid * 0.55) * 0.009;
    // Crown foliage tuft in terracotta pot
    for (int i = 0; i < 7; i++) {
        float fi = float(i);
        vec2 lp = potBase + vec2(-0.052 + fi * 0.018, 0.078 + sin(fi * 1.65) * 0.018);
        vec2 q = rot2(-1.15 + fi * 0.38) * (p - lp);
        float dLeaf = sdLeaf(q, 0.036);
        vec3 leafCol = mix(vec3(0.15, 0.37, 0.24), vec3(0.34, 0.62, 0.34), hash21(vec2(fi, 9.2)));
        float vein = exp(-abs(q.x) * 240.0) * smoothstep(-0.02, 0.02, q.y);
        leafCol += vec3(0.12, 0.18, 0.08) * vein;
        col = paintShape(col, dLeaf, leafCol, ink, 0.0024, aa);
    }
    // Two cascading vine strands draping gracefully down right wall
    for (int strand = 0; strand < 2; strand++) {
        float fs = float(strand);
        vec2 prevPt = potBase + vec2(fs == 0.0 ? 0.044 : -0.018, 0.062);
        for (int k = 1; k <= 6; k++) {
            float fk = float(k);
            vec2 nextPt = potBase + vec2(
                (fs == 0.0 ? 0.066 + fk * 0.017 : -0.022 + fk * 0.007) + sin(fk * 1.1 + fs * 2.0) * 0.018 + sway * fk * 0.25,
                0.065 - fk * (fs == 0.0 ? 0.058 : 0.047)
            );
            float dStem = sdCapsule(p, prevPt, nextPt, 0.0032);
            col = mix(col, vec3(0.15, 0.34, 0.21), cov(dStem, aa));

            float side = mod(fk + fs, 2.0) < 0.5 ? 1.0 : -1.0;
            vec2 leafCenter = mix(prevPt, nextPt, 0.68) + vec2(side * 0.018, -0.006);
            vec2 q = rot2(side * 0.62 - 0.10) * (p - leafCenter);
            float dLeaf = sdLeaf(q, 0.032 - fk * 0.0012);
            vec3 leafCol = mix(vec3(0.15, 0.38, 0.25), vec3(0.36, 0.64, 0.35), 0.45 + 0.55 * (side * 0.5 + 0.5));
            float vein = exp(-abs(q.x) * 260.0) * smoothstep(-0.018, 0.015, q.y);
            leafCol += vec3(0.14, 0.18, 0.07) * vein;
            leafCol += vec3(0.16, 0.11, 0.04) * smoothstep(0.72, 0.46, leafCenter.x);
            col = paintShape(col, dLeaf, leafCol, ink, 0.0022, aa);
            prevPt = nextPt;
        }
    }

    // --- Cozy Warm Fairy String Lights Draped Gracefully Across Upper Wall ---
    float wireY = 0.455 - 0.055 * cos((p.x + 0.05) * 2.05);
    float dWire = abs(p.y - wireY) - 0.0018;
    col = mix(col, vec3(0.11, 0.07, 0.12), cov(dWire, aa) * 0.85);
    for (int i = -4; i <= 4; i++) {
        float bx = float(i) * 0.195 - 0.04;
        float by = 0.455 - 0.055 * cos((bx + 0.05) * 2.05) - 0.013;
        float dBulb = length(p - vec2(bx, by));
        float twinkle = 0.72 + 0.28 * sin(u_time * 2.6 + float(i) * 1.7);
        vec3 bulbHue = (mod(float(i + 8), 2.0) < 0.5) ? vec3(1.0, 0.80, 0.40) : vec3(1.0, 0.62, 0.46);
        col += bulbHue * exp(-dBulb * 26.0) * 0.44 * twinkle * (0.85 + u_treble * 0.55);
        col = mix(col, vec3(1.0, 0.96, 0.82), cov(dBulb - 0.0065, aa));
    }

    return col;
}

// --- Desk Surface (Lowered & enriched for generous cozy framing) ---
vec3 renderDesk(vec2 p, float aa) {
    vec3 ink = vec3(0.14, 0.08, 0.11);

    // Tabletop spans y in [-0.400, -0.175], front wooden lip [-0.442, -0.400], dark cozy apron < -0.442
    float grain = sin(p.y * 150.0 + vnoise2(p * vec2(5.5, 34.0)) * 4.8) * 0.5 + 0.5;
    float plankLine = exp(-abs(p.y + 0.295) * 280.0) * 0.14;
    vec3 woodTop = mix(vec3(0.32, 0.19, 0.13), vec3(0.45, 0.28, 0.18), grain * 0.45 + smoothstep(-0.40, -0.175, p.y) * 0.42);
    woodTop *= (1.0 - plankLine);

    // Rich golden pool of desk lamp light across wood tabletop
    float lampPool = exp(-length((p - vec2(-0.26, -0.265)) * vec2(1.30, 3.0)) * 2.0);
    woodTop += vec3(0.52, 0.34, 0.12) * lampPool * (0.88 + u_bass * 0.22 + u_mid * 0.16);

    // Warm amber + cyan VU equalizer reflection spilling onto wood right in front of turntable
    float vuPool = exp(-length((p - vec2(0.37, -0.325)) * vec2(3.2, 9.5)) * 1.35);
    float vuEnergy = (u_spectrum[3] + u_spectrum[9] + u_spectrum[16]) * 0.33;
    vec3 vuBounce = mix(vec3(1.0, 0.60, 0.18), vec3(0.24, 0.90, 0.92), smoothstep(0.20, 0.54, p.x));
    woodTop += vuBounce * vuPool * (0.20 + vuEnergy * 0.38);

    // Soft ambient occlusion contact shadows grounding every object on the desk
    float shHam = exp(-length((p - vec2(-0.175, -0.282)) * vec2(4.5, 19.0)) * 1.45);
    float shMug = exp(-length((p - vec2(-0.505, -0.286)) * vec2(10.5, 24.0)) * 1.35);
    float shLamp = exp(-length((p - vec2(-0.700, -0.294)) * vec2(8.5, 24.0)) * 1.35);
    float shTurn = exp(-length((p - vec2(0.385, -0.292)) * vec2(2.6, 15.0)) * 1.45);
    float shadow = clamp(shHam * 0.64 + shMug * 0.56 + shLamp * 0.60 + shTurn * 0.64, 0.0, 0.74);
    woodTop *= (1.0 - shadow);

    // Cute woven cork coaster resting underneath the ceramic mug
    float dCoaster = sdEllipse(p - vec2(-0.505, -0.284), vec2(0.064, 0.017));
    vec3 corkCol = mix(vec3(0.56, 0.38, 0.22), vec3(0.74, 0.54, 0.33), vnoise2(p * 120.0));
    woodTop = paintShape(woodTop, dCoaster, corkCol, ink, 0.0026, aa);

    // Front bevel lip of wooden desk
    vec3 woodFront = mix(vec3(0.20, 0.11, 0.09), vec3(0.30, 0.18, 0.13), grain * 0.5);
    woodFront += vec3(0.22, 0.14, 0.05) * lampPool * 0.65;
    float bevel = exp(-abs(p.y + 0.400) * 210.0);
    woodFront += vec3(0.38, 0.26, 0.14) * bevel;

    // Warm dark under-desk shadow space (compact at very bottom)
    vec3 underDesk = mix(vec3(0.07, 0.04, 0.08), vec3(0.11, 0.06, 0.10), smoothstep(-0.50, -0.44, p.y));

    vec3 col = mix(underDesk, woodFront, smoothstep(-0.442 - aa, -0.442 + aa, p.y));
    col = mix(col, woodTop, smoothstep(-0.400 - aa, -0.400 + aa, p.y));
    float topLine = exp(-abs(p.y + 0.175) * 260.0);
    col = mix(col, ink, topLine * 0.65);

    return col;
}

// --- Steaming Ceramic Mug ---
vec3 renderMug(vec2 p, vec3 bg, float aa, bool overlay, bool lumaKey) {
    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.29, 0.22, 0.24) : vec3(0.15, 0.08, 0.10);
    vec2 mp = p - vec2(-0.505, -0.232);

    // Animated curling steam wisps rising above the mug (u_mid drives swirl & rise)
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float sy = mp.y - 0.056;
        if (sy > -0.01 && sy < 0.23) {
            float phase = u_time * (1.35 + fi * 0.24) + u_audioTime * 0.42 + fi * 2.1;
            float wave = sin(sy * 29.0 - phase) * (0.011 + sy * 0.082) * (0.85 + u_mid * 0.45);
            float cx = (fi - 1.0) * 0.017 + wave;
            float dist = abs(mp.x - cx);
            float fade = smoothstep(0.0, 0.032, sy) * smoothstep(0.22, 0.06, sy);
            vec3 steamCol = mix(vec3(0.96, 0.90, 0.84), vec3(1.0, 0.86, 0.58), 0.55);
            if (lumaKey) {
                // Taper width smoothly to zero as steam rises so color stays bright cream with zero dark fade
                float halfW = 0.0068 * fade;
                float wispCore = smoothstep(halfW + aa * 1.1, max(halfW - aa * 0.8, 0.0), dist) * step(0.0012, halfW);
                col = mix(col, steamCol, wispCore);
            } else {
                float wisp = exp(-dist * (100.0 - sy * 165.0)) * fade;
                col += steamCol * wisp * (0.30 + u_mid * 0.22);
            }
        }
    }

    // C-handle on left side
    float dHandle = abs(sdCircle(mp - vec2(-0.044, 0.002), 0.025)) - 0.0075;
    dHandle = max(dHandle, mp.x + 0.035);
    vec3 mugGlaze = vec3(0.26, 0.56, 0.56);
    col = paintShape(col, dHandle, ensureLumaOpaque(mugGlaze * 0.88, lumaKey), ink, 0.0028, aa);

    // Mug body (cozy sage-teal glazed stoneware with cream band)
    float dMug = sdRoundBox(mp, vec2(0.046, 0.051), 0.012);
    float lightX = smoothstep(0.048, -0.042, mp.x);
    vec3 mugCol = mix(vec3(0.18, 0.39, 0.42), vec3(0.38, 0.74, 0.70), lightX);
    mugCol += vec3(0.38, 0.26, 0.10) * smoothstep(0.01, -0.046, mp.x) * smoothstep(-0.04, 0.04, mp.y);
    float band = smoothstep(0.002, -0.002, abs(mp.y + 0.004) - 0.012);
    mugCol = mix(mugCol, mix(vec3(0.78, 0.70, 0.58), vec3(0.99, 0.92, 0.80), lightX), band * 0.88);
    float spec = smoothstep(0.012, 0.002, length((mp - vec2(-0.025, 0.012)) * vec2(1.4, 0.55)));
    mugCol += vec3(0.45, 0.42, 0.36) * spec;
    col = paintShape(col, dMug, ensureLumaOpaque(mugCol, lumaKey), ink, 0.0032, aa);

    // Ceramic rim & coffee top
    float dRim = sdEllipse(mp - vec2(0.0, 0.045), vec2(0.046, 0.012));
    col = paintShape(col, dRim, vec3(0.94, 0.88, 0.78), ink, 0.0025, aa);
    float dCoffee = sdEllipse(mp - vec2(0.0, 0.044), vec2(0.038, 0.008));
    col = mix(col, ensureLumaOpaque(vec3(0.30, 0.15, 0.09), lumaKey), cov(dCoffee, aa));

    return col;
}

// --- Cute Chubby Lo-Fi Hamster + Oversized Glowing Headphones ---
vec3 renderHamster(vec2 p, vec3 bg, float aa, bool overlay, bool lumaKey) {
    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.30, 0.18, 0.18) : vec3(0.18, 0.09, 0.10);

    // Relaxed lo-fi head bob & squash-and-stretch
    float beatPhase = u_audioTime * PI * 1.45;
    float bobWave = sin(beatPhase);
    float headNod = bobWave * 0.010 - u_bass * 0.014 - u_drum * 0.011;
    float headTilt = sin(beatPhase * 0.5) * 0.062 + cos(beatPhase) * 0.016 * u_bass;
    float squash = 1.0 - (u_bass * 0.038 + u_drum * 0.030 + max(0.0, -bobWave) * 0.020);

    vec2 hamOrigin = vec2(-0.175, -0.285);
    vec2 hp = p - hamOrigin;

    vec2 headPivot = vec2(0.0, 0.258 + headNod);
    vec2 h = rot2(headTilt) * (hp - headPivot);

    // Warm golden-amber pulsing sonic bass arcs radiating outside headphones
    float bassPulse = clamp(u_bass * 0.88 + u_drum * 0.55, 0.0, 1.35);
    for (int side = -1; side <= 1; side += 2) {
        float fs = float(side);
        vec2 earOut = h - vec2(fs * 0.184, -0.012);
        vec2 wp = rot2(fs * -PI * 0.5) * earOut;
        for (int r = 0; r < 2; r++) {
            float fr = float(r);
            float tRip = fract(u_audioTime * 0.82 + fr * 0.5);
            float rad = 0.028 + fr * 0.025 + tRip * 0.028;
            float dRip = sdArc(wp, vec2(sin(0.82), cos(0.82)), rad, 0.0028);
            float fade = (1.0 - tRip) * bassPulse;
            vec3 ripCol = mix(vec3(1.0, 0.72, 0.28), vec3(0.38, 0.94, 0.92), fr * 0.45);
            if (lumaKey) {
                // Taper arc thickness smoothly to zero as it expands so it stays bright gold with zero olive fade
                float thick = 0.0036 * clamp(fade, 0.0, 1.0);
                float dTap = sdArc(wp, vec2(sin(0.82), cos(0.82)), rad, thick);
                col = mix(col, min(ripCol * 1.15, vec3(1.0)), cov(dTap, aa * 1.1) * step(0.0010, thick));
            } else {
                col += ripCol * exp(-max(dRip, 0.0) * 145.0) * fade * 0.58;
            }
        }
    }

    // --- 1. Chunky Retro Headband Arch (passes neatly behind ears) ---
    vec2 bandP = h - vec2(0.0, 0.002);
    float dBandOuter = sdArc(bandP, vec2(sin(1.46), cos(1.46)), 0.165, 0.019);
    float dBandPad = sdArc(bandP, vec2(sin(1.30), cos(1.30)), 0.150, 0.009);
    float bandLight = smoothstep(0.15, -0.13, bandP.x) * 0.6 + smoothstep(0.04, 0.18, bandP.y) * 0.4;
    vec3 bandCol = mix(vec3(0.24, 0.32, 0.40), vec3(0.48, 0.59, 0.68), bandLight);
    bandCol += vec3(0.40, 0.28, 0.12) * smoothstep(0.0, -0.14, bandP.x) * smoothstep(0.08, 0.18, bandP.y);
    col = paintShape(col, dBandOuter, ensureLumaOpaque(bandCol, lumaKey), ink, 0.0035, aa);
    col = paintShape(col, dBandPad, ensureLumaOpaque(vec3(0.24, 0.15, 0.16), lumaKey), ink, 0.002, aa);

    // --- 2. Chubby Sitting Torso & Cute Round Tail ---
    vec2 bp = vec2(hp.x * sqrt(squash), hp.y / squash);

    // Cute stubby fluffy hamster tail peeking on lower-left
    float dTail = sdCircle(bp - vec2(-0.146, 0.058), 0.029);
    vec3 tailCol = mix(vec3(0.76, 0.50, 0.30), vec3(0.96, 0.80, 0.58), smoothstep(0.02, -0.02, bp.x + 0.146));
    col = paintShape(col, dTail, tailCol, ink, 0.0032, aa);

    // Plump sitting mochi-pear body with softly cushioned flat bottom
    float dLower = sdEllipse(bp - vec2(0.0, 0.098), vec2(0.158, 0.112));
    float dUpper = sdEllipse(bp - vec2(0.0, 0.175), vec2(0.124, 0.095));
    float dBody = smin(dLower, dUpper, 0.042);
    dBody = smax(dBody, -(bp.y - 0.004), 0.024);

    // Plush smooth 3D dome fur shading (eliminates any 2D normal pinch at belly center!)
    vec2 bRel = (bp - vec2(0.0, 0.115)) / vec2(0.165, 0.135);
    vec3 bodyN = normalize(vec3(bRel, sqrt(max(0.22, 1.0 - dot(bRel, bRel)))));
    float bodyDiff = clamp(dot(bodyN, normalize(vec3(-0.56, 0.62, 0.55))) * 0.5 + 0.5, 0.0, 1.0);
    vec3 furShadow = vec3(0.55, 0.30, 0.17);
    vec3 furMid = vec3(0.82, 0.52, 0.27);
    vec3 furLight = vec3(0.96, 0.72, 0.42);
    vec3 bodyCol = mix(furShadow, furMid, smoothstep(0.18, 0.64, bodyDiff));
    bodyCol = mix(bodyCol, furLight, smoothstep(0.62, 0.96, bodyDiff));

    // Fluffy creamy-white belly oval
    float dBelly = sdEllipse(bp - vec2(0.005, 0.094), vec2(0.094, 0.082));
    float bellyMask = smoothstep(0.018, -0.018, dBelly);
    vec3 bellyCol = mix(vec3(0.84, 0.75, 0.64), vec3(1.0, 0.96, 0.88), bodyDiff * 0.65 + 0.35);
    bodyCol = mix(bodyCol, bellyCol, bellyMask);

    // Cozy soft chin shadow cast onto upper belly
    float neckShadow = exp(-length((bp - vec2(0.0, 0.188)) * vec2(7.5, 20.0)));
    bodyCol *= (1.0 - neckShadow * 0.28);

    // Warm golden rim light along left side facing desk lamp
    float bodyRim = smoothstep(-0.022, -0.002, dBody) * smoothstep(0.04, -0.14, bp.x);
    bodyCol += vec3(0.28, 0.19, 0.07) * bodyRim;

    col = paintShape(col, dBody, bodyCol, ink, 0.0038, aa);

    // --- 3. Rounded Cute Hamster Ears (100% clear & perky in front of headband!) ---
    float earWiggle = sin(beatPhase + 0.4) * 0.048;
    for (int side = -1; side <= 1; side += 2) {
        float fs = float(side);
        vec2 earPos = vec2(fs * 0.093, 0.107);
        vec2 ep = rot2(fs * (-0.36 + earWiggle)) * (h - earPos);
        float dEar = sdEllipse(ep, vec2(0.043, 0.049));
        float dInnerEar = sdEllipse(ep - vec2(0.0, -0.005), vec2(0.025, 0.030));

        vec3 earFur = mix(vec3(0.64, 0.37, 0.20), vec3(0.90, 0.62, 0.34), smoothstep(0.04, -0.04, ep.x * fs + ep.y * 0.4));
        if (side < 0) earFur += vec3(0.12, 0.08, 0.03);
        vec3 innerPink = mix(vec3(0.88, 0.48, 0.50), vec3(0.98, 0.68, 0.66), smoothstep(-0.03, 0.03, ep.y));

        vec3 earCol = mix(earFur, innerPink, smoothstep(0.006, -0.006, dInnerEar));
        col = paintShape(col, dEar, earCol, ink, 0.0034, aa);
    }

    // --- 4. Chubby-Cheeked Round Hamster Head ---
    float dCranium = sdEllipse(h - vec2(0.0, 0.026), vec2(0.125, 0.108));
    float dCheekL = sdEllipse(h - vec2(-0.070, -0.026), vec2(0.085, 0.066));
    float dCheekR = sdEllipse(h - vec2(0.070, -0.026), vec2(0.085, 0.066));
    float dHead = smin(dCranium, min(dCheekL, dCheekR), 0.036);
    // Cute little crown hair tufts
    float dTuft1 = sdEllipse(rot2(0.35) * (h - vec2(-0.012, 0.132)), vec2(0.020, 0.012));
    float dTuft2 = sdEllipse(rot2(-0.25) * (h - vec2(0.012, 0.130)), vec2(0.017, 0.010));
    dHead = smin(dHead, min(dTuft1, dTuft2), 0.010);

    // Plush smooth 3D dome head shading (rich golden-honey fur with cozy lamp falloff)
    vec2 hRel = (h - vec2(0.0, 0.008)) / vec2(0.145, 0.125);
    vec3 headN = normalize(vec3(hRel, sqrt(max(0.24, 1.0 - dot(hRel, hRel)))));
    float headDiff = clamp(dot(headN, normalize(vec3(-0.52, 0.64, 0.56))) * 0.5 + 0.5, 0.0, 1.0);
    vec3 headFur = mix(vec3(0.62, 0.35, 0.19), vec3(0.86, 0.56, 0.30), smoothstep(0.16, 0.60, headDiff));
    headFur = mix(headFur, vec3(0.96, 0.74, 0.44), smoothstep(0.60, 0.96, headDiff));

    // Classic Syrian golden hamster cream-white cheek & muzzle fur markings
    float dMaskL = sdEllipse(h - vec2(-0.064, -0.032), vec2(0.074, 0.053));
    float dMaskR = sdEllipse(h - vec2(0.064, -0.032), vec2(0.074, 0.053));
    float dMuzzle = sdEllipse(h - vec2(0.0, -0.027), vec2(0.055, 0.044));
    float dFaceMask = smin(smin(dMaskL, dMaskR, 0.028), dMuzzle, 0.025);
    float faceMask = smoothstep(0.015, -0.014, dFaceMask);
    vec3 creamFur = mix(vec3(0.87, 0.78, 0.67), vec3(0.99, 0.94, 0.86), headDiff * 0.6 + 0.4);
    vec3 headCol = mix(headFur, creamFur, faceMask);

    // Soft pale golden-cream eyebrow dots above eyes
    float dBrowL = sdEllipse(rot2(0.18) * (h - vec2(-0.047, 0.047)), vec2(0.017, 0.0095));
    float dBrowR = sdEllipse(rot2(-0.18) * (h - vec2(0.047, 0.047)), vec2(0.017, 0.0095));
    headCol = mix(headCol, creamFur * 0.98, smoothstep(0.008, -0.006, min(dBrowL, dBrowR)) * 0.55);

    // Clearly visible, super cute rosy coral-pink cheeks (warming slightly on u_bass!)
    float dBlushL = length((h - vec2(-0.078, -0.013)) * vec2(0.95, 1.48));
    float dBlushR = length((h - vec2(0.078, -0.013)) * vec2(0.95, 1.48));
    float blush = exp(-dBlushL * dBlushL * 680.0) + exp(-dBlushR * dBlushR * 680.0);
    vec3 blushCol = mix(vec3(0.98, 0.40, 0.45), vec3(1.0, 0.36, 0.50), u_bass * 0.45);
    headCol = mix(headCol, blushCol, clamp(blush * (0.72 + u_bass * 0.16), 0.0, 0.82));

    // Gentle chin underside shading for 3D plush volume
    headCol *= 1.0 - smoothstep(-0.052, -0.095, h.y) * 0.16;

    // Warm lamp rim light on upper-left cheek/forehead
    float headRim = smoothstep(-0.020, -0.002, dHead) * smoothstep(0.04, -0.12, h.x) * smoothstep(-0.05, 0.10, h.y);
    headCol += vec3(0.28, 0.19, 0.07) * headRim;

    // Warm golden glow spilling from headphones onto outer cheeks
    float cupSpill = exp(-length((h - vec2(-0.145, -0.012)) * vec2(9.0, 6.0)))
                   + exp(-length((h - vec2(0.145, -0.012)) * vec2(9.0, 6.0)));
    headCol += vec3(1.0, 0.62, 0.22) * cupSpill * (0.14 + u_bass * 0.22);

    col = paintShape(col, dHead, headCol, ink, 0.0038, aa);

    // --- 5. Blissful Expressive Hamster Face ---
    vec3 faceInk = vec3(0.20, 0.10, 0.11);

    // Happy blissful closed eyes (^ ^) with delicate outer lashes
    for (int side = -1; side <= 1; side += 2) {
        float fs = float(side);
        vec2 ep = h - vec2(fs * 0.048, -0.001);
        float dEye = sdArc(ep, vec2(sin(0.98), cos(0.98)), 0.023, 0.0040);
        vec2 lashA = vec2(fs * 0.019, 0.012);
        vec2 lashB = vec2(fs * 0.028, 0.0155);
        float dLash = sdCapsule(ep, lashA, lashB, 0.0022);
        col = mix(col, faceInk, cov(min(dEye, dLash), aa));
    }

    // Tiny twitching pink button nose with glossy highlight
    float noseTwitch = sin(u_time * 8.5 + sin(u_time * 2.1)) * 0.0016;
    vec2 np = h - vec2(0.0, -0.014 + noseTwitch);
    float dNose = sdEllipse(np, vec2(0.014, 0.0095));
    vec3 noseCol = vec3(0.96, 0.45, 0.52);
    float noseSpec = cov(sdCircle(np - vec2(-0.004, 0.003), 0.0032), aa);
    noseCol = mix(noseCol, vec3(1.0, 0.92, 0.94), noseSpec * 0.85);
    col = paintShape(col, dNose, noseCol, faceInk, 0.0020, aa);

    // Adorable ':3' hamster smile
    vec2 smL = h - vec2(-0.013, -0.022);
    vec2 smR = h - vec2(0.013, -0.022);
    float dSmileL = sdArc(vec2(smL.x, -smL.y), vec2(sin(1.18), cos(1.18)), 0.013, 0.0027);
    float dSmileR = sdArc(vec2(smR.x, -smR.y), vec2(sin(1.18), cos(1.18)), 0.013, 0.0027);
    float dPhiltrum = sdCapsule(h, vec2(0.0, -0.022 + noseTwitch), vec2(0.0, -0.031), 0.0021);
    col = mix(col, faceInk, cov(min(min(dSmileL, dSmileR), dPhiltrum), aa));

    // Delicate gently curved cheek whiskers
    float dWhisk = 1e5;
    for (int side = -1; side <= 1; side += 2) {
        float fs = float(side);
        dWhisk = min(dWhisk, sdCapsule(h, vec2(fs * 0.072, -0.019), vec2(fs * 0.121, -0.010), 0.0016));
        dWhisk = min(dWhisk, sdCapsule(h, vec2(fs * 0.074, -0.028), vec2(fs * 0.125, -0.027), 0.0016));
        dWhisk = min(dWhisk, sdCapsule(h, vec2(fs * 0.070, -0.037), vec2(fs * 0.117, -0.044), 0.0016));
    }
    col = mix(col, vec3(0.32, 0.19, 0.17), cov(dWhisk, aa) * 0.78);

    // --- 6. Oversized Chunky Retro Headphones with Warm Amber-Gold Bass Glow ---
    for (int side = -1; side <= 1; side += 2) {
        float fs = float(side);
        vec2 cp = rot2(fs * -0.10) * (h - vec2(fs * 0.148, -0.012));

        // Plush dark ear cushion hugging cheeks
        float dPad = sdRoundBox(cp - vec2(-fs * 0.015, 0.0), vec2(0.022, 0.056), 0.016);
        vec3 padCol = mix(vec3(0.20, 0.13, 0.17), vec3(0.32, 0.23, 0.26), smoothstep(0.05, -0.04, cp.y));
        col = paintShape(col, dPad, ensureLumaOpaque(padCol, lumaKey), ink, 0.0030, aa);

        // Brushed brass hinge cap
        float dCap = sdRoundBox(cp - vec2(fs * 0.010, 0.064), vec2(0.014, 0.012), 0.005);
        col = paintShape(col, dCap, vec3(0.82, 0.64, 0.34), ink, 0.0025, aa);

        // Chunky sculpted retro slate-teal outer ear-cup housing
        float dCup = sdRoundBox(cp - vec2(fs * 0.014, 0.0), vec2(0.031, 0.062), 0.023);
        float cupShade = smoothstep(0.035, -0.035, cp.x * fs) * 0.45 + smoothstep(-0.06, 0.06, cp.y) * 0.55;
        vec3 cupCol = mix(vec3(0.22, 0.30, 0.39), vec3(0.46, 0.59, 0.68), cupShade);
        // Subtle warm bevel rim on housing
        cupCol += vec3(0.18, 0.13, 0.06) * smoothstep(-0.010, -0.001, dCup);
        col = paintShape(col, dCup, ensureLumaOpaque(cupCol, lumaKey), ink, 0.0034, aa);

        // Recessed dark metallic trim ring + warm amber-gold glowing bass LED oval!
        vec2 ledP = cp - vec2(fs * 0.020, 0.0);
        float dTrim = sdRoundBox(ledP, vec2(0.014, 0.042), 0.011);
        col = paintShape(col, dTrim, ensureLumaOpaque(vec3(0.18, 0.16, 0.22), lumaKey), ink, 0.0018, aa);

        float dLedRing = abs(sdRoundBox(ledP, vec2(0.0095, 0.034), 0.008)) - 0.0032;
        float dLedCore = sdRoundBox(ledP, vec2(0.006, 0.026), 0.005);
        // Warm amber-gold glow that shifts gently toward warm sunset coral/peach on bass & drum peaks!
        vec3 ledGlowCol = mix(vec3(1.0, 0.68, 0.22), vec3(1.0, 0.48, 0.36), clamp(u_drum * 0.45, 0.0, 0.6));
        float bassBoost = 0.72 + u_bass * 0.55 + u_drum * 0.30;
        if (!lumaKey) {
            col += ledGlowCol * exp(-max(dLedRing, 0.0) * 44.0) * (0.28 + u_bass * 0.35);
        }
        col = mix(col, ledGlowCol * (0.55 + u_bass * 0.30), cov(dLedCore, aa));
        col = mix(col, min(ledGlowCol * bassBoost + vec3(0.16, 0.12, 0.04), vec3(1.0)), cov(dLedRing, aa));
    }

    // --- 7. Cute Little Paws Tapping Gently Near the Desk ---
    float tapL = max(0.0, sin(beatPhase)) * (0.008 + u_drum * 0.012 + u_bass * 0.006);
    float tapR = max(0.0, -sin(beatPhase)) * (0.008 + u_drum * 0.012 + u_bass * 0.006);
    for (int side = -1; side <= 1; side += 2) {
        float fs = float(side);
        float tap = (side < 0) ? tapL : tapR;
        vec2 pp = rot2(fs * -0.14) * (hp - vec2(fs * 0.068, 0.030 + tap));

        float dPaw = sdEllipse(pp, vec2(0.031, 0.020));
        float dT1 = sdCircle(pp - vec2(-0.013, -0.014), 0.0085);
        float dT2 = sdCircle(pp - vec2(0.0, -0.016), 0.009);
        float dT3 = sdCircle(pp - vec2(0.013, -0.014), 0.0085);
        dPaw = smin(dPaw, min(min(dT1, dT2), dT3), 0.006);

        vec3 pawCol = mix(vec3(0.92, 0.64, 0.58), vec3(1.0, 0.84, 0.78), smoothstep(-0.02, 0.02, pp.y));
        col = paintShape(col, dPaw, pawCol, ink, 0.0030, aa);
    }

    return col;
}

// --- Spinning Vinyl Record Player + Articulated Tonearm + 24-Bar VU Equalizer ---
vec3 renderTurntable(vec2 p, vec3 bg, float aa, bool overlay, bool lumaKey) {
    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.28, 0.20, 0.22) : vec3(0.14, 0.08, 0.11);
    vec2 tp = p - vec2(0.385, -0.202);

    // Rubber isolator feet under plinth
    float dFootL = sdRoundBox(tp - vec2(-0.230, -0.098), vec2(0.028, 0.012), 0.005);
    float dFootR = sdRoundBox(tp - vec2(0.230, -0.098), vec2(0.028, 0.012), 0.005);
    col = paintShape(col, min(dFootL, dFootR), ensureLumaOpaque(vec3(0.22, 0.18, 0.21), lumaKey), ink, 0.0025, aa);

    // --- 1. Wooden Plinth Front Face + Perspective Top Deck ---
    float dFront = sdRoundBox(tp - vec2(0.0, -0.048), vec2(0.288, 0.046), 0.008);
    float dTop = sdTrapezoid(tp - vec2(0.0, 0.088), 0.288, 0.244, 0.092) - 0.008;

    float fGrain = sin(tp.y * 190.0 + vnoise2(tp * vec2(12.0, 40.0)) * 3.5) * 0.5 + 0.5;
    vec3 woodFront = mix(vec3(0.30, 0.16, 0.11), vec3(0.45, 0.25, 0.16), fGrain * 0.65);
    woodFront += vec3(0.18, 0.11, 0.04) * smoothstep(0.14, -0.28, tp.x);
    col = paintShape(col, dFront, ensureLumaOpaque(woodFront, lumaKey), ink, 0.0034, aa);

    float tGrain = sin(tp.y * 140.0 + vnoise2(tp * vec2(8.0, 32.0)) * 3.0) * 0.5 + 0.5;
    vec3 woodTop = mix(vec3(0.40, 0.23, 0.15), vec3(0.60, 0.37, 0.22), tGrain * 0.5 + smoothstep(0.24, -0.26, tp.x) * 0.5);
    float bevel = exp(-abs(tp.y + 0.004) * 240.0) * step(abs(tp.x), 0.282);
    woodTop += vec3(0.35, 0.24, 0.12) * bevel;
    col = paintShape(col, dTop, ensureLumaOpaque(woodTop, lumaKey), ink, 0.0034, aa);

    // Brushed charcoal-slate inset deck plate
    float dPlate = sdTrapezoid(tp - vec2(0.0, 0.088), 0.264, 0.226, 0.078) - 0.005;
    vec3 plateCol = mix(vec3(0.15, 0.14, 0.20), vec3(0.26, 0.23, 0.29), smoothstep(0.22, -0.22, tp.x));
    col = paintShape(col, dPlate, ensureLumaOpaque(plateCol, lumaKey), ink, 0.0022, aa);

    // --- 2. Front Amp Panel: Glowing 24-Bar Warm Amber/Cyan VU Equalizer ---
    float dBezel = sdRoundBox(tp - vec2(-0.036, -0.049), vec2(0.219, 0.030), 0.005);
    col = paintShape(col, dBezel, ensureLumaOpaque(vec3(0.09, 0.08, 0.13), lumaKey), ink, 0.0022, aa);

    vec2 vuMin = vec2(-0.242, -0.072);
    vec2 vuMax = vec2(0.170, -0.026);
    vec2 vuUV = (tp - vuMin) / (vuMax - vuMin);
    if (vuUV.x >= -0.02 && vuUV.x <= 1.02 && vuUV.y >= -0.10 && vuUV.y <= 1.10) {
        float colF = clamp(vuUV.x, 0.0, 0.9999) * 24.0;
        int idx = int(floor(colF));
        float cellX = fract(colF);
        float barVal = clamp(0.14 + u_spectrum[idx] * 0.92, 0.08, 1.0);

        float inX = step(0.0, vuUV.x) * step(vuUV.x, 1.0);
        float inY = step(0.0, vuUV.y) * step(vuUV.y, 1.0);
        float segY = fract(vuUV.y * 7.0);
        float segBox = step(0.16, cellX) * step(cellX, 0.84) * step(0.18, segY) * step(segY, 0.86);

        vec3 barHue = mix(vec3(1.0, 0.68, 0.16), vec3(1.0, 0.44, 0.34), smoothstep(0.15, 0.60, vuUV.y));
        barHue = mix(barHue, vec3(0.22, 0.97, 0.93), smoothstep(0.60, 0.90, vuUV.y));

        if (inX > 0.5 && inY > 0.5) {
            float lit = step(vuUV.y, barVal);
            col = mix(col, ensureLumaOpaque(vec3(0.18, 0.14, 0.18), lumaKey), segBox * (1.0 - lit) * 0.72);
            // Bright LED brick + subtle peak top-segment boost
            float isTopLit = step(barVal - 0.145, vuUV.y) * lit;
            col = mix(col, barHue * (1.16 + isTopLit * 0.25), segBox * lit);
            // Subtle diagonal glass glare across VU window
            float vuGlass = smoothstep(0.08, 0.0, abs(vuUV.x * 0.55 - vuUV.y * 0.25 - 0.20));
            col += vec3(0.12, 0.12, 0.15) * vuGlass;
        }
        if (!lumaKey) {
            float distToBar = max(0.0, vuUV.y - barVal);
            col += barHue * exp(-distToBar * 6.5) * exp(-abs(vuUV.x - clamp(vuUV.x, 0.0, 1.0)) * 28.0) * 0.22 * barVal;
        }
    }

    // Two brushed brass knobs & glowing cyan-amber pilot LED
    vec2 k1 = tp - vec2(0.214, -0.049);
    vec2 k2 = tp - vec2(0.253, -0.049);
    float dK1 = sdCircle(k1, 0.015);
    float dK2 = sdCircle(k2, 0.012);
    vec3 brass = vec3(0.86, 0.68, 0.36);
    col = paintShape(col, dK1, mix(brass * 0.6, brass * 1.15, smoothstep(0.014, -0.014, k1.x - k1.y)), ink, 0.0022, aa);
    col = paintShape(col, dK2, mix(brass * 0.6, brass * 1.15, smoothstep(0.011, -0.011, k2.x - k2.y)), ink, 0.0022, aa);
    col = mix(col, ink, cov(sdCapsule(k1, vec2(0.0, 0.003), vec2(-0.006, 0.010), 0.0018), aa));
    col = mix(col, ink, cov(sdCapsule(k2, vec2(0.0, 0.002), vec2(0.005, 0.008), 0.0016), aa));

    float dPwr = length(tp - vec2(0.233, -0.025));
    if (!lumaKey) col += vec3(0.32, 0.96, 0.90) * exp(-dPwr * 120.0) * (0.65 + u_bass * 0.35);
    col = mix(col, vec3(0.75, 1.0, 0.98), cov(dPwr - 0.0038, aa));

    // --- 3. Spinning Black Vinyl Platter + Grooves + Iridescent Sheen + Rotating Label ---
    vec2 recCenter = vec2(-0.048, 0.090);
    vec2 rp = tp - recCenter;
    float tiltY = 0.38;

    // Soft cast shadow underneath platter rim on brushed deck plate
    float dPlatSh = sdEllipse(rp - vec2(0.006, -0.015), vec2(0.192, 0.192 * tiltY));
    if (!lumaKey) col *= (1.0 - cov(dPlatSh, aa * 4.0) * 0.45);

    // Machined silver platter rim with spinning strobe dots
    vec2 rimP = rp - vec2(0.0, -0.009);
    float dPlatter = sdEllipse(rimP, vec2(0.186, 0.186 * tiltY));
    vec3 silverCol = mix(vec3(0.46, 0.47, 0.54), vec3(0.90, 0.88, 0.84), 0.5 + 0.5 * cos(rimP.x * 16.0 - 0.8));
    float strobe = smoothstep(0.4, 0.7, sin(rimP.x * 135.0 + u_audioTime * 14.0)) * step(rimP.y, -0.02);
    silverCol = mix(silverCol, vec3(0.24, 0.24, 0.28), strobe * 0.55);
    col = paintShape(col, dPlatter, ensureLumaOpaque(silverCol, lumaKey), ink, 0.0026, aa);

    // Circular vinyl space
    vec2 discP = vec2(rp.x, rp.y / tiltY);
    float r = length(discP);
    float dVinyl = (r - 0.180) * tiltY;

    if (dVinyl < aa * 3.0) {
        float ang = atan(discP.y, discP.x);
        float spin = u_audioTime * 2.15 + u_time * 0.65;
        float spinAng = ang + spin;

        vec3 vinylCol = lumaKey ? vec3(0.24, 0.22, 0.295) : vec3(0.072, 0.065, 0.092);

        // Concentric micro-grooves + track separation bands
        float inGrooves = smoothstep(0.068, 0.078, r) * smoothstep(0.178, 0.168, r);
        float grooves = 0.5 + 0.5 * sin(r * 315.0 + sin(spinAng * 2.0) * 0.45);
        float trackBands = smoothstep(0.92, 0.98, sin(r * 62.0));
        vinylCol += vec3(0.048, 0.043, 0.058) * grooves * inGrooves;
        vinylCol += vec3(0.036, 0.032, 0.048) * trackBands * inGrooves;

        // Anisotropic bow-tie specular highlight + iridescent diffraction shimmer
        float lobe1 = pow(abs(cos(ang - 0.58)), 6.0);
        float lobeSharp = pow(abs(cos(ang - 0.58)), 22.0);
        float lobe2 = pow(abs(cos(ang + 1.05)), 12.0) * 0.35;
        vec3 irid = 0.55 + 0.45 * cos(r * 46.0 - spin * 1.4 + ang * 2.0 + vec3(0.0, 2.09, 4.18));
        vec3 warmSpec = mix(vec3(1.0, 0.84, 0.58), irid, 0.44 + u_treble * 0.24);

        vinylCol += warmSpec * lobe1 * inGrooves * (0.30 + grooves * 0.20 + u_treble * 0.14);
        vinylCol += vec3(1.0, 0.94, 0.80) * lobeSharp * inGrooves * (0.34 + u_treble * 0.22);
        vinylCol += vec3(0.45, 0.78, 0.98) * lobe2 * inGrooves * 0.25;

        float edgeGlint = smoothstep(0.168, 0.179, r);
        vinylCol += vec3(0.24, 0.20, 0.22) * edgeGlint * (0.4 + 0.6 * lobe1);

        // Rotating colorful center record label
        if (r < 0.070) {
            float labelMask = smoothstep(0.068, 0.064, r);
            float halfSplit = smoothstep(-0.08, 0.08, sin(spinAng));
            vec3 lblCol = mix(vec3(0.95, 0.42, 0.30), vec3(0.98, 0.74, 0.28), halfSplit);
            float wedge = smoothstep(0.74, 0.82, cos(spinAng - 0.6)) * smoothstep(0.020, 0.026, r);
            lblCol = mix(lblCol, vec3(0.24, 0.80, 0.79), wedge);
            float ring = smoothstep(0.004, 0.0, abs(r - 0.048));
            lblCol = mix(lblCol, vec3(0.98, 0.93, 0.82), ring * 0.85);
            float txt = smoothstep(0.0025, 0.0, abs(r - 0.036)) * smoothstep(0.2, 0.5, sin(spinAng + 1.5));
            lblCol = mix(lblCol, vec3(0.22, 0.12, 0.14), txt * 0.55);
            // Tiny dark center spindle collar ring
            float hole = smoothstep(0.011, 0.007, r);
            lblCol = mix(lblCol, vec3(0.22, 0.16, 0.18), hole * 0.75);
            vinylCol = mix(vinylCol, lblCol, labelMask);
        }

        col = paintShape(col, dVinyl, ensureLumaOpaque(vinylCol, lumaKey), ink, 0.0025, aa);
    }

    // Sleek fine metallic center spindle pin
    float dSpindle = sdCapsule(rp, vec2(0.0, 0.0), vec2(0.0, 0.010), 0.0030);
    col = paintShape(col, dSpindle, vec3(0.96, 0.90, 0.70), ink, 0.0015, aa);

    // --- 4. Smooth Curved S-Shaped Articulated Metallic Tonearm ---
    float armVib = sin(u_audioTime * 18.0) * 0.0008 * u_bass;
    vec2 pivot = vec2(0.178, 0.128);
    vec2 mid1 = vec2(0.172, 0.088);
    vec2 mid2 = vec2(0.152, 0.058);
    vec2 mid3 = vec2(0.126, 0.042);
    vec2 needle = vec2(0.102, 0.035 + armVib);
    vec2 weight = vec2(0.186, 0.152);

    // Soft tonearm shadow on deck/vinyl
    if (!lumaKey) {
        vec2 shOff = vec2(0.007, -0.010);
        float dArmSh = smin(sdCapsule(tp - shOff, pivot, mid1, 0.0045),
                       smin(sdCapsule(tp - shOff, mid1, mid2, 0.0045),
                       smin(sdCapsule(tp - shOff, mid2, mid3, 0.0045),
                            sdCapsule(tp - shOff, mid3, needle, 0.006), 0.010), 0.012), 0.012);
        col *= (1.0 - cov(dArmSh, aa * 2.5) * 0.42);
    }

    // Gimbal pivot base
    float dBase = sdEllipse(tp - pivot, vec2(0.036, 0.020));
    float dBaseTop = sdEllipse(tp - (pivot + vec2(0.0, 0.006)), vec2(0.024, 0.014));
    col = paintShape(col, dBase, ensureLumaOpaque(vec3(0.24, 0.22, 0.29), lumaKey), ink, 0.0024, aa);
    col = paintShape(col, dBaseTop, vec3(0.82, 0.76, 0.66), ink, 0.0020, aa);

    // Rear counterweight
    float dWeight = sdCapsule(tp, pivot + vec2(0.004, 0.010), weight, 0.010);
    col = paintShape(col, dWeight, vec3(0.60, 0.58, 0.64), ink, 0.0022, aa);

    // Smooth brushed chrome S-arm
    float dArm = smin(sdCapsule(tp, pivot + vec2(0.0, 0.004), mid1, 0.0040),
                 smin(sdCapsule(tp, mid1, mid2, 0.0038),
                 smin(sdCapsule(tp, mid2, mid3, 0.0037),
                      sdCapsule(tp, mid3, needle + vec2(0.009, 0.003), 0.0036), 0.010), 0.012), 0.012);
    vec3 chromeCol = mix(vec3(0.70, 0.70, 0.76), vec3(0.98, 0.94, 0.86), 0.58);
    col = paintShape(col, dArm, chromeCol, ink, 0.0020, aa);

    // Headshell + delicate finger-lift hook + glowing amber stylus spark
    vec2 hp2 = rot2(0.32) * (tp - needle);
    float dHead = sdRoundBox(hp2, vec2(0.017, 0.0070), 0.0028);
    float dLift = sdCapsule(hp2, vec2(0.004, 0.006), vec2(0.012, 0.014), 0.0018);
    col = paintShape(col, dLift, chromeCol, ink, 0.0014, aa);
    col = paintShape(col, dHead, ensureLumaOpaque(vec3(0.26, 0.24, 0.30), lumaKey), ink, 0.0020, aa);

    float dSty = length(tp - (needle + vec2(-0.014, -0.004)));
    if (!lumaKey) col += vec3(1.0, 0.64, 0.28) * exp(-dSty * 115.0) * (0.60 + u_treble * 0.75 + u_mid * 0.35);
    col = mix(col, vec3(1.0, 0.94, 0.76), cov(dSty - 0.0032, aa));

    return col;
}

// --- Sleek Arched Brass Desk Lamp + Volumetric Golden Light Cone ---
vec3 renderDeskLamp(vec2 p, vec3 bg, float aa, bool overlay, bool lumaKey) {
    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.29, 0.21, 0.16) : vec3(0.14, 0.08, 0.10);

    vec2 bulbPos = vec2(-0.462, 0.200);
    vec2 coneDir = normalize(vec2(0.58, -0.81));
    vec2 coneRight = vec2(-coneDir.y, coneDir.x);

    // --- 1. Soft Volumetric Golden Light Cone (skip wide dim haze in lumaKey mode to prevent dark halos!) ---
    vec2 lp = p - bulbPos;
    float along = dot(lp, coneDir);
    float across = dot(lp, coneRight);
    if (!lumaKey && along > -0.02) {
        float coneHalfW = 0.072 + max(along, 0.0) * 0.72;
        float beamEdge = smoothstep(coneHalfW + 0.14, coneHalfW * 0.25, abs(across));
        float crispShaft = smoothstep(coneHalfW + 0.03, coneHalfW * 0.62, abs(across)) * 0.22;
        float falloff = smoothstep(-0.01, 0.055, along) * exp(-max(along, 0.0) * 1.55);
        float coneGlow = (beamEdge * 0.85 + crispShaft) * falloff * (0.36 + u_bass * 0.09 + u_mid * 0.09);
        if (overlay) coneGlow *= smoothstep(0.75, 0.25, along);
        col += vec3(1.0, 0.80, 0.40) * coneGlow;
    }

    // --- 2. Weighted Brass Base + Clean Straight Pole + Exact Smooth Semicircular Brass Arch ---
    vec2 basePos = vec2(-0.700, -0.278);
    float dBase = sdEllipse(p - basePos, vec2(0.088, 0.025));
    dBase = smax(dBase, -(p.y - (basePos.y - 0.010)), 0.008);
    vec3 brassBase = mix(vec3(0.56, 0.38, 0.16), vec3(0.96, 0.80, 0.44), smoothstep(0.07, -0.06, p.x - basePos.x));
    col = paintShape(col, dBase, brassBase, ink, 0.0032, aa);

    // Straight vertical brass stem up to arch spring point (-0.700, 0.215)
    float dPole = sdCapsule(p, vec2(-0.700, -0.258), vec2(-0.700, 0.215), 0.0095);
    // Exact smooth circular gooseneck arch centered at (-0.595, 0.215), radius 0.105, from left (-PI/2) to +0.92 rad!
    vec2 archP = rot2(0.32) * (p - vec2(-0.595, 0.215));
    float dArch = sdArc(archP, vec2(sin(1.25), cos(1.25)), 0.105, 0.0092);
    float dStem = min(dPole, dArch);

    // Subtle brass sheen along stem
    float stemShade = 0.52 + 0.48 * sin((p.x * 24.0 + p.y * 6.0));
    vec3 brassArm = mix(vec3(0.60, 0.42, 0.18), vec3(0.98, 0.83, 0.46), stemShade);
    col = paintShape(col, dStem, brassArm, ink, 0.0028, aa);

    // Small decorative brass collar rings at base & arch spring
    float dCol1 = sdRoundBox(p - vec2(-0.700, -0.250), vec2(0.018, 0.009), 0.004);
    float dCol2 = sdRoundBox(p - vec2(-0.700, 0.195), vec2(0.014, 0.007), 0.003);
    col = paintShape(col, min(dCol1, dCol2), vec3(0.92, 0.74, 0.38), ink, 0.0022, aa);

    // --- 3. Retro Tilted Dome Lampshade + Glowing Warm Bulb ---
    vec2 sp = vec2(across, -along);
    float dInner = sdEllipse(sp - vec2(0.0, -0.002), vec2(0.080, 0.025));
    vec3 bulbCol = vec3(1.0, 0.95, 0.74) * (1.06 + u_bass * 0.14);
    col = paintShape(col, dInner, bulbCol, ink, 0.0024, aa);

    // Bright halo around glowing bulb opening
    if (!lumaKey) {
        col += vec3(1.0, 0.80, 0.38) * exp(-length(p - bulbPos) * 11.5) * (0.50 + u_bass * 0.22);
    }

    // Outer metallic vintage brass dome shade with sleek curved finial crown
    float dShade = sdTrapezoid(sp - vec2(0.0, 0.044), 0.084, 0.034, 0.044) - 0.010;
    float dTopCap = sdEllipse(sp - vec2(0.0, 0.088), vec2(0.026, 0.018));
    dShade = smin(dShade, dTopCap, 0.014);
    float dFinial = sdCircle(sp - vec2(0.0, 0.104), 0.011);
    float shadeLight = smoothstep(0.07, -0.06, sp.x) * 0.7 + smoothstep(0.0, 0.09, sp.y) * 0.3;
    vec3 shadeCol = mix(vec3(0.46, 0.30, 0.14), vec3(0.95, 0.77, 0.42), shadeLight);
    shadeCol += vec3(0.32, 0.25, 0.12) * smoothstep(0.024, 0.004, abs(sp.x + 0.028)) * smoothstep(0.0, 0.08, sp.y);
    col = paintShape(col, dFinial, vec3(0.94, 0.76, 0.40), ink, 0.0024, aa);
    col = paintShape(col, dShade, shadeCol, ink, 0.0032, aa);

    return col;
}

// --- Drifting Golden Dust Motes & Floating Musical Notes (u_treble + u_mid) ---
vec3 renderSparklesAndNotes(vec2 p, vec3 bg, float aa, bool overlay, bool lumaKey) {
    vec3 col = bg;

    // 1. Drifting glowing dust motes
    for (int i = 0; i < 16; i++) {
        float fi = float(i);
        float rx = hash21(vec2(fi, 11.4));
        float ry = hash21(vec2(fi, 27.9));
        float speed = 0.032 + 0.042 * hash21(vec2(fi, 53.1));
        vec2 mp = vec2(
            mix(-0.56, 0.58, rx) + sin(u_time * 0.75 + fi * 1.9) * 0.035,
            mod(ry + u_time * speed, 0.76) - 0.26
        );
        float d = length(p - mp);
        float twinkle = 0.48 + 0.52 * sin(u_time * 3.8 + fi * 4.3);
        float size = 0.0030 + 0.0028 * hash21(vec2(fi, 89.2));
        vec3 moteCol = mix(vec3(1.0, 0.85, 0.48), vec3(0.62, 0.96, 1.0), step(0.75, rx));
        float intensity = twinkle * (0.58 + u_treble * 1.15);
        float ovFade = overlay ? smoothstep(0.78, 0.32, length(mp - vec2(0.05, 0.00))) : 1.0;
        if (lumaKey) {
            // Scale sparkle radius with twinkle & fade so it stays crisp bright gold with zero dark dim dot
            float rScale = smoothstep(0.32, 0.85, twinkle) * ovFade;
            float rDot = size * 1.25 * rScale;
            float core = cov(d - rDot, aa * 1.1) * step(0.0014, rDot);
            col = mix(col, min(moteCol * 1.25, vec3(1.0)), core);
        } else {
            col += moteCol * (exp(-d * 115.0) * 0.45 + cov(d - size, aa) * 0.85) * intensity * ovFade;
        }
    }

    // 2. Cute floating glowing musical eighth-notes drifting upward from vinyl & headphones
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float cycle = fract(u_audioTime * 0.16 + u_time * 0.07 + fi * 0.20);
        vec2 startPos = (mod(fi, 2.0) < 0.5)
            ? vec2(0.33 + (fi - 2.0) * 0.03, -0.05)
            : vec2(-0.08 + (fi - 2.0) * 0.04, 0.04);
        vec2 np = startPos + vec2(
            sin(cycle * TAU * 1.3 + fi * 2.4) * 0.055 + cycle * 0.04,
            cycle * 0.42
        );
        float fade = smoothstep(0.0, 0.16, cycle) * smoothstep(1.0, 0.68, cycle);
        float noteScale = (0.027 + 0.006 * sin(fi * 3.1)) * (0.92 + u_treble * 0.28 + u_mid * 0.12);
        vec2 q = rot2(sin(u_time * 2.2 + fi * 1.7) * 0.22) * (p - np);
        float dNote = sdMusicNote(q, noteScale);

        vec3 noteHue = (mod(fi, 3.0) < 1.0) ? vec3(1.0, 0.78, 0.36) :
                       (mod(fi, 3.0) < 2.0) ? vec3(0.36, 0.96, 0.92) : vec3(1.0, 0.56, 0.66);
        float bright = fade * (0.78 + u_treble * 0.85);
        if (lumaKey) {
            // Scale-in/out bright solid note (no semi-dim dark outline in luma-key!)
            float dNoteOv = sdMusicNote(q, max(noteScale * fade, 0.0001));
            vec3 fill = mix(noteHue, vec3(1.0, 0.98, 0.90), 0.35);
            float vis = step(0.18, fade);
            col = mix(col, fill, cov(dNoteOv, aa) * vis);
        } else {
            col += noteHue * exp(-max(dNote, 0.0) * 68.0) * 0.45 * bright;
            col = mix(col, mix(noteHue, vec3(1.0, 0.98, 0.90), 0.35), cov(dNote, aa) * fade * 0.94);
        }
    }

    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5 * u_resolution) / u_resolution.y;
    float aa = 1.25 / u_resolution.y;
    bool overlay = (u_blendMode != 0);
    bool lumaKey = (u_blendMode == 1);

    vec3 col = vec3(0.0);

    // 1. Cozy bedroom wall, twilight window, city bokeh, shelf & trailing pothos plant (base mode only)
    if (!overlay) {
        col = renderRoomBackground(p, aa);
        if (p.y < -0.170) {
            col = renderDesk(p, aa);
        }
    }

    // 2. Steaming ceramic mug
    col = renderMug(p, col, aa, overlay, lumaKey);

    // 3. Spinning vinyl record player + articulated tonearm + 24-bar VU equalizer
    col = renderTurntable(p, col, aa, overlay, lumaKey);

    // 4. Cute chubby lo-fi hamster + oversized glowing headphones
    col = renderHamster(p, col, aa, overlay, lumaKey);

    // 5. Sleek arched brass desk lamp + volumetric golden light cone
    col = renderDeskLamp(p, col, aa, overlay, lumaKey);

    // 6. Floating glowing dust motes & musical notes (u_treble)
    col = renderSparklesAndNotes(p, col, aa, overlay, lumaKey);

    // 7. Cozy lo-fi film warmth, subtle grain & gentle vignette (base mode only)
    if (!overlay) {
        vec2 vigUV = fragCoord / u_resolution - 0.5;
        float vig = 1.0 - dot(vigUV, vigUV) * 0.56;
        col *= clamp(vig, 0.58, 1.0);

        float grain = (vnoise2(fragCoord * 0.45 + vec2(u_time * 17.0, u_time * 11.0)) - 0.5) * 0.020;
        col += grain;
        col = col / (1.0 + col * 0.15);
        col = pow(max(col, 0.0), vec3(0.96, 0.98, 1.02));
    } else if (!lumaKey) {
        col = col / (1.0 + col * 0.14);
    }

    return clamp(col, 0.0, 1.0);
}
