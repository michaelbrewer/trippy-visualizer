// Abyssal Trench Scroll — Atmospheric Deep-Sea Bioluminescent Parallax Visualizer
// Infinite multi-plane deep-ocean scroll in midnight teal, cobalt & bioluminescent
// cyan/violet/coral: descending volumetric god-rays, gliding manta rays, gentle whales
// & shimmering fish schools; 5 deterministic abyssal formations (volcanic basalt arches,
// smoking hydrothermal vents, bioluminescent coral spires, sunken ancient pillars &
// shipwreck ribs, deep canyon cliffs); swaying foreground kelp forests, pulsing
// translucent jellyfish & sparkling marine snow.

const float AB_PI   = 3.14159265;
const float AB_TAU  = 6.28318530;
const float CHUNK_W = 0.86;

// --- Fast Trig-Free Hashing & Value Noise (OpenGL 4.1 Core safe) ---

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 hash21(float p) {
    vec3 p3 = fract(vec3(p) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float vnoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash12(i);
    float b = hash12(i + vec2(1.0, 0.0));
    float c = hash12(i + vec2(0.0, 1.0));
    float d = hash12(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
    float v = 0.64 * vnoise2(p);
    p = p * 2.07 + vec2(13.7, 7.9);
    v += 0.36 * vnoise2(p);
    return v;
}

float fbm3(vec2 p) {
    float v = 0.54 * vnoise2(p);
    p = p * 2.04 + vec2(13.7, 7.9);
    v += 0.30 * vnoise2(p);
    p = p * 2.08 + vec2(7.1, 19.3);
    v += 0.16 * vnoise2(p);
    return v;
}

float ridge1D(float x, float seed) {
    float n1 = vnoise2(vec2(x, seed));
    float n2 = vnoise2(vec2(x * 2.31 + 5.7, seed + 2.9));
    float r1 = 1.0 - abs(n1 * 2.0 - 1.0);
    float r2 = 1.0 - abs(n2 * 2.0 - 1.0);
    return 0.65 * r1 * r1 + 0.35 * r2;
}

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// --- SDF Primitives ---

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdCapsuleTaper(vec2 p, vec2 a, vec2 b, float r0, float r1) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h) - mix(r0, r1, h);
}

float sdQuadBranch(vec2 p, vec2 a, vec2 c, vec2 b, float r0, float r1) {
    vec2 m1 = 0.4444 * a + 0.4444 * c + 0.1111 * b;
    vec2 m2 = 0.1111 * a + 0.4444 * c + 0.4444 * b;
    float d1 = sdCapsuleTaper(p, a,  m1, r0, mix(r0, r1, 0.333));
    float d2 = sdCapsuleTaper(p, m1, m2, mix(r0, r1, 0.333), mix(r0, r1, 0.667));
    float d3 = sdCapsuleTaper(p, m2, b,  mix(r0, r1, 0.667), r1);
    return min(d1, min(d2, d3));
}

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdEllipseApprox(vec2 p, vec2 r) {
    vec2 q = p / r;
    float k0 = length(q);
    float k1 = length(q / r);
    return k0 * (k0 - 1.0) / max(k1, 1e-5);
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

int posMod(float x, float m) {
    float r = mod(x, m);
    if (r < 0.0) r += m;
    return int(floor(r + 0.1));
}

int chunkArchetype(float cid) {
    return posMod(cid, 5.0);
}

// =========================================================================
// 0. ABYSSAL WATER COLUMN & DESCENDING VOLUMETRIC GOD-RAYS
// =========================================================================
vec3 evalWaterBackdrop(vec2 sp, float scrollX, float mid, float bass, float spMid) {
    float y01 = clamp(sp.y + 0.5, 0.0, 1.0);

    // Profound abyssal blue-black rising through midnight indigo into deep pelagic teal
    vec3 abyssFloor = vec3(0.003, 0.011, 0.032);
    vec3 midIndigo  = vec3(0.009, 0.048, 0.122);
    vec3 upperTeal  = vec3(0.022, 0.146, 0.244);
    vec3 surfAqua   = vec3(0.064, 0.310, 0.430);

    vec3 col = mix(abyssFloor, midIndigo, smoothstep(0.0, 0.46, y01));
    col = mix(col, upperTeal, smoothstep(0.38, 0.88, y01));
    col = mix(col, surfAqua, smoothstep(0.84, 1.04, y01) * 0.65);

    // Subtle deep-water volumetric mist drifts (parallax 0.20x)
    float driftT = u_time * 0.042 + u_audioTime * 0.022;
    float waterMist = fbm2(vec2((sp.x + scrollX * 0.20) * 1.8 - driftT, sp.y * 2.8));
    col += vec3(0.006, 0.026, 0.052) * waterMist * smoothstep(-0.42, 0.30, sp.y);

    // Descending slanted cathedral volumetric god-rays / underwater light shafts
    if (sp.y > -0.36) {
        float t = u_time * 0.22 + u_audioTime * 0.12;
        float sway = sin(t * 0.38) * 0.05 + spMid * 0.035;
        float rayX = (sp.x + scrollX * 0.22) - (0.50 - sp.y) * (0.35 + sway);

        float b1 = 0.5 + 0.5 * sin(rayX * 7.6 + t * 0.24 + vnoise2(vec2(rayX * 2.1, t * 0.18)) * 1.8);
        float b2 = 0.5 + 0.5 * sin(rayX * 16.2 - t * 0.30 + vnoise2(vec2(rayX * 4.4, sp.y * 0.5)) * 1.5);
        float b3 = vnoise2(vec2(rayX * 5.0 + t * 0.14, sp.y * 0.55 - t * 0.08));

        float broadShafts = b1 * b1 * b1 * smoothstep(0.24, 0.80, b3);
        float fineShafts  = b2 * b2 * b2 * b2 * smoothstep(0.34, 0.86, b3);
        float shaftSum    = broadShafts * 0.74 + fineShafts * 0.48;

        float depthAtten = exp(-max(0.0, 0.52 - sp.y) * 2.20);
        float bottomFade = smoothstep(-0.36, 0.06, sp.y);
        float rayStr = shaftSum * depthAtten * bottomFade * (0.96 + 0.55 * mid + 0.18 * bass);

        // Realistic foreshortened underwater surface wave caustics right near upper surface
        float caustic = 0.0;
        if (sp.y > 0.28) {
            float persp = 1.0 / max(0.55 - sp.y, 0.06);
            vec2 cUv = vec2((sp.x + scrollX * 0.26) * 5.5 + t * 0.32, persp * 1.35 - t * 0.45);
            float w1 = vnoise2(cUv * 1.2 + vec2(t * 0.22, -t * 0.14));
            float w2 = vnoise2(cUv * 2.1 - vec2(t * 0.28, w1 * 1.1));
            float ripple = pow(clamp(1.0 - abs(w1 * 2.0 - 1.0), 0.0, 1.0), 3.0) * (0.55 + 0.45 * w2);
            caustic = ripple * smoothstep(0.28, 0.495, sp.y) * (0.42 + 0.35 * mid);
        }

        vec3 rayDeep = vec3(0.03, 0.34, 0.56);
        vec3 rayTop  = vec3(0.22, 0.88, 0.96);
        vec3 rayCol  = mix(rayDeep, rayTop, smoothstep(-0.18, 0.50, sp.y));
        col += rayCol * (rayStr * 0.68 + caustic * 0.46);

        // Soft sunlit aqua-cerulean surface veil at viewport top
        float crest = exp(-max(0.0, 0.50 - sp.y) * 14.0) * (0.60 + 0.40 * b3);
        col += vec3(0.18, 0.78, 0.90) * crest * (0.28 + 0.16 * mid);
    }

    return col;
}

// =========================================================================
// 1. FAR ABYSSAL TRENCH RIDGES & PELAGIC SILHOUETTES (0.34x - 0.54x)
// =========================================================================

void evalFarTrenchWalls(inout vec3 col, vec2 sp, float scrollX, float mid) {
    float xFar = sp.x + scrollX * 0.34;
    float rFar = ridge1D(xFar * 0.85 + 2.1, 4.7) * 0.19 + ridge1D(xFar * 1.95 - 1.7, 9.1) * 0.055;
    float hFar = -0.14 + rFar + 0.038 * sin(xFar * 0.58);
    float dFar = hFar - sp.y;
    float mFar = smoothstep(-0.005, 0.005, dFar);
    if (mFar > 0.001) {
        float nd = clamp(dFar / 0.36, 0.0, 1.0);
        vec3 cFar = mix(vec3(0.017, 0.082, 0.158), vec3(0.007, 0.028, 0.068), smoothstep(0.0, 0.80, nd));
        float rimFar = exp(-max(0.0, dFar) * 90.0) * (0.5 + 0.5 * sin(xFar * 4.5 + u_time * 0.3));
        cFar += vec3(0.045, 0.24, 0.38) * rimFar * (0.45 + 0.30 * mid);
        col = mix(col, cFar, mFar * 0.82);
    }

    float xMid = sp.x + scrollX * 0.50 + 3.7;
    float rMid = ridge1D(xMid * 1.25 + 0.8, 14.3) * 0.14 + ridge1D(xMid * 2.8 + 4.2, 6.7) * 0.042;
    float hMid = -0.23 + rMid + 0.028 * cos(xMid * 0.88);
    float dMid = hMid - sp.y;
    float mMid = smoothstep(-0.003, 0.003, dMid);
    if (mMid > 0.001) {
        float nd = clamp(dMid / 0.30, 0.0, 1.0);
        vec3 cMid = mix(vec3(0.012, 0.054, 0.112), vec3(0.005, 0.018, 0.048), smoothstep(0.0, 0.75, nd));
        float rimMid = exp(-max(0.0, dMid) * 85.0);
        cMid += vec3(0.04, 0.22, 0.36) * rimMid * (0.40 + 0.25 * mid);
        col = mix(col, cMid, mMid * 0.90);
    }
}

// Gentle Humpback Whale Silhouette gliding serenely through high twilight water (0.40x)
vec3 evalWhale(vec2 q, float swimT, float px) {
    if (abs(q.x) > 0.38 || abs(q.y) > 0.17) return vec3(0.0);

    float xTail = clamp((0.08 - q.x) / 0.36, 0.0, 1.0);
    float bodyWave = sin(swimT * 1.05 - xTail * 2.4) * 0.022 * xTail * xTail;
    vec2 p = vec2(q.x, q.y - bodyWave);

    float dHead  = sdEllipseApprox(p - vec2(0.115, 0.004), vec2(0.115, 0.040));
    float dTorso = sdCapsuleTaper(p, vec2(0.11, 0.002), vec2(-0.08, 0.006), 0.044, 0.024);
    float dStock = sdCapsuleTaper(p, vec2(-0.07, 0.006), vec2(-0.235, 0.002), 0.024, 0.0075);
    float dBody  = smin(dHead, smin(dTorso, dStock, 0.028), 0.026);

    float dDorsal = sdCapsuleTaper(p, vec2(-0.068, 0.024), vec2(-0.105, 0.036), 0.011, 0.004);
    dBody = smin(dBody, dDorsal, 0.014);

    float finSwing = sin(swimT * 1.05 + 0.8) * 0.008;
    float dFlip = sdQuadBranch(
        p,
        vec2(0.072, -0.022),
        vec2(0.025, -0.068 + finSwing * 0.5),
        vec2(-0.064, -0.094 + finSwing),
        0.0185, 0.0038
    );

    float flukeFlap = cos(swimT * 1.05 - 2.3) * 0.016;
    float dFlukeTop = sdQuadBranch(
        p,
        vec2(-0.228, 0.002),
        vec2(-0.268, 0.034 + flukeFlap * 0.5),
        vec2(-0.312, 0.056 + flukeFlap * 0.8),
        0.013, 0.0024
    );
    float dFlukeBot = sdQuadBranch(
        p,
        vec2(-0.228, 0.000),
        vec2(-0.264, -0.026 + flukeFlap * 0.6),
        vec2(-0.298, -0.044 + flukeFlap),
        0.012, 0.0024
    );
    float dFlukes = smin(dFlukeTop, dFlukeBot, 0.010);

    float dWhale = smin(smin(dBody, dFlip, 0.010), dFlukes, 0.008);
    float mask = smoothstep(px * 2.2, -px * 1.8, dWhale);
    if (mask <= 0.001) return vec3(0.0);

    float topMask = smoothstep(-0.012, 0.024, p.y);
    float dorsalRim = exp(-abs(dWhale) * 145.0) * (0.45 + 0.55 * topMask);

    float caust = 1.0 - abs(vnoise2(p * vec2(26.0, 34.0) + vec2(swimT * 0.35, -swimT * 0.2)) * 2.0 - 1.0);
    float backCaustic = caust * caust * caust * topMask * smoothstep(-0.22, 0.16, p.x) * mask;

    return vec3(mask, dorsalRim * mask, backCaustic);
}

// Gliding Manta Ray Silhouette — silky curved diamond wings, cephalic lobes & whip tail (0.48x)
vec3 evalMantaRay(vec2 q, float faceDir, float flapT, float px) {
    q.x *= faceDir;
    if (abs(q.x) > 0.24 || abs(q.y) > 0.12) return vec3(0.0);

    float flap   = sin(flapT);
    float tipLag = sin(flapT - 0.85);

    vec2 bp = rot2(-0.07) * q;
    float dCore = sdEllipseApprox(bp - vec2(0.010, 0.0), vec2(0.064, 0.0155));

    float dUpWing = sdQuadBranch(
        q,
        vec2(0.036, 0.005),
        vec2(-0.006, 0.034 + flap * 0.016),
        vec2(-0.092, 0.056 + tipLag * 0.022),
        0.0175, 0.0018
    );
    float dUpMem = sdCapsuleTaper(q, vec2(-0.022, 0.002), vec2(-0.016, 0.026 + flap * 0.012), 0.013, 0.0075);
    dUpWing = smin(dUpWing, dUpMem, 0.014);

    float dLoWing = sdQuadBranch(
        q,
        vec2(0.032, -0.005),
        vec2(0.002, -0.034 + flap * 0.013),
        vec2(-0.060, -0.068 + tipLag * 0.020),
        0.0175, 0.0018
    );
    float dLoMem = sdCapsuleTaper(q, vec2(-0.024, -0.003), vec2(-0.010, -0.026 + flap * 0.010), 0.013, 0.0075);
    dLoWing = smin(dLoWing, dLoMem, 0.014);

    float dHorn1 = sdCapsuleTaper(q, vec2(0.060, 0.006), vec2(0.090, 0.011), 0.0046, 0.0014);
    float dHorn2 = sdCapsuleTaper(q, vec2(0.060, -0.005), vec2(0.086, -0.009), 0.0042, 0.0014);

    float dManta = smin(dCore, smin(dUpWing, dLoWing, 0.012), 0.010);
    dManta = smin(dManta, min(dHorn1, dHorn2), 0.004);

    float tailT = clamp((-q.x - 0.044) / 0.165, 0.0, 1.0);
    float tailY = -0.004 + sin(flapT * 1.15 - tailT * 4.4) * 0.010 * tailT;
    float dTail = abs(q.y - tailY) - mix(0.0028, 0.0005, tailT);
    float inTailX = smoothstep(-0.038, -0.052, q.x) * smoothstep(-0.212, -0.190, q.x);

    float mBody = smoothstep(px * 1.8, -px * 1.4, dManta);
    float mTail = smoothstep(px * 1.4, -px * 0.8, dTail) * inTailX;
    float mask  = max(mBody, mTail);
    if (mask <= 0.001) return vec3(0.0);

    float rim   = exp(-abs(dManta) * 165.0) * mBody + mTail * 0.65;
    float sheen = smoothstep(-0.016, -0.002, dManta) * smoothstep(-0.04, 0.04, q.y) * mBody;

    return vec3(mask, clamp(rim, 0.0, 1.0), sheen);
}

// Shimmering School of Tiny Silver-Cyan Fish curving organically through mid-water (0.54x)
vec2 evalFishSchool(vec2 wp, float swimT, float treb, float px) {
    float bandW = 1.42;
    float bid = floor(wp.x / bandW);
    float bh = hash11(bid * 31.7 + 5.3);
    if (bh < 0.22) return vec2(0.0);

    float localX = wp.x - (bid + 0.5) * bandW;
    if (abs(localX) > 0.46) return vec2(0.0);

    float baseY = 0.04 + 0.24 * hash11(bid * 17.3 + 2.1);
    float curveY = baseY + 0.052 * sin(localX * 5.0 + bid * 2.1 + swimT * 0.42);
    float dy = wp.y - curveY;

    float schoolEnv = smoothstep(0.44, 0.06, abs(localX));
    float halfH = 0.046 * schoolEnv + 0.010;
    if (abs(dy) > halfH + 0.014) return vec2(0.0);

    float slope = 0.052 * 5.0 * cos(localX * 5.0 + bid * 2.1 + swimT * 0.42);
    float baseAng = -atan(slope * 0.65);

    float fishMask = 0.0;
    float fishGlint = 0.0;

    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        vec2 sc = (layer == 0) ? vec2(34.0, 48.0) : vec2(44.0, 62.0);
        vec2 gp = vec2(localX - swimT * (0.048 + 0.014 * fl) + fl * 0.37, dy + fl * 0.019) * sc;
        vec2 cid = floor(gp);
        vec2 cf  = fract(gp) - 0.5;
        float h1 = hash12(cid + vec2(bid * 19.0 + fl * 71.0, 7.3));
        if (h1 < 0.44) continue;

        vec2 jitter = (hash22(cid * 3.1 + bid + fl * 13.0) - 0.5) * 0.44;
        vec2 fp = rot2(baseAng + (h1 - 0.5) * 0.22) * (cf - jitter);

        float bodyLen = 0.24;
        float tx = clamp((fp.x + bodyLen) / (2.0 * bodyLen), 0.0, 1.0);
        float halfW = 0.088 * sin(tx * AB_PI) * (0.65 + 0.35 * tx);
        float dBody = max(abs(fp.y) - halfW, abs(fp.x) - bodyLen);
        float dFork = sdSegment(vec2(fp.x, abs(fp.y)), vec2(-0.20, 0.0), vec2(-0.33, 0.085)) - 0.022;
        float d = min(dBody, dFork);

        float aa = px * sc.y * 1.1;
        float m = smoothstep(aa, -aa * 0.5, d) * schoolEnv * smoothstep(halfH + 0.008, halfH * 0.25, abs(dy));
        if (m > 0.001) {
            float glintPhase = sin(swimT * 4.2 + h1 * 21.0 + localX * 9.0 + fl * 2.0);
            float glint = pow(max(0.0, glintPhase), 4.0) * (0.65 + 0.70 * treb);
            fishMask = max(fishMask, m * (layer == 0 ? 1.0 : 0.75));
            fishGlint = max(fishGlint, m * glint);
        }
    }

    return vec2(fishMask, fishGlint);
}

