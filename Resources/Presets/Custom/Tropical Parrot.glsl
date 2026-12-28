// Tropical Parrot — Vivid Scarlet Macaw flying to the beat over a lush tropical island paradise (OpenGL 4.1 GLSL)
// Reacts to: u_audioTime (smooth figure-8 flight & rhythmic wingbeats), u_bass & u_drum (wing downstroke bursts,
// radiant beat halos & palm breeze sway), u_mid (palm frond sway, sunbeam warmth & beak chirp),
// u_treble (sparkling wingtip sun-motes & ocean sun-glitter), u_spectrum[24] (pulsing turquoise lagoon wave crests)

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

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdCapsule(vec2 p, vec2 a, vec2 b, float r) {
    return sdSegment(p, a, b) - r;
}

// Tapered curved feather vane from root a to tip b
float sdFeather(vec2 p, vec2 a, vec2 b, float rBase, float rTip, float bow) {
    vec2 pa = p - a, ba = b - a;
    float len2 = max(dot(ba, ba), 1e-6);
    float h = clamp(dot(pa, ba) / len2, 0.0, 1.0);
    float invL = inversesqrt(len2);
    vec2 perp = vec2(-ba.y, ba.x) * invL;
    vec2 q = pa - ba * h - perp * (sin(h * PI) * bow);
    float rad = mix(rBase, rTip, smoothstep(0.14, 1.0, h)) + sin(h * PI) * rBase * 0.22;
    return length(q) - rad;
}

// Crisp 4-point concave diamond star sparkle SDF
float sdStar4(vec2 p, float r, float sharp) {
    p = abs(p) / max(r, 1e-4);
    float d = pow(p.x, 0.55) + pow(p.y, 0.55) - 1.0;
    return d * r * 0.45 / max(sharp * 0.28, 0.5);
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

// Keep solid parrot pixels opaque under luma-key overlay (u_blendMode == 1)
vec3 ensureLumaOpaque(vec3 c, bool lumaKey) {
    if (!lumaKey) return c;
    float peak = max(c.r, max(c.g, c.b));
    if (peak < 0.295) {
        c += vec3(0.295 - peak) * vec3(0.95, 0.92, 1.0);
    }
    return c;
}

// --- Smooth Spectrum Lookup across u_spectrum[24] ---
float sampleSpectrum(float u) {
    float f = clamp(u, 0.0, 0.999) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    return mix(u_spectrum[i0], u_spectrum[i1], fract(f));
}

// --- Parrot Flight Path (Graceful Figure-8 Swooping Orbit synced to u_audioTime) ---
vec2 parrotFlightPos(float t, float beatLift) {
    float x = 0.34 * sin(t);
    float y = 0.110 + 0.095 * sin(2.0 * t) + 0.018 * cos(t) + beatLift;
    return vec2(x, y);
}

vec2 parrotFlightVel(float t) {
    float vx = 0.34 * cos(t);
    float vy = 0.190 * cos(2.0 * t) - 0.018 * sin(t);
    return vec2(vx, vy);
}

// --- Background: Radiant Golden-Hour Tropical Sky, Sun, Sunbeams, Clouds & Distant Volcanoes ---
vec3 renderTropicalSky(vec2 p, float aa) {
    float horizon = -0.105;
    float sy = clamp((p.y - horizon) / (0.50 - horizon), 0.0, 1.0);

    // Vibrant tropical cerulean zenith -> radiant turquoise mid-sky -> warm golden-peach horizon
    vec3 zenithCol = vec3(0.05, 0.42, 0.80);
    vec3 midSkyCol = vec3(0.18, 0.75, 0.89);
    vec3 peachCol  = vec3(1.00, 0.78, 0.56);
    vec3 goldHoriz = vec3(1.00, 0.92, 0.66);

    vec3 sky = mix(goldHoriz, peachCol, smoothstep(0.0, 0.24, sy));
    sky = mix(sky, midSkyCol, smoothstep(0.15, 0.60, sy));
    sky = mix(sky, zenithCol, smoothstep(0.54, 1.00, sy));

    // Glowing golden tropical sun in upper-left sky
    vec2 sunPos = vec2(-0.36, 0.195);
    vec2 sp = p - sunPos;
    float dSun = length(sp);
    float sunAng = atan(sp.y, sp.x);

    // Warm crepuscular sunbeams fanning across the sky (u_mid + u_bass)
    float rays = 0.5 + 0.5 * sin(sunAng * 10.0 + u_time * 0.16) * cos(sunAng * 6.0 - u_time * 0.10);
    float rayMask = exp(-dSun * 1.40) * smoothstep(-0.16, 0.08, p.y - horizon);
    sky += vec3(1.0, 0.85, 0.48) * rayMask * (0.14 + rays * 0.16) * (0.85 + u_mid * 0.28 + u_bass * 0.16);
    sky += vec3(1.0, 0.78, 0.42) * exp(-dSun * 3.1) * (0.48 + u_bass * 0.12);
    sky += vec3(1.0, 0.95, 0.76) * exp(-dSun * 11.5) * 0.68;

    // Radiant golden-white sun disc
    float sunR = 0.068 * (1.0 + u_bass * 0.035);
    vec3 sunDisc = mix(vec3(1.0, 0.90, 0.56), vec3(1.0, 0.99, 0.92), smoothstep(sunR, 0.0, dSun));
    sky = mix(sky, sunDisc, cov(dSun - sunR, aa * 1.6));

    // Soft drifting tropical cumulus clouds framing the upper sky
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float drift = mod(fi * 0.58 + u_time * (0.012 + fi * 0.0025) + 0.18, 2.3) - 1.15;
        float cy = (i == 0) ? 0.31 : (i == 1) ? 0.04 : (i == 2) ? 0.36 : 0.25;
        float sc = (i == 0) ? 1.08 : (i == 1) ? 0.82 : (i == 2) ? 0.92 : 0.78;
        vec2 cp = (p - vec2(drift, cy)) / sc;

        if (abs(cp.x) < 0.28 && abs(cp.y) < 0.14) {
            float dC = sdCircle(cp - vec2(-0.078, 0.002), 0.042);
            dC = smin(dC, sdCircle(cp - vec2(-0.018, 0.028), 0.056), 0.022);
            dC = smin(dC, sdCircle(cp - vec2(0.050, 0.018), 0.046), 0.022);
            dC = smin(dC, sdCircle(cp - vec2(0.098, -0.002), 0.032), 0.018);
            dC = smax(dC, -(cp.y + 0.022), 0.018);

            float cloudM = smoothstep(0.007, -0.007, dC);
            if (cloudM > 0.001) {
                float sunSide = smoothstep(0.10, -0.08, cp.x - (sunPos.x - drift) * 0.25);
                float topLit = smoothstep(-0.022, 0.055, cp.y);
                vec3 cloudShadow = mix(vec3(0.70, 0.78, 0.89), vec3(0.98, 0.78, 0.70), smoothstep(0.32, 0.04, cy));
                vec3 cloudLit = mix(vec3(1.0, 0.98, 0.93), vec3(1.0, 0.94, 0.80), sunSide * 0.45);
                vec3 cloudCol = mix(cloudShadow, cloudLit, clamp(topLit * 0.80 + sunSide * 0.22, 0.0, 1.0));
                float rim = smoothstep(-0.012, 0.0, dC) * topLit;
                cloudCol += vec3(0.16, 0.12, 0.05) * rim;
                sky = mix(sky, cloudCol, cloudM * 0.84);
            }
        }
    }

    // Tiny distant seabird V-silhouettes drifting lazily near the distant volcano for postcard scale
    for (int b = 0; b < 3; b++) {
        float fb = float(b);
        vec2 bp = vec2(-0.56 + fb * 0.065 + sin(u_time * 0.22 + fb) * 0.025, 0.115 + fb * 0.026 + cos(u_time * 0.4 + fb) * 0.008);
        vec2 q = p - bp;
        if (abs(q.x) < 0.025 && abs(q.y) < 0.020) {
            float flap = sin(u_time * 4.5 + fb * 2.1) * 0.003;
            float wing = abs(q.y - (abs(q.x) * 0.45 - pow(abs(q.x) * 28.0, 2.0) * 0.004 + flap * abs(q.x) * 45.0));
            float birdM = smoothstep(0.0022, 0.0008, wing) * smoothstep(0.015, 0.011, abs(q.x));
            sky = mix(sky, vec3(0.18, 0.36, 0.46), birdM * 0.55);
        }
    }

    // Distant volcanic mountain ridge (layered emerald-teal islands along horizon)
    float farH = horizon
        + 0.145 * exp(-pow((p.x + 0.66) * 3.2, 2.0))
        + 0.095 * exp(-pow((p.x + 0.42) * 4.5, 2.0))
        + 0.072 * exp(-pow((p.x - 0.10) * 3.8, 2.0))
        + 0.012 * sin(p.x * 16.0 + 1.2) * smoothstep(-0.9, -0.2, p.x) * smoothstep(0.35, -0.1, p.x);
    float farMask = smoothstep(aa * 1.8, -aa * 1.8, p.y - farH) * step(horizon - 0.005, p.y);
    if (farMask > 0.001) {
        // Faceted tropical volcanic ridge shading
        float ridgeLine = sin((p.x + 0.66) * 14.0 + (p.y - horizon) * 18.0) * 0.5 + 0.5;
        float slopeSun = smoothstep(0.08, -0.10, (p.x + 0.64) * 0.5);
        vec3 farCol = mix(vec3(0.13, 0.44, 0.55), vec3(0.24, 0.60, 0.52), slopeSun * 0.45 + ridgeLine * 0.25 + smoothstep(horizon, farH, p.y) * 0.30);
        farCol = mix(farCol, vec3(0.95, 0.85, 0.68), smoothstep(0.08, 0.0, p.y - horizon) * 0.34);
        sky = mix(sky, farCol, farMask);
    }

    // Closer lush emerald volcanic ridge behind the right cove with sunlit ridge facets
    float nearH = horizon
        + 0.175 * exp(-pow((p.x - 0.66) * 3.0, 2.0))
        + 0.098 * exp(-pow((p.x - 0.40) * 4.8, 2.0))
        + 0.011 * sin(p.x * 23.0) * smoothstep(0.18, 0.45, p.x);
    float nearMask = smoothstep(aa * 1.6, -aa * 1.6, p.y - nearH) * step(horizon - 0.005, p.y);
    if (nearMask > 0.001) {
        float ridge = smoothstep(0.70, 0.42, p.x);
        float gully = smoothstep(0.35, 0.72, sin((p.x - 0.58) * 26.0 - (p.y - horizon) * 18.0) * 0.5 + 0.5);
        float canopy = vnoise2(p * 42.0) * 0.16 + vnoise2(p * 92.0) * 0.08;
        vec3 mtnShadow = vec3(0.06, 0.35, 0.35);
        vec3 mtnLit = vec3(0.26, 0.68, 0.34);
        vec3 mtnCol = mix(mtnShadow, mtnLit, clamp(ridge * 0.62 + gully * 0.22 + canopy, 0.0, 1.0));
        mtnCol += vec3(0.25, 0.22, 0.06) * ridge * smoothstep(0.05, 0.14, p.y - horizon);
        mtnCol = mix(mtnCol, vec3(0.74, 0.89, 0.79), smoothstep(0.05, 0.0, p.y - horizon) * 0.30);
        sky = mix(sky, mtnCol, nearMask);
    }

    return sky;
}

