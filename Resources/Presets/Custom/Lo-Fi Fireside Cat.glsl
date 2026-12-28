// Lo-Fi Fireside Cat — Cozy midnight cabin hearth & sleeping ginger tabby (OpenGL 4.1 GLSL)
// 100% original procedural 2D SDF illustration with volumetric flickering firelight.
// Supports both standalone full-cabin mode (u_blendMode == 0) and Layer 2 Overlay mode (u_blendMode != 0).
// Reacts to: u_bass (flame surge, hearth bloom, cat breathing), u_mid (flame sway, candle & steam dance),
// u_treble (rising sparks, starry window, dreamy sleep sparkles), u_drum (ember burst & fire flare),
// u_spectrum[24] (organic spectrum-shaped flame ridge across the logs).

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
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

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.52;
    mat2 m = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * vnoise2(p);
        p = m * p * 2.03 + vec2(11.3, 5.7);
        a *= 0.48;
    }
    return v;
}

// Standard CCW 2D rotation matrix (column-major GLSL)
mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
}

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

float sdCircle(vec2 p, float r) {
    return length(p) - r;
}

float sdBox(vec2 p, vec2 b) {
    vec2 q = abs(p) - b;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

float sdRoundBox(vec2 p, vec2 b, float r) {
    return sdBox(p, b - vec2(r)) - r;
}

float sdEllipse(vec2 p, vec2 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-5);
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

// Exact uneven capsule (tapered teardrop / pot / curved limb)
float sdUnevenCapsule(vec2 p, vec2 pa, vec2 pb, float ra, float rb) {
    p -= pa;
    pb -= pa;
    float l = max(length(pb), 1e-6);
    vec2 q = vec2(dot(p, vec2(pb.y, -pb.x)), dot(p, pb)) / l;
    q.x = abs(q.x);
    float b = clamp((ra - rb) / l, -0.999, 0.999);
    float a = sqrt(max(1.0 - b * b, 0.0));
    float k = dot(q, vec2(-b, a));
    if (k < 0.0) return length(q) - ra;
    if (k > a * l) return length(q - vec2(0.0, l)) - rb;
    return dot(q, vec2(a, b)) - ra;
}

// Exact isosceles trapezoid centered vertically in [-he, +he] with bottom half-width r1 and top half-width r2
float sdTrapezoid(vec2 p, float r1, float r2, float he) {
    vec2 k1 = vec2(r2, he);
    vec2 k2 = vec2(r2 - r1, 2.0 * he);
    p.x = abs(p.x);
    vec2 ca = vec2(p.x - min(p.x, (p.y < 0.0) ? r1 : r2), abs(p.y) - he);
    vec2 cb = p - k1 + k2 * clamp(dot(k1 - p, k2) / max(dot(k2, k2), 1e-6), 0.0, 1.0);
    float s = (cb.x < 0.0 && ca.y < 0.0) ? -1.0 : 1.0;
    return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}

float sdTriangle(vec2 p, vec2 p0, vec2 p1, vec2 p2) {
    vec2 e0 = p1 - p0, e1 = p2 - p1, e2 = p0 - p2;
    vec2 v0 = p - p0,  v1 = p - p1,  v2 = p - p2;
    vec2 pq0 = v0 - e0 * clamp(dot(v0, e0) / dot(e0, e0), 0.0, 1.0);
    vec2 pq1 = v1 - e1 * clamp(dot(v1, e1) / dot(e1, e1), 0.0, 1.0);
    vec2 pq2 = v2 - e2 * clamp(dot(v2, e2) / dot(e2, e2), 0.0, 1.0);
    float s = sign(e0.x * e2.y - e0.y * e2.x);
    vec2 d = min(min(vec2(dot(pq0, pq0), s * (v0.x * e0.y - v0.y * e0.x)),
                     vec2(dot(pq1, pq1), s * (v1.x * e1.y - v1.y * e1.x))),
                     vec2(dot(pq2, pq2), s * (v2.x * e2.y - v2.y * e2.x)));
    return -sqrt(d.x) * sign(d.y);
}

// Open circular arc centered at c, symmetric about midAngle (CCW from +x) with half-span halfAp in (0, pi)
float sdArcSimple(vec2 p, vec2 c, float r, float midAngle, float halfAp) {
    vec2 q = rot2(-midAngle) * (p - c);
    q.y = abs(q.y);
    vec2 sc = vec2(cos(halfAp), sin(halfAp));
    return (sc.y * q.x > sc.x * q.y) ? abs(length(q) - r) : length(q - r * sc);
}

// Smoothly interpolated spectrum lookup across u_spectrum[0..23]
float specAt(float t) {
    float x = clamp(t, 0.0, 1.0) * 23.0;
    int i0 = int(floor(x));
    int i1 = min(i0 + 1, 23);
    return mix(u_spectrum[i0], u_spectrum[i1], fract(x));
}

// Arched firebox opening SDF (negative inside opening)
float sdFirebox(vec2 p, float fpX) {
    vec2 q = p - vec2(fpX, -0.025);
    float rect = sdBox(q - vec2(0.0, -0.055), vec2(0.202, 0.072));
    float arch = sdEllipse(q - vec2(0.0, 0.015), vec2(0.202, 0.128));
    float opened = min(rect, arch);
    return max(opened, -(p.y - (-0.152)));
}

// Tiny stylized slanted 'z' glyph for dreamy sleep motes
float sdZGlyph(vec2 p, float s) {
    p /= s;
    p.x -= p.y * 0.16;
    float d = sdSegment(p, vec2(-0.52, 0.56), vec2(0.52, 0.56));
    d = min(d, sdSegment(p, vec2(0.52, 0.56), vec2(-0.52, -0.56)));
    d = min(d, sdSegment(p, vec2(-0.52, -0.56), vec2(0.52, -0.56)));
    return d * s;
}

// 4-point dreamy sparkle star
float sdStar4(vec2 p, float r) {
    p = abs(p);
    float d1 = length(vec2(p.x * 2.8, p.y));
    float d2 = length(vec2(p.x, p.y * 2.8));
    return min(d1, d2) - r;
}

// Rich hearth flame palette: deep cherry crimson -> fiery tangerine -> molten gold -> delicate warm cream core
vec3 flamePalette(float t) {
    vec3 c0 = vec3(0.42, 0.03, 0.01);
    vec3 c1 = vec3(0.92, 0.16, 0.02);
    vec3 c2 = vec3(1.00, 0.44, 0.05);
    vec3 c3 = vec3(1.00, 0.78, 0.18);
    vec3 c4 = vec3(1.00, 0.96, 0.76);
    vec3 col = mix(c0, c1, smoothstep(0.06, 0.30, t));
    col = mix(col, c2, smoothstep(0.28, 0.56, t));
    col = mix(col, c3, smoothstep(0.54, 0.80, t));
    col = mix(col, c4, smoothstep(0.78, 0.97, t));
    return col;
}

// Evaluates multi-tongue animated flame field at position fq relative to log base
float evalFlameField(vec2 fq, float t, float at, float specBand, float heightScale, float phaseOff) {
    float hFactor = clamp(fq.y * 5.2, 0.0, 1.8);
    float sway = (0.016 + u_mid * 0.024) * hFactor;
    float curl = sin(t * 3.8 + at * 1.3 + fq.y * 19.0 + phaseOff) * sway
               + cos(t * 6.1 - fq.y * 27.0 + phaseOff * 1.7) * 0.007 * hFactor;
    vec2 fw = vec2(fq.x - curl, fq.y);

    // Sculpted 5 asymmetric organic flame plumes dancing across the logs
    float plume = 0.0;
    float centers[5] = float[5](-0.118, -0.052, 0.006, 0.068, 0.118);
    float heights[5] = float[5](0.118,  0.175, 0.228, 0.168, 0.110);
    float widths[5]  = float[5](0.042,  0.052, 0.062, 0.050, 0.040);

    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float pSpec = specAt(fi / 4.0 * 0.85 + 0.07);
        float lick = sin(t * (4.4 + fi * 1.05) + at * 1.4 + fi * 2.3 + phaseOff);
        float cx = centers[i] + lick * (0.016 + u_mid * 0.012) * hFactor;
        float h = (heights[i] + pSpec * 0.052 + u_bass * 0.040 + u_drum * 0.036) * heightScale;
        h *= (0.88 + 0.18 * cos(t * (3.5 + fi * 1.15) + fi * 1.9 + phaseOff));
        float yN = clamp(fw.y / max(h, 0.02), 0.0, 1.2);
        // Taper gracefully from wide rounded belly to pointed curling flame tip
        float halfW = widths[i] * pow(max(1.0 - yN * 0.93, 0.0), 0.70) * (1.0 + 0.18 * sin(yN * 4.8 + fi));
        float dx = (fw.x - cx) / max(halfW, 0.007);
        float dPlume = max(0.0, 1.0 - dx * dx) * max(0.0, 1.0 - yN);
        plume = max(plume, dPlume);
    }

    // Add organic rising FBM flame wisps & curling tongues (strictly attenuated above plume tips)
    float turb1 = fbm2(vec2(fw.x * 15.5 + phaseOff, fw.y * 11.5 - t * 2.9 - at * 1.2));
    float turb2 = fbm2(vec2(fw.x * 29.0 + 5.2, fw.y * 21.0 - t * 4.6 - at * 1.8));
    float warp = (turb1 - 0.50) * 0.68 + (turb2 - 0.50) * 0.36;

    float baseCut = smoothstep(-0.024, 0.008, fw.y);
    float topCut  = smoothstep(0.252 * heightScale, 0.165 * heightScale, fw.y);
    float sideCut = smoothstep(0.178, 0.115, abs(fw.x));
    float val = (plume * 1.14 + warp * (0.30 + 0.48 * clamp(fq.y * 4.5, 0.0, 1.0)) * smoothstep(0.0, 0.18, plume))
        * baseCut * topCut * sideCut;
    // Organic spectrum-shaped ridge lift across the logs
    val += specBand * 0.13 * baseCut * topCut * sideCut * exp(-abs(fq.y - 0.090) * 13.5) * smoothstep(0.0, 0.15, plume);
    return val;
}