// =========================================================================
// 2. MIDGROUND SEAFLOOR & 5 DETERMINISTIC ABYSSAL FORMATIONS (0.82x)
// =========================================================================

float midSeafloorY(float wx) {
    float cid = floor(wx / CHUNK_W);
    int arch = chunkArchetype(cid);
    float u = fract(wx / CHUNK_W);
    float win = smoothstep(0.0, 0.18, u) * smoothstep(1.0, 0.82, u);

    float base = -0.315 + 0.030 * sin(wx * 1.80) + 0.018 * cos(wx * 3.6 + 0.8);
    float crag = (ridge1D(wx * 3.9, 12.4) - 0.45) * 0.048;

    float archMod = 0.0;
    if (arch == 1) {
        archMod = 0.042 * exp(-pow((u - 0.50) / 0.24, 2.0)) * win;
    } else if (arch == 4) {
        archMod = -0.028 * exp(-pow((u - 0.28) / 0.20, 2.0)) * win;
    }
    return base + crag + archMod;
}

vec3 shadeBasalt(vec2 wp, float topDist, float normalHint, float mid, float seed) {
    float strata  = vnoise2(vec2(wp.x * 8.5 + seed * 3.1, wp.y * 26.0));
    float ledges  = 0.5 + 0.5 * sin(wp.y * 46.0 + strata * 4.5 + wp.x * 6.0);
    float cragTex = fbm2(wp * 18.0 + seed * 5.2);
    float facet   = smoothstep(0.24, 0.74, strata * 0.42 + cragTex * 0.36 + ledges * 0.22);

    vec3 deepObsidian = vec3(0.007, 0.017, 0.038);
    vec3 basaltMid    = vec3(0.024, 0.068, 0.122);
    vec3 basaltShelf  = vec3(0.042, 0.118, 0.185);

    vec3 col = mix(deepObsidian, basaltMid, facet * 0.88 * exp(-max(0.0, topDist) * 4.2));
    col = mix(col, basaltShelf, smoothstep(0.64, 0.92, ledges * cragTex) * exp(-max(0.0, topDist) * 8.0) * 0.62);

    float causticRip = 0.52 + 0.48 * sin(wp.x * 28.0 + u_time * 1.4 + strata * 4.5);
    float rim = exp(-max(0.0, topDist) * 60.0) * clamp(normalHint, 0.0, 1.0);
    col += vec3(0.10, 0.50, 0.70) * rim * (0.64 + 0.36 * causticRip) * (0.82 + 0.30 * mid);
    return col;
}