// --- Crystal-Clear Turquoise Ocean with Glassy Ripples, Sun Glitter & u_spectrum[24] Pulsing Waves ---
vec3 renderOcean(vec2 p, float aa) {
    float horizon = -0.105;
    float depth = clamp((horizon - p.y) / (horizon + 0.50), 0.0, 1.0);
    float persp = 1.0 / (depth + 0.14);

    // Deep cerulean-turquoise horizon -> vibrant tropical lagoon -> translucent mint-aqua shallows
    vec3 deepSea     = vec3(0.04, 0.47, 0.74);
    vec3 midLagoon   = vec3(0.03, 0.73, 0.80);
    vec3 shallowMint = vec3(0.16, 0.90, 0.83);

    vec3 water = mix(deepSea, midLagoon, smoothstep(0.0, 0.45, depth));
    water = mix(water, shallowMint, smoothstep(0.42, 0.96, depth));

    // Warm golden horizon reflection whisper
    water = mix(water, vec3(0.90, 0.86, 0.68), exp(-depth * 14.0) * 0.36);

    // Smooth horizontally stretched glassy wave swells subtly pulsing to u_spectrum[24] (zero grid artifacts!)
    float specU = clamp((p.x + 0.88) / 1.76, 0.0, 1.0);
    float specVal = sampleSpectrum(specU);

    // Strictly monotonic perspective wave coordinate (compresses naturally toward horizon, zero stationary rings!)
    float zWave = 2.6 / (depth + 0.13) - depth * 4.2;
    vec2 r1 = rot2(0.24) * vec2(p.x * 11.0, zWave * 1.15 - u_time * 0.85);
    vec2 r2 = rot2(-0.30) * vec2(p.x * 20.0 + 3.7, zWave * 2.25 - u_time * 1.35);
    float wNoise = vnoise2(r1) * 0.62 + vnoise2(r2) * 0.38;

    float swell1 = sin(zWave * 3.0 + u_time * 1.95 + u_audioTime * 0.55 + wNoise * 2.3 + sin(p.x * 8.5 + u_time * 0.4) * 0.4);
    float swell2 = sin(zWave * 5.8 + u_time * 2.85 + wNoise * 3.0 - p.x * 4.5);

    // Soft wave troughs + sparkling aquamarine-white crests synced to u_spectrum[24]
    float trough = smoothstep(0.15, -0.88, swell1) * (0.20 + depth * 0.14);
    float crest = smoothstep(0.50 - specVal * 0.28, 0.95, swell1 * 0.68 + swell2 * 0.32);
    vec3 troughCol = vec3(0.02, 0.42, 0.65);
    vec3 crestCol = mix(vec3(0.32, 0.96, 0.92), vec3(0.95, 1.0, 0.98), smoothstep(0.50, 1.0, crest) * (0.45 + specVal * 0.55));
    water = mix(water, troughCol, trough);
    water = mix(water, crestCol, crest * (0.20 + specVal * 0.30) * smoothstep(0.02, 0.14, depth));

    // Organic translucent sunlit lagoon ripples in shallow foreground water
    float shallowRipple = pow(0.5 + 0.5 * sin(zWave * 4.4 + wNoise * 4.8 + u_time * 1.6), 3.0);
    water += vec3(0.14, 0.26, 0.20) * shallowRipple * smoothstep(0.45, 0.96, depth) * (0.45 + specVal * 0.40);

    // Shimmering animated golden sun-glitter reflection path under the sun (x = -0.36)
    float sunX = -0.36;
    float glintSpread = 0.062 + depth * 0.165;
    float inSunPath = exp(-pow((p.x - sunX) / glintSpread, 2.0));
    float facet1 = sin(zWave * 9.2 + u_time * 3.8 + sin(p.x * 26.0 + u_time * 1.2) * 1.5 + wNoise * 3.2);
    float facet2 = sin(zWave * 15.5 + u_time * 5.1 + cos(p.x * 42.0 - u_time * 1.7) * 1.3);
    float glitLines = smoothstep(0.38, 0.95, facet1 * 0.62 + facet2 * 0.38);
    float crispGlint = smoothstep(0.72, 0.98, facet1 * 0.55 + facet2 * 0.45);
    vec3 sunGlint = mix(vec3(1.0, 0.88, 0.48), vec3(1.0, 0.99, 0.90), crispGlint);
    water += sunGlint * inSunPath * (0.18 + glitLines * 0.38 + crispGlint * 0.82 * (0.75 + u_treble * 0.65));

    // Crisp golden horizon shimmer line
    water += vec3(1.0, 0.94, 0.74) * exp(-abs(p.y - horizon) * 280.0) * 0.34;

    return water;
}