// Renders cozy midnight window with moon, stars, snow-dusted pines, and falling snow
vec3 renderWindow(vec2 uv, vec2 winCenter, vec2 winHalf, float fireFlicker, float px, out float maskOut) {
    vec2 q = uv - winCenter;
    float outerD = sdRoundBox(q, winHalf + vec2(0.026, 0.026), 0.012);
    float sillD = sdRoundBox(q - vec2(0.0, -winHalf.y - 0.024), vec2(winHalf.x + 0.052, 0.020), 0.008);
    float frameUnion = min(outerD, sillD);
    maskOut = smoothstep(px, -px, frameUnion);
    if (maskOut <= 0.001) return vec3(0.0);

    float glassD = sdRoundBox(q, winHalf, 0.005);
    vec3 col = vec3(0.0);

    if (glassD < px * 2.0) {
        // Midnight winter sky gradient (cool indigo -> deep slate blue near horizon)
        float gy = clamp((q.y + winHalf.y) / (2.0 * winHalf.y), 0.0, 1.0);
        vec3 skyTop = vec3(0.025, 0.045, 0.13);
        vec3 skyBot = vec3(0.09, 0.16, 0.30);
        vec3 sky = mix(skyBot, skyTop, pow(gy, 0.85));

        // Soft moonlight glow in upper-right pane
        vec2 moonPos = winCenter + vec2(0.095, 0.095);
        float moonDist = length(uv - moonPos);
        sky += vec3(0.16, 0.25, 0.45) * exp(-moonDist * 7.2);
        sky += vec3(0.32, 0.44, 0.66) * exp(-moonDist * 22.0) * (0.75 + u_treble * 0.35);

        // Crisp glowing crescent moon
        float m1 = sdCircle(uv - moonPos, 0.036);
        float m2 = sdCircle(uv - (moonPos + vec2(0.015, 0.011)), 0.033);
        float crescent = max(m1, -m2);
        sky = mix(sky, vec3(0.97, 0.96, 0.88), smoothstep(px, -px, crescent));

        // Twinkling stars
        vec2 sg = (q + winHalf) * 26.0;
        vec2 sid = floor(sg);
        vec2 sf = fract(sg) - 0.5;
        float sr = hash21(sid + vec2(17.3, 41.9));
        if (sr > 0.84 && gy > 0.28) {
            vec2 soff = (vec2(fract(sr * 13.7), fract(sr * 29.1)) - 0.5) * 0.55;
            float sd = length(sf - soff);
            float tw = 0.55 + 0.45 * sin(u_time * (2.6 + sr * 3.0) + sr * 50.0);
            float star = smoothstep(0.16, 0.02, sd) * tw * (0.7 + u_treble * 0.9);
            sky += vec3(0.82, 0.92, 1.0) * star;
        }

        // Distant snowy hill along window bottom
        float hillH = -winHalf.y + 0.056 + 0.018 * sin(q.x * 11.0 + 1.1) + 0.009 * cos(q.x * 23.0);
        float hillMask = smoothstep(px, -px, q.y - hillH);
        vec3 snowHill = mix(vec3(0.12, 0.18, 0.31), vec3(0.28, 0.36, 0.52), smoothstep(-0.03, 0.01, q.y - hillH));
        sky = mix(sky, snowHill, hillMask);

        // Four snow-dusted pine tree silhouettes
        for (int i = 0; i < 4; i++) {
            float fi = float(i);
            float tx = -winHalf.x + 0.048 + fi * 0.114 + sin(fi * 3.1) * 0.014;
            float th = 0.095 + fract(fi * 0.37) * 0.045;
            float ty = -winHalf.y + 0.026;
            float treeD = 1e5;
            float snowTip = 0.0;
            for (int tier = 0; tier < 3; tier++) {
                float ft = float(tier);
                float w = (0.048 - ft * 0.011) * (0.85 + 0.25 * fract(fi * 0.61));
                float y0 = ty + ft * th * 0.28;
                float y1 = y0 + th * 0.52;
                float td = sdTriangle(q, vec2(tx - w, y0), vec2(tx + w, y0), vec2(tx, y1));
                if (td < treeD) {
                    treeD = td;
                    snowTip = smoothstep(y1 - 0.024, y1 - 0.004, q.y) * smoothstep(-w * 0.4, w * 0.5, q.x - tx);
                }
            }
            float tMask = smoothstep(px, -px, treeD);
            vec3 treeCol = mix(vec3(0.03, 0.06, 0.12), vec3(0.08, 0.14, 0.24), smoothstep(-0.02, 0.06, q.y - ty));
            treeCol = mix(treeCol, vec3(0.45, 0.56, 0.74), snowTip * 0.55);
            sky = mix(sky, treeCol, tMask);
        }

        // Gently falling snow (2 parallax layers)
        for (int layer = 0; layer < 2; layer++) {
            float fl = float(layer);
            float scale = mix(18.0, 29.0, fl);
            float speed = mix(0.26, 0.16, fl);
            vec2 sp = q * scale;
            sp.y += u_time * speed * scale * 0.22 + u_audioTime * 0.18;
            sp.x += sin(u_time * 0.55 + sp.y * 0.35 + fl * 2.1) * 0.45 + u_time * 0.45;
            vec2 id = floor(sp);
            vec2 f = fract(sp) - 0.5;
            float rnd = hash21(id + vec2(fl * 31.7, 7.3));
            if (rnd > 0.64) {
                vec2 off = (vec2(fract(rnd * 19.3), fract(rnd * 43.1)) - 0.5) * 0.52;
                float flk = smoothstep(mix(0.16, 0.11, fl), 0.02, length(f - off));
                sky += vec3(0.78, 0.88, 1.0) * flk * mix(0.65, 0.42, fl) * (0.85 + u_treble * 0.4);
            }
        }

        // Cozy snow accumulation nestled in bottom glass corners & warm firelight reflection on left pane
        float snowLedge = smoothstep(-winHalf.y + 0.014 + 0.005 * sin(q.x * 28.0), -winHalf.y + 0.002, q.y);
        sky = mix(sky, vec3(0.55, 0.66, 0.82), snowLedge * 0.55);
        float leftRefl = smoothstep(0.10, -winHalf.x, q.x) * smoothstep(winHalf.y, -winHalf.y, q.y);
        sky += vec3(1.0, 0.46, 0.14) * leftRefl * 0.12 * fireFlicker;
        float cornerFrost = smoothstep(0.16, 0.26, length(q / winHalf * 0.18));
        sky = mix(sky, sky + vec3(0.12, 0.19, 0.30), cornerFrost * 0.25);

        col = sky;
    }

    // Wooden window muntins & outer frame
    float vBar = abs(q.x) - 0.0085;
    float hBar = abs(q.y - 0.015) - 0.0085;
    float bars = min(vBar, hBar);
    float outerFrame = max(outerD, -glassD);
    float woodMask = smoothstep(px, -px, min(min(outerFrame, sillD), bars));

    float grain = vnoise2(vec2(q.x * 16.0, q.y * 95.0)) * 0.12;
    vec3 woodBase = vec3(0.20, 0.11, 0.07) + grain * vec3(0.08, 0.04, 0.02);
    float fireFace = smoothstep(0.16, -winHalf.x - 0.03, q.x);
    woodBase += vec3(0.46, 0.20, 0.05) * fireFace * 0.48 * fireFlicker;
    float sillTop = smoothstep(0.012, 0.0, abs(q.y - (-winHalf.y - 0.008))) * step(abs(q.x), winHalf.x + 0.04);
    woodBase += vec3(0.18, 0.26, 0.45) * sillTop * 0.58;
    float recessShadow = smoothstep(0.018, 0.0, abs(glassD)) * step(glassD, 0.0);
    col *= (1.0 - recessShadow * 0.36);

    col = mix(col, woodBase, woodMask);
    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;
    float px = 1.0 / u_resolution.y;
    bool overlay = (u_blendMode != 0);

    // Core audio-reactive hearth flicker & pulse
    float t = u_time;
    float at = u_audioTime;
    float flickerWave = 0.88
        + 0.07 * sin(t * 7.3 + at * 1.4)
        + 0.05 * sin(t * 13.7 - at * 2.1)
        + 0.04 * vnoise2(vec2(t * 6.5, 1.7));
    float fireEnergy = clamp(0.75 + u_bass * 0.42 + u_drum * 0.38, 0.55, 1.55);
    float fireFlicker = flickerWave * fireEnergy;

    float fpX = -0.26;
    vec2 hearthPos = vec2(fpX, -0.045);
    vec2 winCenter = vec2(0.55, 0.22);
    vec2 winHalf = vec2(0.21, 0.185);
    float floorY = -0.155;

    vec3 col = vec3(0.0);

    // =========================================================================
    // 1. CABIN WALLS, WOODEN FLOORBOARDS & AMBIENT FIRELIGHT (Standalone only)
    // =========================================================================
    if (!overlay) {
        if (uv.y >= floorY) {
            float plankY = uv.y * 12.5;
            float plankId = floor(plankY);
            float plankF = fract(plankY);
            float groove = smoothstep(0.055, 0.0, plankF) + smoothstep(0.945, 1.0, plankF);
            float woodGrain = vnoise2(vec2(uv.x * 7.5 + plankId * 3.1, uv.y * 55.0));
            float plankTone = 0.88 + 0.20 * hash11(plankId * 13.7);
            vec3 wallBase = vec3(0.11, 0.062, 0.048) * plankTone * (0.90 + 0.18 * woodGrain);
            wallBase *= (1.0 - groove * 0.36);

            // Warm radial firelight pool across the cabin wall
            float dHearth = length((uv - hearthPos) * vec2(0.85, 1.05));
            float firePool = exp(-dHearth * 1.95) * fireFlicker;
            wallBase += vec3(0.58, 0.22, 0.05) * firePool * 0.65;

            // Cool midnight blue spill around window on the right
            float dWin = length((uv - winCenter) * vec2(1.0, 0.9));
            float moonSpill = exp(-dWin * 2.9);
            wallBase += vec3(0.06, 0.11, 0.24) * moonSpill * 0.55;

            // Baseboard trim strip right above floor
            float baseTrim = smoothstep(px, -px, abs(uv.y - (floorY + 0.016)) - 0.016);
            wallBase = mix(wallBase, wallBase * 0.68 + vec3(0.05, 0.025, 0.015), baseTrim);
            col = wallBase;
        } else {
            // Perspective-hinted cozy cabin wooden floorboards
            float depth = clamp((floorY - uv.y) / (floorY + 0.50), 0.0, 1.0);
            float perspY = pow(depth, 0.72) * 7.5;
            float rowId = floor(perspY);
            float rowF = fract(perspY);
            float perspX = uv.x / (0.62 + depth * 0.55);
            float boardX = perspX * 2.1 + hash11(rowId * 7.3) * 3.0;
            float boardId = floor(boardX);
            float boardF = fract(boardX);

            float seamH = smoothstep(0.06, 0.0, rowF) + smoothstep(0.95, 1.0, rowF);
            float seamV = smoothstep(0.025, 0.0, boardF) + smoothstep(0.975, 1.0, boardF);
            float grain = vnoise2(vec2(perspX * 22.0 + boardId * 4.1, perspY * 6.0));
            float tone = 0.85 + 0.25 * hash21(vec2(boardId, rowId));

            vec3 woodFloor = vec3(0.12, 0.062, 0.036) * tone * (0.88 + 0.22 * grain);
            woodFloor *= (1.0 - max(seamH * 0.45, seamV * 0.30));

            // Warm golden-orange firelight reflection shimmering along floorboards
            vec2 fDelta = uv - vec2(fpX, -0.14);
            float fDist = length(fDelta * vec2(0.82, 1.75));
            float floorGlow = exp(-fDist * 2.35) * fireFlicker;
            float specStreak = exp(-abs(fDelta.x) * 3.8) * exp(-max(-fDelta.y, 0.0) * 3.6);
            float sheen = (0.65 + 0.35 * grain) * (1.0 - seamH * 0.6);
            woodFloor += vec3(0.95, 0.38, 0.08) * floorGlow * 0.55 * sheen;
            woodFloor += vec3(1.00, 0.68, 0.22) * specStreak * 0.28 * fireFlicker * sheen;

            // Subtle cool moonlight wash on far-right floorboards under the window
            float rightMoon = exp(-length((uv - vec2(0.56, -0.24)) * vec2(1.4, 2.0)) * 2.2);
            woodFloor += vec3(0.05, 0.09, 0.20) * rightMoon * 0.55;

            woodFloor *= mix(0.55, 1.0, smoothstep(0.0, 0.07, depth));
            col = woodFloor;
        }

        // Midnight snow window on right wall
        float winMask = 0.0;
        vec3 winCol = renderWindow(uv, winCenter, winHalf, fireFlicker, px, winMask);
        col = mix(col, winCol, winMask);
    }

    // =========================================================================
    // 2. STACKED FIREWOOD IN WROUGHT-IRON CRADLE (far left, standalone only)
    // =========================================================================
    if (!overlay && uv.x < -0.50 && uv.y < -0.05 && uv.y > -0.35) {
        vec2 pileBase = vec2(-0.745, -0.212);
        // Smooth contact shadow (well inside guard region — zero edge clip!)
        float pileShad = smoothstep(0.025, -0.008, sdEllipse(uv - (pileBase + vec2(0.0, -0.032)), vec2(0.105, 0.020)));
        col *= (1.0 - pileShad * 0.45);

        // Wrought-iron firewood cradle curved base & side uprights
        vec2 cp = uv - (pileBase + vec2(0.0, 0.018));
        float cradleArc = sdArcSimple(cp, vec2(0.0, 0.042), 0.092, -1.5708, 1.32) - 0.0045;
        float footL = sdSegment(cp, vec2(-0.068, -0.030), vec2(-0.078, -0.048)) - 0.004;
        float footR = sdSegment(cp, vec2(0.068, -0.030), vec2(0.078, -0.048)) - 0.004;
        float cradleD = min(cradleArc, min(footL, footR));
        col = mix(col, vec3(0.05, 0.04, 0.045), smoothstep(px, -px, cradleD));

        // 5 stacked split log ends
        vec2 logOffs[5] = vec2[5](
            vec2(-0.054, 0.002), vec2(0.001, -0.001), vec2(0.056, 0.003),
            vec2(-0.027, 0.043), vec2(0.028, 0.044)
        );
        for (int i = 0; i < 5; i++) {
            vec2 lp = uv - (pileBase + logOffs[i]);
            float r = 0.027 + 0.0025 * hash11(float(i) * 5.7);
            float ld = sdCircle(lp, r);
            if (ld < px * 2.0) {
                float lm = smoothstep(px, -px, ld);
                float bark = smoothstep(-0.0065, -0.001, ld);
                float rings = 0.5 + 0.5 * sin(length(lp) * 340.0 + hash11(float(i)) * 6.0);
                vec3 endGrain = mix(vec3(0.28, 0.16, 0.09), vec3(0.42, 0.25, 0.13), rings * 0.5);
                vec3 barkCol = vec3(0.10, 0.06, 0.04);
                vec3 lc = mix(endGrain, barkCol, bark);
                float lit = smoothstep(-0.016, 0.024, lp.x) * fireFlicker;
                lc += vec3(0.58, 0.23, 0.05) * lit * 0.58;
                col = mix(col, lc, lm);
            }
        }
    }

    // =========================================================================
    // 3. STONE / BRICK FIREPLACE SURROUND & MANTEL
    // =========================================================================
    float fireboxD = sdFirebox(uv, fpX);
    float surroundD = sdRoundBox(uv - vec2(fpX, 0.028), vec2(0.325, 0.180), 0.010);
    float chimneyD  = sdBox(uv - vec2(fpX, 0.39), vec2(0.255, 0.175));
    float hearthD   = sdRoundBox(uv - vec2(fpX, -0.172), vec2(0.380, 0.030), 0.008);
    float mantelD   = sdRoundBox(uv - vec2(fpX, 0.224), vec2(0.378, 0.026), 0.007);
    float corbelL   = sdRoundBox(uv - vec2(fpX - 0.275, 0.184), vec2(0.032, 0.024), 0.006);
    float corbelR   = sdRoundBox(uv - vec2(fpX + 0.275, 0.184), vec2(0.032, 0.024), 0.006);

    if (!overlay) {
        float hShadow = smoothstep(0.024, 0.0, sdRoundBox(uv - vec2(fpX, -0.194), vec2(0.388, 0.026), 0.012));
        col *= (1.0 - hShadow * 0.48);

        float stoneBodyD = max(min(surroundD, chimneyD), -fireboxD);
        float stoneMask = smoothstep(px, -px, stoneBodyD);
        if (stoneMask > 0.001) {
            vec2 sp = vec2(uv.x - fpX, uv.y) * vec2(10.5, 19.5);
            float row = floor(sp.y);
            sp.x += mod(row, 2.0) * 0.5;
            vec2 bid = floor(sp);
            vec2 bf = fract(sp) - 0.5;
            float blockEdge = sdRoundBox(bf, vec2(0.455, 0.43), 0.08);
            float mortar = smoothstep(-0.04, 0.035, blockEdge);

            float brnd = hash21(bid + vec2(3.1, 19.7));
            float btex = vnoise2(uv * 52.0 + bid * 2.3);
            vec3 stoneA = vec3(0.24, 0.18, 0.16);
            vec3 stoneB = vec3(0.33, 0.21, 0.16);
            vec3 stoneC = vec3(0.20, 0.17, 0.19);
            vec3 sCol = mix(mix(stoneA, stoneB, brnd), stoneC, smoothstep(0.55, 0.95, hash21(bid * 1.7 + 9.0)));
            sCol *= (0.85 + 0.28 * btex);

            // Clean flush radial arch of keystone/voussoir bricks crowning the firebox arch
            vec2 archQ = uv - vec2(fpX, -0.010);
            float archOuter = sdEllipse(archQ, vec2(0.246, 0.172));
            float archInner = sdEllipse(archQ, vec2(0.202, 0.128));
            float archRing = max(archOuter, -archInner);
            if (archRing < px * 2.0 && uv.y >= -0.012) {
                float ang = atan(archQ.y * 1.42, archQ.x);
                float seg = ang * 4.5;
                float segF = fract(seg) - 0.5;
                float aMortar = smoothstep(0.43, 0.49, abs(segF));
                float aRnd = hash11(floor(seg) * 9.3 + 4.1);
                vec3 archStone = mix(vec3(0.34, 0.19, 0.14), vec3(0.24, 0.15, 0.13), aRnd) * (0.9 + 0.2 * btex);
                float aMask = smoothstep(px, -px, archRing);
                sCol = mix(sCol, mix(archStone, vec3(0.08, 0.055, 0.05), aMortar), aMask);
                mortar = mix(mortar, aMortar, aMask);
            }

            vec3 mortarCol = vec3(0.08, 0.055, 0.05);
            sCol = mix(sCol, mortarCol, mortar);

            float archProximity = exp(-max(fireboxD, 0.0) * 10.5);
            float fireWash = exp(-length((uv - hearthPos) * vec2(1.4, 1.8)) * 2.5);
            sCol += vec3(1.0, 0.44, 0.10) * archProximity * 0.50 * fireFlicker;
            sCol += vec3(0.85, 0.30, 0.06) * fireWash * 0.24 * fireFlicker;

            float mantelShade = smoothstep(0.155, 0.205, uv.y) * step(uv.y, 0.215);
            sCol *= (1.0 - mantelShade * 0.48);

            float candleGlow = exp(-length(uv - vec2(fpX + 0.265, 0.365)) * 7.5) * (0.85 + u_mid * 0.35);
            sCol += vec3(1.0, 0.64, 0.24) * candleGlow * 0.42 * step(0.23, uv.y);

            col = mix(col, sCol, stoneMask);
        }

        // Raised stone hearth slab
        float hearthMask = smoothstep(px, -px, hearthD);
        if (hearthMask > 0.001) {
            float topBevel = smoothstep(-0.172, -0.145, uv.y);
            float slabSeams = smoothstep(0.004, 0.0, abs(fract((uv.x - fpX) * 3.8 + 0.5) - 0.5) - 0.008);
            float stex = vnoise2(uv * 48.0);
            vec3 hCol = mix(vec3(0.16, 0.12, 0.11), vec3(0.28, 0.20, 0.17), topBevel) * (0.88 + 0.22 * stex);
            hCol *= (1.0 - slabSeams * 0.32);
            float hLit = exp(-abs(uv.x - fpX) * 4.5) * topBevel * fireFlicker;
            hCol += vec3(1.0, 0.48, 0.12) * hLit * 0.62;
            col = mix(col, hCol, hearthMask);
        }

        // Wooden mantel beam & corbel brackets
        float woodMantelD = min(mantelD, min(corbelL, corbelR));
        float mantelMask = smoothstep(px, -px, woodMantelD);
        if (mantelMask > 0.001) {
            float grain = vnoise2(vec2(uv.x * 14.0, uv.y * 120.0));
            vec3 mWood = mix(vec3(0.18, 0.095, 0.055), vec3(0.29, 0.16, 0.088), grain);
            float underLit = smoothstep(0.228, 0.198, uv.y) * exp(-abs(uv.x - fpX) * 2.4) * fireFlicker;
            float topRim = smoothstep(0.236, 0.250, uv.y);
            mWood += vec3(0.95, 0.42, 0.09) * underLit * 0.50;
            mWood += vec3(0.32, 0.20, 0.12) * topRim * 0.45;
            float cPool = exp(-abs(uv.x - (fpX + 0.265)) * 7.0) * topRim;
            mWood += vec3(1.0, 0.68, 0.28) * cPool * 0.45;
            col = mix(col, mWood, mantelMask);
        }
    }

    // =========================================================================
    // 4. MANTEL DECOR: POTTED PLANT, FRAMED MINI PAINTING & SWAYING CANDLES
    // =========================================================================
    float mantelTopY = 0.250;

    if (!overlay) {
        // 4a. Mini framed twilight mountain painting with cream inner mat & glass sheen
        vec2 picC = vec2(fpX - 0.02, mantelTopY + 0.084);
        vec2 picOuter = vec2(0.086, 0.070);
        vec2 picMat = vec2(0.075, 0.059);
        vec2 picArt = vec2(0.065, 0.049);
        float picFrameD = sdRoundBox(uv - picC, picOuter, 0.004);
        if (picFrameD < px * 2.0) {
            float pm = smoothstep(px, -px, picFrameD);
            vec2 pq = (uv - picC) / picArt;
            vec3 art = mix(vec3(0.16, 0.14, 0.28), vec3(0.52, 0.28, 0.30), clamp(0.55 - pq.y * 0.55, 0.0, 1.0));
            float tinyMoon = smoothstep(0.16, 0.06, length(pq - vec2(0.42, 0.44)));
            art = mix(art, vec3(0.98, 0.91, 0.72), tinyMoon);
            // Layered twilight ridges
            float mtnFar = -0.05 + 0.38 * max(0.0, 1.0 - abs(pq.x + 0.34) * 1.45) + 0.32 * max(0.0, 1.0 - abs(pq.x - 0.30) * 1.6);
            float mtnNear = -0.35 + 0.30 * max(0.0, 1.0 - abs(pq.x - 0.08) * 1.4);
            art = mix(art, vec3(0.12, 0.10, 0.20), smoothstep(0.05, -0.05, pq.y - mtnFar));
            art = mix(art, vec3(0.06, 0.05, 0.11), smoothstep(0.05, -0.05, pq.y - mtnNear));
            // Subtle warm diagonal glass reflection
            float sheen = smoothstep(0.18, 0.0, abs((pq.x - pq.y) - 0.35)) * 0.10;
            art += vec3(1.0, 0.85, 0.65) * sheen;

            // Off-white cream mat border & rich wooden frame
            float matMask = smoothstep(px, -px, max(sdBox(uv - picC, picMat), -sdBox(uv - picC, picArt)));
            float frameMask = smoothstep(px, -px, max(picFrameD, -sdBox(uv - picC, picMat)));
            vec3 matCol = vec3(0.76, 0.68, 0.58) * (0.86 + 0.16 * smoothstep(-0.07, 0.07, uv.x - picC.x));
            vec3 fWood = vec3(0.28, 0.15, 0.085) + vec3(0.36, 0.20, 0.08) * smoothstep(-0.08, 0.09, uv.x - picC.x);
            vec3 picCol = mix(art, matCol, matMask);
            picCol = mix(picCol, fWood, frameMask);
            col = mix(col, picCol, pm);
        }

        // 4b. Cozy potted plant with chunky tapered terracotta pot & cascading ivy leaves
        vec2 potC = vec2(fpX - 0.258, mantelTopY + 0.032);
        vec2 pq = uv - potC;
        float potBody = sdTrapezoid(pq - vec2(0.0, -0.002), 0.025, 0.036, 0.030) - 0.0025;
        float potRim  = sdRoundBox(pq - vec2(0.0, 0.029), vec2(0.041, 0.008), 0.0035);
        float potD = min(potBody, potRim);

        // Foliage cluster + graceful trailing ivy vine hanging over the mantel corner
        vec2 leafPos[10] = vec2[10](
            vec2(-0.022, 0.062), vec2(0.004, 0.080), vec2(0.028, 0.064),
            vec2(-0.042, 0.044), vec2(0.040, 0.045), vec2(0.002, 0.048),
            vec2(-0.056, 0.015), vec2(-0.066, -0.020), vec2(-0.058, -0.055),
            vec2(-0.046, -0.082)
        );
        float leafAng[10] = float[10](0.55, 0.08, -0.52, 0.92, -0.82, -0.15, 1.18, 1.38, 1.12, 0.85);
        float leavesD = 1e5;
        float leafShade = 0.0;
        for (int i = 0; i < 10; i++) {
            vec2 lp = rot2(leafAng[i]) * (pq - leafPos[i]);
            float ld = sdEllipse(lp, vec2(0.019, 0.0115));
            if (ld < leavesD) {
                leavesD = ld;
                leafShade = hash11(float(i) * 4.3 + 1.2);
            }
        }
        float stemD = sdSegment(pq, vec2(-0.022, 0.046), vec2(-0.065, -0.020)) - 0.0022;
        stemD = min(stemD, sdSegment(pq, vec2(-0.065, -0.020), vec2(-0.048, -0.080)) - 0.0019);
        leavesD = min(leavesD, stemD);

        float leafMask = smoothstep(px, -px, leavesD);
        if (leafMask > 0.001) {
            vec3 lCol = mix(vec3(0.09, 0.26, 0.13), vec3(0.22, 0.44, 0.21), leafShade);
            lCol += vec3(0.42, 0.25, 0.06) * smoothstep(-0.035, 0.042, pq.x) * fireFlicker * 0.48;
            col = mix(col, lCol, leafMask);
        }
        float potMask = smoothstep(px, -px, potD);
        if (potMask > 0.001) {
            float cylLit = smoothstep(-0.036, 0.036, pq.x);
            vec3 terra = mix(vec3(0.32, 0.12, 0.07), vec3(0.68, 0.29, 0.14), cylLit);
            // Subtle shadow line directly under pot lip
            float rimShade = smoothstep(0.012, 0.021, pq.y) * step(pq.y, 0.022);
            terra *= (1.0 - rimShade * 0.35);
            terra += vec3(0.30, 0.14, 0.04) * fireFlicker * pow(cylLit, 2.0);
            col = mix(col, terra, potMask);
        }
    }

    // 4c. Glowing Pillar Candles on right side of mantel (renders in BOTH standalone & overlay!)
    {
        vec2 cBase = vec2(fpX + 0.265, mantelTopY);
        float sway = sin(t * 4.2 + at * 1.8) * (0.0035 + u_mid * 0.0065);
        vec2 cFlamePos  = cBase + vec2(0.000, 0.104);
        vec2 cFlamePos2 = cBase + vec2(-0.042, 0.068);

        // Warm golden candlelight halo (in overlay, tighten cleanly so luma-key has zero muddy dark ring!)
        if (!overlay) {
            float halo1 = exp(-length(uv - (cFlamePos + vec2(sway, 0.006))) * 9.5) * (0.68 + u_mid * 0.35);
            float halo2 = exp(-length(uv - (cFlamePos2 + vec2(sway * 0.8, 0.004))) * 12.5) * (0.52 + u_treble * 0.30);
            col += vec3(1.0, 0.62, 0.20) * (halo1 * 0.44 + halo2 * 0.28);
        } else {
            float h1 = smoothstep(0.14, 0.82, exp(-length(uv - (cFlamePos + vec2(sway, 0.006))) * 34.0));
            float h2 = smoothstep(0.14, 0.82, exp(-length(uv - (cFlamePos2 + vec2(sway * 0.8, 0.004))) * 40.0));
            col += vec3(1.0, 0.72, 0.24) * (h1 * 0.65 + h2 * 0.50) * (0.75 + u_mid * 0.35);
        }

        if (!overlay) {
            float saucerD = sdRoundBox(uv - (cBase + vec2(-0.018, 0.005)), vec2(0.052, 0.005), 0.003);
            float wax1 = sdRoundBox(uv - (cBase + vec2(0.000, 0.046)), vec2(0.019, 0.042), 0.004);
            float wax2 = sdRoundBox(uv - (cBase + vec2(-0.042, 0.028)), vec2(0.015, 0.024), 0.004);
            // Melted wax drip beads
            float drip1 = sdSegment(uv, cBase + vec2(-0.012, 0.085), cBase + vec2(-0.012, 0.063)) - 0.0035;
            float drip2 = sdSegment(uv, cBase + vec2(0.009, 0.085), cBase + vec2(0.009, 0.072)) - 0.0030;
            float waxD = smin(min(wax1, wax2), min(drip1, drip2), 0.003);
            float waxM = smoothstep(px, -px, waxD);
            if (waxM > 0.001) {
                float topGlow = exp(-length(uv - cFlamePos) * 24.0) + exp(-length(uv - cFlamePos2) * 30.0);
                vec3 waxCol = vec3(0.76, 0.65, 0.50) + vec3(0.45, 0.26, 0.08) * topGlow;
                // Gentle vertical cylinder shading
                float wEdge = smoothstep(0.019, 0.004, abs(uv.x - cBase.x));
                waxCol *= (0.86 + 0.16 * wEdge);
                col = mix(col, waxCol, waxM);
            }
            // Tiny dark wicks
            float wick1 = sdSegment(uv, cBase + vec2(0.0, 0.086), cFlamePos - vec2(0.0, 0.007)) - 0.0012;
            float wick2 = sdSegment(uv, cBase + vec2(-0.042, 0.051), cFlamePos2 - vec2(0.0, 0.005)) - 0.0011;
            col = mix(col, vec3(0.08, 0.05, 0.04), smoothstep(px, -px, min(wick1, wick2)));
            col = mix(col, vec3(0.54, 0.38, 0.16), smoothstep(px, -px, saucerD));
        }

        // Crisp swaying teardrop candle flames (2 candles)
        for (int ci = 0; ci < 2; ci++) {
            vec2 fp = (ci == 0) ? cFlamePos : cFlamePos2;
            float sc = (ci == 0) ? 1.0 : 0.80;
            vec2 q = (uv - fp) / sc;
            float topTipY = 0.022 + u_mid * 0.006 + u_treble * 0.003;
            vec2 tip = vec2(sway * 1.4, topTipY);
            float teardrop = sdUnevenCapsule(q, vec2(0.0, -0.006), tip, 0.0078, 0.0008);
            float fm = smoothstep(px * 1.3, -px * 0.7, teardrop);
            float innerCore = smoothstep(0.009, 0.001, length((q - vec2(sway * 0.25, -0.002)) * vec2(1.3, 0.9)));
            float blueBase = smoothstep(0.005, 0.0, length(q - vec2(0.0, -0.008)));
            vec3 fCol = mix(vec3(1.0, 0.48, 0.06), vec3(1.0, 0.97, 0.82), innerCore);
            fCol = mix(fCol, vec3(0.35, 0.55, 1.0), blueBase * 0.45);
            col = mix(col, fCol * 1.15, fm);
        }
    }

    // =========================================================================
    // 5. FIREBOX INTERIOR, LAYERED DANCING FLAMES & GLOWING CHARRED LOGS
    // =========================================================================
    float inFirebox = smoothstep(px, -px, fireboxD);
    if (inFirebox > 0.001) {
        vec3 fbCol = vec3(0.0);

        if (!overlay) {
            // Soot-darkened interior firebricks illuminated warmly by the flames
            vec2 bp = vec2(uv.x - fpX, uv.y) * vec2(18.0, 32.0);
            float brow = floor(bp.y);
            bp.x += mod(brow, 2.0) * 0.5;
            vec2 bf = fract(bp) - 0.5;
            float bMortar = smoothstep(0.40, 0.48, max(abs(bf.x), abs(bf.y)));
            vec3 backBrick = mix(vec3(0.065, 0.030, 0.024), vec3(0.028, 0.014, 0.013), bMortar);
            float backGlow = exp(-length((uv - vec2(fpX, -0.055)) * vec2(2.6, 3.0)) * 2.2) * fireFlicker;
            fbCol = backBrick + vec3(0.66, 0.17, 0.03) * backGlow * (1.0 - bMortar * 0.5);
        }

        vec2 fq = uv - vec2(fpX, -0.112);
        float specBand = specAt(clamp((fq.x + 0.16) / 0.32, 0.0, 1.0));

        // ---- 5a. Back Roaring Flame Layer (behind the foreground logs!) ----
        float fBack = evalFlameField(fq - vec2(0.0, 0.008), t, at, specBand, 1.05, 0.0);
        // Soft radial flame aura (only inside standalone firebox; overlay uses soft smooth radial bloom)
        if (!overlay) {
            float backAura = smoothstep(0.02, 0.42, fBack);
            fbCol += vec3(0.95, 0.22, 0.03) * backAura * 0.44 * fireFlicker;
        }

        float backBody = smoothstep(0.14, 0.28, fBack);
        float backTemp = clamp((fBack - 0.10) * 0.96, 0.0, 0.94);
        vec3 backFlameCol = flamePalette(backTemp);
        fbCol = mix(fbCol, backFlameCol * (1.04 + u_drum * 0.16), backBody);

        // ---- 5b. Glowing Hot Coal Bed along firebox floor ----
        float coalY = -0.140 + 0.014 * vnoise2(vec2(uv.x * 32.0, 3.1));
        float coalD = uv.y - coalY;
        float coalWidth = smoothstep(0.180, 0.125, abs(uv.x - fpX));
        if (coalD < 0.022 && coalWidth > 0.01) {
            float coalN = vnoise2(vec2(uv.x * 52.0, uv.y * 52.0 + t * 0.30));
            float coalN2 = vnoise2(vec2(uv.x * 110.0, uv.y * 110.0));
            float coalPulse = 0.75 + 0.25 * sin(t * 3.2 + coalN * 6.2) + u_bass * 0.35 + u_drum * 0.42;
            float coalMask = smoothstep(0.006, -0.005, coalD) * coalWidth;
            vec3 coalCol = mix(vec3(0.16, 0.02, 0.01), vec3(1.0, 0.42, 0.05), pow(coalN, 1.25) * coalPulse);
            coalCol += vec3(1.0, 0.85, 0.32) * smoothstep(0.66, 0.88, coalN2 * coalN) * coalPulse;
            if (overlay) {
                // Feather coal bottom cleanly to 0 in overlay mode so there's zero flat bottom cutoff!
                float ovCoalFade = smoothstep(-0.151, -0.142, uv.y);
                fbCol = mix(fbCol, max(coalCol, vec3(0.55, 0.16, 0.03)) * ovCoalFade, coalMask * ovCoalFade);
            } else {
                fbCol = mix(fbCol, coalCol, coalMask);
            }
        }

        // ---- 5c. 3 Stacked Glowing Charred Logs (criss-crossed pyramid nestled in flames) ----
        vec2 logA0 = vec2(fpX - 0.148, -0.116), logA1 = vec2(fpX + 0.056, -0.042);
        vec2 logB0 = vec2(fpX + 0.145, -0.114), logB1 = vec2(fpX - 0.052, -0.044);
        vec2 logC0 = vec2(fpX - 0.124, -0.126), logC1 = vec2(fpX + 0.122, -0.123);

        float dLogA = sdSegment(uv, logA0, logA1) - 0.0195;
        float dLogB = sdSegment(uv, logB0, logB1) - 0.0190;
        float dLogC = sdSegment(uv, logC0, logC1) - 0.0180;
        float onLogs = smoothstep(px, -px, min(dLogA, min(dLogB, dLogC)));

        for (int li = 0; li < 3; li++) {
            float ld = (li == 0) ? dLogA : ((li == 1) ? dLogB : dLogC);
            if (ld < px * 2.0) {
                float lm = smoothstep(px, -px, ld);
                float barkN = vnoise2(uv * vec2(65.0, 125.0) + float(li) * 7.1);
                float cracks = smoothstep(0.66, 0.84, barkN);
                float rimHeat = smoothstep(-0.011, -0.0005, ld);
                float centerHeat = exp(-abs(uv.x - fpX) * 6.5);
                vec3 charCol = overlay ? vec3(0.28, 0.08, 0.03) : vec3(0.085, 0.040, 0.028);
                charCol += vec3(1.0, 0.36, 0.04) * cracks * (0.65 + u_bass * 0.45 + u_drum * 0.40) * (0.50 + 0.70 * centerHeat);
                charCol += vec3(1.0, 0.62, 0.15) * rimHeat * (0.55 + 0.55 * centerHeat) * fireFlicker;
                fbCol = mix(fbCol, charCol, lm);
            }
        }

        // Cast-iron andiron legs holding the logs
        if (!overlay) {
            float ironL = sdRoundBox(uv - vec2(fpX - 0.118, -0.138), vec2(0.007, 0.018), 0.0025);
            float ironR = sdRoundBox(uv - vec2(fpX + 0.118, -0.138), vec2(0.007, 0.018), 0.0025);
            fbCol = mix(fbCol, vec3(0.035, 0.028, 0.032), smoothstep(px, -px, min(ironL, ironR)));
        }

        // ---- 5d. Foreground Licking Flame Tongues & Incandescent Golden Core ----
        float fFront = evalFlameField(fq - vec2(0.0, 0.006), t * 1.15, at, specBand, 0.84, 2.7);
        float fgMask = smoothstep(0.28, 0.46, fFront) * smoothstep(-0.008, 0.042, fq.y);
        // Let the dark glowing charred cross-logs peek slightly through the foreground licks!
        fgMask *= mix(0.92, 0.56, onLogs * smoothstep(0.06, 0.01, fq.y));
        float heartGlow = exp(-length((fq - vec2(0.0, 0.036)) * vec2(11.5, 13.5)));
        float fgTemp = clamp((fFront - 0.22) * 1.16 + heartGlow * (0.44 + u_bass * 0.22 + u_drum * 0.25), 0.0, 1.0);
        vec3 fgCol = flamePalette(fgTemp);
        fbCol = mix(fbCol, fgCol * (1.06 + u_drum * 0.18), fgMask);

        fbCol += vec3(1.0, 0.54, 0.12) * heartGlow * 0.28 * fireFlicker;

        if (!overlay) {
            float archEdgeAO = smoothstep(0.018, 0.0, -fireboxD);
            fbCol *= (1.0 - archEdgeAO * 0.40);
        }

        col = mix(col, fbCol, inFirebox);
    }

    // Lush volumetric hearth bloom spilling softly into the room (clean crisp glow in overlay!)
    {
        float bloomD = length((uv - vec2(fpX, -0.055)) * vec2(1.22, 1.55));
        if (!overlay) {
            col += vec3(1.0, 0.40, 0.08) * exp(-bloomD * 4.0) * 0.24 * fireFlicker;
            col += vec3(1.0, 0.66, 0.20) * exp(-bloomD * 9.5) * 0.14 * fireFlicker;
        } else {
            // Threshold outer tail in overlay so luma-key stays crisp without a dim brown ring
            float ovBloom = smoothstep(0.18, 0.85, exp(-bloomD * 10.5));
            col += vec3(1.0, 0.58, 0.14) * ovBloom * 0.34 * fireFlicker;
        }
    }

    // =========================================================================
    // 6. RISING GLOWING EMBERS & SPARKS (u_treble brightness + u_drum surge)
    // =========================================================================
    {
        float drumSurge = u_drum * 0.055;
        for (int i = 0; i < 22; i++) {
            float fi = float(i);
            float r1 = hash11(fi * 17.3 + 1.9);
            float r2 = hash11(fi * 31.7 + 8.3);
            float speed = 0.20 + r1 * 0.26;
            float life = fract(t * speed + at * 0.12 + r2);
            float ex = fpX + (r1 - 0.5) * 0.25
                + sin(life * 7.8 + fi * 2.3 + t * 1.4) * (0.025 + life * 0.024)
                + life * 0.045 * (r2 - 0.35);
            float ey = -0.095 + life * (0.28 + drumSurge * (0.6 + r1));
            float fade = smoothstep(0.0, 0.12, life) * smoothstep(1.0, 0.55, life);
            float sparkR = (0.0020 + 0.0022 * (1.0 - life)) * (0.85 + u_treble * 0.55 + u_drum * 0.45);
            float dSpark = length(uv - vec2(ex, ey));
            float core = smoothstep(sparkR, sparkR * 0.2, dSpark);
            float glow = overlay
                ? smoothstep(0.22, 0.85, exp(-dSpark * 220.0)) * 0.45
                : exp(-dSpark * 120.0) * 0.55;
            float clipGate = (fireboxD < 0.015) ? 1.0 : (0.55 * smoothstep(0.0, 0.38, u_treble + u_drum));
            vec3 eCol = mix(vec3(1.0, 0.50, 0.09), vec3(1.0, 0.94, 0.56), core);
            col += eCol * (core + glow) * fade * clipGate * (0.72 + u_treble * 0.65 + u_drum * 0.55);
        }
    }

    // =========================================================================
    // 7. COZY WOVEN CIRCULAR RUG (Foreground center-right)
    // =========================================================================
    vec2 rugC = vec2(0.24, -0.345);
    vec2 rugR = vec2(0.415, 0.115);
    if (!overlay) {
        float rugShad = smoothstep(0.020, -0.008, sdEllipse(uv - (rugC + vec2(0.008, -0.010)), rugR * 1.02));
        col *= (1.0 - rugShad * 0.48);

        float rugD = sdEllipse(uv - rugC, rugR);
        float rugMask = smoothstep(px, -px, rugD);
        if (rugMask > 0.001) {
            vec2 rq = (uv - rugC) / rugR;
            float rr = length(rq);
            float ang = atan(rq.y, rq.x);

            float braid = 0.5 + 0.5 * sin(ang * 44.0 + floor(rr * 10.0) * 1.9);
            float stitch = 0.88 + 0.12 * sin(rr * 95.0) * braid;

            vec3 rCol = vec3(0.46, 0.16, 0.12);
            rCol = mix(rCol, vec3(0.68, 0.52, 0.34), smoothstep(0.28, 0.31, rr));
            rCol = mix(rCol, vec3(0.18, 0.28, 0.26), smoothstep(0.42, 0.45, rr));
            rCol = mix(rCol, vec3(0.74, 0.44, 0.18), smoothstep(0.62, 0.65, rr));
            rCol = mix(rCol, vec3(0.42, 0.13, 0.11), smoothstep(0.74, 0.77, rr));
            rCol = mix(rCol, vec3(0.62, 0.48, 0.34), smoothstep(0.90, 0.93, rr));

            if (rr > 0.45 && rr < 0.62) {
                float dia = abs(fract(ang * 4.46) - 0.5) * 2.0 + abs((rr - 0.535) / 0.085);
                rCol = mix(rCol, vec3(0.80, 0.64, 0.42), smoothstep(0.62, 0.48, dia) * 0.65);
            }

            rCol *= stitch * (0.92 + 0.12 * vnoise2(uv * 90.0));

            float rugFire = smoothstep(0.95, -0.85, rq.x) * fireFlicker;
            rCol *= (0.48 + 0.56 * rugFire);
            rCol += vec3(0.42, 0.16, 0.04) * pow(max(0.0, 1.0 - (rq.x + 0.4) * 0.7), 2.0) * 0.35 * fireFlicker;
            rCol += vec3(0.05, 0.08, 0.16) * smoothstep(0.2, 1.0, rq.x);

            col = mix(col, rCol, rugMask);
        }
    }

    // =========================================================================
    // 8. ADORABLE CURLED-UP SLEEPING TABBY / GINGER CAT (Foreground Center-Right)
    // =========================================================================
    {
        vec2 catC = vec2(0.225, -0.292);
        // Gentle peaceful rhythmic breathing synced to u_audioTime
        float breath = 0.5 + 0.5 * sin(at * 1.15 + t * 0.55);
        float bLift = breath * (0.0085 + u_bass * 0.0035);

        if (!overlay) {
            float catShad = smoothstep(0.032, -0.010, sdEllipse(uv - (catC + vec2(0.018, -0.068)), vec2(0.205, 0.038)));
            col *= (1.0 - catShad * 0.56);
        }

        // ---- 8a. Curled Body (Plump arched back + hip + shoulder cushion) ----
        vec2 bp = rot2(-0.08) * (uv - (catC + vec2(0.052, 0.016 + bLift * 0.9)));
        float dBack  = sdEllipse(bp, vec2(0.146, 0.095 + bLift * 0.55));
        float dHip   = sdEllipse(uv - (catC + vec2(0.128, -0.014 + bLift * 0.3)), vec2(0.086, 0.065));
        float dChest = sdEllipse(uv - (catC + vec2(-0.030, -0.020 + bLift * 0.4)), vec2(0.082, 0.056));
        float dBody  = smin(smin(dBack, dHip, 0.032), dChest, 0.030);
        dBody = smax(dBody, -(uv.y - (catC.y - 0.070)), 0.016);

        float bodyMask = smoothstep(px, -px, dBody);
        if (bodyMask > 0.001) {
            float fur = vnoise2((uv - catC) * vec2(78.0, 125.0));
            vec3 gingerLit  = vec3(0.95, 0.50, 0.17);
            vec3 gingerMid  = vec3(0.76, 0.34, 0.11);
            vec3 gingerShad = vec3(0.30, 0.13, 0.09);
            vec3 creamFur   = vec3(0.96, 0.82, 0.62);

            vec2 bNorm = clamp((uv - (catC + vec2(0.045, 0.005))) / vec2(0.16, 0.10), -1.0, 1.0);
            float fireLit = clamp(0.58 - bNorm.x * 0.52 + bNorm.y * 0.20, 0.0, 1.0);
            vec3 furCol = mix(gingerShad, mix(gingerMid, gingerLit, smoothstep(0.32, 0.95, fireLit)), smoothstep(0.0, 0.85, fireLit));

            // 4 soft velvety curved mackerel-tabby stripes wrapping down from the spine
            vec2 sp = uv - (catC + vec2(0.055, 0.010 + bLift * 0.5));
            float curvedX = sp.x + sp.y * sp.y * 2.1 - sp.y * 0.35;
            float stripeWave = cos((curvedX - 0.01) * 64.0 + (fur - 0.5) * 0.45);
            float spineFade = smoothstep(-0.032, 0.036, sp.y) * smoothstep(-0.115, -0.055, sp.x) * smoothstep(0.175, 0.115, sp.x);
            float stripeMask = smoothstep(0.36, 0.84, stripeWave) * spineFade;
            furCol = mix(furCol, furCol * vec3(0.56, 0.36, 0.28), stripeMask * 0.74);

            // Soft cream-peach fur along lower tucked belly
            float bellyMask = smoothstep(0.058, 0.014, length((uv - (catC + vec2(0.010, -0.048))) * vec2(0.85, 1.6)));
            furCol = mix(furCol, creamFur * (0.58 + 0.42 * fireLit), bellyMask * 0.72);

            // Warm flickering orange firelight rim along fire-facing contour & upper spine
            float rimEdge = smoothstep(-0.022, -0.001, dBody);
            float fireFacing = smoothstep(0.35, -0.75, bNorm.x) + smoothstep(0.28, 0.92, bNorm.y) * 0.65;
            furCol += vec3(1.00, 0.56, 0.14) * rimEdge * clamp(fireFacing, 0.0, 1.25) * 0.68 * fireFlicker;
            float moonFacing = smoothstep(0.35, 0.92, bNorm.x) * smoothstep(-0.1, 0.7, bNorm.y);
            if (!overlay) {
                furCol += vec3(0.16, 0.24, 0.45) * rimEdge * moonFacing * 0.48;
            } else {
                furCol = max(furCol, vec3(0.38, 0.18, 0.08));
            }

            furCol *= (0.94 + 0.12 * fur);
            col = mix(col, furCol, bodyMask);
        }

        // ---- 8b. Tucked Front Paws (resting snugly under chin) ----
        vec2 paw1C = catC + vec2(-0.114, -0.056);
        vec2 paw2C = catC + vec2(-0.052, -0.060);
        float dPaw1 = sdEllipse(rot2(-0.12) * (uv - paw1C), vec2(0.034, 0.019));
        float dPaw2 = sdEllipse(rot2(0.10) * (uv - paw2C), vec2(0.029, 0.018));
        float dPaws = min(dPaw1, dPaw2);
        float pawMask = smoothstep(px, -px, dPaws);
        if (pawMask > 0.001) {
            vec3 pawCol = mix(vec3(0.84, 0.65, 0.46), vec3(0.99, 0.87, 0.70), smoothstep(0.025, -0.025, (uv.x - paw1C.x)));
            float toe1 = sdSegment(uv, paw1C + vec2(-0.013, -0.016), paw1C + vec2(-0.009, -0.002));
            float toe2 = sdSegment(uv, paw1C + vec2(0.002, -0.017), paw1C + vec2(0.004, -0.003));
            float toes = smoothstep(0.0024, 0.0008, min(toe1, toe2));
            pawCol = mix(pawCol, vec3(0.45, 0.25, 0.16), toes * 0.65);
            pawCol += vec3(1.0, 0.56, 0.16) * smoothstep(-0.009, -0.001, dPaws) * 0.45 * fireFlicker;
            col = mix(col, pawCol, pawMask);
        }

        // ---- 8c. Curled Fluffy Ringed Tail tucked seamlessly from right hip around FRONT-BOTTOM ----
        {
            float tailSway = sin(at * 0.85 + t * 0.45) * (0.004 + u_mid * 0.0055);
            // Seated snugly along the lower-right hip curving around front belly to fluffy cream tip by the paws
            vec2 tCenter = catC + vec2(0.052, 0.020);
            vec2 tScale = vec2(1.0, 1.90);
            vec2 tq = (uv - tCenter) * tScale;
            // Starts seamlessly inside lower-right hip (-0.42 rad) and curls around bottom to fluffy front tip (-2.26 rad)
            float tMid = -1.34;
            float tHalf = 0.92;
            float tAng = atan(tq.y, tq.x);
            float tPos = clamp((-0.42 - tAng) / 1.84, 0.0, 1.0); // 0 = base tucked into hip, 1 = fluffy tip near front paws
            tq.y -= tailSway * tPos * 1.4;

            float tailArc = sdArcSimple(tq, vec2(0.0), 0.142, tMid, tHalf) / 1.45;
            float tailThick = mix(0.017, 0.025, smoothstep(0.0, 0.85, tPos));
            float dTail = tailArc - tailThick;

            // Soft contact crease separating tail from body behind it
            float tailCrease = smoothstep(0.014, -0.002, dTail - 0.005) * smoothstep(0.08, 0.24, tPos);
            col *= (1.0 - tailCrease * (overlay ? 0.10 : 0.26));

            float tailMask = smoothstep(px, -px, dTail) * smoothstep(0.0, 0.09, tPos);
            if (tailMask > 0.001) {
                float tLit = clamp(0.28 + 0.72 * tPos, 0.0, 1.0);
                vec3 tBase = mix(vec3(0.36, 0.15, 0.09), vec3(0.92, 0.47, 0.16), tLit);

                // Crisp auburn tabby rings along tail + adorable fluffy cream tail tip
                float rings = smoothstep(0.25, 0.70, sin(tPos * 20.0 + 0.6));
                tBase = mix(tBase, tBase * vec3(0.54, 0.35, 0.28), rings * 0.78 * (1.0 - smoothstep(0.75, 0.87, tPos)));
                tBase = mix(tBase, vec3(0.97, 0.85, 0.66) * (0.70 + 0.30 * tLit), smoothstep(0.78, 0.90, tPos));

                // Warm firelight edge glow on the front-facing curve of the tail
                float edgeRim = smoothstep(-0.014, -0.001, dTail);
                tBase += vec3(1.0, 0.56, 0.15) * edgeRim * (0.35 + 0.65 * tPos) * 0.56 * fireFlicker;
                if (overlay) tBase = max(tBase, vec3(0.34, 0.16, 0.07));
                col = mix(col, tBase, tailMask);
            }
        }

        // ---- 8d. Adorable Nestled Head, Pointed Ears, Peaceful Sleeping Face & Whiskers ----
        {
            vec2 headC = catC + vec2(-0.088, -0.004 + bLift * 0.3);
            float headTilt = -0.08; // gentle cozy tilt slightly down toward fire/paws
            vec2 hp = rot2(-headTilt) * (uv - headC);

            float earTwitch = pow(max(0.0, sin(t * 0.75 + 1.1)), 22.0) * (0.04 + u_treble * 0.08);

            // Soft drop shadow cast by head onto body/paws
            float headShad = smoothstep(0.022, -0.005, sdEllipse(hp - vec2(0.010, -0.014), vec2(0.072, 0.056)));
            col *= (1.0 - headShad * (overlay ? 0.15 : 0.32));

            // Plump cranium + soft chubby cheeks + subtle cheek fur tufts
            float dCranium = sdCircle(hp - vec2(0.0, 0.010), 0.057);
            float dCheeks  = sdEllipse(hp - vec2(0.0, -0.010), vec2(0.072, 0.047));
            float dSkull   = smin(dCranium, dCheeks, 0.022);

            // Balanced unmistakable pointed triangular cat ears with rounded tips
            vec2 lEarTip = vec2(-0.058 - earTwitch * 0.03, 0.100 + earTwitch * 0.02);
            vec2 rEarTip = vec2(0.056, 0.099);
            float dEarL = sdTriangle(hp, vec2(-0.056, 0.026), vec2(-0.012, 0.056), lEarTip) - 0.0065;
            float dEarR = sdTriangle(hp, vec2(0.012, 0.056), vec2(0.056, 0.027), rEarTip) - 0.0065;
            float dHead = smin(dSkull, min(dEarL, dEarR), 0.008);

            // Soft warm pink inner ear triangles
            float dInEarL = sdTriangle(hp, vec2(-0.046, 0.036), vec2(-0.021, 0.054), lEarTip + vec2(0.007, -0.017)) - 0.003;
            float dInEarR = sdTriangle(hp, vec2(0.021, 0.054), vec2(0.045, 0.037), rEarTip + vec2(-0.007, -0.017)) - 0.003;

            float headMask = smoothstep(px, -px, dHead);
            if (headMask > 0.001) {
                float hFur = vnoise2(hp * 118.0 + 3.7);
                float hFireLit = clamp(0.60 - hp.x * 5.2 + hp.y * 1.4, 0.0, 1.0);

                vec3 hCol = mix(vec3(0.42, 0.18, 0.10), vec3(0.95, 0.51, 0.18), smoothstep(0.0, 0.95, hFireLit));
                if (overlay) hCol = max(hCol, vec3(0.36, 0.17, 0.08));

                // Classic cute tabby forehead stripes (3 soft russet marks between the ears) + cheek dashes
                float fStr1 = sdSegment(hp, vec2(-0.016, 0.034), vec2(-0.020, 0.058)) - 0.0038;
                float fStr2 = sdSegment(hp, vec2(-0.002, 0.030), vec2(-0.001, 0.060)) - 0.0042;
                float fStr3 = sdSegment(hp, vec2(0.013, 0.034), vec2(0.018, 0.057)) - 0.0038;
                float cStrL = min(
                    sdSegment(hp, vec2(-0.050, -0.002), vec2(-0.068, 0.002)) - 0.0028,
                    sdSegment(hp, vec2(-0.048, -0.014), vec2(-0.066, -0.013)) - 0.0026
                );
                float cStrR = min(
                    sdSegment(hp, vec2(0.044, -0.002), vec2(0.062, 0.002)) - 0.0028,
                    sdSegment(hp, vec2(0.042, -0.014), vec2(0.060, -0.013)) - 0.0026
                );
                float headStripes = smoothstep(0.004, -0.002, min(min(fStr1, min(fStr2, fStr3)), min(cStrL, cStrR)));
                hCol = mix(hCol, hCol * vec3(0.56, 0.38, 0.32), headStripes * 0.72);

                // Soft warm pink inner ears
                float inEarMask = smoothstep(px, -px, min(dInEarL, dInEarR));
                vec3 pinkEar = mix(vec3(0.74, 0.38, 0.38), vec3(0.99, 0.64, 0.58), hFireLit);
                hCol = mix(hCol, pinkEar, inEarMask * 0.88);

                // Soft cream muzzle & chin fluff
                float muzzleD = sdEllipse(hp - vec2(-0.004, -0.027), vec2(0.036, 0.022));
                float muzzleMask = smoothstep(0.012, -0.008, muzzleD);
                vec3 mCream = mix(vec3(0.78, 0.62, 0.48), vec3(0.99, 0.89, 0.74), hFireLit);
                hCol = mix(hCol, mCream, muzzleMask * 0.90);

                // Warm rosy cozy cheeks beneath the sleeping eyes
                float blushL = exp(-length((hp - vec2(-0.038, -0.016)) * vec2(52.0, 72.0)));
                float blushR = exp(-length((hp - vec2(0.030, -0.016)) * vec2(52.0, 72.0)));
                hCol = mix(hCol, vec3(0.96, 0.44, 0.38), clamp(blushL + blushR, 0.0, 1.0) * 0.40);

                // Peaceful closed sleeping eyes (gentle downward-curving resting eyelids ◡ ◡)
                float eyeL = sdArcSimple(hp, vec2(-0.027, 0.014), 0.0185, -1.5708, 0.74);
                float eyeR = sdArcSimple(hp, vec2(0.019, 0.014), 0.0185, -1.5708, 0.74);
                // Tiny delicate outer eyelash flicks
                float lashL = sdSegment(hp, vec2(-0.039, 0.000), vec2(-0.045, -0.003));
                float lashR = sdSegment(hp, vec2(0.031, 0.000), vec2(0.037, -0.003));
                float eyesD = min(min(eyeL, eyeR) - 0.0024, min(lashL, lashR) - 0.0014);
                float eyesMask = smoothstep(px * 1.1, -px * 0.8, eyesD);
                hCol = mix(hCol, vec3(0.18, 0.08, 0.06), eyesMask);

                // Adorable tiny 'w' sleeping smile below the nose (now properly curved upward-cupped!)
                float mL = sdArcSimple(hp, vec2(-0.0110, -0.0235), 0.0072, -1.5708, 1.08);
                float mR = sdArcSimple(hp, vec2(0.0030, -0.0235), 0.0072, -1.5708, 1.08);
                float mouthD = min(mL, mR) - 0.0015;
                hCol = mix(hCol, vec3(0.24, 0.11, 0.08), smoothstep(px, -px * 0.7, mouthD));

                // Tiny cute pink triangle nose sitting neatly above the 'w' smile!
                float noseD = sdTriangle(hp, vec2(-0.011, -0.014), vec2(0.003, -0.014), vec2(-0.004, -0.0215)) - 0.0020;
                float noseMask = smoothstep(px, -px, noseD);
                hCol = mix(hCol, vec3(0.98, 0.50, 0.54), noseMask);
                // Tiny specular highlight dot on pink nose
                float noseSpec = smoothstep(0.0030, 0.0008, length(hp - vec2(-0.0065, -0.0155)));
                hCol = mix(hCol, vec3(1.0, 0.86, 0.84), noseSpec * 0.65);

                // Luminous warm orange firelight rim along the left edge of the head & left ear
                float headRim = smoothstep(-0.014, -0.001, dHead);
                float headFireSide = smoothstep(0.015, -0.056, hp.x);
                hCol += vec3(1.00, 0.58, 0.16) * headRim * headFireSide * 0.74 * fireFlicker;
                hCol *= (0.95 + 0.10 * hFur);

                col = mix(col, hCol, headMask);
            }

            // Crisp delicate curved whiskers extending outside both cheeks
            float wDL = 1e5;
            wDL = min(wDL, sdSegment(hp, vec2(-0.044, -0.014), vec2(-0.098, -0.005)));
            wDL = min(wDL, sdSegment(hp, vec2(-0.045, -0.021), vec2(-0.103, -0.022)));
            wDL = min(wDL, sdSegment(hp, vec2(-0.043, -0.028), vec2(-0.095, -0.039)));
            float wMaskL = smoothstep(px * 1.2, 0.0, wDL - 0.0011);
            col = mix(col, mix(vec3(0.94, 0.78, 0.58), vec3(1.0, 0.86, 0.56), 0.45 * fireFlicker), wMaskL * 0.90);

            float wDR = 1e5;
            wDR = min(wDR, sdSegment(hp, vec2(0.036, -0.014), vec2(0.090, -0.006)));
            wDR = min(wDR, sdSegment(hp, vec2(0.037, -0.021), vec2(0.095, -0.022)));
            wDR = min(wDR, sdSegment(hp, vec2(0.035, -0.028), vec2(0.087, -0.038)));
            float wMaskR = smoothstep(px * 1.2, 0.0, wDR - 0.0011);
            col = mix(col, vec3(0.78, 0.62, 0.48), wMaskR * 0.74);
        }

        // ---- 8e. Dreamy Floating Sleep 'z' Motes & Star Sparkles (u_treble) ----
        for (int zi = 0; zi < 3; zi++) {
            float fz = float(zi);
            float phase = fract(t * 0.14 + fz * 0.333);
            vec2 zp = catC + vec2(-0.095 + phase * 0.075 + sin(phase * 6.28 + fz * 2.0) * 0.018,
                                  0.098 + phase * 0.165);
            float zScale = mix(0.009, 0.016, phase);
            float zFade = smoothstep(0.0, 0.18, phase) * smoothstep(1.0, 0.70, phase);
            float zd = sdZGlyph(uv - zp, zScale) - 0.0015;
            float zm = smoothstep(px * 1.4, -px * 0.5, zd);
            float zGlow = overlay ? exp(-max(zd, 0.0) * 190.0) * 0.25 : exp(-max(zd, 0.0) * 95.0) * 0.38;
            vec3 zCol = mix(vec3(1.0, 0.86, 0.54), vec3(0.92, 0.95, 1.0), 0.25);
            col += zCol * (zm * (overlay ? 0.95 : 0.68) + zGlow) * zFade * (0.45 + u_treble * 0.75);
        }

        for (int si = 0; si < 5; si++) {
            float fs = float(si);
            float sp = fract(t * (0.16 + fs * 0.03) + fs * 0.21);
            vec2 spPos = catC + vec2(-0.12 + fs * 0.065 + sin(t * 1.1 + fs * 2.4) * 0.022,
                                     0.075 + sp * 0.18);
            float sFade = smoothstep(0.0, 0.2, sp) * smoothstep(1.0, 0.65, sp);
            float tw = 0.5 + 0.5 * sin(t * 4.5 + fs * 13.0);
            float sd = sdStar4(uv - spPos, 0.0052 * (0.7 + 0.5 * tw));
            float sm = smoothstep(px * 1.2, -px * 0.4, sd);
            float sg = overlay ? exp(-length(uv - spPos) * 165.0) * 0.30 : exp(-length(uv - spPos) * 85.0) * 0.35;
            col += vec3(1.0, 0.90, 0.58) * (sm + sg) * sFade * (0.35 + u_treble * 0.95);
        }
    }

    // =========================================================================
    // 9. STEAMING CERAMIC MUG ON WOODEN COASTER BESIDE THE RUG (Standalone)
    // =========================================================================
    if (!overlay) {
        vec2 mugC = vec2(0.655, -0.345);
        float mShad = smoothstep(0.018, -0.005, sdEllipse(uv - (mugC + vec2(0.008, -0.043)), vec2(0.054, 0.016)));
        col *= (1.0 - mShad * 0.50);

        // Cozy little wooden coaster under the mug
        float coasterD = sdEllipse(uv - (mugC + vec2(0.0, -0.037)), vec2(0.048, 0.014));
        col = mix(col, vec3(0.28, 0.16, 0.09), smoothstep(px, -px, coasterD));

        // D-shaped handle on the right
        vec2 hq = uv - (mugC + vec2(0.036, 0.000));
        float handleD = abs(sdEllipse(hq, vec2(0.022, 0.024))) - 0.0058;
        handleD = max(handleD, -(hq.x + 0.004));
        float handleM = smoothstep(px, -px, handleD);

        // Mug cylinder body
        float bodyD = sdRoundBox(uv - mugC, vec2(0.038, 0.038), 0.010);
        float bodyM = smoothstep(px, -px, bodyD);

        float rimOuter = sdEllipse(uv - (mugC + vec2(0.0, 0.034)), vec2(0.037, 0.0105));
        float rimInner = sdEllipse(uv - (mugC + vec2(0.0, 0.034)), vec2(0.031, 0.0075));

        float mugLit = smoothstep(0.035, -0.035, uv.x - mugC.x);
        vec3 glaze = mix(vec3(0.14, 0.27, 0.30), vec3(0.32, 0.52, 0.50), mugLit);
        glaze += vec3(0.95, 0.52, 0.18) * pow(mugLit, 2.2) * 0.48 * fireFlicker;
        // Crisp specular firelight streak along left-front glazed curve
        float mugSpec = exp(-pow((uv.x - (mugC.x - 0.022)) / 0.005, 2.0)) * smoothstep(-0.025, 0.020, uv.y - mugC.y);
        glaze += vec3(1.0, 0.82, 0.58) * mugSpec * 0.35 * fireFlicker;
        glaze *= (0.94 + 0.10 * hash21(floor(uv * 220.0)));

        col = mix(col, glaze * 0.85, handleM);
        col = mix(col, glaze, bodyM);
        col = mix(col, glaze * 1.18, smoothstep(px, -px, rimOuter));
        col = mix(col, vec3(0.16, 0.08, 0.05), smoothstep(px, -px, rimInner));

        // Silky curling warm steam wisps rising above the mug
        vec2 sq = uv - (mugC + vec2(0.0, 0.044));
        if (sq.y > -0.005 && sq.y < 0.21 && abs(sq.x) < 0.075) {
            float steam = 0.0;
            for (int w = 0; w < 3; w++) {
                float fw = float(w);
                float phase = t * (0.9 + fw * 0.2) + at * 0.45 + fw * 2.1;
                float sx = (fw - 1.0) * 0.013 + sin(sq.y * 34.0 - phase) * (0.009 + sq.y * 0.09) * (0.85 + u_mid * 0.45);
                float width = 0.0055 + sq.y * 0.065;
                float ribbon = exp(-pow((sq.x - sx) / width, 2.0));
                float vFade = smoothstep(0.0, 0.025, sq.y) * smoothstep(0.185, 0.055, sq.y);
                steam += ribbon * vFade * (0.28 - fw * 0.03);
            }
            vec3 steamCol = mix(vec3(0.75, 0.78, 0.86), vec3(1.0, 0.82, 0.62), 0.55);
            col += steamCol * steam * (0.68 + u_mid * 0.35);
        }
    }

    // =========================================================================
    // 10. FLOATING WARM DUST MOTES & COZY FILM-TONED VIGNETTE
    // =========================================================================
    {
        for (int d = 0; d < 12; d++) {
            float fd = float(d);
            float r1 = hash11(fd * 23.1 + 4.7);
            float r2 = hash11(fd * 41.3 + 9.1);
            vec2 dp = vec2(
                -0.55 + r1 * 1.15 + sin(t * 0.35 + fd * 1.7) * 0.04,
                -0.25 + fract(r2 + t * 0.025) * 0.65
            );
            float distM = length(uv - dp);
            float mote = smoothstep(0.0045, 0.0008, distM);
            float inWarmBeam = exp(-length((dp - hearthPos) * vec2(1.0, 1.3)) * 1.5);
            float tw = 0.45 + 0.55 * sin(t * 2.2 + fd * 7.0);
            col += vec3(1.0, 0.78, 0.40) * mote * inWarmBeam * tw * (0.35 + u_treble * 0.65);
        }
    }

    if (!overlay) {
        float vig = 1.0 - dot(uv * vec2(0.55, 0.75), uv * vec2(0.55, 0.75)) * 0.52;
        col *= clamp(vig, 0.55, 1.0);
    }

    // Soft warm filmic tone mapping
    col = col / (1.0 + col * 0.24);
    col = pow(max(col, 0.0), vec3(0.96));
    return clamp(col, 0.0, 1.0);
}