// --- Formation 0: Monumental Volcanic Basalt Archway ---
vec4 evalBasaltArch(vec2 wp, float cx, float floorY, float seed, float mid, float drum, float px, inout vec3 overlayGlow) {
    vec2 q = wp - vec2(cx, floorY);
    if (abs(q.x) > 0.42 || q.y < -0.14 || q.y > 0.52) return vec4(0.0);

    float spanW = 0.29 + 0.025 * hash11(seed * 7.1);
    float archH = 0.40 + 0.035 * hash11(seed * 13.3);
    float tilt  = (hash11(seed * 19.7) - 0.5) * 0.04;
    vec2 aq = vec2(q.x - tilt * q.y, q.y);

    float rockN = (fbm3(aq * 11.5 + seed * 4.3) - 0.5) * 0.056;
    float ledgeN = sin(aq.y * 34.0 + rockN * 18.0) * 0.007;

    vec2 outR = vec2(spanW + 0.072 * smoothstep(0.26, -0.06, aq.y), archH);
    float dOuter = sdEllipseApprox(aq - vec2(0.0, 0.02), outR) + rockN + ledgeN;

    float spireSide = (hash11(seed * 29.1) > 0.5) ? 1.0 : -1.0;
    float dSpire = sdCapsuleTaper(aq, vec2(spireSide * spanW * 0.56, archH * 0.58), vec2(spireSide * spanW * 0.70, archH * 1.10), 0.058, 0.014) + rockN * 0.7;
    float dButt = sdCapsuleTaper(aq, vec2(-spireSide * spanW * 0.72, 0.0), vec2(-spireSide * spanW * 0.86, archH * 0.48), 0.068, 0.022) + rockN * 0.65;
    dOuter = smin(smin(dOuter, dSpire, 0.038), dButt, 0.042);

    vec2 inR = vec2(spanW * 0.55, archH * 0.67);
    float dInner = sdEllipseApprox(aq - vec2(0.0, -0.01), inR) - rockN * 0.75;
    if (aq.y > archH * 0.30 && abs(aq.x) < spanW * 0.48) {
        float stal = ridge1D(aq.x * 28.0 + seed * 3.0, seed + 5.0);
        dInner -= stal * 0.028 * smoothstep(archH * 0.30, archH * 0.64, aq.y);
    }

    float dArch = max(dOuter, -dInner);
    float mask = smoothstep(px * 1.5, -px * 1.5, dArch) * smoothstep(-0.10, -0.02, aq.y);
    if (mask <= 0.001) return vec4(0.0);

    float outerDepth = max(0.0, -dOuter);
    float innerEdge  = exp(-max(0.0, dInner) * 52.0);
    float topNorm = smoothstep(-0.04, 0.28, aq.y) * smoothstep(0.10, 0.0, outerDepth);
    vec3 col = shadeBasalt(wp, outerDepth, topNorm, mid, seed);

    // Subtle cool cyan ambient scatter along inner arch stone vault
    col += vec3(0.045, 0.30, 0.46) * innerEdge * (0.45 + 0.22 * mid);

    // Delicate fine bioluminescent mineral lichen veins hugging the inner stone vault
    float fWarp = fbm2(aq * 16.0 + seed * 5.0) * 0.14;
    float v1 = 1.0 - abs(vnoise2((aq + fWarp) * 38.0 + vec2(seed * 7.1, 2.3)) * 2.0 - 1.0);
    float v2 = vnoise2(aq * 12.0 + vec2(3.1, seed * 2.7));
    float fineVeins = pow(clamp(v1, 0.0, 1.0), 16.0) * smoothstep(0.45, 0.80, v2) * smoothstep(0.10, 0.002, max(0.0, dInner));

    vec3 veinCol = mix(vec3(0.10, 0.94, 1.00), vec3(0.76, 0.30, 0.98), smoothstep(-0.14, 0.14, aq.x));
    float pulse = 0.78 + 0.36 * drum + 0.20 * mid;

    // Tiny clustered glowing sea-anemone polyps nestled along basalt crags
    vec2 budGrid = aq * 46.0;
    vec2 bid = floor(budGrid);
    vec2 bf  = fract(budGrid) - 0.5;
    float bh = hash12(bid + seed * 11.0);
    float bud = 0.0;
    if (bh > 0.74 && abs(dArch) < 0.020) {
        float bd = length(bf - (hash22(bid * 2.3) - 0.5) * 0.36);
        bud = smoothstep(0.22, 0.04, bd) + exp(-bd * 9.0) * 0.30;
    }
    vec3 budCol = (bh > 0.88) ? vec3(1.00, 0.44, 0.56) : ((bh > 0.81) ? vec3(0.84, 0.34, 1.00) : vec3(0.16, 0.98, 1.00));

    vec3 bioLight = veinCol * (fineVeins * 1.25) * pulse + budCol * bud * (0.90 + 0.42 * drum);
    col += bioLight;

    float rimContour = exp(-abs(dArch) * 105.0) * smoothstep(-0.02, 0.14, aq.y);
    overlayGlow += (bioLight + vec3(0.10, 0.76, 0.96) * rimContour * 0.52) * mask;

    return vec4(col, mask);
}

// --- Formation 1: Smoking Hydrothermal Vents & Rising Warm-Amber/Cyan Plumes ---
vec4 evalHydrothermalVents(vec2 wp, float cx, float floorY, float seed, float bass, float drum, float px, inout vec3 overlayGlow, inout vec3 plumeAdd) {
    vec2 q = wp - vec2(cx, floorY);
    if (abs(q.x) > 0.42 || q.y < -0.10 || q.y > 0.88) return vec4(0.0);

    float dRock = 1e5;
    float throatGlow = 0.0;
    float fissureGlow = 0.0;
    float collarHeat = 0.0;

    float ventX[3];
    float ventH[3];
    float ventW[3];
    ventX[0] = -0.155; ventH[0] = 0.195 + 0.028 * hash11(seed * 3.1); ventW[0] = 0.044;
    ventX[1] =  0.012; ventH[1] = 0.305 + 0.036 * hash11(seed * 7.7); ventW[1] = 0.058;
    ventX[2] =  0.158; ventH[2] = 0.225 + 0.028 * hash11(seed * 11.9); ventW[2] = 0.046;

    float tPlume = u_time * 0.62 + u_audioTime * 0.52;
    float surge  = 0.80 + 0.60 * bass + 0.38 * drum;

    float dMound = sdEllipseApprox(q - vec2(0.0, -0.02), vec2(0.28, 0.085)) + (fbm2(q * 16.0 + seed) - 0.5) * 0.028;
    dRock = dMound;

    for (int i = 0; i < 3; i++) {
        float vx = ventX[i];
        float vh = ventH[i];
        float vw = ventW[i];
        float dx = q.x - vx;

        if (abs(dx) < vw * 2.4 && q.y < vh + 0.04) {
            float yt = clamp(q.y / vh, 0.0, 1.0);
            float cragN = (fbm2(vec2(q.y * 18.0 + float(i) * 4.1, dx * 22.0 + seed)) - 0.5) * 0.020;
            float flange = 0.014 * pow(max(0.0, sin(yt * 17.0 + float(i) * 2.2)), 4.0) * (1.0 - 0.3 * yt);
            float halfW = mix(vw * 1.65, vw * 0.32, pow(yt, 0.68)) + flange + cragN;

            float craterDip = -0.010 * exp(-pow(dx / max(vw * 0.26, 0.008), 2.0));
            float lipJagged = (vnoise2(vec2(dx * 65.0 + float(i) * 9.0, seed)) - 0.5) * 0.012;
            float dSide = abs(dx) - halfW;
            float dTop  = q.y - (vh + craterDip + lipJagged);
            float dChim = max(dSide, dTop);
            dRock = smin(dRock, dChim, 0.024);

            vec2 td = (q - vec2(vx, vh - 0.008)) * vec2(26.0 / (vw / 0.045), 42.0);
            float throat = exp(-dot(td, td));
            throatGlow = max(throatGlow, throat);
            collarHeat = max(collarHeat, exp(-dot(td * vec2(0.55, 0.42), td * vec2(0.55, 0.42))) * smoothstep(vh - 0.09, vh, q.y));

            if (dChim < 0.005) {
                float crackN = 1.0 - abs(vnoise2(vec2(dx * 46.0 + float(i) * 3.0, q.y * 18.0 + seed)) * 2.0 - 1.0);
                float crack = pow(clamp(crackN, 0.0, 1.0), 11.0) * smoothstep(0.20, 0.96, yt);
                fissureGlow = max(fissureGlow, crack);
            }
        }

        // Rising Volumetric Mineral Plume (Molten Amber -> Violet -> Electric Cyan)
        float py = q.y - (vh - 0.014);
        if (py > -0.02 && py < 0.54) {
            float pt = clamp(py / 0.50, 0.0, 1.0);
            float driftX = 0.115 * pow(pt, 1.32) + sin(py * 12.0 - tPlume * 2.0 + float(i) * 2.1) * (0.012 + 0.024 * pt);
            float pxLocal = dx - driftX;
            float plumeW = vw * (0.44 + 2.45 * pow(pt, 0.78)) * (0.90 + 0.24 * bass);

            if (abs(pxLocal) < plumeW * 1.85) {
                float envX = exp(-pow(pxLocal / max(plumeW * 0.62, 0.01), 2.0));
                float envY = smoothstep(-0.015, 0.032, py) * smoothstep(0.51, 0.18, py);

                vec2 flowP = vec2(pxLocal * 12.5 - pt * 1.6, py * 10.0 - tPlume * 1.55 + float(i) * 7.3);
                float billow = fbm3(flowP);
                float wisps  = vnoise2(flowP * 2.2 + vec2(billow * 1.4, -tPlume * 0.7));
                float density = envX * envY * smoothstep(0.18, 0.80, billow * 0.62 + wisps * 0.48);

                vec3 hotCore   = vec3(1.00, 0.82, 0.34);
                vec3 warmAmber = vec3(0.98, 0.38, 0.14);
                vec3 violetMid = vec3(0.50, 0.26, 0.92);
                vec3 coldCyan  = vec3(0.12, 0.90, 1.00);

                vec3 pCol = mix(hotCore, warmAmber, smoothstep(0.0, 0.22, pt));
                pCol = mix(pCol, violetMid, smoothstep(0.18, 0.50, pt));
                pCol = mix(pCol, coldCyan,  smoothstep(0.35, 0.80, pt));

                vec2 spCoord = vec2(pxLocal * 42.0, (py - tPlume * 0.18) * 38.0 + float(i) * 11.0);
                vec2 spCell  = floor(spCoord);
                vec2 spF     = fract(spCoord) - 0.5;
                float sph    = hash12(spCell + seed * 19.0);
                float spark  = 0.0;
                if (sph > 0.78) {
                    spark = smoothstep(0.18, 0.02, length(spF - (hash22(spCell) - 0.5) * 0.42)) * envX * envY;
                }

                float scaleI = (i == 1) ? 1.15 : 0.82;
                plumeAdd += pCol * density * 0.64 * surge * scaleI;
                plumeAdd += mix(hotCore, coldCyan, pt) * spark * 0.92 * surge;
            }
        }
    }

    vec3 throatCol = vec3(1.00, 0.54, 0.16) * throatGlow * (0.85 + 0.50 * bass + 0.35 * drum);
    plumeAdd += throatCol * 0.55;

    float mask = smoothstep(px * 1.5, -px * 1.5, dRock) * smoothstep(-0.06, 0.01, q.y);
    if (mask <= 0.001) return vec4(0.0);

    vec3 col = shadeBasalt(wp, max(0.0, -dRock), 0.72, bass, seed + 2.0);
    vec3 magma = mix(vec3(0.98, 0.32, 0.10), vec3(1.00, 0.84, 0.36), clamp(fissureGlow + throatGlow, 0.0, 1.0));
    vec3 ventGlow = magma * (fissureGlow * 1.45 + throatGlow * 0.68) * surge + vec3(0.88, 0.30, 0.08) * collarHeat * 0.36;
    col += ventGlow;

    float rim = exp(-abs(dRock) * 95.0) * smoothstep(0.02, 0.18, q.y);
    overlayGlow += (ventGlow + vec3(0.96, 0.50, 0.24) * rim * 0.42) * mask;

    return vec4(col, mask);
}