// --- Iconic Arching Palm Tree with Segmented Trunk, Coconuts & Crisp Feathered Fronds ---
vec3 renderPalmTree(vec2 p, vec3 bg, vec2 basePos, vec2 crownPos, vec2 bendCtrl, float sc, float swayPhase, float aa) {
    vec3 col = bg;
    vec3 ink = vec3(0.08, 0.14, 0.11);

    // Rhythmic tropical ocean breeze sway driven by u_mid + u_bass
    float sway = (sin(u_time * 1.45 + swayPhase) * 0.016 + sin(u_audioTime * 2.1 + swayPhase) * 0.010)
               * (0.75 + u_mid * 0.55 + u_bass * 0.38) * sc;
    vec2 cr = crownPos + vec2(sway, -abs(sway) * 0.25);
    vec2 ctrl = bendCtrl + vec2(sway * 0.42, 0.0);

    vec2 mid = 0.5 * (basePos + cr);
    if (length(p - mid) > 0.64 * sc) return col;

    // 1. Curved Segmented Palm Trunk
    float dTrunk = 1e5;
    float bestT = 0.0;
    float bestSide = 0.0;
    vec2 prev = basePos;
    for (int i = 1; i <= 7; i++) {
        float t1 = float(i) / 7.0;
        float it = 1.0 - t1;
        vec2 cur = it * it * basePos + 2.0 * it * t1 * ctrl + t1 * t1 * cr;
        vec2 pa = p - prev, ba = cur - prev;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float tSeg = mix(float(i - 1) / 7.0, t1, h);
        float rad = mix(0.025, 0.010, pow(tSeg, 0.72)) * sc;
        vec2 diff = pa - ba * h;
        float d = length(diff) - rad;
        if (d < dTrunk) {
            dTrunk = d;
            bestT = tSeg;
            vec2 tanV = normalize(ba);
            vec2 normV = vec2(-tanV.y, tanV.x);
            bestSide = dot(diff, normV) / max(rad, 1e-4);
        }
        prev = cur;
    }

    if (dTrunk < 0.015) {
        float rings = 0.5 + 0.5 * sin(bestT * 54.0);
        float sunLit = smoothstep(-0.85, 0.85, -bestSide);
        vec3 barkDark  = vec3(0.32, 0.19, 0.12);
        vec3 barkLight = vec3(0.78, 0.56, 0.34);
        vec3 barkCol = mix(barkDark, barkLight, sunLit * 0.78 + rings * 0.22);
        barkCol *= 0.86 + 0.14 * smoothstep(0.15, 0.85, rings);
        col = paintShape(col, dTrunk, barkCol, ink, 0.0026 * sc, aa);
    }

    // 2. Graceful Arching Feathered Palm Fronds (exact bounded SDF)
    for (int i = 0; i < 8; i++) {
        float fi = float(i);
        float ang = (i == 0) ? 2.74 : (i == 1) ? 2.22 : (i == 2) ? 1.72 : (i == 3) ? 1.18 :
                    (i == 4) ? 0.68 : (i == 5) ? 0.22 : (i == 6) ? -0.24 : 3.20;
        float len = ((i == 1 || i == 4) ? 0.245 : (i == 2 || i == 3) ? 0.210 : (i == 0 || i == 5) ? 0.238 : 0.178) * sc;
        float droop = ((i == 2 || i == 3) ? 0.50 : 0.74) * (0.88 + 0.12 * sin(fi * 2.3));
        float flutter = sin(u_time * 2.3 + fi * 1.4 + swayPhase) * 0.055 * (0.7 + u_mid * 0.6 + u_bass * 0.3);

        vec2 dir = vec2(cos(ang + flutter), sin(ang + flutter));
        vec2 tip = cr + dir * len + vec2(0.0, -droop * len * 0.72);
        vec2 chord = tip - cr;
        float chordLen2 = max(dot(chord, chord), 1e-6);

        vec2 rp = p - cr;
        float u = clamp(dot(rp, chord) / chordLen2, 0.0, 1.0);
        for (int iter = 0; iter < 2; iter++) {
            vec2 spP = cr + dir * (len * u) + vec2(0.0, -droop * len * 0.72 * u * u);
            vec2 spT = dir * len + vec2(0.0, -droop * len * 1.44 * u);
            u = clamp(u + dot(p - spP, spT) / max(dot(spT, spT), 1e-6), 0.0, 1.0);
        }
        vec2 spPos = cr + dir * (len * u) + vec2(0.0, -droop * len * 0.72 * u * u);
        vec2 spTan = normalize(dir * len + vec2(0.0, -droop * len * 1.44 * u));

        vec2 spNorm = vec2(-spTan.y, spTan.x);
        if (spNorm.y < 0.0) spNorm = -spNorm;

        vec2 rel = p - spPos;
        float alongEnd = dot(rel, spTan);
        float v = dot(rel, spNorm);
        float uDist = u * len;

        float ribRad = mix(0.0044, 0.0012, u) * sc;
        float dRib = length(vec2(alongEnd, v)) - ribRad;

        float env = sin(pow(clamp(u, 0.0, 1.0), 0.66) * PI) * 0.056 * sc * smoothstep(0.03, 0.16, u);
        float maxV = (v < 0.0) ? env * 1.12 : env * 0.54;
        float spacing = 0.0155 * sc;
        float shearU = uDist - abs(v) * 0.56;
        float cell = abs(fract(shearU / spacing) - 0.5) * spacing;
        float leafHalfW = spacing * 0.42 * clamp(1.0 - abs(v) / max(maxV, 1e-4), 0.0, 1.0);

        float dLeaf2D = max(cell - leafHalfW, abs(v) - maxV);
        float dLeaflets = max(dLeaf2D, abs(alongEnd) - 0.0015 * sc);
        float dFrond = min(dRib, dLeaflets);

        if (dFrond < 0.010) {
            bool isFront = (i == 1 || i == 3 || i == 4 || i == 6);
            vec3 baseGreen = isFront ? vec3(0.13, 0.56, 0.23) : vec3(0.06, 0.36, 0.22);
            vec3 tipLime   = isFront ? vec3(0.52, 0.88, 0.24) : vec3(0.20, 0.62, 0.27);
            vec3 frondCol = mix(baseGreen, tipLime, smoothstep(0.12, 0.90, u) * 0.72 + smoothstep(-0.02, 0.02, v) * 0.28);
            float sunEdge = smoothstep(-0.004, 0.012, v) * smoothstep(0.18, 0.85, u);
            frondCol += vec3(0.24, 0.21, 0.04) * sunEdge * (isFront ? 1.0 : 0.45);
            frondCol = mix(frondCol, vec3(0.76, 0.92, 0.36), cov(dRib, aa) * 0.55);
            col = paintShape(col, dFrond, frondCol, ink, 0.0016 * sc, aa);
        }
    }

    // 3. Cluster of 3 Glossy Tropical Coconuts tucked snugly under crown
    vec2 cocoOff[3] = vec2[3](vec2(-0.015, -0.012), vec2(0.014, -0.014), vec2(0.000, -0.024));
    for (int c = 0; c < 3; c++) {
        vec2 cp = p - (cr + cocoOff[c] * sc);
        float dCoco = sdCircle(cp, 0.0145 * sc);
        if (dCoco < 0.008) {
            float cLit = smoothstep(0.012 * sc, -0.012 * sc, cp.x - cp.y * 0.8);
            vec3 cocoCol = mix(vec3(0.26, 0.14, 0.08), vec3(0.64, 0.40, 0.19), cLit);
            cocoCol += vec3(0.30, 0.24, 0.14) * cov(sdCircle(cp - vec2(-0.004, 0.005) * sc, 0.0038 * sc), aa);
            col = paintShape(col, dCoco, cocoCol, ink, 0.0020 * sc, aa);
        }
    }

    return col;
}