// --- Formation 2: Bioluminescent Coral Spires, Delicate Feathery Sea Fan & Staghorn Coral ---
vec4 evalCoralSpires(vec2 wp, float cx, float floorY, float seed, float mid, float drum, float spMid, float px, inout vec3 overlayGlow) {
    vec2 q = wp - vec2(cx, floorY);
    if (abs(q.x) > 0.44 || q.y < -0.10 || q.y > 0.52) return vec4(0.0);

    // 1. Craggy sculpted dark volcanic reef pinnacle mass
    float rockN = (fbm3(q * 15.0 + seed * 5.7) - 0.5) * 0.036;
    float dBase = sdEllipseApprox(q - vec2(0.0, -0.02), vec2(0.29, 0.10)) + rockN;
    float dSp1  = sdCapsuleTaper(q, vec2(-0.01, -0.02), vec2(0.02, 0.33), 0.088, 0.016) + rockN * 0.85;
    float dSp2  = sdCapsuleTaper(q, vec2(-0.15, -0.02), vec2(-0.19, 0.20), 0.062, 0.015) + rockN * 0.75;
    float dSp3  = sdCapsuleTaper(q, vec2( 0.15, -0.02), vec2( 0.19, 0.24), 0.066, 0.015) + rockN * 0.75;
    float dReef = smin(dBase, smin(dSp1, min(dSp2, dSp3), 0.036), 0.040);
    float maskReef = smoothstep(px * 1.5, -px * 1.5, dReef);

    float fanSway = sin(u_time * 1.15 + seed * 2.0) * 0.008 * (1.0 + 0.6 * mid);
    vec3 fanColAcc = vec3(0.0);
    float fanMaskAcc = 0.0;

    // 2a. Delicate Feathery Gorgonian Sea Fan (left shoulder — fine curved veins + lacy filigree!)
    vec2 fl = q - vec2(-0.185, 0.185);
    if (abs(fl.x) < 0.16 && fl.y > -0.02 && fl.y < 0.21) {
        vec2 flSway = vec2(fl.x - fanSway * clamp(fl.y / 0.16, 0.0, 1.0), fl.y);
        // Fine organic curving skeleton veins (slender & graceful, NOT neon sticks!)
        float v1 = sdQuadBranch(flSway, vec2(0.0, 0.0), vec2(-0.038, 0.058), vec2(-0.092, 0.132), 0.0038, 0.0009);
        float v2 = sdQuadBranch(flSway, vec2(-0.026, 0.046), vec2(-0.070, 0.072), vec2(-0.112, 0.088), 0.0024, 0.0007);
        float v3 = sdQuadBranch(flSway, vec2(0.0, 0.0), vec2(-0.014, 0.078), vec2(-0.038, 0.165), 0.0034, 0.0008);
        float v4 = sdQuadBranch(flSway, vec2(0.0, 0.0), vec2( 0.024, 0.076), vec2( 0.036, 0.168), 0.0034, 0.0008);
        float v5 = sdQuadBranch(flSway, vec2(0.0, 0.0), vec2( 0.046, 0.056), vec2( 0.095, 0.125), 0.0036, 0.0008);
        float v6 = sdQuadBranch(flSway, vec2( 0.032, 0.046), vec2( 0.070, 0.068), vec2( 0.105, 0.082), 0.0022, 0.0007);
        float dVeins = min(min(min(v1, v2), min(v3, v4)), min(v5, v6));

        // Organic scalloped lacy fan canopy filled with delicate cellular coral lattice!
        float ang = atan(flSway.x, max(flSway.y + 0.015, 0.001));
        float rad = length(flSway - vec2(0.0, 0.005));
        float rimN = 0.158 + 0.018 * sin(ang * 7.0 + seed) + 0.012 * vnoise2(vec2(ang * 14.0, seed));
        float fanEnv = smoothstep(0.96, 0.68, abs(ang)) * smoothstep(rimN, rimN - 0.025, rad) * smoothstep(0.012, 0.038, rad);

        float lace = 0.0;
        float polyps = 0.0;
        if (fanEnv > 0.01) {
            // Fine cellular lace mesh inside the sea fan
            float mesh1 = abs(sin(ang * 36.0 + sin(rad * 42.0) * 1.4));
            float mesh2 = abs(sin(rad * 145.0 + sin(ang * 18.0) * 1.2));
            lace = (smoothstep(0.28, 0.04, mesh1) * 0.68 + smoothstep(0.26, 0.05, mesh2) * 0.42) * fanEnv;
            // Sparkling tiny glowing polyp pearls scattered across the outer lacy fan!
            vec2 pg = flSway * 88.0;
            vec2 pid = floor(pg);
            float ph = hash12(pid + seed * 13.0);
            if (ph > 0.66) {
                polyps = smoothstep(0.26, 0.04, length(fract(pg) - 0.5)) * fanEnv * smoothstep(0.05, 0.15, rad);
            }
        }

        float mVein = smoothstep(px * 1.4, -px * 0.9, dVeins);
        float fanLum = clamp(mVein * 0.85 + lace * 0.58, 0.0, 1.0);
        if (fanLum > 0.001 || polyps > 0.001) {
            vec3 baseV = vec3(0.32, 0.06, 0.56);
            vec3 tipV  = vec3(0.96, 0.34, 0.96);
            vec3 cFan  = mix(baseV, tipV, clamp(rad / 0.15, 0.0, 1.0)) * fanLum
                       + vec3(1.00, 0.62, 0.96) * polyps * (0.95 + 0.45 * drum);
            fanColAcc += cFan * (0.85 + 0.35 * mid + 0.25 * drum);
            fanMaskAcc = max(fanMaskAcc, max(mVein, lace * 0.72));
        }
    }

    // 2b. Organic Sculptural Acropora Staghorn Coral (right shoulder — dark teal branches + luminous rounded aqua tips!)
    vec2 fr = q - vec2(0.188, 0.215);
    if (abs(fr.x) < 0.15 && fr.y > -0.03 && fr.y < 0.19) {
        vec2 frS = vec2(fr.x - fanSway * clamp(fr.y / 0.14, 0.0, 1.0), fr.y);
        float c0 = sdQuadBranch(frS, vec2(0.0, 0.0), vec2(-0.028, 0.052), vec2(-0.064, 0.110), 0.0072, 0.0042);
        float c1 = sdQuadBranch(frS, vec2(0.0, 0.0), vec2( 0.010, 0.062), vec2( 0.018, 0.132), 0.0070, 0.0044);
        float c2 = sdQuadBranch(frS, vec2(0.0, 0.0), vec2( 0.044, 0.046), vec2( 0.084, 0.094), 0.0066, 0.0040);
        float c3 = sdQuadBranch(frS, vec2(-0.022, 0.046), vec2(-0.056, 0.058), vec2(-0.082, 0.074), 0.0048, 0.0032);
        float c4 = sdQuadBranch(frS, vec2( 0.012, 0.058), vec2( 0.046, 0.082), vec2( 0.056, 0.118), 0.0048, 0.0032);
        float c5 = sdQuadBranch(frS, vec2(-0.036, 0.072), vec2(-0.028, 0.104), vec2(-0.032, 0.128), 0.0042, 0.0030);
        float dStag = smin(smin(c0, c1, 0.008), smin(c2, min(c3, min(c4, c5)), 0.008), 0.008);
        float mStag = smoothstep(px * 1.5, -px * 1.1, dStag);

        // Distance to rounded luminous growing tips
        float dTips = min(min(length(frS - vec2(-0.064, 0.110)), length(frS - vec2(0.018, 0.132))),
                          min(length(frS - vec2( 0.084, 0.094)), length(frS - vec2(-0.082, 0.074))));
        dTips = min(dTips, min(length(frS - vec2(0.056, 0.118)), length(frS - vec2(-0.032, 0.128))));
        float tipEnv = smoothstep(0.145, 0.085, abs(fr.x)) * smoothstep(0.185, 0.125, fr.y) * smoothstep(-0.025, 0.02, fr.y);
        float tipGlow = exp(-dTips * 42.0) * tipEnv;
        float tipHalo = exp(-dTips * 30.0) * 0.22 * tipEnv;

        if (mStag > 0.001 || tipHalo > 0.01) {
            float rimEdge = exp(-abs(dStag) * 195.0);
            vec3 stalkC = mix(vec3(0.02, 0.22, 0.34), vec3(0.10, 0.72, 0.88), clamp(frS.y / 0.12 + rimEdge * 0.45, 0.0, 1.0));
            vec3 tipC   = vec3(0.32, 1.00, 0.98) * (tipGlow * 1.15 + tipHalo) * (0.85 + 0.42 * drum);
            fanColAcc += stalkC * mStag + tipC;
            fanMaskAcc = max(fanMaskAcc, mStag);
        }
    }

    // 3. Sculpted Layered Bioluminescent Mushroom / Shelf Corals embedded into the reef!
    vec3 coralLight = vec3(0.0);
    float maskCoral = 0.0;
    float bioWave = u_audioTime * 1.7 + u_time * 0.85 + seed * 3.0;

    vec4 shelfSpec[7];
    shelfSpec[0] = vec4(-0.068, 0.075, 0.078, 0.016);
    shelfSpec[1] = vec4( 0.054, 0.135, 0.084, 0.017);
    shelfSpec[2] = vec4(-0.036, 0.205, 0.068, 0.015);
    shelfSpec[3] = vec4( 0.030, 0.275, 0.054, 0.013);
    shelfSpec[4] = vec4(-0.162, 0.108, 0.058, 0.014);
    shelfSpec[5] = vec4( 0.145, 0.148, 0.064, 0.015);
    shelfSpec[6] = vec4( 0.016, 0.335, 0.046, 0.012);

    for (int i = 0; i < 7; i++) {
        vec2 sc = shelfSpec[i].xy;
        float sw = shelfSpec[i].z;
        float sh = shelfSpec[i].w;
        vec2 sq = q - sc;
        if (abs(sq.x) > sw * 1.5 || abs(sq.y) > 0.055) continue;

        float nx = sq.x / sw;
        float ruffle = sin(nx * 13.0 + float(i) * 2.1) * 0.0024 * (1.0 - 0.3 * nx * nx);
        float capArch = -0.012 * (1.0 - nx * nx) + ruffle;
        float dCap = sdEllipseApprox(vec2(sq.x, sq.y + capArch), vec2(sw, sh));
        float mCap = smoothstep(px * 1.6, -px * 1.4, dCap);

        float auraEnv = smoothstep(sw * 1.48, sw * 1.05, abs(sq.x)) * smoothstep(0.052, 0.018, abs(sq.y));
        float aura = exp(-max(0.0, dCap) * 48.0) * 0.22 * auraEnv;
        float waveP = 0.74 + 0.30 * sin(bioWave - sc.y * 8.5 + float(i)) + 0.26 * drum + 0.20 * spMid;

        vec3 rimC, coreC;
        int pal = posMod(float(i) + floor(seed), 3.0);
        if (pal == 0) {
            rimC = vec3(0.14, 0.98, 1.00); coreC = vec3(0.03, 0.26, 0.64);
        } else if (pal == 1) {
            rimC = vec3(0.94, 0.30, 1.00); coreC = vec3(0.32, 0.07, 0.62);
        } else {
            rimC = vec3(1.00, 0.48, 0.34); coreC = vec3(0.58, 0.12, 0.28);
        }

        if (mCap > 0.001) {
            float gillRip = 0.62 + 0.38 * sin(nx * 36.0);
            float rimBand = exp(-abs(dCap) * 165.0) * 0.92;
            float underGlow = smoothstep(0.006, -0.012, sq.y + capArch) * gillRip * 0.68;
            float spot = smoothstep(0.66, 0.88, vnoise2(sq * 95.0 + float(i) * 7.0)) * 0.42;
            vec3 capCol = mix(coreC, rimC, clamp(rimBand + underGlow * 0.72 + spot, 0.0, 1.0)) * waveP;
            coralLight = mix(coralLight, capCol, mCap);
            maskCoral = max(maskCoral, mCap);
        }
        overlayGlow += rimC * aura * waveP * 0.68;
    }

    float totalMask = max(max(maskReef, maskCoral), fanMaskAcc);
    if (totalMask <= 0.001 && dot(fanColAcc, vec3(1.0)) <= 0.01) return vec4(0.0);

    vec3 col = shadeBasalt(wp, max(0.0, -dReef), 0.70, mid, seed + 4.0) * maskReef;
    col += mix(vec3(0.14, 0.06, 0.28), vec3(0.05, 0.22, 0.34), smoothstep(-0.15, 0.15, q.x)) * maskReef * smoothstep(0.0, 0.28, q.y) * 0.65;
    col = mix(col, coralLight, maskCoral);
    col += fanColAcc;

    overlayGlow += coralLight * maskCoral + fanColAcc;
    overlayGlow += vec3(0.12, 0.78, 0.96) * exp(-abs(dReef) * 115.0) * maskReef * 0.32;

    return vec4(col, max(totalMask, clamp(dot(fanColAcc, vec3(0.5)), 0.0, 1.0)));
}