// --- Vibrant 5-Petal Tropical Hibiscus Blossom ---
vec3 renderHibiscus(vec2 p, vec3 bg, vec2 pos, float sc, vec3 petalA, vec3 petalB, float spin, float aa) {
    vec2 hp = p - pos;
    if (length(hp) > 0.075 * sc) return bg;

    vec3 col = bg;
    vec3 ink = vec3(0.22, 0.06, 0.12);
    float ang = atan(hp.y, hp.x) + spin;
    float r = length(hp);
    float petals = 0.5 + 0.5 * cos(ang * 5.0);
    float dFlower = r - (0.018 + 0.023 * pow(petals, 0.62)) * sc;

    if (dFlower < 0.008) {
        float radial = clamp(r / (0.042 * sc), 0.0, 1.0);
        vec3 fCol = mix(petalA, petalB, smoothstep(0.18, 0.92, radial));
        fCol += vec3(0.20, 0.10, 0.06) * pow(petals, 2.0) * radial;
        col = paintShape(col, dFlower, fCol, ink, 0.0018 * sc, aa);
        float dStamen = sdCapsule(hp, vec2(0.0), vec2(0.012, 0.010) * sc, 0.0022 * sc);
        float dCenter = sdCircle(hp, 0.0068 * sc);
        float dTip = sdCircle(hp - vec2(0.013, 0.011) * sc, 0.0042 * sc);
        col = paintShape(col, min(dCenter, min(dStamen, dTip)), vec3(1.0, 0.92, 0.24), ink, 0.0014 * sc, aa);
    }
    return col;
}

// --- Lush Fanning Tropical Botanical Foliage (Broad Arching Banana/Bird-of-Paradise Leaves!) ---
vec3 renderTropicalFoliage(vec2 p, vec3 bg, vec2 origin, float sc, float leanDir, float aa) {
    vec2 fp = (p - origin) / sc;
    if (length(fp) > 0.22) return bg;

    vec3 col = bg;
    vec3 ink = vec3(0.06, 0.16, 0.10);

    // 5 individual overlapping broad arching tropical leaves with crisp midrib veins!
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        // Back leaves deeper forest-emerald, front leaves bright sunlit tropical lime
        float ang = (i == 0) ? 1.95 : (i == 1) ? 1.05 : (i == 2) ? 2.55 : (i == 3) ? 0.45 : 1.52;
        ang += leanDir * 0.22 + sin(u_time * 1.4 + fi * 1.3) * 0.03 * (0.7 + u_mid * 0.5);
        float L = (i == 2 || i == 3) ? 0.125 : (i == 4) ? 0.105 : 0.135;
        vec2 tip = vec2(cos(ang), sin(ang)) * L;
        float bow = (cos(ang) >= 0.0 ? -1.0 : 1.0) * 0.016;

        float dLeaf = sdFeather(fp, vec2(0.0, -0.012), tip, 0.022, 0.003, bow);
        if (dLeaf < 0.010) {
            vec2 ba = tip - vec2(0.0, -0.012);
            float along = clamp(dot(fp - vec2(0.0, -0.012), ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
            float veinDist = abs(sdSegment(fp, vec2(0.0, -0.012), tip * 0.92));

            bool isFront = (i >= 2);
            vec3 cDark  = isFront ? vec3(0.08, 0.44, 0.20) : vec3(0.05, 0.30, 0.18);
            vec3 cLight = isFront ? vec3(0.36, 0.78, 0.24) : vec3(0.16, 0.54, 0.24);
            vec3 lCol = mix(cDark, cLight, smoothstep(0.05, 0.88, along));
            // Delicate sunlit central leaf midrib vein
            lCol = mix(lCol, vec3(0.64, 0.88, 0.34), smoothstep(0.0045, 0.001, veinDist) * 0.55 * (1.0 - along * 0.4));
            col = paintShape(col, dLeaf, lCol, ink, 0.0018 / sc, aa / sc);
        }
    }
    return col;
}

// --- Foreground/Midground Tropical Sandy Beach Cove, Surf Foam, Foliage & Palms ---
vec3 renderIslandsAndPalms(vec2 p, vec3 bg, float aa) {
    vec3 col = bg;
    vec3 ink = vec3(0.09, 0.14, 0.11);

    float surfWave = sin(u_time * 1.9 + p.x * 10.0 + u_bass * 0.55) * 0.008;
    float foamNoise = vnoise2(vec2(p.x * 26.0, p.y * 26.0 - u_time * 1.25));

    // --- 1. Main Right Tropical Sandy Beach Cove ---
    float beachEdgeR = -0.62 + 0.47 * smoothstep(0.02, 0.86, p.x)
                     + 0.022 * sin(p.x * 9.0 - 0.6) * smoothstep(0.06, 0.45, p.x);
    float dBeachR = p.y - beachEdgeR;

    float foamDistR = abs(dBeachR - surfWave - 0.014);
    float foamMaskR = smoothstep(0.026, 0.004, foamDistR + (foamNoise - 0.5) * 0.020)
                    * step(p.y, beachEdgeR + 0.052);
    float foamLaceR = smoothstep(0.016, 0.003, abs(dBeachR - surfWave - 0.042) + (foamNoise - 0.5) * 0.016) * 0.58;
    col = mix(col, vec3(0.95, 0.99, 0.98), clamp(foamMaskR * 0.92 + foamLaceR, 0.0, 0.92));

    float sandMaskR = cov(dBeachR, aa * 1.5);
    if (sandMaskR > 0.001) {
        float sandGrain = vnoise2(p * 120.0) * 0.045;
        float wetness = smoothstep(-0.046, -0.002, dBeachR);
        vec3 drySand = mix(vec3(0.95, 0.78, 0.48), vec3(1.00, 0.92, 0.66), smoothstep(0.85, 0.25, p.x)) + sandGrain - 0.022;
        vec3 wetSand = vec3(0.74, 0.56, 0.34);
        vec3 sandCol = mix(drySand, wetSand, wetness * 0.62);
        sandCol = mix(sandCol, vec3(0.98, 0.99, 0.96), smoothstep(-0.010, 0.002, dBeachR) * 0.50);
        col = mix(col, sandCol, sandMaskR);
    }

    // Lush emerald grassy knoll curving smoothly down below y = -0.50
    float hillEdgeR = -0.66 + 0.52 * smoothstep(0.32, 0.92, p.x)
                    + 0.018 * sin(p.x * 16.0 + 0.4) * smoothstep(0.35, 0.70, p.x);
    float dHillR = p.y - hillEdgeR;
    if (dHillR < 0.012) {
        float grassTex = vnoise2(p * 42.0) * 0.22 + vnoise2(p * 95.0) * 0.08;
        vec3 gDark = vec3(0.08, 0.40, 0.21);
        vec3 gBright = vec3(0.34, 0.76, 0.27);
        vec3 grassCol = mix(gDark, gBright, clamp(smoothstep(-0.48, -0.18, p.y) * 0.65 + smoothstep(0.88, 0.42, p.x) * 0.35 + grassTex - 0.14, 0.0, 1.0));
        col = paintShape(col, dHillR, grassCol, ink, 0.0024, aa);
    }

    // --- 2. Cozy Left Foreground Sandy Spit & Tropical Corner ---
    float beachEdgeL = -0.60 + 0.33 * smoothstep(-0.34, -0.92, p.x) + 0.014 * sin(p.x * 13.0);
    float dBeachL = p.y - beachEdgeL;
    float foamL = smoothstep(0.024, 0.004, abs(dBeachL - surfWave - 0.012) + (foamNoise - 0.5) * 0.018)
                * step(p.y, beachEdgeL + 0.048);
    float foamL2 = smoothstep(0.015, 0.003, abs(dBeachL - surfWave - 0.036) + (foamNoise - 0.5) * 0.015) * 0.52;
    col = mix(col, vec3(0.95, 0.99, 0.98), clamp(foamL * 0.90 + foamL2, 0.0, 0.90));

    float sandMaskL = cov(dBeachL, aa * 1.5);
    if (sandMaskL > 0.001) {
        float wetnessL = smoothstep(-0.042, -0.002, dBeachL);
        vec3 sandL = mix(vec3(0.99, 0.87, 0.58), vec3(0.74, 0.56, 0.34), wetnessL * 0.58);
        sandL = mix(sandL, vec3(0.98, 0.99, 0.96), smoothstep(-0.009, 0.002, dBeachL) * 0.45);
        col = mix(col, sandL, sandMaskL);
    }

    float hillEdgeL = -0.64 + 0.34 * smoothstep(-0.48, -0.94, p.x) + 0.014 * sin(p.x * 18.0);
    float dHillL = p.y - hillEdgeL;
    if (dHillL < 0.012) {
        vec3 grassL = mix(vec3(0.09, 0.43, 0.22), vec3(0.38, 0.78, 0.29), smoothstep(-0.48, -0.28, p.y) * 0.75 + vnoise2(p * 55.0) * 0.22);
        col = paintShape(col, dHillL, grassL, ink, 0.0024, aa);
    }

    // --- 3. Back Layer Tropical Foliage nestled behind the palm bases ---
    col = renderTropicalFoliage(p, col, vec2(0.74, -0.30), 0.95, -0.4, aa);
    col = renderTropicalFoliage(p, col, vec2(0.87, -0.25), 0.90, 0.3, aa);
    col = renderTropicalFoliage(p, col, vec2(-0.86, -0.39), 0.96, 0.4, aa);

    // --- 4. Three Iconic Arching Tropical Palm Trees (framing sides while keeping central sky wide open!) ---
    col = renderPalmTree(p, col, vec2(0.80, -0.26), vec2(0.85, 0.03), vec2(0.84, -0.10), 0.84, 1.8, aa);
    col = renderPalmTree(p, col, vec2(0.68, -0.29), vec2(0.56, 0.13), vec2(0.66, -0.05), 1.08, 0.4, aa);
    col = renderPalmTree(p, col, vec2(-0.80, -0.39), vec2(-0.66, 0.02), vec2(-0.77, -0.16), 0.98, 3.1, aa);

    // --- 5. Foreground Tropical Foliage & Vibrant Hibiscus Blossoms hugging the grassy knolls ---
    col = renderTropicalFoliage(p, col, vec2(0.62, -0.40), 0.88, -0.6, aa);
    col = renderTropicalFoliage(p, col, vec2(-0.75, -0.46), 0.85, 0.6, aa);

    col = renderHibiscus(p, col, vec2(0.60, -0.375), 0.90, vec3(0.98, 0.16, 0.42), vec3(1.00, 0.56, 0.64), 0.2, aa);
    col = renderHibiscus(p, col, vec2(0.73, -0.290), 0.80, vec3(1.00, 0.54, 0.10), vec3(1.00, 0.88, 0.24), 0.9, aa);
    col = renderHibiscus(p, col, vec2(0.83, -0.310), 0.84, vec3(0.94, 0.16, 0.54), vec3(1.00, 0.50, 0.74), 1.5, aa);
    col = renderHibiscus(p, col, vec2(-0.78, -0.420), 0.92, vec3(0.98, 0.18, 0.36), vec3(1.00, 0.60, 0.48), 0.5, aa);

    return col;
}

// --- Expressive 3-Tier Feathered Scarlet Macaw Wing (Scarlet -> Golden Yellow -> Cobalt/Turquoise!) ---
vec3 renderMacawWing(vec2 bp, vec3 bg, vec2 shoulder, float flap, float sc, float shadeMul, float yawTilt, float aa, bool lumaKey) {
    vec2 wp = (rot2(yawTilt) * (bp - shoulder)) / sc;
    if (length(wp - vec2(-0.05, flap * 0.12)) > 0.40) return bg;

    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.30, 0.18, 0.22) : vec3(0.16, 0.06, 0.10);

    // Continuous 3D-foreshortened sweeping macaw wing skeleton
    float aFlap = abs(flap);
    float glideLift = clamp(1.0 - aFlap, 0.0, 1.0);
    vec2 P0 = vec2(0.000, 0.000);
    vec2 P1 = vec2(0.058 - aFlap * 0.012, flap * 0.122 + 0.024 * glideLift);
    vec2 P2 = vec2(-0.070 - glideLift * 0.092, flap * 0.278 + 0.054 * glideLift);
    vec2 P3 = vec2(-0.132, flap * 0.052 - 0.010);

    vec2 backFan = normalize(P3 - P1);
    float bowSign = (flap >= 0.0) ? -1.0 : 1.0;

    // --- Tier 1: 8 Lush Overlapping Cobalt & Electric Turquoise Primary/Secondary Flight Feathers ---
    for (int i = 0; i < 8; i++) {
        float fi = float(i);
        float u = fi / 7.0;
        vec2 spineRoot = mix(mix(P0, P1, 0.22 + u * 0.64), P3, 0.14 * (1.0 - u));
        // Inner feathers overlap tightly as a lush fan; outermost 3 primary wingtip feathers splay gracefully!
        float tipSplay = smoothstep(0.68, 1.0, u) * 0.016;
        vec2 tipPos = mix(P3 + backFan * 0.024, P2 + vec2(tipSplay * 0.35, tipSplay * bowSign * -0.45), pow(u, 0.80))
                    + backFan * (sin(u * PI) * 0.056);
        float rBase = 0.024 - u * 0.0045;
        float rTip  = 0.0085 - u * 0.0028;
        float dF = sdFeather(wp, spineRoot, tipPos, rBase, rTip, 0.012 * bowSign);

        if (dF < 0.010) {
            float along = clamp(dot(wp - spineRoot, tipPos - spineRoot) / max(dot(tipPos - spineRoot, tipPos - spineRoot), 1e-6), 0.0, 1.0);
            vec3 deepCobalt = vec3(0.05, 0.24, 0.82);
            vec3 vividBlue  = vec3(0.06, 0.50, 0.98);
            vec3 turqSheen  = vec3(0.08, 0.88, 0.97);
            vec3 fCol = mix(deepCobalt, vividBlue, smoothstep(0.0, 0.62, along));
            fCol = mix(fCol, turqSheen, smoothstep(0.38, 0.94, along) * (0.45 + 0.42 * (1.0 - u)));
            fCol += vec3(0.08, 0.16, 0.20) * smoothstep(-0.010, -0.001, dF);
            fCol *= shadeMul;
            col = paintShape(col, dF, ensureLumaOpaque(fCol, lumaKey), ink, 0.0022 / sc, aa / sc);
        }
    }

    // --- Tier 2: 7 Radiant Sunburst Golden-Yellow Mid-Wing Covert Feathers (clean full sweep!) ---
    for (int i = 0; i < 7; i++) {
        float fi = float(i);
        float u = fi / 6.0 * 0.92;
        vec2 root = mix(P0, P1, 0.14 + u * 0.84);
        vec2 target = mix(P3 + backFan * 0.018, P2, pow(u, 0.80)) + backFan * (sin(u * PI) * 0.048);
        vec2 tip = mix(root, target, 0.58 - u * 0.06);
        float dGold = sdFeather(wp, root, tip, 0.022 - u * 0.005, 0.010 - u * 0.0025, 0.008 * bowSign);

        if (dGold < 0.010) {
            float along = clamp(dot(wp - root, tip - root) / max(dot(tip - root, tip - root), 1e-6), 0.0, 1.0);
            vec3 mangoGold = vec3(1.00, 0.68, 0.08);
            vec3 sunYellow = vec3(1.00, 0.94, 0.20);
            vec3 gCol = mix(mangoGold, sunYellow, smoothstep(0.08, 0.76, along));
            gCol = mix(gCol, vec3(0.16, 0.85, 0.58), smoothstep(0.74, 1.0, along) * 0.48);
            gCol *= shadeMul;
            col = paintShape(col, dGold, ensureLumaOpaque(gCol, lumaKey), ink, 0.0021 / sc, aa / sc);
        }
    }

    // --- Tier 3: Sleek Tapered Vivid Scarlet Shoulder & Leading Coverts (smooth aerodynamic curve!) ---
    float dRed = sdFeather(wp, P0, P1, 0.030, 0.018, -0.006 * bowSign);
    dRed = smin(dRed, sdFeather(wp, P1, mix(P1, P2, 0.36), 0.017, 0.006, 0.004 * bowSign), 0.012);
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float u = fi / 5.0 * 0.84;
        vec2 root = mix(P0, P1, 0.08 + u * 0.88);
        vec2 target = mix(P3, P2, pow(u, 0.80)) + backFan * 0.034;
        vec2 tip = mix(root, target, 0.35 - u * 0.05);
        dRed = smin(dRed, sdFeather(wp, root, tip, 0.020 - u * 0.004, 0.010 - u * 0.002, 0.005 * bowSign), 0.007);
    }

    if (dRed < 0.010) {
        float leadLit = smoothstep(-0.04, 0.05, wp.x) * 0.55 + smoothstep(-0.08, 0.14, wp.y * sign(flap + 0.001)) * 0.45;
        vec3 crimson = vec3(0.76, 0.07, 0.09);
        vec3 scarlet = vec3(0.98, 0.16, 0.12);
        vec3 vermil  = vec3(1.00, 0.44, 0.18);
        vec3 rCol = mix(crimson, scarlet, smoothstep(0.14, 0.64, leadLit));
        rCol = mix(rCol, vermil, smoothstep(0.64, 1.0, leadLit));
        rCol *= shadeMul;

        float rootBlend = smoothstep(0.018, 0.056, length(wp - vec2(0.005, 0.0)));
        float outW = (0.0024 / sc) * mix(0.18, 1.0, rootBlend);
        col = paintShape(col, dRed, ensureLumaOpaque(rCol, lumaKey), ink, outW, aa / sc);
    }

    return col;
}