// --- Formation 3: Sunken Ancient Fluted Stone Pillars & Shipwreck Ribs ---
vec4 evalSunkenRuins(vec2 wp, float cx, float floorY, float seed, float mid, float treb, float px, inout vec3 overlayGlow) {
    vec2 q = wp - vec2(cx, floorY);
    if (abs(q.x) > 0.42 || q.y < -0.10 || q.y > 0.48) return vec4(0.0);

    float dSolid = 1e5;
    float fluteVal = 0.0;
    float runeGlow = 0.0;
    float isWood = 0.0;

    // 1. Tall broken Atlantean fluted Doric column
    vec2 p1 = rot2(0.055) * (q - vec2(-0.155, -0.01));
    if (abs(p1.x) < 0.095 && p1.y > -0.06 && p1.y < 0.40) {
        float colH = 0.325;
        float taper = mix(0.039, 0.032, clamp(p1.y / colH, 0.0, 1.0));
        float breakY = colH + p1.x * 0.52 + (vnoise2(vec2(p1.x * 55.0, seed)) - 0.5) * 0.018;
        float dShaft = max(abs(p1.x) - taper, p1.y - breakY);
        float dBase1 = sdBox(p1 - vec2(0.0, 0.012), vec2(0.060, 0.014));
        float dBase2 = sdBox(p1 - vec2(0.0, 0.030), vec2(0.049, 0.008));
        float dRing  = sdBox(p1 - vec2(0.0, 0.042), vec2(0.043, 0.005));
        float dP1 = min(dShaft, min(dBase1, min(dBase2, dRing)));
        dP1 += (vnoise2(p1 * 62.0 + seed) - 0.5) * 0.0022;
        if (dP1 < dSolid) {
            dSolid = dP1;
            fluteVal = 0.5 + 0.5 * sin(p1.x * 340.0);
            float g1 = exp(-abs(p1.y - 0.215) * 460.0);
            float g2 = exp(-abs(p1.y - 0.192) * 460.0);
            float chevron = exp(-abs(p1.y - 0.2035 - abs(fract(p1.x * 58.0) - 0.5) * 0.018) * 420.0);
            runeGlow = max(runeGlow, (g1 + g2 + chevron * 0.80) * 0.72 * step(abs(p1.x), taper - 0.004));
        }
    }

    // 2. Companion broken fluted column carrying a tilted weathered Doric capital & lintel block
    vec2 p2 = rot2(-0.065) * (q - vec2(-0.018, -0.01));
    if (abs(p2.x) < 0.115 && p2.y > -0.06 && p2.y < 0.28) {
        float taper2 = mix(0.035, 0.029, clamp(p2.y / 0.20, 0.0, 1.0));
        float dShaft2 = max(abs(p2.x) - taper2, max(p2.y - 0.195, -0.04 - p2.y));
        float dBase2  = sdBox(p2 - vec2(0.0, 0.010), vec2(0.052, 0.012));
        float dCap1   = sdBox(p2 - vec2(0.0, 0.195), vec2(0.042, 0.008));
        float dCap2   = sdBox(p2 - vec2(0.0, 0.206), vec2(0.050, 0.007));
        vec2 lp = rot2(0.10) * (p2 - vec2(-0.018, 0.228));
        float dLint = sdBox(lp, vec2(0.076, 0.016)) + (vnoise2(lp * 48.0 + seed) - 0.5) * 0.003;
        float dP2 = min(min(dShaft2, dBase2), min(min(dCap1, dCap2), dLint));
        dP2 += (vnoise2(p2 * 58.0 + seed + 3.0) - 0.5) * 0.0020;
        if (dP2 < dSolid) {
            dSolid = dP2;
            fluteVal = 0.5 + 0.5 * sin(p2.x * 340.0);
            float gBand = exp(-abs(p2.y - 0.125) * 460.0) + exp(-abs(p2.y - 0.110) * 460.0) * 0.65;
            runeGlow = max(runeGlow, gBand * 0.72 * step(abs(p2.x), taper2 - 0.004));
        }
    }

    // 3. Ancient Sunken Shipwreck Hull — sweeping curved oak ribs & broken tilted mast stub
    if (q.x > 0.03 && q.x < 0.40 && q.y > -0.06 && q.y < 0.34) {
        float dKeel = sdCapsuleTaper(q, vec2(0.055, -0.015), vec2(0.365, 0.072), 0.022, 0.014);
        float dHull = sdQuadBranch(q, vec2(0.07, 0.00), vec2(0.22, 0.025), vec2(0.35, 0.078), 0.030, 0.018);
        // Broken snapped ship mast stub angled dramatically upward out of the hull
        float dMast = sdCapsuleTaper(q, vec2(0.19, 0.025), vec2(0.245, 0.295), 0.010, 0.0055);
        float dYard = sdCapsuleTaper(q, vec2(0.185, 0.215), vec2(0.295, 0.245), 0.0048, 0.0032);
        float dShip = min(min(dKeel, dHull), min(dMast, dYard));

        for (int r = 0; r < 6; r++) {
            float fr = float(r);
            float rx = 0.090 + fr * 0.050;
            float by = -0.005 + fr * 0.014;
            float ribH = (0.225 - abs(fr - 2.1) * 0.028) * (0.90 + 0.18 * hash11(seed * 7.0 + fr * 3.1));
            vec2 a = vec2(rx, by);
            vec2 c = vec2(rx + 0.038, by + ribH * 0.48);
            vec2 b = vec2(rx - 0.014, by + ribH);
            float dRib = sdQuadBranch(q, a, c, b, 0.0095, 0.0035);
            dShip = min(dShip, dRib);
        }
        float dPlank1 = sdQuadBranch(q, vec2(0.095, 0.072), vec2(0.195, 0.096), vec2(0.295, 0.128), 0.0075, 0.0055);
        float dPlank2 = sdQuadBranch(q, vec2(0.140, 0.140), vec2(0.215, 0.156), vec2(0.275, 0.174), 0.0058, 0.0038);
        dShip = min(dShip, min(dPlank1, dPlank2));
        dShip += (vnoise2(q * 54.0 + seed) - 0.5) * 0.0025;

        if (dShip < dSolid) {
            dSolid = dShip;
            isWood = 1.0;
        }
    }

    // Delicate drifting bioluminescent lantern wisps weaving through the ruins
    float wisp = 0.0;
    for (int w = 0; w < 3; w++) {
        float fw = float(w);
        vec2 wc = vec2(-0.11 + fw * 0.165 + sin(u_time * 0.58 + fw * 2.1 + seed) * 0.026,
                        0.15 + 0.075 * sin(u_time * 0.82 + fw * 3.4) + fw * 0.022);
        float wd = length(q - wc);
        wisp += exp(-wd * 58.0) * 0.42 + exp(-wd * 195.0) * 0.88;
    }
    vec3 wispCol = vec3(0.24, 0.98, 0.92) * wisp * (0.72 + 0.48 * treb);
    overlayGlow += wispCol;

    float mask = smoothstep(px * 1.4, -px * 1.4, dSolid);
    if (mask <= 0.001) {
        return vec4(wispCol, clamp(wisp * 0.45, 0.0, 1.0));
    }

    vec3 col;
    if (isWood > 0.5) {
        float grain = vnoise2(q * vec2(18.0, 85.0) + seed);
        vec3 woodDark = vec3(0.012, 0.024, 0.044);
        vec3 woodLit  = vec3(0.062, 0.255, 0.360);
        float edge = exp(-max(0.0, -dSolid) * 115.0);
        col = mix(woodDark, woodLit, clamp(edge * 0.78 + grain * 0.16, 0.0, 1.0));
    } else {
        float stoneN = fbm2(q * 34.0 + seed * 3.0);
        vec3 stoneDark = vec3(0.014, 0.032, 0.062);
        vec3 stoneLit  = vec3(0.048, 0.138, 0.215);
        col = mix(stoneDark, stoneLit, (0.30 + 0.50 * fluteVal) * (0.62 + 0.38 * stoneN));
        float topRim = exp(-max(0.0, -dSolid) * 90.0) * smoothstep(0.04, 0.28, q.y);
        col += vec3(0.11, 0.50, 0.68) * topRim * (0.65 + 0.35 * mid);
        col += vec3(0.16, 0.96, 1.00) * runeGlow * (0.82 + 0.42 * mid);
    }

    float moss = smoothstep(0.62, 0.88, vnoise2(q * 32.0 + seed * 5.0)) * exp(-max(0.0, -dSolid) * 75.0) * smoothstep(0.04, 0.24, q.y);
    vec3 mossCol = vec3(0.12, 0.92, 0.88) * moss * 0.65;
    col += mossCol + wispCol;

    float contour = exp(-abs(dSolid) * 125.0);
    overlayGlow += (vec3(0.14, 0.80, 0.94) * contour * 0.54 + vec3(0.16, 0.96, 1.0) * runeGlow * 0.92 + mossCol) * mask;

    return vec4(col, mask);
}

// --- Formation 4: Deep Abyssal Columnar-Basalt Canyon Cliffs & Brine Cascade ---
vec4 evalCanyonCliff(vec2 wp, float cx, float floorY, float seed, float mid, float bass, float px, inout vec3 overlayGlow) {
    vec2 q = wp - vec2(cx, floorY);
    if (abs(q.x) > 0.42 || q.y < -0.14 || q.y > 0.56) return vec4(0.0);

    float u = (q.x + 0.34) / 0.68;
    float cliffEnv = smoothstep(0.02, 0.38, u) * smoothstep(1.06, 0.72, u);
    float colFreq = 22.0;
    float colId = floor((q.x + 0.34) * colFreq);
    float colH = hash11(colId * 73.1 + seed * 11.3);
    float stepTop = 0.04 + cliffEnv * (0.37 + 0.12 * colH);
    float shelfBulge = 0.032 * exp(-pow((q.y - 0.22) / 0.042, 2.0)) * smoothstep(0.10, 0.30, u);

    float depth = stepTop - q.y;
    float mask = smoothstep(-px * 1.5, px * 1.5, depth) * smoothstep(0.02, 0.06, u + shelfBulge) * smoothstep(1.04, 0.95, u);

    // Silky shimmering bioluminescent brine/silt waterfall cascading down sheer cliff face!
    float cascade = 0.0;
    float cascX = -0.092 + 0.012 * sin(q.y * 17.0 - u_time * 1.5);
    if (abs(q.x - cascX) < 0.060 && q.y > -0.06 && q.y < 0.30) {
        float cw = mix(0.011, 0.028, smoothstep(0.28, -0.02, q.y));
        float envC = exp(-pow((q.x - cascX) / cw, 2.0)) * smoothstep(0.058, 0.036, abs(q.x - cascX)) * smoothstep(0.29, 0.22, q.y) * smoothstep(-0.05, 0.02, q.y);
        float s1 = vnoise2(vec2((q.x - cascX) * 72.0, q.y * 19.0 + u_time * 2.2 + u_audioTime * 1.4));
        float s2 = vnoise2(vec2((q.x - cascX) * 125.0, q.y * 34.0 + u_time * 3.5));
        cascade = envC * (0.45 + 0.55 * s1) * (0.55 + 0.45 * s2) * (0.85 + 0.42 * mid + 0.24 * bass);
        float pool = exp(-dot((q - vec2(cascX, 0.005)) * vec2(22.0, 48.0), (q - vec2(cascX, 0.005)) * vec2(22.0, 48.0))) * 0.55;
        cascade = max(cascade, pool * (0.75 + 0.35 * bass));
    }
    vec3 cascCol = mix(vec3(0.12, 0.80, 1.00), vec3(0.60, 0.98, 1.00), clamp(cascade, 0.0, 1.0)) * cascade * 0.92;

    if (mask <= 0.001) {
        if (cascade > 0.01) {
            overlayGlow += cascCol;
            return vec4(cascCol, clamp(cascade * 0.78, 0.0, 1.0));
        }
        return vec4(0.0);
    }

    float colFrac = fract((q.x + 0.34) * colFreq);
    float hexGroove = smoothstep(0.10, 0.01, abs(colFrac - 0.5));
    float hexFace   = 0.62 + 0.38 * sin(colFrac * AB_PI);
    float topCap    = exp(-max(0.0, depth) * 75.0);

    vec3 col = shadeBasalt(wp, max(0.0, depth), 0.92, mid, seed + 6.0);
    col *= hexFace;
    col *= (1.0 - 0.56 * hexGroove);
    col += vec3(0.07, 0.36, 0.52) * topCap * 0.65;

    // Fine hairline glowing cobalt-violet & cyan mineral crystal fissures (refined & subtle!)
    float fWarp = fbm2(q * 16.0 + seed * 3.0) * 0.09;
    float seamN = 1.0 - abs(vnoise2(vec2((q.x + fWarp) * 38.0 + seed * 3.0, (q.y + fWarp) * 32.0 - q.x * 8.0)) * 2.0 - 1.0);
    float patchM = smoothstep(0.50, 0.85, vnoise2(q * 11.0 + seed * 5.0));
    float crystal = pow(clamp(seamN, 0.0, 1.0), 18.0) * patchM * smoothstep(0.02, 0.24, q.y);

    vec2 cGrid = q * 42.0;
    vec2 cid = floor(cGrid);
    vec2 cf  = fract(cGrid) - 0.5;
    float ch = hash12(cid + seed * 17.0);
    float shard = 0.0;
    if (ch > 0.84 && q.y > 0.05) {
        float sd = length((cf - (hash22(cid * 2.1) - 0.5) * 0.34) * vec2(1.8, 0.9));
        shard = smoothstep(0.17, 0.03, sd) + exp(-sd * 10.0) * 0.30;
    }

    vec3 crysCol = mix(vec3(0.44, 0.26, 1.00), vec3(0.14, 0.96, 1.00), smoothstep(0.06, 0.34, q.y));
    vec3 crysLight = crysCol * (crystal * 1.15 + shard * 0.78) * (0.90 + 0.40 * mid);

    col += crysLight + cascCol;

    float topRim = exp(-max(0.0, depth) * 100.0);
    overlayGlow += (crysLight + cascCol + vec3(0.14, 0.80, 0.98) * (topRim * 0.62 + hexGroove * 0.14 * smoothstep(0.08, 0.32, q.y))) * mask;

    return vec4(col, mask);
}

// =========================================================================
// 3. FOREGROUND GIANT KELP FORESTS & BIOLUMINESCENT JELLYFISH (1.00x)
// =========================================================================

vec4 evalKelpStalk(vec2 q, float height, float lean, float swayAmp, float phase, float seed, float px, out vec3 overlayRim) {
    overlayRim = vec3(0.0);
    if (q.y < -0.04 || q.y > height + 0.07 || abs(q.x) > 0.16) return vec4(0.0);

    float yt = clamp(q.y / max(height, 0.05), 0.0, 1.0);
    float stalkX = lean * yt * yt + sin(yt * 4.8 - phase) * swayAmp * pow(yt, 1.15);
    float dx = q.x - stalkX;

    float stemR = mix(0.0054, 0.0016, yt);
    float dStem = abs(dx) - stemR;
    float inY = smoothstep(-0.01, 0.01, q.y) * smoothstep(height + 0.012, height - 0.015, q.y);
    float mStem = smoothstep(px * 1.5, -px * 1.1, dStem) * inY;

    float nodeSpacing = 0.048;
    float nodeIdx = floor(q.y / nodeSpacing);
    float mLeaf = 0.0;
    float leafBodyLum = 0.0;
    float leafRim = 0.0;
    float leafVein = 0.0;
    float bulbGlow = 0.0;

    for (int o = -1; o <= 1; o++) {
        float ni = nodeIdx + float(o);
        if (ni < 0.5) continue;
        float ny = (ni + 0.32) * nodeSpacing;
        if (ny > height - 0.010) continue;

        float side = (mod(ni, 2.0) < 0.5) ? 1.0 : -1.0;
        float nh = hash11(ni * 13.7 + seed * 7.1);
        float nYt = ny / height;
        float nx = lean * nYt * nYt + sin(nYt * 4.8 - phase) * swayAmp * pow(nYt, 1.15);
        vec2 lq = q - vec2(nx, ny);
        if (lq.x * side < -0.015 || abs(lq.x) > 0.135 || abs(lq.y) > 0.082) continue;

        float leafLen = (0.078 + 0.036 * nh) * mix(0.72, 1.08, sin(nYt * AB_PI));
        float leafAng = side * (0.36 + 0.24 * nh + 0.16 * sin(phase * 0.85 - nYt * 3.8 + ni)) + swayAmp * 2.0;
        vec2 lp = rot2(-leafAng) * vec2(lq.x * side, lq.y);

        float u = lp.x / max(leafLen, 0.01);
        if (u > -0.06 && u < 1.08) {
            float ruffle = sin(u * 12.5 - phase * 1.35 + ni * 2.1) * 0.0052 * u;
            float ly = lp.y - ruffle;
            float wLeaf = (0.0135 + 0.004 * sin(u * 22.0 + ni)) * sin(clamp(u, 0.0, 1.0) * AB_PI) * (1.0 - 0.28 * u);
            float dL = abs(ly) - wLeaf;
            float inU = smoothstep(-0.02, 0.06, u) * smoothstep(1.03, 0.93, u);
            float ml = smoothstep(px * 1.6, -px * 1.1, dL) * inU;
            if (ml > 0.001) {
                mLeaf = max(mLeaf, ml);
                float transGrad = smoothstep(0.0, 0.85, u) * (0.45 + 0.55 * smoothstep(-wLeaf, wLeaf, ly));
                leafBodyLum = max(leafBodyLum, ml * transGrad);
                leafRim = max(leafRim, exp(-abs(dL) * 290.0) * ml);
                leafVein = max(leafVein, exp(-abs(ly) * 440.0) * ml * smoothstep(0.90, 0.10, u));
            }
        }

        // Delicate varied-size pneumatocyst gas-bladder pearl at blade junction
        float bRad = 0.0028 + 0.0014 * nh;
        float dBulb = length(lq - vec2(side * 0.0058, 0.0022)) - bRad;
        bulbGlow = max(bulbGlow, smoothstep(px * 1.4, -px * 1.1, dBulb) * (0.55 + 0.45 * nh));
    }

    float mask = max(max(mStem, mLeaf * 0.86), bulbGlow);
    if (mask <= 0.001) return vec4(0.0);

    vec3 deepJade  = vec3(0.008, 0.052, 0.068);
    vec3 litTeal   = vec3(0.032, 0.255, 0.265);
    vec3 rimAqua   = vec3(0.14, 0.92, 0.86);
    vec3 pearlCol  = vec3(0.45, 1.00, 0.94);

    vec3 col = mix(deepJade, litTeal, clamp(leafBodyLum * (0.55 + 0.45 * yt) + mStem * 0.35 * yt, 0.0, 1.0));
    col += rimAqua * (leafRim * 0.46 + leafVein * 0.24) + pearlCol * bulbGlow * 0.62;

    overlayRim = rimAqua * (mStem * 0.54 + leafRim * 0.70 + leafVein * 0.44 + leafBodyLum * 0.18) + pearlCol * bulbGlow * 0.80;
    return vec4(col, mask);
}

// Delicate Bioluminescent Jellyfish — seam-free blown-glass dome, 4-lobe gonad glow,
// radial canal ribs, scalloped margin & gossamer beaded tentacles!
vec3 evalJellyfish(vec2 uv, vec2 center, float scale, float tilt, float seed, int palIdx, float bass, float drum, float treb) {
    float swimPhase = u_audioTime * 2.10 + u_time * 0.85 + seed * AB_TAU;
    float pulseWave = 0.5 + 0.5 * sin(swimPhase);
    float drumKick  = drum * 0.38 + bass * 0.20;
    float squeeze   = pulseWave * 0.13 + drumKick * 0.11;

    vec2 pos = center + vec2(
        sin(swimPhase * 0.36 + seed * 3.1) * 0.016,
        (cos(swimPhase - 0.55) * 0.015 + drumKick * 0.018) * scale
    );

    vec2 p = (uv - pos) / scale;
    if (abs(p.x) > 0.96 || p.y > 0.80 || p.y < -1.36) return vec3(0.0);

    p = rot2(tilt + sin(swimPhase * 0.44 + seed) * 0.060) * p;

    vec3 rimCol, coreCol, tentCol, accentCol;
    if (palIdx == 0) {
        rimCol    = vec3(0.14, 0.96, 1.00);
        coreCol   = vec3(0.04, 0.34, 0.88);
        tentCol   = vec3(0.24, 0.88, 1.00);
        accentCol = vec3(0.65, 0.98, 1.00);
    } else if (palIdx == 1) {
        rimCol    = vec3(0.90, 0.26, 1.00);
        coreCol   = vec3(0.36, 0.08, 0.84);
        tentCol   = vec3(0.96, 0.42, 0.92);
        accentCol = vec3(0.45, 0.88, 1.00);
    } else {
        rimCol    = vec3(1.00, 0.46, 0.32);
        coreCol   = vec3(0.76, 0.14, 0.36);
        tentCol   = vec3(1.00, 0.72, 0.34);
        accentCol = vec3(1.00, 0.84, 0.55);
    }

    float flash = 0.84 + 0.42 * drum + 0.18 * bass;
    vec3 glow = vec3(0.0);

    vec2 bp = vec2(p.x * (1.0 + squeeze * 0.74), p.y / (1.0 + squeeze * 0.36));
    float R = 0.34;
    float H = 0.32;

    // Seam-free ambient bioluminescent aura fading completely inside outer AABB
    float haloR = length(bp - vec2(0.0, 0.14));
    float haloEnv = smoothstep(0.74, 0.10, haloR);
    float halo = exp(-haloR * haloR * 6.5) * haloEnv * 0.26;
    glow += mix(coreCol, rimCol, 0.42) * halo * flash;

    // 1. Trailing gossamer tentacles
    if (p.y < 0.05 && p.y > -1.28 && abs(p.x) < 0.68) {
        float ty = clamp(-p.y, 0.0, 1.26);
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float u = (fi / 5.0) * 2.0 - 1.0;
            float rootX = u * (R * 0.86) / (1.0 + squeeze * 0.74);
            float len = 0.80 + 0.36 * hash11(seed * 19.3 + fi * 4.7);
            if (ty > len) continue;

            float wave = sin(ty * 8.2 - swimPhase * 1.40 + fi * 1.35 + seed * 5.0) * (0.030 + 0.052 * ty)
                       + cos(ty * 4.0 - swimPhase * 0.70 + fi * 2.3) * 0.018 * ty;
            float tx = rootX * (1.0 - ty * 0.16) + wave;
            float dist = abs(p.x - tx);
            float fade = smoothstep(len, len * 0.12, ty) * smoothstep(-0.03, 0.04, ty);

            float strand = exp(-dist * 130.0) * 0.56 + exp(-dist * 38.0) * 0.14;
            float beads  = pow(0.5 + 0.5 * sin(ty * 48.0 - swimPhase * 2.5 + fi * 3.1), 7.0) * exp(-dist * 105.0) * (0.35 + 0.65 * treb);
            vec3 tC = mix(rimCol, tentCol, clamp(ty / len, 0.0, 1.0));
            glow += tC * (strand + beads) * fade * (0.76 + 0.32 * drum);
        }

        // 2. Translucent ruffled lacy oral arms
        if (abs(p.x) < 0.25 && ty < 0.78) {
            for (int a = 0; a < 3; a++) {
                float fa = float(a) - 1.0;
                float armLen = 0.58 + 0.14 * (1.0 - abs(fa));
                if (ty > armLen) continue;
                float armWave = sin(ty * 10.2 - swimPhase * 1.30 + fa * 1.8) * (0.024 + 0.030 * ty);
                float ax = fa * 0.052 * (1.0 - ty * 0.32) + armWave;
                float ruffle = 0.016 + 0.010 * sin(ty * 34.0 - swimPhase * 2.0 + fa);
                float dArm = abs(p.x - ax);
                float rib = exp(-dArm / max(ruffle, 0.005)) * (0.38 + 0.28 * sin(ty * 40.0 + dArm * 85.0));
                float armFade = smoothstep(armLen, 0.04, ty) * smoothstep(-0.05, 0.05, ty);
                glow += mix(coreCol, rimCol, 0.52) * rib * armFade * 0.68 * flash;
            }
        }
    }

    // 3. Translucent Blown-Glass Bell Dome, Radial Ribs & Scalloped Skirt
    if (bp.y > -0.14 && bp.y < H + 0.16 && abs(bp.x) < R + 0.16) {
        float skirtWave = -0.020 + 0.016 * cos(bp.x / R * 5.0 * AB_PI) * (1.0 - 0.3 * abs(bp.x / R))
                        - 0.012 * (bp.x * bp.x) / (R * R);

        float nx = bp.x / R;
        float ny = max(0.0, bp.y - skirtWave) / (H - skirtWave);
        float bellDist = length(vec2(nx, pow(max(ny, 0.0), 0.90)));
        bellDist -= 0.042 * exp(-pow((ny - 0.12) * 7.5, 2.0));

        float aboveSkirt = smoothstep(skirtWave - 0.024, skirtWave + 0.012, bp.y);
        float inBell = smoothstep(1.03, 0.92, bellDist) * aboveSkirt;

        float fresnel  = pow(clamp(bellDist, 0.0, 1.0), 3.4) * inBell;
        float outerRim = exp(-abs(bellDist - 0.98) * 32.0) * aboveSkirt;
        float skirtRim = exp(-abs(bp.y - skirtWave) * 52.0) * smoothstep(1.05, 0.88, abs(nx));

        float domeZ = sqrt(max(0.0, 1.0 - min(1.0, nx * nx + ny * ny * 0.55)));
        float theta = atan(nx, max(domeZ, 0.08));
        float ribWave = pow(0.5 + 0.5 * cos(theta * 14.0), 6.0);
        float pulseRing = exp(-pow((ny - fract(1.0 - swimPhase / AB_TAU)) * 6.5, 2.0)) * drum;
        float ribs = ribWave * inBell * smoothstep(0.04, 0.28, ny) * smoothstep(0.96, 0.52, ny);

        vec2 gp = bp - vec2(0.0, H * 0.44);
        float g1 = exp(-dot((gp - vec2(-0.055, 0.0)) * vec2(12.0, 14.0), (gp - vec2(-0.055, 0.0)) * vec2(12.0, 14.0)));
        float g2 = exp(-dot((gp - vec2( 0.055, 0.0)) * vec2(12.0, 14.0), (gp - vec2( 0.055, 0.0)) * vec2(12.0, 14.0)));
        float g3 = exp(-dot((gp - vec2( 0.0,  0.03)) * vec2(10.0, 12.0), (gp - vec2( 0.0,  0.03)) * vec2(10.0, 12.0)));
        float heart = (g1 + g2) * 0.48 + g3 * 0.56;

        float spots = smoothstep(0.76, 0.94, vnoise2(bp * 46.0 + seed * 7.0)) * inBell * smoothstep(0.25, 0.82, ny);

        vec3 dome = coreCol * (inBell * 0.28 + heart * 0.68)
                  + rimCol * (fresnel * 0.66 + outerRim * 0.92 + skirtRim * 0.85 + ribs * 0.46)
                  + accentCol * (ribs * pulseRing * 0.65 + outerRim * 0.28 + spots * 0.42 + heart * 0.25 * drum);

        glow += dome * flash;
    }

    return glow;
}