// --- Long Silky Undulating Scarlet Macaw Tail Ribbons ---
vec3 renderMacawTail(vec2 bp, vec3 bg, float flapPhase, float aa, bool lumaKey) {
    if (bp.x > -0.02 || bp.x < -0.52 || abs(bp.y) > 0.26) return bg;

    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.30, 0.18, 0.22) : vec3(0.16, 0.06, 0.10);

    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float len = (i == 3) ? 0.370 : (i == 2) ? 0.305 : (i == 1) ? 0.255 : 0.200;
        float spreadY = (i == 3) ? 0.010 : (i == 2) ? -0.014 : (i == 1) ? 0.025 : -0.034;
        float wBase = (i == 3) ? 0.0165 : 0.0135;

        float dTail = 1e5;
        float bestS = 0.0;
        vec2 prev = vec2(-0.088, -0.012 + spreadY * 0.25);
        for (int k = 1; k <= 6; k++) {
            float s1 = float(k) / 6.0;
            float wave = sin(flapPhase * 1.15 - s1 * 4.2 + fi * 0.75) * 0.024 * s1 * (0.8 + u_bass * 0.35);
            float droop = -0.030 * s1 * s1 + spreadY * s1;
            vec2 cur = vec2(-0.088 - len * s1, -0.012 + droop + wave);

            vec2 pa = bp - prev, ba = cur - prev;
            float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
            float s = mix(float(k - 1) / 6.0, s1, h);
            float r = mix(wBase, 0.0022, pow(s, 0.88)) + sin(s * PI) * 0.003;
            float d = length(pa - ba * h) - r;
            if (d < dTail) {
                dTail = d;
                bestS = s;
            }
            prev = cur;
        }

        if (dTail < 0.009) {
            vec3 tCol;
            if (i == 0) {
                tCol = mix(vec3(0.06, 0.38, 0.90), vec3(0.10, 0.86, 0.96), bestS);
            } else if (i == 1) {
                tCol = mix(vec3(0.98, 0.44, 0.12), vec3(1.00, 0.90, 0.20), smoothstep(0.15, 0.82, bestS));
            } else if (i == 2) {
                tCol = mix(vec3(0.84, 0.10, 0.12), vec3(0.98, 0.24, 0.14), smoothstep(0.0, 0.60, bestS));
                tCol = mix(tCol, vec3(0.08, 0.58, 0.96), smoothstep(0.66, 0.96, bestS));
            } else {
                tCol = mix(vec3(0.96, 0.14, 0.12), vec3(1.00, 0.40, 0.16), smoothstep(0.10, 0.58, bestS));
                tCol = mix(tCol, vec3(0.10, 0.74, 0.98), smoothstep(0.72, 0.98, bestS));
            }
            tCol += vec3(0.15, 0.12, 0.08) * smoothstep(-0.006, -0.001, dTail) * (1.0 - bestS * 0.4);
            col = paintShape(col, dTail, ensureLumaOpaque(tCol, lumaKey), ink, 0.0021, aa);
        }
    }
    return col;
}