// =========================================================================
// 4. FINE SPARKLING MARINE SNOW & BIOLUMINESCENT PLANKTON (O(1) per layer!)
// =========================================================================
vec3 evalMarineSnow(vec2 sp, float scrollX, float treb, float spAir, float px) {
    vec3 snow = vec3(0.0);

    // Layer A: Subtle soft bokeh plankton drifting slowly in mid-water (0.62x)
    {
        vec2 p = vec2(sp.x + scrollX * 0.62, sp.y + u_time * 0.015) * 8.2;
        vec2 cid = floor(p);
        vec2 cf  = fract(p);
        vec2 h   = hash22(cid + vec2(17.3, 41.9));
        if (h.x > 0.48) {
            vec2 pos = 0.24 + 0.52 * h;
            pos.x += sin(u_time * 0.75 + h.y * 12.0) * 0.05;
            float d = length(cf - pos);
            float env = smoothstep(0.24, 0.04, d);
            float r = 0.012 + 0.018 * hash12(cid * 3.1 + 9.2);
            float tw = 0.45 + 0.55 * sin(u_time * (1.6 + 2.2 * h.x) + h.y * 24.0);
            float dotG = (smoothstep(r + px * 11.0, r * 0.15, d) * 0.72 + exp(-d * 24.0) * 0.16) * env;
            vec3 c = (h.y > 0.76) ? vec3(0.78, 0.52, 1.00) : vec3(0.28, 0.92, 1.00);
            snow += c * dotG * tw * (0.24 + 0.30 * treb);
        }
    }

    // Layer B: Fine crisp sparkling marine snow crystals flaring on treble (1.14x)
    {
        vec2 p = vec2(sp.x + scrollX * 1.14, sp.y + u_time * 0.026) * 16.5;
        vec2 cid = floor(p);
        vec2 cf  = fract(p);
        vec2 h   = hash22(cid + vec2(83.1, 19.7));
        if (h.x > 0.46) {
            vec2 pos = 0.24 + 0.52 * h;
            pos.x += cos(u_time * 1.05 + h.x * 16.0) * 0.05;
            float d = length(cf - pos);
            float env = smoothstep(0.22, 0.03, d);
            float r = 0.010 + 0.015 * hash12(cid * 5.7 + 2.1);
            float sparkle = pow(0.5 + 0.5 * sin(u_time * (2.6 + 3.6 * h.y) + h.x * 31.0), 3.5);
            float core = smoothstep(r + px * 16.0, 0.0, d);
            float halo = exp(-d * 32.0) * 0.24 * env;
            vec3 c = mix(vec3(0.58, 0.96, 1.00), vec3(1.00, 0.84, 0.94), smoothstep(0.68, 0.96, h.y));
            snow += c * (core * 0.82 + halo) * (0.28 + 0.92 * sparkle * (0.62 + 0.78 * treb + 0.42 * spAir));
        }
    }

    return snow;
}

// =========================================================================
// MAIN SCENE RENDERER
// =========================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    vec2 sp = (fragCoord - 0.5 * res) / res.y;
    bool isOverlay = (u_blendMode != 0);

    // Constant-indexed audio signals (zero dynamic spectrum loops!)
    float bass  = clamp(u_bass,   0.0, 1.2);
    float mid   = clamp(u_mid,    0.0, 1.2);
    float treb  = clamp(u_treble, 0.0, 1.2);
    float drum  = clamp(u_drum,   0.0, 1.2);
    float spLow = u_spectrum[2];
    float spMid = u_spectrum[8];
    float spHi  = u_spectrum[14];
    float spAir = u_spectrum[20];

    // Smooth underwater current scroll (offset +0.28 frames Arch 0 heroically at t=2.0)
    float scrollX = 0.28 + u_time * 0.065 + u_audioTime * 0.045;

    // ---------------------------------------------------------------------
    // 0. ABYSSAL WATER GRADIENT & VOLUMETRIC GOD-RAYS
    // ---------------------------------------------------------------------
    vec3 col = isOverlay ? vec3(0.0) : evalWaterBackdrop(sp, scrollX, mid, bass, spMid);
    vec3 overlayAcc = vec3(0.0);

    // ---------------------------------------------------------------------
    // 1. FAR ABYSSAL TRENCH WALLS (0.34x/0.50x) & PELAGIC SILHOUETTES
    // ---------------------------------------------------------------------
    if (!isOverlay && sp.y < 0.24) {
        evalFarTrenchWalls(col, sp, scrollX, mid);
    }

    // 1a. Gentle Humpback Whale Silhouette cruising serenely high in the light shafts (0.40x)
    if (sp.y > 0.08 && sp.y < 0.49) {
        float whaleX = sp.x + scrollX * 0.40 - u_time * 0.016;
        float wCellW = 2.18;
        float wid = floor(whaleX / wCellW);
        for (int o = -1; o <= 1; o++) {
            float id = wid + float(o);
            float wh = hash11(id * 29.3 + 4.1);
            float cx = (id + 0.42 + 0.14 * wh) * wCellW;
            float cy = 0.30 + 0.05 * sin(id * 3.7) + 0.014 * sin(u_time * 0.42 + id);
            vec2 wq = vec2(whaleX - cx, sp.y - cy);
            if (abs(wq.x) < 0.38 && abs(wq.y) < 0.17) {
                vec3 wRes = evalWhale(wq, u_time + u_audioTime * 0.32 + id * 4.0, px);
                if (wRes.x > 0.001) {
                    vec3 whaleBody = mix(vec3(0.010, 0.046, 0.108), vec3(0.026, 0.118, 0.205), smoothstep(-0.06, 0.05, wq.y));
                    vec3 whaleRim  = vec3(0.16, 0.78, 0.92) * (0.65 + 0.35 * mid);
                    vec3 whaleCaust = vec3(0.14, 0.72, 0.88) * wRes.z * (0.45 + 0.35 * mid);
                    if (!isOverlay) {
                        col = mix(col, whaleBody + whaleRim * wRes.y * 0.48 + whaleCaust, wRes.x * 0.76);
                    } else {
                        overlayAcc += (whaleRim * wRes.y * 0.82 + whaleCaust * 0.72) * wRes.x;
                    }
                }
            }
        }
    }

    // 1b. Gliding Manta Ray Silhouettes (0.48x, staggered cleanly in mid-upper water below whale!)
    if (sp.y > -0.08 && sp.y < 0.38) {
        float mantaX = sp.x + scrollX * 0.48 - u_time * 0.024 + 0.96;
        float mCellW = 1.18;
        float midId = floor(mantaX / mCellW);
        for (int o = -1; o <= 1; o++) {
            float id = midId + float(o);
            float mh1 = hash11(id * 19.7 + 1.3);
            float mh2 = hash11(id * 41.3 + 8.7);
            float cx = (id + 0.34 + 0.28 * mh1) * mCellW;
            float cy = 0.09 + 0.14 * mh2 + 0.018 * sin(u_time * 0.62 + id * 2.4);
            float mScale = 0.86 + 0.28 * mh1;
            vec2 mq = (vec2(mantaX - cx, sp.y - cy)) / mScale;
            if (abs(mq.x) < 0.24 && abs(mq.y) < 0.12) {
                float flapT = u_time * 2.0 + u_audioTime * 0.80 + id * 3.2;
                vec3 mRes = evalMantaRay(mq, 1.0, flapT, px / mScale);
                if (mRes.x > 0.001) {
                    vec3 mBody = vec3(0.009, 0.042, 0.098);
                    vec3 mRim  = vec3(0.16, 0.86, 0.98) * (0.70 + 0.36 * mid + 0.20 * drum);
                    if (!isOverlay) {
                        col = mix(col, mBody + mRim * (mRes.y * 0.46 + mRes.z * 0.16), mRes.x * 0.84);
                    } else {
                        overlayAcc += mRim * (mRes.y * 0.90 + mRes.z * 0.34 + 0.10) * mRes.x;
                    }
                }
            }
            if (mh2 > 0.46) {
                vec2 mq2 = (vec2(mantaX - (cx - 0.21), sp.y - (cy - 0.078))) / (mScale * 0.56);
                if (abs(mq2.x) < 0.24 && abs(mq2.y) < 0.12) {
                    float flapT2 = u_time * 2.30 + u_audioTime * 0.80 + id * 5.1 + 1.4;
                    vec3 mRes2 = evalMantaRay(mq2, 1.0, flapT2, px / (mScale * 0.56));
                    if (mRes2.x > 0.001) {
                        vec3 mRim2 = vec3(0.14, 0.80, 0.96) * (0.65 + 0.32 * mid);
                        if (!isOverlay) {
                            col = mix(col, vec3(0.012, 0.050, 0.114) + mRim2 * mRes2.y * 0.40, mRes2.x * 0.72);
                        } else {
                            overlayAcc += mRim2 * (mRes2.y * 0.78 + mRes2.z * 0.28) * mRes2.x;
                        }
                    }
                }
            }
        }
    }

    // 1c. Shimmering Schools of Tiny Silver-Cyan Fish (0.54x)
    if (sp.y > -0.06 && sp.y < 0.40) {
        vec2 fishWP = vec2(sp.x + scrollX * 0.54, sp.y);
        vec2 fish = evalFishSchool(fishWP, u_time + u_audioTime * 0.45, treb, px);
        if (fish.x > 0.001) {
            vec3 fishBase  = vec3(0.05, 0.26, 0.42);
            vec3 fishGlint = vec3(0.68, 0.97, 1.00);
            if (!isOverlay) {
                col = mix(col, fishBase, fish.x * 0.70);
                col += fishGlint * fish.y * 0.82;
            } else {
                overlayAcc += mix(vec3(0.16, 0.74, 0.92), fishGlint, clamp(fish.y, 0.0, 1.0)) * (fish.x * 0.46 + fish.y * 0.88);
            }
        }
    }

    // ---------------------------------------------------------------------
    // 2. MIDGROUND TRENCH WALLS, SEAFLOOR & 5 ABYSSAL FORMATIONS (0.82x)
    // ---------------------------------------------------------------------
    vec2 midWP = vec2(sp.x + scrollX * 0.82, sp.y);
    float midCid = floor(midWP.x / CHUNK_W);

    vec3 ventPlumeAcc = vec3(0.0);

    for (int co = -1; co <= 1; co++) {
        float cid = midCid + float(co);
        int arch = chunkArchetype(cid);
        float cx = (cid + 0.50) * CHUNK_W + (hash11(cid * 17.9 + 2.3) - 0.5) * 0.07;
        if (abs(midWP.x - cx) > 0.45) continue;

        float floorY = midSeafloorY(cx);
        float seed = cid * 1.73 + 3.1;
        vec4 res = vec4(0.0);

        if (arch == 0) {
            res = evalBasaltArch(midWP, cx, floorY, seed, mid, drum, px, overlayAcc);
        } else if (arch == 1) {
            res = evalHydrothermalVents(midWP, cx, floorY, seed, bass, drum, px, overlayAcc, ventPlumeAcc);
        } else if (arch == 2) {
            res = evalCoralSpires(midWP, cx, floorY, seed, mid, drum, spMid, px, overlayAcc);
        } else if (arch == 3) {
            res = evalSunkenRuins(midWP, cx, floorY, seed, mid, treb, px, overlayAcc);
        } else {
            res = evalCanyonCliff(midWP, cx, floorY, seed, mid, bass, px, overlayAcc);
        }

        if (!isOverlay && res.a > 0.001) {
            col = mix(col, res.rgb, res.a);
        }
    }

    if (dot(ventPlumeAcc, vec3(1.0)) > 0.001) {
        if (!isOverlay) {
            col += ventPlumeAcc;
        } else {
            overlayAcc += ventPlumeAcc * 1.12;
        }
    }

    // Continuous Midground Volcanic Seafloor Terrain (0.82x)
    if (sp.y < -0.14) {
        float sfY = midSeafloorY(midWP.x);
        float sfDepth = sfY - sp.y;
        float sfMask = smoothstep(-px * 1.5, px * 1.5, sfDepth);
        if (sfMask > 0.001) {
            if (!isOverlay) {
                vec3 floorCol = shadeBasalt(midWP, max(0.0, sfDepth), 1.0, mid, 1.7);
                float siltN = vnoise2(midWP * 46.0);
                float siltGlow = smoothstep(0.78, 0.95, siltN) * exp(-max(0.0, sfDepth) * 44.0) * (0.45 + 0.45 * spHi);
                floorCol += vec3(0.10, 0.88, 0.96) * siltGlow * 0.52;
                floorCol = mix(floorCol, vec3(0.004, 0.011, 0.028), smoothstep(-0.37, -0.50, sp.y) * 0.72);
                col = mix(col, floorCol, sfMask);
            } else {
                float floorRim = exp(-abs(sfDepth) * 120.0) * 0.30;
                overlayAcc += vec3(0.08, 0.70, 0.90) * floorRim;
            }
        }
    }

    if (!isOverlay && sp.y < -0.18) {
        float trenchHaze = exp(-pow((sp.y + 0.34) / 0.11, 2.0)) * 0.12;
        col = mix(col, vec3(0.012, 0.068, 0.138), trenchHaze);
    }

    // ---------------------------------------------------------------------
    // 3. FOREGROUND KELP FORESTS, GLOWING JELLYFISH & MARINE SNOW (1.00x)
    // ---------------------------------------------------------------------
    vec2 fgWP = vec2(sp.x + scrollX * 1.00, sp.y);

    // 3a. Swaying Giant Kelp Forests
    if (sp.y < 0.26) {
        float kelpCellW = 0.56;
        float kcid = floor(fgWP.x / kelpCellW);
        float swayPhase = u_time * 1.50 + u_audioTime * 0.88;
        float swayAmp   = 0.022 + 0.026 * bass + 0.012 * spLow;

        for (int o = -1; o <= 1; o++) {
            float id = kcid + float(o);
            float kh1 = hash11(id * 23.7 + 5.1);
            if (kh1 < 0.32) continue;

            float kh2 = hash11(id * 51.3 + 9.4);
            float baseX = (id + 0.22 + 0.56 * kh2) * kelpCellW;
            if (abs(fgWP.x - baseX) > 0.24) continue;

            for (int s = 0; s < 3; s++) {
                float fs = float(s) - 1.0;
                float sh = hash11(id * 11.3 + float(s) * 7.9);
                if (s == 2 && kh1 < 0.62) continue;

                float sx = baseX + fs * 0.052 + (sh - 0.5) * 0.020;
                float sy = -0.505;
                float kH = (0.35 + 0.26 * sh) * (s == 1 ? 1.14 : 0.84);
                float lean = fs * 0.026 + (sh - 0.5) * 0.032;

                vec3 kRim;
                vec4 kRes = evalKelpStalk(fgWP - vec2(sx, sy), kH, lean, swayAmp * (0.85 + 0.35 * sh), swayPhase + id * 1.9 + float(s) * 0.8, id + float(s), px, kRim);
                if (kRes.a > 0.001) {
                    if (!isOverlay) {
                        col = mix(col, kRes.rgb, kRes.a * 0.90);
                    } else {
                        overlayAcc += kRim * kRes.a;
                    }
                }
            }
        }
    }

    // 3b. Foreground Dark Basalt Framing Sill + seam-free glowing sea-anemone polyps (y < -0.35)
    if (sp.y < -0.34) {
        float fgBank = -0.455 + 0.044 * sin(fgWP.x * 2.3 + 0.5) * sin(fgWP.x * 1.1) + (ridge1D(fgWP.x * 4.5, 3.3) - 0.5) * 0.036;
        float fgDepth = fgBank - sp.y;
        float fgMask = smoothstep(-px * 1.5, px * 1.5, fgDepth);

        // Seam-free tiny glowing sea-anemone polyps perched along the dark basalt crest
        float pCell = floor(fgWP.x * 14.0);
        float ph = hash11(pCell * 31.1 + 4.7);
        if (ph > 0.56) {
            float px0 = (pCell + 0.36 + 0.28 * hash11(pCell * 11.7)) / 14.0;
            float py0 = -0.455 + 0.044 * sin(px0 * 2.3 + 0.5) * sin(px0 * 1.1) + (ridge1D(px0 * 4.5, 3.3) - 0.5) * 0.036 + 0.005;
            vec2 aq = fgWP - vec2(px0, py0);
            float pd = length(aq);
            // Smooth strict radial envelope vanishing completely inside cell width (ZERO square cutoffs!)
            float envP = smoothstep(0.024, 0.004, pd);
            if (envP > 0.001) {
                float core = smoothstep(0.0065, 0.0012, pd);
                float halo = exp(-pd * 135.0) * 0.55 * envP;
                // Delicate tiny glowing anemone crown tendrils fanning upward
                float fanA = atan(aq.x, max(aq.y + 0.004, 0.001));
                float tend = pow(0.5 + 0.5 * cos(fanA * 10.0), 4.0) * smoothstep(0.015, 0.004, pd) * smoothstep(-0.002, 0.004, aq.y);
                float glowP = core * 0.90 + halo + tend * 0.65;
                vec3 pCol = (ph > 0.80) ? vec3(1.00, 0.44, 0.54) : ((ph > 0.68) ? vec3(0.84, 0.36, 1.00) : vec3(0.14, 0.96, 1.00));
                if (!isOverlay) {
                    col += pCol * glowP * (0.72 + 0.38 * drum);
                } else {
                    overlayAcc += pCol * glowP * (0.85 + 0.38 * drum);
                }
            }
        }

        if (!isOverlay && fgMask > 0.001) {
            vec3 fgRock = vec3(0.004, 0.010, 0.024);
            float fgRim = exp(-max(0.0, fgDepth) * 95.0);
            fgRock += vec3(0.05, 0.30, 0.44) * fgRim * 0.68;
            col = mix(col, fgRock, fgMask);
        }
    }

    // 3c. Delicate Bioluminescent Jellyfish (2 depth tiers — cleanly spaced 3-palette jewels!)
    // Tier 1: Mid-foreground companion jellyfish (0.88x)
    {
        float jCellW = 1.14;
        vec2 jWP = vec2(sp.x + scrollX * 0.88, sp.y);
        float jid = floor(jWP.x / jCellW);
        for (int o = -1; o <= 1; o++) {
            float id = jid + float(o);
            float jh1 = hash11(id * 37.1 + 3.7);
            float jh2 = hash11(id * 63.9 + 11.2);
            float jx = (id + 0.28 + 0.44 * jh1) * jCellW;
            float jy = 0.10 + 0.18 * jh2 + 0.022 * sin(u_time * 0.66 + id * 2.7);
            float jScale = 0.142 + 0.040 * jh1;
            if (abs(jWP.x - jx) > jScale * 1.02 || jWP.y > jy + jScale * 0.85 || jWP.y < jy - jScale * 1.42) continue;

            int pal = posMod(id + 2.0, 3.0);
            float tilt = (jh2 - 0.5) * 0.34;
            vec3 jGlow = evalJellyfish(jWP, vec2(jx, jy), jScale, tilt, id * 1.13 + 0.7, pal, bass, drum, treb);
            if (!isOverlay) {
                col += jGlow * 0.78;
            } else {
                overlayAcc += jGlow * 0.92;
            }
        }
    }

    // Tier 2: Close Hero Foreground Bioluminescent Jellyfish (1.06x, cleanly phase-offset!)
    {
        float jCellW = 0.98;
        vec2 jWP = vec2(sp.x + scrollX * 1.06 + 0.68, sp.y);
        float jid = floor(jWP.x / jCellW);
        for (int o = -1; o <= 1; o++) {
            float id = jid + float(o);
            float jh1 = hash11(id * 19.3 + 7.1);
            float jh2 = hash11(id * 47.7 + 2.9);
            float jx = (id + 0.30 + 0.40 * jh1) * jCellW;
            float jy = -0.02 + 0.20 * jh2 + 0.026 * sin(u_time * 0.72 + id * 3.1);
            float jScale = 0.215 + 0.060 * jh2;
            if (abs(jWP.x - jx) > jScale * 1.02 || jWP.y > jy + jScale * 0.85 || jWP.y < jy - jScale * 1.42) continue;

            int pal = posMod(id, 3.0);
            float tilt = (jh1 - 0.5) * 0.36;
            vec3 jGlow = evalJellyfish(jWP, vec2(jx, jy), jScale, tilt, id * 2.37 + 5.1, pal, bass, drum, treb);
            if (!isOverlay) {
                col += jGlow * 0.96;
            } else {
                overlayAcc += jGlow * 1.08;
            }
        }
    }

    // 3d. Fine Sparkling Marine Snow & Bioluminescent Plankton (treble-reactive)
    vec3 snow = evalMarineSnow(sp, scrollX, treb, spAir, px);
    if (!isOverlay) {
        col += snow;
    } else {
        overlayAcc += snow * 1.25;
    }

    // ---------------------------------------------------------------------
    // 4. CINEMATIC DEEP-SEA FILMIC TONEMAPPING & SUBTLE VIGNETTE
    // ---------------------------------------------------------------------
    if (!isOverlay) {
        float vig = 1.0 - dot(sp * vec2(0.40, 0.68), sp * vec2(0.40, 0.68));
        col *= clamp(0.78 + 0.26 * vig, 0.0, 1.0);
        col = col / (1.0 + col * 0.28);
        col = pow(clamp(col, 0.0, 1.0), vec3(0.95));
    } else {
        col = overlayAcc / (1.0 + overlayAcc * 0.22);
    }

    return clamp(col, 0.0, 1.0);
}