// --- Star of the Show: Vivid Scarlet Macaw Parrot in Lively Dynamic Flight ---
vec3 renderParrotAndMagic(vec2 p, vec3 bg, float aa, bool overlay, bool lumaKey) {
    vec3 col = bg;
    vec3 ink = lumaKey ? vec3(0.30, 0.18, 0.22) : vec3(0.16, 0.06, 0.10);

    // Smooth musical figure-8 flight & beat-synced wingbeats
    float tFlight = u_audioTime * 0.52 + u_time * 0.14;
    float flapPhase = u_audioTime * PI * 1.85 + 0.35;
    float rawFlap = sin(flapPhase);
    // Expressive wing downstroke burst driven by u_bass + u_drum!
    float flapNear = clamp(rawFlap * (0.88 + u_bass * 0.22) - u_drum * 0.35, -1.08, 1.08);
    // Far wing slightly phase-offset & gracefully fanned in 3D perspective for unmistakable twin-wing flight!
    float flapFar  = clamp(sin(flapPhase + 0.25) * (0.88 + u_bass * 0.20) - u_drum * 0.30, -1.02, 1.08);
    // Perspective yaw opens the far wing cleanly forward on BOTH upstroke AND downstroke!
    float farYaw   = mix(0.46, -0.26, smoothstep(-0.7, 0.7, flapFar));

    float beatLift = -flapNear * 0.014 + u_drum * 0.015 + u_bass * 0.009;
    vec2 parrotPos = parrotFlightPos(tFlight, beatLift);
    vec2 vel = parrotFlightVel(tFlight);
    float dirX = (vel.x >= 0.0) ? 1.0 : -1.0;
    float pitch = clamp(atan(vel.y, max(abs(vel.x), 0.18)) * 0.56, -0.32, 0.32);

    // --- 1. Radiant Golden-Turquoise Beat Burst Halos on u_drum & u_bass ---
    float drumEnergy = clamp(u_drum * 0.92 + u_bass * 0.45, 0.0, 1.35);
    if (!lumaKey) {
        float dAura = length(p - parrotPos);
        col += vec3(1.0, 0.86, 0.40) * exp(-dAura * 5.0) * (0.14 + drumEnergy * 0.16);
        for (int r = 0; r < 2; r++) {
            float fr = float(r);
            float cycle = fract(u_audioTime * 0.72 + fr * 0.5);
            float rad = 0.072 + cycle * 0.21;
            float dRing = abs(length(p - parrotPos) - rad);
            float fade = (1.0 - cycle) * smoothstep(0.0, 0.14, cycle) * drumEnergy;
            vec3 ringCol = (r == 0) ? vec3(1.0, 0.86, 0.26) : vec3(0.18, 0.96, 0.94);
            col += ringCol * exp(-dRing * 84.0) * fade * 0.46;
        }
    } else {
        // Two staggered expanding rings of joyful golden & turquoise 4-point star bursts for luma-key overlay!
        for (int r = 0; r < 2; r++) {
            float fr = float(r);
            float cycle = fract(u_audioTime * 0.72 + fr * 0.5);
            float rad = 0.096 + cycle * 0.17;
            float burstScale = (1.0 - cycle) * smoothstep(0.0, 0.16, cycle) * clamp(drumEnergy, 0.45, 1.25);
            for (int k = 0; k < 6; k++) {
                float fk = float(k);
                float a = fk * (TAU / 6.0) + fr * 0.52 + u_time * 0.35;
                vec2 spPos = parrotPos + vec2(cos(a), sin(a)) * (rad * (0.88 + 0.24 * hash21(vec2(fk, fr + 3.7))));
                float sRad = 0.017 * burstScale;
                float dS = sdStar4(rot2(a * 0.5) * (p - spPos), sRad, 3.0);
                vec3 sCol = (mod(fk + fr, 2.0) < 0.5) ? vec3(1.0, 0.94, 0.42) : vec3(0.42, 1.0, 0.98);
                // Crisp edge in lumaKey mode avoids semi-dim luma fringe over bright backgrounds
                col = mix(col, min(sCol * 1.15 + vec3(0.20), vec3(1.0)), step(0.0, -dS) * step(0.0032, sRad));
            }
        }
    }

    // --- 2. Shimmering Wingtip & Tail Musical Stardust / Sun-Mote Wake (u_treble) ---
    for (int i = 0; i < 18; i++) {
        float fi = float(i);
        float lag = 0.045 + fi * 0.056;
        vec2 pastPos = parrotFlightPos(tFlight - lag, 0.0);
        float seed = hash21(vec2(fi, 19.7));
        float waveOff = sin(u_time * 3.4 + fi * 2.1) * 0.036 + (seed - 0.5) * 0.105;
        vec2 mp = pastPos + vec2(-dirX * (0.07 + fi * 0.009), waveOff + cos(fi * 1.7 + u_time * 2.2) * 0.022);

        float d = length(p - mp);
        float fade = (1.0 - fi / 18.0);
        float twinkle = 0.52 + 0.48 * sin(u_time * 5.2 + fi * 3.7 + u_audioTime * 2.0);
        float starSize = (0.015 + 0.012 * seed) * (0.80 + u_treble * 0.65) * (0.48 + 0.52 * fade);
        vec3 moteCol = (mod(fi, 3.0) < 1.0) ? vec3(1.00, 0.88, 0.24) :
                       (mod(fi, 3.0) < 2.0) ? vec3(0.16, 0.96, 0.98) : vec3(1.00, 0.42, 0.52);

        if (d < 0.070) {
            vec2 sp = rot2(u_time * 1.2 + fi * 0.7) * (p - mp);
            float effR = starSize * (lumaKey ? twinkle * fade : 1.0);
            float dStar = sdStar4(sp, effR, 3.0);
            if (lumaKey) {
                float vis = step(0.0032, effR);
                vec3 sBright = mix(moteCol, vec3(1.0, 0.99, 0.94), smoothstep(effR * 0.55, 0.0, d));
                col = mix(col, min(sBright * 1.12, vec3(1.0)), step(0.0, -dStar) * vis);
            } else {
                // Crisp sparkling diamond star with glowing halo so it shimmers vividly against sunlit sky!
                float glow = exp(-d * 62.0) * 0.48 * twinkle * fade * (0.75 + u_treble * 0.90);
                col += moteCol * glow;
                float starM = cov(dStar, aa * 0.85) * fade * twinkle;
                vec3 coreCol = mix(moteCol, vec3(1.0, 0.99, 0.94), smoothstep(starSize * 0.45, 0.0, d));
                col = mix(col, coreCol, clamp(starM * 1.15, 0.0, 1.0));
            }
        }
    }

    // --- Transform into Parrot-Local Space (+X forward/head, -X tail, +Y dorsal, -Y belly) ---
    float parrotScale = 0.85;
    vec2 bp = (p - parrotPos) / parrotScale;
    bp.x *= dirX;
    bp = rot2(-pitch) * bp;

    if (length(bp - vec2(-0.08, 0.02)) > 0.56) return col;

    // --- 3. Far Wing (clearly separated in 3D perspective on BOTH upstroke & downstroke!) ---
    vec2 farShoulder = vec2(0.056, mix(0.012, 0.036, smoothstep(-0.6, 0.6, flapFar)));
    col = renderMacawWing(bp, col, farShoulder, flapFar, 0.88, 0.78, farYaw, aa, lumaKey);

    // --- 4. Long Undulating Multi-Ribbon Scarlet/Gold/Cobalt Tail Feathers ---
    col = renderMacawTail(bp, col, flapPhase, aa, lumaKey);

    // --- 5. Cute Tucked Charcoal Parrot Claws under lower belly ---
    vec2 clawP = bp - vec2(-0.042, -0.056);
    float dClaw = min(
        sdCapsule(clawP, vec2(0.0, 0.010), vec2(-0.016, -0.008), 0.0065),
        sdCapsule(clawP, vec2(0.006, 0.008), vec2(-0.006, -0.012), 0.0060)
    );
    col = paintShape(col, dClaw, ensureLumaOpaque(vec3(0.32, 0.30, 0.36), lumaKey), ink, 0.0020, aa);

    // --- 6. Plump Aerodynamic Scarlet Macaw Torso, Neck & Head ---
    vec2 bodyQ = rot2(0.18) * (bp - vec2(-0.008, -0.010));
    float dTorso = sdEllipse(bodyQ, vec2(0.104, 0.056));
    float dNeck  = sdCapsule(bp, vec2(0.045, 0.008), vec2(0.108, 0.042), 0.044);
    float dHead  = sdCircle(bp - vec2(0.114, 0.046), 0.053);
    // Cute lively scarlet crown crest feather tufts!
    float dTuft1 = sdFeather(bp, vec2(0.088, 0.086), vec2(0.056, 0.114), 0.010, 0.0028, 0.004);
    float dTuft2 = sdFeather(bp, vec2(0.104, 0.092), vec2(0.078, 0.119), 0.009, 0.0025, 0.003);
    float dBird  = smin(smin(dTorso, dNeck, 0.024), dHead, 0.022);
    dBird = smin(dBird, min(dTuft1, dTuft2), 0.006);

    if (dBird < 0.012) {
        vec2 bRel = clamp((bp - vec2(0.035, 0.018)) / vec2(0.16, 0.11), -1.0, 1.0);
        vec3 birdN = normalize(vec3(bRel, sqrt(max(0.24, 1.0 - dot(bRel, bRel) * 0.72))));
        float diff = clamp(dot(birdN, normalize(vec3(0.35, 0.72, 0.60))) * 0.5 + 0.5, 0.0, 1.0);

        vec3 rubyShadow = vec3(0.62, 0.05, 0.08);
        vec3 vividRed   = vec3(0.97, 0.14, 0.11);
        vec3 coralLight = vec3(1.00, 0.42, 0.17);
        vec3 plumCol = mix(rubyShadow, vividRed, smoothstep(0.14, 0.60, diff));
        plumCol = mix(plumCol, coralLight, smoothstep(0.60, 0.98, diff));

        float scallop = sin(bp.x * 135.0 + sin(bp.y * 90.0) * 1.4) * 0.5 + 0.5;
        plumCol *= 0.95 + 0.07 * scallop;

        float rim = smoothstep(-0.014, -0.001, dBird) * smoothstep(-0.01, 0.08, bp.y);
        plumCol += vec3(0.28, 0.17, 0.04) * rim;

        float wingSh = exp(-length((bp - vec2(-0.005, -0.018)) * vec2(12.0, 16.0))) * smoothstep(0.3, -0.6, flapNear);
        plumCol *= (1.0 - wingSh * 0.25);

        // --- Iconic Scarlet Macaw Bright Cream-White Facial Cheek Patch ---
        vec2 cp = rot2(-0.22) * (bp - vec2(0.130, 0.044));
        float dPatchA = sdEllipse(cp, vec2(0.035, 0.030));
        float dPatchB = sdCircle(bp - vec2(0.145, 0.052), 0.024);
        float dPatch = max(smin(dPatchA, dPatchB, 0.012), dBird + 0.0015);
        float patchM = cov(dPatch, aa);
        vec3 creamPatch = mix(vec3(0.91, 0.88, 0.81), vec3(1.00, 0.99, 0.95), smoothstep(-0.025, 0.025, cp.y));
        float cheekDots = cov(sdCircle(bp - vec2(0.122, 0.029), 0.0030), aa)
                        + cov(sdCircle(bp - vec2(0.132, 0.026), 0.0028), aa)
                        + cov(sdCircle(bp - vec2(0.141, 0.027), 0.0026), aa);
        creamPatch = mix(creamPatch, vec3(0.92, 0.20, 0.16), clamp(cheekDots, 0.0, 1.0) * 0.72);
        plumCol = mix(plumCol, creamPatch, patchM);

        col = paintShape(col, dBird, ensureLumaOpaque(plumCol, lumaKey), ink, 0.0028, aa);
    }

    // --- 7. Bright Crisp Joyful Eye + Amber Iris + White Specular Catchlight ---
    vec2 eyePos = vec2(0.128, 0.055);
    float dEyeRing = sdCircle(bp - eyePos, 0.0145);
    float dPupil   = sdCircle(bp - (eyePos + vec2(0.0022, 0.0005)), 0.0096);
    vec3 irisCol = mix(vec3(0.92, 0.74, 0.20), vec3(1.00, 0.94, 0.46), smoothstep(-0.012, 0.012, bp.y - eyePos.y));
    col = paintShape(col, dEyeRing, irisCol, ink, 0.0021, aa);
    vec3 pupilCol = lumaKey ? vec3(0.22, 0.22, 0.30) : vec3(0.07, 0.05, 0.10);
    col = mix(col, pupilCol, cov(dPupil, aa));
    float dSpec1 = sdCircle(bp - (eyePos + vec2(-0.0025, 0.0042)), 0.0039);
    float dSpec2 = sdCircle(bp - (eyePos + vec2(0.0045, -0.0038)), 0.0020);
    col = mix(col, vec3(1.0), cov(min(dSpec1, dSpec2), aa));

    // --- 8. Sculpted Curved Hooked Parrot Beak (Ivory Upper Hook + Charcoal Lower Mandible) ---
    float chirp = u_drum * 0.0052 + u_mid * 0.0022;
    vec2 lbP = rot2(0.24 + chirp * 10.0) * (bp - vec2(0.160, 0.017 - chirp));
    float dLowerBeak = sdEllipse(lbP, vec2(0.022, 0.0145));
    float lbLit = smoothstep(-0.014, 0.014, lbP.y);
    vec3 lowerCol = mix(vec3(0.16, 0.15, 0.20), vec3(0.36, 0.34, 0.42), lbLit);
    col = paintShape(col, dLowerBeak, ensureLumaOpaque(lowerCol, lumaKey), ink, 0.0025, aa);

    float dBeakOuter = sdEllipse(bp - vec2(0.145, 0.029), vec2(0.064, 0.048));
    float dBeakCut   = sdCircle(bp - vec2(0.157, 0.003), 0.032);
    float dBeakBack  = 0.146 - bp.x;
    float dBeakBot   = -(bp.y + 0.004);
    float dUpperBeak = smax(smax(dBeakOuter, -dBeakCut, 0.0042), smax(dBeakBack, dBeakBot, 0.005), 0.0038);
    if (dUpperBeak < 0.010) {
        float bLit = smoothstep(-0.004, 0.070, bp.y) * 0.65 + smoothstep(0.205, 0.15, bp.x) * 0.35;
        vec3 ivoryBot = vec3(0.83, 0.75, 0.59);
        vec3 ivoryTop = vec3(1.00, 0.96, 0.86);
        vec3 beakCol = mix(ivoryBot, ivoryTop, clamp(bLit, 0.0, 1.0));
        float tipDark = smoothstep(0.018, -0.002, bp.y) * smoothstep(0.175, 0.196, bp.x);
        float baseDark = smoothstep(0.028, 0.015, bp.y) * smoothstep(0.166, 0.148, bp.x);
        beakCol = mix(beakCol, ensureLumaOpaque(vec3(0.22, 0.20, 0.26), lumaKey), clamp(tipDark * 0.85 + baseDark * 0.62, 0.0, 0.90));
        float crestGlint = exp(-abs(sdEllipse(bp - vec2(0.144, 0.031), vec2(0.052, 0.039))) * 220.0) * smoothstep(0.034, 0.066, bp.y);
        beakCol += vec3(0.20, 0.18, 0.12) * crestGlint;
        float dCere = sdCircle(bp - vec2(0.156, 0.062), 0.0026);
        beakCol = mix(beakCol, ensureLumaOpaque(vec3(0.30, 0.24, 0.24), lumaKey), cov(dCere, aa) * 0.82);
        col = paintShape(col, dUpperBeak, ensureLumaOpaque(beakCol, lumaKey), ink, 0.0026, aa);
    }

    // --- 9. Near Wing (in front of body, brightest sunlit tricolor scarlet/gold/cobalt plumage!) ---
    col = renderMacawWing(bp, col, vec2(0.006, 0.008), flapNear, 1.06, 1.04, 0.04, aa, lumaKey);

    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5 * u_resolution) / u_resolution.y;
    float aa = 1.25 / u_resolution.y;
    bool overlay = (u_blendMode != 0);
    bool lumaKey = (u_blendMode == 1);

    vec3 col = vec3(0.0);

    // 1. Lush Tropical Island Paradise Background (Base mode ONLY; exact vec3(0.0) in Layer 2 overlay!)
    if (!overlay) {
        if (p.y >= -0.106) {
            col = renderTropicalSky(p, aa);
        } else {
            col = renderOcean(p, aa);
        }
        float sunWash = exp(-length((p - vec2(-0.36, 0.195)) * vec2(1.0, 1.4)) * 2.2);
        col += vec3(0.16, 0.11, 0.03) * sunWash * (0.75 + u_mid * 0.35);

        col = renderIslandsAndPalms(p, col, aa);
    }

    // 2. Vivid Scarlet Macaw Parrot in dynamic beat-synced flight + shimmering sparkle wake
    col = renderParrotAndMagic(p, col, aa, overlay, lumaKey);

    // 3. Vibrant tropical postcard color grading & gentle warm sun-kissed vignette (base mode only)
    if (!overlay) {
        vec2 vigUV = fragCoord / u_resolution - 0.5;
        float vig = 1.0 - dot(vigUV, vigUV) * 0.30;
        col *= clamp(vig, 0.78, 1.0);
        col = col / (1.0 + col * 0.10);
        col = pow(max(col, 0.0), vec3(0.97, 0.99, 1.00));
    } else if (!lumaKey) {
        col = col / (1.0 + col * 0.12);
    }

    return clamp(col, 0.0, 1.0);
}
