// Sacred Floral Vortex — Infinite Psychedelic Crystal Mirror Chamber of Blooming Exotic Flowers (OpenGL 4.1 GLSL)
// Reacts to: u_time & u_audioTime (continuous forward zoom & botanical petal unfurling),
//            u_bass (tunnel breathing, bloom opening surge & core pulse),
//            u_mid (iridescent liquid plasma veins & prismatic facet dispersion),
//            u_treble (sparkling golden pollen trails, stamen glints & filigree highlights),
//            u_drum (chromatic shockwave halos & infinity core flare),
//            u_spectrum[24] (24-band radial crystal spectrum ribs lining the mirror chamber)

const float PI  = 3.14159265;
const float TAU = 6.28318530;

mat2 rot2(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, -s, s, c);
}

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.53);
    return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 m = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 3; i++) {
        v += a * vnoise2(p);
        p = m * p * 2.04 + vec2(6.3, 2.7);
        a *= 0.5;
    }
    return v;
}

float sampleSpec(float u) {
    float f = clamp(u, 0.0, 0.999) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    return mix(u_spectrum[i0], u_spectrum[i1], fract(f));
}

// Saturation-preserving psychedelic botanical tonemapper
vec3 floralTonemap(vec3 c) {
    float peak = max(c.r, max(c.g, c.b));
    if (peak <= 0.0001) return vec3(0.0);
    float mapped = peak / (1.0 + peak * 0.40);
    vec3 scaled = c * (mapped / peak);
    float hot = smoothstep(2.2, 5.4, peak);
    return clamp(mix(scaled, vec3(mapped), hot * 0.34), 0.0, 1.0);
}

// Signed distance & local UV (t along petal [0..1], vNorm across [-1..1]) for a pointed organic petal
vec3 evalPetal(vec2 q, float startX, float len, float halfW, float peakBias, float pinchExp, float ruffle) {
    float u = q.x - startX;
    float t = clamp(u / max(len, 1e-4), 0.0, 1.0);
    float s = pow(max(t, 1e-5), peakBias);
    float prof = pow(max(sin(s * PI), 0.0), pinchExp);
    float wave = 1.0 + ruffle * sin(t * PI * 3.0) * smoothstep(0.14, 0.78, t);
    float hw = max(halfW * prof * wave, 0.0008);

    float dSide = abs(q.y) - hw;
    float dEnds = max(-u, u - len);
    float d;
    if (u >= 0.0 && u <= len) {
        d = dSide;
    } else {
        float du = (u < 0.0) ? -u : (u - len);
        float dv = max(abs(q.y) - hw * 0.22, 0.0);
        d = length(vec2(du, dv));
    }
    d = max(d, dEnds * 0.85);
    float vNorm = clamp(q.y / max(hw, 0.004), -1.4, 1.4);
    return vec3(d, t, vNorm);
}

// Single-sector radial fold (for non-overlapping petals, stamens, and rays)
vec3 foldPetals(vec2 p, float count, float phase) {
    float a = atan(p.y, p.x) - phase;
    float r = length(p);
    float sec = TAU / count;
    float id = floor(a / sec + 0.5);
    float da = a - id * sec;
    return vec3(cos(da) * r, sin(da) * r, id);
}

// Seam-free parity-ordered petal pair (count MUST be even!)
// Guarantees identical UNDER/OVER draw order across every sector boundary with zero clipping or dark-gap seams
void getPetalPair(vec2 p, float count, float phase, float startX, float len, float halfW,
                  float peakBias, float pinchExp, float ruffle, float curl,
                  out vec3 eUnder, out vec3 eOver) {
    float a = atan(p.y, p.x) - phase;
    float r = length(p);
    float sec = TAU / count;
    float id0 = floor(a / sec + 0.5);
    float da0 = a - id0 * sec;
    float side = (da0 >= 0.0) ? 1.0 : -1.0;
    float id1 = id0 + side;
    float da1 = da0 - side * sec;

    // Even-indexed petals always tuck cleanly UNDER odd-indexed petals
    bool id0IsEven = (mod(id0 + 1024.0, 2.0) < 0.5);
    float daU = id0IsEven ? da0 : da1;
    float daO = id0IsEven ? da1 : da0;

    vec2 qU = vec2(cos(daU) * r, sin(daU) * r);
    qU.y += curl * smoothstep(startX, startX + len, qU.x) * (qU.x - startX);
    eUnder = evalPetal(qU, startX, len, halfW, peakBias, pinchExp, ruffle);

    vec2 qO = vec2(cos(daO) * r, sin(daO) * r);
    qO.y += curl * smoothstep(startX, startX + len, qO.x) * (qO.x - startX);
    eOver = evalPetal(qO, startX, len, halfW, peakBias, pinchExp, ruffle);
}

// ============================================================================
// SPECIES 0: NIGHT-BLOOMING CEREUS (Epiphyllum oxypetalum — Queen of the Night)
// Luminous pearlescent-white overlapping pointed petals backed by burnished
// bronze-crimson starburst outer tepals & radiant golden stamen crown
// ============================================================================
vec3 shadeCereusPetal(vec3 e, bool innerTier) {
    float t = e.y;
    float vn = abs(e.z);
    if (!innerTier) {
        vec3 baseBlush = vec3(0.90, 0.72, 0.60);
        vec3 pearlBody = vec3(0.97, 0.98, 1.00);
        vec3 opalTint  = vec3(0.72, 0.88, 1.00);
        vec3 roseOpal  = vec3(1.00, 0.82, 0.94);
        vec3 pCol = mix(baseBlush, pearlBody, smoothstep(0.04, 0.44, t));
        float veins = 0.5 + 0.5 * sin(e.z * 16.0 - t * 3.0);
        // Moonlit opalescent sheen across curved silk petal
        pCol = mix(pCol, mix(opalTint, roseOpal, smoothstep(0.3, 0.85, t)), smoothstep(0.52, 0.96, vn) * 0.34 + veins * 0.06);
        pCol += vec3(0.26, 0.25, 0.22) * exp(-vn * 9.0) * (1.0 - t * 0.38);
        float shade3D = mix(0.68, 1.08, smoothstep(0.0, 0.46, t)) * mix(1.04, 0.82, smoothstep(0.68, 1.0, vn));
        float rim = smoothstep(0.82, 0.98, vn) * smoothstep(0.15, 0.9, t);
        return pCol * shade3D + vec3(0.55, 0.62, 0.76) * rim * 0.30;
    } else {
        vec3 nectarGold = vec3(1.00, 0.82, 0.34);
        vec3 purePearl  = vec3(1.00, 0.99, 0.97);
        vec3 pCol = mix(nectarGold, purePearl, smoothstep(0.05, 0.48, t));
        float veins = 0.5 + 0.5 * sin(e.z * 14.0);
        pCol *= mix(0.93, 1.06, veins * 0.4 + 0.6);
        pCol *= mix(0.84, 1.10, smoothstep(0.04, 0.52, t)) * mix(1.04, 0.84, smoothstep(0.74, 1.0, vn));
        pCol += vec3(0.38, 0.34, 0.24) * exp(-vn * 10.0) * 0.42;
        return pCol;
    }
}

void evalCereus(vec2 p, float bloom, float aa, float treble, float bass,
                out vec3 outCol, out float outAlpha, out float outSdf) {
    float r = length(p);
    float ang = atan(p.y, p.x);

    float outerOpen = mix(0.38, 1.04, bloom);
    float midOpen   = mix(0.30, 1.00, smoothstep(0.06, 0.92, bloom));
    float innerOpen = mix(0.22, 0.95, smoothstep(0.18, 1.00, bloom));
    float stamOpen  = smoothstep(0.26, 0.96, bloom);

    vec3 col = vec3(0.0);
    float alpha = 0.0;
    float sdf = 10.0;

    // 1. Outer Burnished Bronze-Crimson Starburst Tepals (18 slender curved rays)
    vec3 fOut = foldPetals(p, 18.0, 0.08);
    vec2 qOut = fOut.xy;
    qOut.y += 0.055 * sin(qOut.x * 5.2 + fOut.z * 0.7) * smoothstep(0.12, 0.92, qOut.x);
    vec3 tep = evalPetal(qOut, 0.14 * outerOpen, 0.86 * outerOpen, 0.064 * mix(0.58, 1.0, bloom), 0.46, 0.82, 0.0);
    sdf = min(sdf, tep.x);
    float mTep = smoothstep(aa * 1.4, -aa * 1.4, tep.x);
    if (mTep > 0.001) {
        float t = tep.y;
        float vn = abs(tep.z);
        vec3 darkBronze = vec3(0.28, 0.04, 0.09);
        vec3 deepCrim   = vec3(0.70, 0.09, 0.18);
        vec3 copperGold = vec3(0.98, 0.50, 0.16);
        vec3 tepCol = mix(darkBronze, deepCrim, smoothstep(0.0, 0.54, t));
        tepCol = mix(tepCol, copperGold, smoothstep(0.60, 1.0, t) * 0.76);
        tepCol += vec3(1.00, 0.58, 0.24) * exp(-vn * 8.5) * 0.34;
        tepCol *= mix(1.0, 0.52, smoothstep(0.60, 1.0, vn)) * mix(0.40, 1.16, smoothstep(0.08, 0.56, t));
        col = mix(col, tepCol, mTep);
        alpha = max(alpha, mTep);
    }

    // 2. Mid Tier: 10 Overlapping Luminous Pearlescent-White Pointed Petals (seam-free parity pair!)
    vec3 mU, mO;
    getPetalPair(p, 10.0, 0.16, 0.09 * midOpen, 0.68 * midOpen,
                 0.192 * mix(0.54, 1.0, bloom), 0.60, 0.76, 0.045, 0.022, mU, mO);
    float dMid = min(mU.x, mO.x);
    sdf = min(sdf, dMid);
    // Crisp dark cast shadow from white cup onto bronze starburst
    col *= mix(1.0, 0.32, smoothstep(0.065, -0.005, dMid) * alpha);

    float covU = smoothstep(aa * 1.4, -aa * 1.4, mU.x);
    if (covU > 0.001) {
        vec3 cU = shadeCereusPetal(mU, false);
        // Realistic soft overlap shadow from the over-petal tucked on top
        cU *= mix(1.0, 0.58, smoothstep(0.065, -0.005, mO.x));
        col = mix(col, cU, covU);
        alpha = max(alpha, covU);
    }
    float covO = smoothstep(aa * 1.4, -aa * 1.4, mO.x);
    if (covO > 0.001) {
        col = mix(col, shadeCereusPetal(mO, false), covO);
        alpha = max(alpha, covO);
    }

    // 3. Inner Tier: 10 Cupped Pearl-Ivory Petals glowing with golden nectar light
    vec3 iU, iO;
    getPetalPair(p, 10.0, 0.16 + PI / 10.0, 0.05 * innerOpen, 0.52 * innerOpen,
                 0.154 * mix(0.48, 1.0, bloom), 0.64, 0.74, 0.035, -0.018, iU, iO);
    float dIn = min(iU.x, iO.x);
    sdf = min(sdf, dIn);
    col *= mix(1.0, 0.42, smoothstep(0.055, -0.005, dIn) * alpha);

    float covIU = smoothstep(aa * 1.4, -aa * 1.4, iU.x);
    if (covIU > 0.001) {
        vec3 cIU = shadeCereusPetal(iU, true);
        cIU *= mix(1.0, 0.62, smoothstep(0.055, -0.005, iO.x));
        col = mix(col, cIU, covIU);
        alpha = max(alpha, covIU);
    }
    float covIO = smoothstep(aa * 1.4, -aa * 1.4, iO.x);
    if (covIO > 0.001) {
        col = mix(col, shadeCereusPetal(iO, true), covIO);
        alpha = max(alpha, covIO);
    }

    // 4. Radiant Multi-Ring Golden Stamen Crown & Glowing Pollen Anthers
    float cupR = 0.28 * mix(0.38, 1.0, stamOpen);
    col = mix(col, vec3(0.58, 0.24, 0.03), smoothstep(cupR * 0.92, cupR * 0.10, r) * 0.62 * alpha);

    // Outer airy ring of 24 curved champagne-gold filaments + blazing pollen tips
    vec3 fSt = foldPetals(p, 24.0, 0.04 + sin(r * 7.0) * 0.14);
    float filLen = 0.30 * mix(0.32, 1.0, stamOpen) * (1.0 + bass * 0.08);
    float dFil = length(vec2(fSt.x - clamp(fSt.x, 0.04, filLen), fSt.y));
    float filMask = exp(-dFil * (105.0 / max(aa * 135.0, 1.0)));
    float dAnth1 = length(fSt.xy - vec2(filLen, 0.0)) - (0.021 * mix(0.5, 1.0, stamOpen));
    float dAnth2 = length(fSt.xy - vec2(filLen * 0.66, 0.0)) - (0.015 * mix(0.5, 1.0, stamOpen));
    float anthMask = smoothstep(aa * 1.4, -aa * 1.4, min(dAnth1, dAnth2));

    col = mix(col, vec3(1.00, 0.84, 0.32), clamp(filMask * 0.78 * stamOpen, 0.0, 1.0));
    col = mix(col, vec3(1.00, 0.95, 0.56) * (1.22 + treble * 0.55), anthMask * stamOpen);
    alpha = max(alpha, anthMask * stamOpen);

    // Central luminous golden-ivory star stigma
    float coreStar = 0.070 * mix(0.42, 1.0, bloom) * (1.0 + 0.24 * cos(ang * 8.0));
    float mCore = smoothstep(aa * 1.5, -aa * 1.5, r - coreStar);
    col = mix(col, vec3(1.00, 0.96, 0.74) * (1.18 + bass * 0.25), mCore);
    alpha = max(alpha, mCore);

    outCol = col;
    outAlpha = alpha;
    outSdf = sdf;
}

// ============================================================================
// SPECIES 1: STARGAZER LILY (Lilium 'Stargazer')
// Vibrant magenta-crimson 6-petal stars with crisp snow-white ruffled margins,
// dark ruby throat spots, chartreuse nectar star, and bold rust-saffron anthers
// ============================================================================
void evalStargazer(vec2 p, float bloom, float aa, float treble, float bass,
                   out vec3 outCol, out float outAlpha, out float outSdf) {
    float r = length(p);
    float ang = atan(p.y, p.x);

    float openOut  = mix(0.36, 1.03, bloom);
    float openIn   = mix(0.30, 0.99, smoothstep(0.08, 0.96, bloom));
    float stamOpen = smoothstep(0.22, 0.95, bloom);

    vec3 col = vec3(0.0);
    float alpha = 0.0;
    float sdf = 10.0;

    // Deep emerald calyx leaves peeking between the 6 lily petals
    vec3 fCal = foldPetals(p, 6.0, PI / 6.0);
    vec3 cal = evalPetal(fCal.xy, 0.12 * openOut, 0.58 * openOut, 0.092 * mix(0.55, 1.0, bloom), 0.58, 0.85, 0.0);
    sdf = min(sdf, cal.x);
    float mCal = smoothstep(aa * 1.5, -aa * 1.5, cal.x);
    if (mCal > 0.001) {
        vec3 leafCol = mix(vec3(0.03, 0.24, 0.12), vec3(0.16, 0.58, 0.22), smoothstep(0.1, 0.9, cal.y));
        leafCol *= mix(1.0, 0.62, smoothstep(0.6, 1.0, abs(cal.z)));
        col = mix(col, leafCol, mCal);
        alpha = max(alpha, mCal);
    }

    // Two alternating tiers of 3 broad recurved pointed petals = iconic 3-over-3 Stargazer 6-petal star!
    for (int tier = 0; tier < 2; tier++) {
        float phase = (tier == 0) ? 0.0 : (PI / 3.0);
        float pLen  = (tier == 0) ? (0.88 * openOut) : (0.84 * openIn);
        float pWid  = (tier == 0) ? (0.280 * mix(0.50, 1.0, bloom)) : (0.262 * mix(0.48, 1.0, bloom));

        vec3 fPet = foldPetals(p, 3.0, phase);
        vec3 pet = evalPetal(fPet.xy, 0.042 * openOut, pLen, pWid, 0.56, 0.72, 0.095);
        sdf = min(sdf, pet.x);
        float mPet = smoothstep(aa * 1.4, -aa * 1.4, pet.x);

        if (tier == 1) {
            col *= mix(1.0, 0.34, smoothstep(0.06, -0.005, pet.x) * (1.0 - mPet) * alpha);
        }

        if (mPet > 0.001) {
            float t = pet.y;
            float vn = abs(pet.z);

            vec3 deepCrimson = vec3(0.68, 0.02, 0.28);
            vec3 vividMag    = vec3(1.00, 0.10, 0.50);
            vec3 blushPink   = vec3(1.00, 0.56, 0.78);
            vec3 snowWhite   = vec3(0.99, 0.98, 1.00);
            vec3 limeThroat  = vec3(0.76, 0.96, 0.22);

            vec3 pCol = mix(deepCrimson, vividMag, smoothstep(0.06, 0.54, t));
            pCol = mix(pCol, blushPink, smoothstep(0.60, 0.84, vn) * 0.58);

            // Crisp iconic SNOW-WHITE ruffled margin & pointed tip
            float edgeDist = max(vn, smoothstep(0.76, 0.98, t) * 0.96);
            float whiteMargin = smoothstep(0.73, 0.86, edgeDist);
            pCol = mix(pCol, snowWhite, whiteMargin);

            // Chartreuse-lime nectar star along the inner central midrib
            float midGroove = exp(-vn * 9.5);
            float nectarMask = midGroove * smoothstep(0.46, 0.04, t);
            pCol = mix(pCol, limeThroat, nectarMask * 0.88);
            pCol += vec3(0.32, 0.06, 0.18) * exp(-vn * 12.0) * smoothstep(0.26, 0.86, t) * (1.0 - whiteMargin);

            // Iconic DARK RUBY throat papillae spots with tiny raised sheen!
            vec2 spotUV = vec2(t * 11.2, pet.z * 5.0);
            vec2 sCell = floor(spotUV);
            vec2 sFrac = fract(spotUV) - 0.5;
            float sRnd = hash21(sCell + vec2(fPet.z * 13.7 + float(tier) * 29.0, 4.1));
            vec2 sJitter = vec2(hash21(sCell + 7.3) - 0.5, hash21(sCell + 19.1) - 0.5) * 0.42;
            float dSpot = length((sFrac - sJitter) * vec2(0.82, 1.32));
            float spotZone = smoothstep(0.13, 0.23, t) * smoothstep(0.72, 0.50, t)
                           * smoothstep(0.66, 0.46, vn) * step(0.34, sRnd);
            float spotMask = smoothstep(0.25, 0.09, dSpot) * spotZone;
            pCol = mix(pCol, vec3(0.20, 0.005, 0.06), spotMask * 0.92);

            float veins = 0.5 + 0.5 * sin(pet.z * 18.0 - t * 3.5);
            float archShade = mix(0.64, 1.14, smoothstep(0.0, 0.46, t))
                            * mix(1.06, 0.86, smoothstep(0.72, 1.0, t))
                            * (0.94 + 0.08 * veins);
            pCol *= archShade;

            col = mix(col, pCol, mPet);
            alpha = max(alpha, mPet);
        }
    }

    // Deep velvety ruby-emerald throat
    col = mix(col, vec3(0.14, 0.18, 0.05), smoothstep(0.14 * openIn, 0.02, r) * 0.65 * alpha);

    // 6 Bold Curved Pale-Green Filaments + Iconic RUST-SAFFRON Anthers
    vec3 fSt = foldPetals(p, 6.0, PI / 6.0);
    float filLen = 0.39 * mix(0.32, 1.0, stamOpen) * (1.0 + bass * 0.07);
    vec2 qFil = fSt.xy;
    float filCurve = 0.038 * sin((qFil.x / max(filLen, 0.01)) * PI);
    float dFil = length(vec2(qFil.x - clamp(qFil.x, 0.04, filLen), qFil.y - filCurve)) - 0.012;
    float mFil = smoothstep(aa * 1.4, -aa * 1.4, dFil) * stamOpen;
    vec3 filCol = mix(vec3(0.66, 0.94, 0.52), vec3(1.00, 0.88, 0.94), smoothstep(0.05, filLen, qFil.x));
    col = mix(col, filCol, mFil);
    alpha = max(alpha, mFil);

    vec2 anthPos = qFil - vec2(filLen, 0.0);
    vec2 aRot = rot2(0.42) * anthPos;
    float dAnth = length(vec2(aRot.x - clamp(aRot.x, -0.062, 0.062), aRot.y)) - 0.030 * mix(0.50, 1.0, stamOpen);
    float mAnth = smoothstep(aa * 1.4, -aa * 1.4, dAnth) * stamOpen;
    if (mAnth > 0.001) {
        vec3 rustCol = mix(vec3(0.62, 0.14, 0.02), vec3(1.00, 0.46, 0.04), smoothstep(0.028, -0.022, aRot.y));
        rustCol += vec3(1.00, 0.80, 0.22) * smoothstep(0.024, 0.0, length(aRot - vec2(0.0, -0.008))) * (0.55 + treble * 0.55);
        col = mix(col, rustCol, mAnth);
        alpha = max(alpha, mAnth);
    }

    // Central emerald pistil & 3-lobed crimson stigma
    float dPistil = r - 0.052 * mix(0.45, 1.0, bloom) * (1.0 + 0.18 * cos(ang * 3.0));
    float mPistil = smoothstep(aa * 1.5, -aa * 1.5, dPistil);
    col = mix(col, mix(vec3(0.84, 0.98, 0.48), vec3(0.98, 0.22, 0.56), smoothstep(0.015, 0.048, r)), mPistil);
    alpha = max(alpha, mPistil);

    outCol = col;
    outAlpha = alpha;
    outSdf = sdf;
}

// ============================================================================
// SPECIES 2: EGYPTIAN BLUE LOTUS / ELECTRIC SAPPHIRE WATERLILY (Nymphaea caerulea)
// Layered sky-blue to cobalt-violet pointed petals opening around a blazing
// sunlit gold stamen ring & sculpted golden seed crown
// ============================================================================
vec3 shadeLotusPetal(vec3 e, bool innerTier) {
    float t = e.y;
    float vn = abs(e.z);
    if (!innerTier) {
        vec3 aquaBase  = vec3(0.66, 0.95, 1.00);
        vec3 skyBlue   = vec3(0.10, 0.72, 1.00);
        vec3 cobaltTip = vec3(0.32, 0.14, 0.98);
        vec3 pCol = mix(aquaBase, skyBlue, smoothstep(0.04, 0.46, t));
        pCol = mix(pCol, cobaltTip, smoothstep(0.50, 0.98, t));
        float veins = 0.5 + 0.5 * sin(e.z * 16.0 - t * 3.0);
        pCol += vec3(0.18, 0.52, 0.82) * exp(-vn * 10.0) * 0.45;
        pCol *= (0.91 + 0.12 * veins);
        pCol *= mix(0.72, 1.10, smoothstep(0.05, 0.50, t)) * mix(1.06, 0.78, smoothstep(0.68, 1.0, vn));
        pCol += vec3(0.24, 0.88, 1.00) * smoothstep(0.80, 0.98, vn) * smoothstep(0.2, 0.92, t) * 0.36;
        return pCol;
    } else {
        vec3 goldRefl    = vec3(0.96, 0.96, 0.72);
        vec3 electricSky = vec3(0.22, 0.84, 1.00);
        vec3 royalViolet = vec3(0.44, 0.22, 1.00);
        vec3 pCol = mix(goldRefl, electricSky, smoothstep(0.04, 0.40, t));
        pCol = mix(pCol, royalViolet, smoothstep(0.56, 1.00, t));
        pCol += vec3(0.36, 0.76, 1.00) * exp(-vn * 9.5) * 0.40;
        pCol *= mix(0.84, 1.12, smoothstep(0.05, 0.48, t)) * mix(1.05, 0.80, smoothstep(0.72, 1.0, vn));
        return pCol;
    }
}

void evalBlueLotus(vec2 p, float bloom, float aa, float treble, float bass,
                   out vec3 outCol, out float outAlpha, out float outSdf) {
    float r = length(p);
    float ang = atan(p.y, p.x);

    float outOpen  = mix(0.38, 1.04, bloom);
    float midOpen  = mix(0.30, 1.00, smoothstep(0.08, 0.94, bloom));
    float inOpen   = mix(0.22, 0.94, smoothstep(0.18, 1.00, bloom));
    float stamOpen = smoothstep(0.20, 0.95, bloom);

    vec3 col = vec3(0.0);
    float alpha = 0.0;
    float sdf = 10.0;

    // 1. Outer Deep Indigo-Teal Sepal Crown (10 dark pointed sepals)
    vec3 fSep = foldPetals(p, 10.0, 0.0);
    vec3 sep = evalPetal(fSep.xy, 0.14 * outOpen, 0.80 * outOpen, 0.130 * mix(0.55, 1.0, bloom), 0.62, 0.82, 0.0);
    sdf = min(sdf, sep.x);
    float mSep = smoothstep(aa * 1.4, -aa * 1.4, sep.x);
    if (mSep > 0.001) {
        vec3 sCol = mix(vec3(0.02, 0.16, 0.30), vec3(0.14, 0.28, 0.72), smoothstep(0.1, 0.9, sep.y));
        sCol *= mix(1.0, 0.54, smoothstep(0.6, 1.0, abs(sep.z)));
        col = mix(col, sCol, mSep);
        alpha = max(alpha, mSep);
    }

    // 2. Outer Lotus Petals (12 long slender-pointed electric sapphire -> cobalt-violet petals, seam-free!)
    vec3 oU, oO;
    getPetalPair(p, 12.0, PI / 12.0, 0.10 * outOpen, 0.78 * outOpen,
                 0.162 * mix(0.50, 1.0, bloom), 0.64, 0.76, 0.025, 0.010, oU, oO);
    float dOut = min(oU.x, oO.x);
    sdf = min(sdf, dOut);
    col *= mix(1.0, 0.35, smoothstep(0.06, -0.005, dOut) * alpha);

    float covOU = smoothstep(aa * 1.4, -aa * 1.4, oU.x);
    if (covOU > 0.001) {
        vec3 cOU = shadeLotusPetal(oU, false) * mix(1.0, 0.58, smoothstep(0.055, -0.005, oO.x));
        col = mix(col, cOU, covOU);
        alpha = max(alpha, covOU);
    }
    float covOO = smoothstep(aa * 1.4, -aa * 1.4, oO.x);
    if (covOO > 0.001) {
        col = mix(col, shadeLotusPetal(oO, false), covOO);
        alpha = max(alpha, covOO);
    }

    // 3. Inner Lotus Petals (12 luminous sky-blue -> periwinkle overlapping cup petals)
    vec3 iU, iO;
    getPetalPair(p, 12.0, 0.0, 0.07 * midOpen, 0.60 * midOpen,
                 0.146 * mix(0.48, 1.0, bloom), 0.68, 0.74, 0.02, -0.010, iU, iO);
    float dIn = min(iU.x, iO.x);
    sdf = min(sdf, dIn);
    col *= mix(1.0, 0.38, smoothstep(0.055, -0.005, dIn) * alpha);

    float covIU = smoothstep(aa * 1.4, -aa * 1.4, iU.x);
    if (covIU > 0.001) {
        vec3 cIU = shadeLotusPetal(iU, true) * mix(1.0, 0.62, smoothstep(0.050, -0.005, iO.x));
        col = mix(col, cIU, covIU);
        alpha = max(alpha, covIU);
    }
    float covIO = smoothstep(aa * 1.4, -aa * 1.4, iO.x);
    if (covIO > 0.001) {
        col = mix(col, shadeLotusPetal(iO, true), covIO);
        alpha = max(alpha, covIO);
    }

    // 4. Blazing Sunlit Gold Double-Tier Stamen Ring
    float stRingR = 0.32 * mix(0.36, 1.0, inOpen);
    col *= mix(1.0, 0.30, smoothstep(stRingR + 0.06, stRingR - 0.04, r) * alpha);

    // Outer 28 slender golden stamen anthers
    vec3 fSt1 = foldPetals(p, 28.0, 0.04);
    vec3 st1 = evalPetal(fSt1.xy, 0.08 * stamOpen, 0.27 * mix(0.35, 1.0, stamOpen) * (1.0 + bass * 0.08),
                         0.026 * mix(0.55, 1.0, stamOpen), 0.74, 0.68, 0.0);
    float mSt1 = smoothstep(aa * 1.4, -aa * 1.4, st1.x);
    if (mSt1 > 0.001) {
        float t = st1.y;
        vec3 sCol = mix(vec3(0.86, 0.36, 0.02), vec3(1.00, 0.80, 0.10), smoothstep(0.0, 0.52, t));
        sCol = mix(sCol, vec3(1.00, 0.98, 0.58), smoothstep(0.58, 1.0, t)) * (1.14 + treble * 0.44);
        sCol *= mix(1.0, 0.72, smoothstep(0.65, 1.0, abs(st1.z)));
        col = mix(col, sCol, mSt1);
        alpha = max(alpha, mSt1);
    }

    // Inner 20 brighter golden-white curved stamen crown
    vec3 fSt2 = foldPetals(p, 20.0, PI / 20.0);
    vec3 st2 = evalPetal(fSt2.xy, 0.06 * stamOpen, 0.18 * mix(0.35, 1.0, stamOpen),
                         0.022 * mix(0.55, 1.0, stamOpen), 0.72, 0.70, 0.0);
    float mSt2 = smoothstep(aa * 1.4, -aa * 1.4, st2.x);
    if (mSt2 > 0.001) {
        vec3 sCol2 = mix(vec3(1.00, 0.68, 0.06), vec3(1.00, 0.99, 0.74), smoothstep(0.2, 0.95, st2.y)) * (1.18 + treble * 0.45);
        col = mix(col, sCol2, mSt2);
        alpha = max(alpha, mSt2);
    }

    // Sculpted sunlit golden lotus seed-pod crown
    float podR = 0.105 * mix(0.42, 1.0, bloom);
    float mPod = smoothstep(aa * 1.5, -aa * 1.5, r - podR);
    if (mPod > 0.001) {
        float dome = smoothstep(podR, 0.0, r);
        float pits = 0.5 + 0.5 * cos(ang * 10.0) * sin(r / max(podR, 0.01) * PI * 2.5);
        vec3 podCol = mix(vec3(0.84, 0.42, 0.02), vec3(1.00, 0.96, 0.54), dome * 0.72 + pits * 0.28);
        col = mix(col, podCol * (1.12 + bass * 0.22), mPod);
        alpha = max(alpha, mPod);
    }

    outCol = col;
    outAlpha = alpha;
    outSdf = sdf;
}

// ============================================================================
// SPECIES 3: PASSIONFLOWER / SUNSET ORCHID (Passiflora)
// Violet-turquoise-ivory banded coronal starburst filaments over 10 orchid
// petals with a warm amber-gold core & exotic 5-star stamen crown
// ============================================================================
vec3 shadeOrchidPetal(vec3 e) {
    float t = e.y;
    float vn = abs(e.z);
    vec3 deepOrchid = vec3(0.32, 0.05, 0.58);
    vec3 sunsetMag  = vec3(0.88, 0.16, 0.68);
    vec3 peachGold  = vec3(1.00, 0.56, 0.48);
    vec3 lavenderIv = vec3(0.96, 0.88, 1.00);
    vec3 pCol = mix(deepOrchid, sunsetMag, smoothstep(0.08, 0.58, t));
    pCol = mix(pCol, peachGold, smoothstep(0.64, 0.96, t) * 0.34);
    pCol = mix(pCol, lavenderIv, smoothstep(0.70, 0.96, vn) * 0.64);
    float veins = 0.5 + 0.5 * sin(e.z * 16.0 - t * 3.0);
    pCol += vec3(0.46, 0.18, 0.58) * exp(-vn * 10.0) * 0.45;
    pCol *= mix(0.68, 1.10, smoothstep(0.05, 0.52, t)) * (0.93 + 0.09 * veins);
    return pCol;
}

void evalPassionflower(vec2 p, float bloom, float aa, float treble, float bass,
                       out vec3 outCol, out float outAlpha, out float outSdf) {
    float r = length(p);

    float outOpen  = mix(0.38, 1.03, bloom);
    float corOpen  = mix(0.28, 1.00, smoothstep(0.10, 0.96, bloom));
    float coreOpen = smoothstep(0.18, 0.95, bloom);

    vec3 col = vec3(0.0);
    float alpha = 0.0;
    float sdf = 10.0;

    // 1. 10 Broad Sunset-Orchid / Royal Violet Sepals & Petals (seam-free parity pair!)
    vec3 pU, pO;
    getPetalPair(p, 10.0, 0.0, 0.11 * outOpen, 0.79 * outOpen,
                 0.200 * mix(0.48, 1.0, bloom), 0.62, 0.72, 0.04, 0.010, pU, pO);
    sdf = min(sdf, min(pU.x, pO.x));

    float covU = smoothstep(aa * 1.4, -aa * 1.4, pU.x);
    if (covU > 0.001) {
        vec3 cU = shadeOrchidPetal(pU) * mix(1.0, 0.56, smoothstep(0.06, -0.005, pO.x));
        col = mix(col, cU, covU);
        alpha = max(alpha, covU);
    }
    float covO = smoothstep(aa * 1.4, -aa * 1.4, pO.x);
    if (covO > 0.001) {
        col = mix(col, shadeOrchidPetal(pO), covO);
        alpha = max(alpha, covO);
    }

    // 2. Iconic Passionflower Banded Coronal Starburst Filaments (48 wavy radial threads!)
    float corR  = 0.70 * corOpen * (1.0 + bass * 0.06);
    float corIn = 0.14 * corOpen;
    float backRing = smoothstep(corR + 0.04, corR * 0.72, r) * smoothstep(corIn * 0.55, corIn * 1.2, r);
    col *= mix(1.0, 0.24, backRing * 0.85 * alpha);

    float wiggle = sin(r * 25.0 - u_time * 1.2) * 0.028 * smoothstep(corIn, corR, r);
    vec3 fCor = foldPetals(p, 48.0, wiggle);
    float filT = clamp((fCor.x - corIn) / max(corR - corIn, 0.01), 0.0, 1.0);
    float filW = mix(0.017, 0.0045, pow(filT, 1.35)) * mix(0.52, 1.0, corOpen);
    float dCor = abs(fCor.y) - filW;
    dCor = max(dCor, max(corIn - fCor.x, fCor.x - corR));
    sdf = min(sdf, dCor);
    float mCor = smoothstep(aa * 1.35, -aa * 1.35, dCor);

    if (mCor > 0.001) {
        // High-contrast iconic Passiflora rings: Indigo -> Ivory -> Electric Turquoise -> Ivory -> Violet -> Sunset Gold tip!
        vec3 bIndigo = vec3(0.24, 0.04, 0.56);
        vec3 bIvory  = vec3(0.99, 0.97, 1.00);
        vec3 bTurq   = vec3(0.02, 0.96, 0.96);
        vec3 bViolet = vec3(0.60, 0.14, 1.00);
        vec3 bAmber  = vec3(1.00, 0.76, 0.18);

        vec3 cCol = bIndigo;
        cCol = mix(cCol, bIvory,  smoothstep(0.12, 0.22, filT));
        cCol = mix(cCol, bTurq,   smoothstep(0.34, 0.44, filT));
        cCol = mix(cCol, bIvory,  smoothstep(0.58, 0.65, filT));
        cCol = mix(cCol, bViolet, smoothstep(0.71, 0.80, filT));
        cCol = mix(cCol, bAmber,  smoothstep(0.86, 0.98, filT));
        cCol *= (1.04 + treble * 0.30 * smoothstep(0.32, 0.95, filT));
        col = mix(col, cCol, mCor);
        alpha = max(alpha, mCor);
    }

    // 3. Warm Amber-Gold Core & 5-Armed Stamen Star + 3-Lobed Royal Stigmas
    float domeR = 0.20 * mix(0.42, 1.0, coreOpen);
    float mDome = smoothstep(aa * 1.5, -aa * 1.5, r - domeR);
    if (mDome > 0.001) {
        float dome = smoothstep(domeR, 0.0, r);
        vec3 domeCol = mix(vec3(0.68, 0.22, 0.03), vec3(1.00, 0.88, 0.26), pow(dome, 0.75));
        col = mix(col, domeCol * (1.10 + bass * 0.22), mDome);
        alpha = max(alpha, mDome);
    }

    vec3 f5 = foldPetals(p, 5.0, 0.18);
    float armLen = 0.29 * mix(0.36, 1.0, coreOpen);
    float dArm = length(vec2(f5.x - clamp(f5.x, 0.06, armLen), f5.y)) - 0.014;
    float dPad = length((f5.xy - vec2(armLen, 0.0)) * vec2(1.4, 0.72)) - 0.044 * mix(0.48, 1.0, coreOpen);
    float m5 = smoothstep(aa * 1.4, -aa * 1.4, min(dArm, dPad));
    if (m5 > 0.001) {
        vec3 padCol = mix(vec3(0.96, 0.56, 0.06), vec3(1.00, 0.95, 0.42), smoothstep(0.042, 0.0, dPad + 0.032));
        col = mix(col, padCol * (1.14 + treble * 0.34), m5);
        alpha = max(alpha, m5);
    }

    vec3 f3 = foldPetals(p, 3.0, -0.35);
    float stLen = 0.21 * mix(0.36, 1.0, coreOpen);
    float dSt3 = length(vec2(f3.x - clamp(f3.x, 0.03, stLen), f3.y)) - 0.012;
    float dKnob = length(f3.xy - vec2(stLen, 0.0)) - 0.032 * mix(0.48, 1.0, coreOpen);
    float m3 = smoothstep(aa * 1.4, -aa * 1.4, min(dSt3, dKnob));
    if (m3 > 0.001) {
        vec3 knobCol = mix(vec3(0.44, 0.04, 0.42), vec3(0.98, 0.44, 0.90), smoothstep(0.032, 0.0, dKnob + 0.022));
        col = mix(col, knobCol, m3);
        alpha = max(alpha, m3);
    }

    outCol = col;
    outAlpha = alpha;
    outSdf = sdf;
}

// ============================================================================
// SPECIES 4: FLAME LILY (Gloriosa superba)
// Six fiercely reflexed, crimped wavy flame-tongued tepals grading from bright
// sunlit gold base -> molten tangerine -> fiery scarlet-crimson tips with
// luminous yellow margins, plus 6 wide-spreading stamens & bold yellow anthers
// ============================================================================
void evalFlameLily(vec2 p, float bloom, float aa, float treble, float bass,
                   out vec3 outCol, out float outAlpha, out float outSdf) {
    float r = length(p);
    float ang = atan(p.y, p.x);

    float openOut  = mix(0.32, 1.05, bloom);
    float openIn   = mix(0.28, 0.98, smoothstep(0.08, 0.96, bloom));
    float stamOpen = smoothstep(0.18, 0.94, bloom);

    vec3 col = vec3(0.0);
    float alpha = 0.0;
    float sdf = 10.0;

    // Two alternating tiers of 3 deeply crimped, serpentine-waved flame tepals (= 6 fiery tongues)
    for (int tier = 0; tier < 2; tier++) {
        float phase = (tier == 0) ? 0.0 : (PI / 3.0);
        float pLen  = (tier == 0) ? (0.94 * openOut) : (0.88 * openIn);
        float pWid  = (tier == 0) ? (0.172 * mix(0.48, 1.0, bloom)) : (0.160 * mix(0.46, 1.0, bloom));

        vec3 fPet = foldPetals(p, 3.0, phase);
        vec2 q = fPet.xy;
        float tApprox = clamp((q.x - 0.03) / max(pLen, 0.01), 0.0, 1.0);
        // Pronounced flame-like serpentine sway + iconic Gloriosa crimped ruffled edges
        float swaySign = (tier == 0) ? 1.0 : -1.0;
        q.y += swaySign * sin(tApprox * PI * 3.0 + float(tier) * 1.1) * 0.032 * smoothstep(0.10, 0.94, tApprox) * openOut;
        float crimp = 0.30 * (0.78 + 0.22 * sin(tApprox * 26.0));
        vec3 pet = evalPetal(q, 0.036 * openOut, pLen, pWid, 0.45, 0.74, crimp);
        sdf = min(sdf, pet.x);
        float mPet = smoothstep(aa * 1.4, -aa * 1.4, pet.x);

        if (tier == 1) {
            col *= mix(1.0, 0.36, smoothstep(0.055, -0.005, pet.x) * (1.0 - mPet) * alpha);
        }

        if (mPet > 0.001) {
            float t = pet.y;
            float vn = abs(pet.z);

            // Iconic Gloriosa superba fire palette: small lime-gold base -> blazing tangerine -> rich fiery scarlet blade with crisp sunlit-gold ruffled rim!
            vec3 limeBase     = vec3(0.76, 0.95, 0.16);
            vec3 brightGold   = vec3(1.00, 0.90, 0.10);
            vec3 moltenOrange = vec3(1.00, 0.36, 0.02);
            vec3 fieryScarlet = vec3(0.96, 0.04, 0.12);
            vec3 deepCrimson  = vec3(0.58, 0.01, 0.08);

            // Fiery scarlet dominates the mid-to-outer blade while gold glows at base & wavy margins
            vec3 pCol = mix(limeBase, brightGold, smoothstep(0.02, 0.16, t));
            pCol = mix(pCol, moltenOrange, smoothstep(0.15, 0.34, t));
            pCol = mix(pCol, fieryScarlet, smoothstep(0.28, 0.54, t));
            pCol = mix(pCol, deepCrimson, smoothstep(0.78, 1.00, t) * 0.44);

            // Signature bright sunlit-gold crimped margin glowing along the wavy flame edges!
            float rippleEdge = 0.64 + 0.08 * sin(t * PI * 9.0);
            float goldEdge = smoothstep(rippleEdge, 0.88, vn) * smoothstep(0.96, 0.56, t);
            pCol = mix(pCol, brightGold, goldEdge * 0.95);

            // Luminous gold-orange flame keel + sculpted ruffled folds
            float keel = exp(-vn * 11.0);
            pCol = mix(pCol, mix(brightGold, moltenOrange, smoothstep(0.18, 0.62, t)), keel * 0.44);
            float crimpShade = 0.5 + 0.5 * sin(t * 28.0 + vn * 9.0);
            float veins = 0.5 + 0.5 * sin(pet.z * 16.0 - t * 4.0);
            float archShade = mix(0.76, 1.16, smoothstep(0.0, 0.42, t))
                            * mix(1.06, 0.86, smoothstep(0.76, 1.0, t))
                            * (0.89 + 0.10 * veins + 0.09 * crimpShade * smoothstep(0.40, 0.95, vn));
            pCol *= archShade;
            pCol += vec3(0.24, 0.11, 0.01) * (goldEdge + keel * 0.45) * (0.35 + bass * 0.48);

            col = mix(col, pCol, mPet);
            alpha = max(alpha, mPet);
        }
    }

    // Deep lime-emerald star throat & central 3-lobed ovary core
    float throatM = smoothstep(0.16 * openOut, 0.02, r);
    col = mix(col, vec3(0.22, 0.46, 0.06), throatM * 0.58 * alpha);

    // 6 Bold Wide-Spreading Chartreuse-Gold Filaments + Large Prominent Yellow Anthers!
    vec3 fSt = foldPetals(p, 6.0, PI / 6.0);
    float filLen = 0.52 * mix(0.28, 1.0, stamOpen) * (1.0 + bass * 0.08);
    vec2 qFil = fSt.xy;
    float filCurve = 0.028 * sin((qFil.x / max(filLen, 0.01)) * PI);
    float dFil = length(vec2(qFil.x - clamp(qFil.x, 0.04, filLen), qFil.y - filCurve)) - 0.014;
    // Subtle dark cast shadow beneath each aggressive spreading stamen
    float dFilSh = length(vec2((qFil.x + 0.014) - clamp(qFil.x + 0.014, 0.04, filLen), qFil.y - 0.014 - filCurve)) - 0.016;
    col *= mix(1.0, 0.46, smoothstep(aa * 3.0, -aa, dFilSh) * stamOpen * alpha);

    float mFil = smoothstep(aa * 1.4, -aa * 1.4, dFil) * stamOpen;
    vec3 filCol = mix(vec3(0.56, 0.92, 0.24), vec3(1.00, 0.94, 0.36), smoothstep(0.06, filLen, qFil.x));
    col = mix(col, filCol, mFil);
    alpha = max(alpha, mFil);

    // Large versatile T-mounted yellow-saffron anthers held prominently outside the flame heart
    vec2 anthPos = qFil - vec2(filLen, 0.0);
    vec2 aRot = rot2(1.42) * anthPos; // Transverse T-bar orientation
    float anthHalf = 0.078 * mix(0.45, 1.0, stamOpen);
    float dAnth = length(vec2(aRot.x - clamp(aRot.x, -anthHalf, anthHalf), aRot.y)) - 0.026 * mix(0.48, 1.0, stamOpen);
    float dAnthSh = length(vec2((aRot.x + 0.012) - clamp(aRot.x + 0.012, -anthHalf, anthHalf), aRot.y - 0.012)) - 0.030 * mix(0.48, 1.0, stamOpen);
    col *= mix(1.0, 0.42, smoothstep(aa * 3.2, -aa, dAnthSh) * stamOpen * alpha);

    float mAnth = smoothstep(aa * 1.4, -aa * 1.4, dAnth) * stamOpen;
    if (mAnth > 0.001) {
        vec3 saffron = mix(vec3(0.84, 0.50, 0.02), vec3(1.00, 0.94, 0.20), smoothstep(0.026, -0.020, aRot.y));
        saffron += vec3(1.00, 0.96, 0.52) * smoothstep(0.022, 0.0, abs(aRot.y + 0.006)) * (0.45 + treble * 0.60);
        col = mix(col, saffron, mAnth);
        alpha = max(alpha, mAnth);
    }

    // Sculpted glossy emerald-lime 3-chambered central ovary & radiating 3-branch style
    float dOvary = r - 0.068 * mix(0.45, 1.0, bloom) * (1.0 + 0.14 * cos(ang * 3.0));
    float mOvary = smoothstep(aa * 1.5, -aa * 1.5, dOvary);
    if (mOvary > 0.001) {
        vec3 ovCol = mix(vec3(0.20, 0.56, 0.10), vec3(0.84, 0.98, 0.34), smoothstep(0.065, 0.012, r));
        col = mix(col, ovCol, mOvary);
        alpha = max(alpha, mOvary);
    }

    outCol = col;
    outAlpha = alpha;
    outSdf = sdf;
}

void evalSpeciesFlower(int species, vec2 localP, float bloom, float aa, float treble, float bass,
                       out vec3 col, out float alpha, out float sdf) {
    if (species == 0) {
        evalCereus(localP, bloom, aa, treble, bass, col, alpha, sdf);
    } else if (species == 1) {
        evalStargazer(localP, bloom, aa, treble, bass, col, alpha, sdf);
    } else if (species == 2) {
        evalBlueLotus(localP, bloom, aa, treble, bass, col, alpha, sdf);
    } else if (species == 3) {
        evalPassionflower(localP, bloom, aa, treble, bass, col, alpha, sdf);
    } else {
        evalFlameLily(localP, bloom, aa, treble, bass, col, alpha, sdf);
    }
}

vec3 speciesTint(int species) {
    if (species == 0) return vec3(1.00, 0.80, 0.52); // Pearlescent Gold / Bronze Cereus
    if (species == 1) return vec3(1.00, 0.14, 0.54); // Vivid Magenta Stargazer
    if (species == 2) return vec3(0.14, 0.76, 1.00); // Electric Sapphire Blue Lotus
    if (species == 3) return vec3(0.56, 0.24, 1.00); // Violet-Turquoise Passionflower
    return vec3(1.00, 0.42, 0.06);                   // Blazing Scarlet-Gold Flame Lily
}

// ============================================================================
// MAIN RENDER: 12-FOLD CRYSTAL MIRROR CHAMBER + BLOOMING BOTANICAL PORTALS
// ============================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / (0.5 * u_resolution.y);
    bool overlay = (u_blendMode != 0);

    // Subtle bass-breathing FOV zoom & graceful vortex roll
    float breath = 1.0 - u_bass * 0.052 - u_drum * 0.024;
    float camRoll = u_time * 0.068 + u_audioTime * 0.024;
    vec2 p = rot2(camRoll) * (uv * breath);

    float r = length(p);
    float ang = atan(p.y, p.x);
    float ang01 = fract(ang / TAU + 0.5);

    // Synchronized forward zoom coordinate (crystal chamber bays & flower rings move in lockstep!)
    float travel  = u_audioTime * 0.36 + u_time * 0.12;
    float zRatio  = 1.82;
    float logStep = log(zRatio);

    // ========================================================================
    // 1. TRUE 12-FOLD OPTICAL CRYSTAL MIRROR CHAMBER (BACKGROUND)
    // ========================================================================
    float sec12   = TAU / 12.0;
    float facAng  = mod(ang + sec12 * 0.5, sec12) - sec12 * 0.5;
    float facNorm = facAng / (sec12 * 0.5); // [-1, 1] across each flat crystal mirror panel
    float prismR  = r * cos(facAng);        // Exact perpendicular distance to 12-sided flat prism wall
    float curDepth = -log(max(prismR, 0.006)) / logStep;
    float logDepth = curDepth + travel;

    // 24-band radial spectrum lookup around the 12 mirror walls (2 EQ bands per mirror panel!)
    float bandF    = ang01 * 24.0;
    int bandIdx    = int(clamp(floor(bandF), 0.0, 23.0));
    float bandFrac = fract(bandF);
    float specVal  = u_spectrum[bandIdx];
    float specSmooth = sampleSpec(ang01);

    // Pure black void in overlay mode; deep obsidian-indigo/emerald/plum crystal walls in standalone mode
    vec3 col = vec3(0.0);

    float bayFrac = fract(logDepth);
    float bayId   = floor(logDepth);
    int wallSpecies = int(mod(bayId + 4.0, 5.0));
    int nextSpecies = int(mod(bayId + 5.0, 5.0));
    vec3 wallTint = mix(speciesTint(wallSpecies), speciesTint(nextSpecies), smoothstep(0.30, 0.85, bayFrac));

    // Domain-warped iridescent liquid plasma veins inside the 12-fold mirrored glass walls
    vec2 mirrorUV = vec2(abs(facNorm) * 2.2, logDepth * 0.85 - u_audioTime * 0.30);
    vec2 qWarp = vec2(
        fbm2(mirrorUV + vec2(u_time * 0.10, -u_audioTime * 0.14)),
        fbm2(mirrorUV + vec2(-u_time * 0.12 + 3.7, u_audioTime * 0.13 + 1.9))
    );
    float veinField   = fbm2(mirrorUV * 1.45 + qWarp * (1.35 + u_mid * 0.80));
    float liquidVeins = pow(1.0 - abs(veinField * 2.0 - 1.0), overlay ? 10.5 : 7.2);
    float fineVeins   = pow(1.0 - abs(fbm2(mirrorUV * 3.1 + qWarp * 2.1) * 2.0 - 1.0), 9.0);

    float wallMask = smoothstep(0.055, 0.18, r);

    if (!overlay) {
        // Deep jewel mirror-chamber shadow base (obsidian-indigo / deep emerald / royal plum)
        float jewelWave = sin(logDepth * 1.15 + abs(facNorm) * 1.8);
        vec3 obsidianIndigo = vec3(0.018, 0.012, 0.068);
        vec3 deepEmerald    = vec3(0.006, 0.046, 0.056);
        vec3 royalPlum      = vec3(0.056, 0.010, 0.072);
        vec3 wallBase = mix(obsidianIndigo, royalPlum, 0.5 + 0.5 * jewelWave);
        wallBase = mix(wallBase, deepEmerald, smoothstep(0.25, 0.92, abs(facNorm)) * 0.58);

        // Rotating prismatic crystal bevel facets catching specular optical sheen
        float rotCut = abs(abs(facNorm) - abs(fract(logDepth + u_time * 0.06) * 2.0 - 1.0));
        float facetPlane = smoothstep(0.48, 0.04, rotCut) * (0.35 + 0.65 * abs(facNorm));
        float glassSheen = pow(1.0 - abs(facNorm), 3.0) * 0.45 + pow(abs(facNorm), 4.0) * 0.75;
        col += wallBase;
        col += wallTint * (facetPlane * 0.11 + glassSheen * 0.085) * (0.75 + u_mid * 0.45) * wallMask;

        // Soft optical mirror reflections of the nearest species colors bouncing off the 12 glass walls
        float reflLobe = exp(-pow((bayFrac - 0.5) * 3.0, 2.0)) * (0.55 + 0.45 * cos(facNorm * PI));
        col += wallTint * reflLobe * (0.12 + specSmooth * 0.09) * wallMask;
    }

    // Iridescent liquid MilkDrop veins flowing down the mirrored crystal panels (standalone only; keeps overlay void pure black!)
    if (!overlay) {
        vec3 veinCol = mix(vec3(0.02, 0.92, 1.00), vec3(1.00, 0.14, 0.72), smoothstep(0.20, 0.80, qWarp.x));
        veinCol = mix(veinCol, vec3(1.00, 0.80, 0.20), smoothstep(0.62, 1.0, liquidVeins));
        col += veinCol * liquidVeins * 0.64 * (0.55 + u_mid * 0.72) * wallMask;
        col += mix(vec3(0.40, 0.94, 1.0), vec3(1.0, 0.56, 0.90), qWarp.y) * fineVeins * 0.32 * (0.45 + u_treble * 0.62) * wallMask;
    }

    // Chromatic Dispersion Crystal Facet Edges (unmistakable R/G/B rainbow prism splits!)
    float disp = 0.036 + u_mid * 0.020 + u_drum * 0.022;
    float seamSharp = overlay ? 68.0 : 42.0;
    float seamR = exp(-abs(abs(facNorm) - (1.0 - disp * 1.5)) * seamSharp);
    float seamG = exp(-abs(abs(facNorm) - (1.0 - disp * 0.4)) * (seamSharp + 6.0));
    float seamB = exp(-abs(abs(facNorm) - 1.0) * (seamSharp + 4.0));
    vec3 longPrism = vec3(seamR * 1.15, seamG * 0.92, seamB * 1.28);

    // Transverse dodecagonal beveled crystal bay rings with chromatic dispersion
    float baySharp = overlay ? 64.0 : 40.0;
    float bayR = exp(-abs(fract(logDepth + disp * 0.60) - 0.5) * baySharp);
    float bayG = exp(-abs(fract(logDepth) - 0.5) * (baySharp + 6.0));
    float bayB = exp(-abs(fract(logDepth - disp * 0.60) - 0.5) * baySharp);
    vec3 ringPrism = vec3(bayR * 1.08, bayG * 0.92, bayB * 1.20);

    // Rotating prismatic diamond-cut crystal cross-facets inside each mirror wall
    float cutPhase = fract(logDepth + sin(u_time * 0.25) * 0.08);
    float dia1 = abs(abs(facNorm) - abs(cutPhase * 2.0 - 1.0));
    float dia2 = abs(abs(facNorm) - (1.0 - abs(cutPhase * 2.0 - 1.0)));
    float diaMin = min(dia1, dia2);
    vec3 diaPrism = vec3(
        exp(-abs(diaMin - disp * 0.42) * 44.0),
        exp(-diaMin * 44.0),
        exp(-abs(diaMin + disp * 0.42) * 44.0)
    );

    float prismStrength = (overlay ? 0.30 : 0.84) * (0.74 + u_treble * 0.42 + u_bass * 0.20) * wallMask;
    col += longPrism * 0.62 * prismStrength;
    col += ringPrism * mix(vec3(0.70, 0.86, 1.0), wallTint, 0.45) * 0.54 * prismStrength;
    if (!overlay) {
        col += diaPrism * mix(vec3(0.14, 0.94, 1.0), vec3(1.0, 0.32, 0.88), facNorm * 0.5 + 0.5) * 0.38 * prismStrength;
    }

    // 24-Band Radial Spectrum Crystal Ribs (u_spectrum[24])
    // Crisp segmented crystalline equalizer ribs ringing every depth bay of the mirror chamber!
    float eqGap = smoothstep(0.18, 0.28, bandFrac) * smoothstep(0.82, 0.72, bandFrac);
    float eqBay = abs(bayFrac - 0.5) * 2.0;
    float eqLen = 0.08 + specVal * 0.64;
    float eqSeg = smoothstep(0.24, 0.36, fract(eqBay * 7.0));
    float eqBar = smoothstep(eqLen + 0.025, eqLen - 0.025, eqBay) * eqGap * (0.25 + 0.75 * eqSeg);
    float eqTip = exp(-abs(eqBay - eqLen) * 44.0) * eqGap;
    float bandU = float(bandIdx) / 23.0;
    vec3 eqCol = mix(vec3(0.02, 0.96, 1.00), vec3(0.58, 0.16, 1.00), smoothstep(0.0, 0.45, bandU));
    eqCol = mix(eqCol, vec3(1.00, 0.14, 0.72), smoothstep(0.42, 0.80, bandU));
    eqCol = mix(eqCol, vec3(1.00, 0.82, 0.16), smoothstep(0.76, 1.0, bandU) * 0.75 + smoothstep(0.74, 1.0, specVal) * 0.32);
    if (!overlay) {
        col += eqCol * (eqBar * 0.38 + eqTip * 0.96) * wallMask * (0.65 + specVal * 0.58);
    } else {
        col += eqCol * eqTip * 0.42 * wallMask * (0.60 + specVal * 0.50);
    }

    // Razor-Crisp Drum-Reactive Chromatic Shockwave Halos sweeping down the 12-sided crystal walls (u_drum)
    float swPhase  = fract(u_audioTime * 0.46 + u_beatCount * 0.16);
    float sw1Pos   = 4.6 - swPhase * 4.6;
    float sw2Pos   = 4.6 - fract(swPhase + 0.5) * 4.6;
    float sw1Env   = smoothstep(4.5, 3.6, sw1Pos) * smoothstep(-0.15, 0.65, sw1Pos);
    float sw2Env   = smoothstep(4.5, 3.6, sw2Pos) * smoothstep(-0.15, 0.65, sw2Pos);
    float swSharp  = overlay ? 10.5 : 7.8;
    float sw1Core  = exp(-abs(curDepth - sw1Pos) * swSharp) * sw1Env;
    float sw2Core  = exp(-abs(curDepth - sw2Pos) * swSharp) * sw2Env;
    float sw1Cyan  = exp(-abs(curDepth - (sw1Pos + 0.085)) * (swSharp + 0.6)) * sw1Env;
    float sw2Cyan  = exp(-abs(curDepth - (sw2Pos + 0.085)) * (swSharp + 0.6)) * sw2Env;
    float sw1Gold  = exp(-abs(curDepth - (sw1Pos - 0.065)) * (swSharp + 1.4)) * sw1Env;
    float sw2Gold  = exp(-abs(curDepth - (sw2Pos - 0.065)) * (swSharp + 1.4)) * sw2Env;
    vec3 swCol = vec3(1.00, 0.14, 0.72) * (sw1Core + sw2Core) * 0.85
               + vec3(0.02, 0.94, 1.00) * (sw1Cyan + sw2Cyan) * 0.76
               + vec3(1.00, 0.80, 0.18) * (sw1Gold + sw2Gold) * 0.65;
    col += swCol * (overlay ? 0.35 : 0.92) * (0.28 + u_drum * 1.15) * (0.72 + 0.28 * cos(facAng * 12.0));

    // ========================================================================
    // 2. RADIANT GOLDEN-MAGENTA INFINITY CORE (VANISHING PORTAL)
    // ========================================================================
    float corePulse = 1.0 + u_bass * 0.16 + u_drum * 0.22;
    float coreRays  = pow(0.5 + 0.5 * cos(ang * 12.0 - u_time * 0.85), 8.0) * exp(-r * 7.8);
    float coreHalo  = exp(-r * (9.2 / corePulse));
    float corePin   = exp(-r * (28.0 / corePulse));
    float coreRing1 = exp(-abs(r - (0.088 * corePulse)) * 78.0);
    float coreRing2 = exp(-abs(r - (0.132 * corePulse)) * 66.0) * (0.55 + 0.45 * cos(ang * 12.0));

    vec3 coreAura = vec3(1.00, 0.12, 0.62) * coreHalo * (overlay ? 0.32 : 0.82)
                  + vec3(1.00, 0.76, 0.18) * (corePin * 1.32 + coreRays * (overlay ? 0.42 : 0.68 + u_drum * 0.55))
                  + vec3(1.00, 0.96, 0.84) * pow(corePin, 2.2) * (0.85 + u_drum * 0.72)
                  + vec3(1.00, 0.58, 0.90) * coreRing1 * (0.78 + u_drum * 0.68)
                  + vec3(0.10, 0.92, 1.00) * coreRing2 * (overlay ? 0.25 : 0.42 + u_treble * 0.48);
    col += coreAura;

    // ========================================================================
    // 3. BACK-TO-FRONT DEPTH RINGS OF DISTINCT BLOOMING EXOTIC FLOWERS
    // ========================================================================
    // 6 exponential depth rings sorted strictly FAR (k=5) -> NEAR (k=0)
    // Spacious geometric spacing reveals the gleaming 12-fold crystal mirror chamber
    // between every depth ring and frames the viewer in lush unfolding botanical portals!
    float ringBase = floor(travel);
    float fracT    = fract(travel);
    float R0       = 2.12;
    float sec6     = TAU / 6.0;

    for (int k = 5; k >= 0; k--) {
        float depthIdx = float(k) + (1.0 - fracT); // 0.0 (exiting corners) .. 6.0 (emerging from core)
        float ringId   = ringBase + float(k);
        int species    = int(mod(ringId + 4.0, 5.0));

        // Perspective ring radius in screen space
        float rRing = R0 * pow(zRatio, -depthIdx);

        // Pronounced physical petal unfurling: tight buds near infinity core -> half-open mid blossoms -> wide lush foreground portals!
        float bloomRaw = smoothstep(4.65, 1.05, depthIdx);
        float bloom = clamp(0.06 + 0.94 * pow(bloomRaw, 1.15) + u_bass * 0.075 + u_drum * 0.045, 0.06, 1.08);

        // Balanced flower scale: huge detailed blossoms with clear crystal-mirror corridors visible between rings!
        float flowerScale = rRing * mix(0.28, 0.46, smoothstep(4.8, 0.95, depthIdx));

        // Fast annular bounding cull (skips ~3-4 rings per pixel for effortless 60fps!)
        if (r < rRing - flowerScale * 1.25 || r > rRing + flowerScale * 1.25) {
            continue;
        }

        float farFade  = smoothstep(5.85, 4.35, depthIdx);
        float nearFade = smoothstep(0.02, 0.30, depthIdx);
        float ringVis  = farFade * nearFade;
        if (ringVis <= 0.002) continue;

        // Alternating 30-degree stagger between consecutive species rings -> 12-fold kaleidoscopic wreath!
        float ringAngleOff = ringId * (PI / 6.0) + sin(u_time * 0.22 + ringId * 0.7) * 0.05;
        float relAng = ang - ringAngleOff;

        // Parity-ordered nearest pair of flowers on the 6-flower ring -> 100% SEAM-FREE overlap!
        float secIdx0 = floor(relAng / sec6 + 0.5);
        float da0     = relAng - secIdx0 * sec6;
        float side    = (da0 >= 0.0) ? 1.0 : -1.0;
        float secIdx1 = secIdx0 + side;

        bool idx0IsEven = (mod(secIdx0 + 1024.0, 2.0) < 0.5);
        float underIdx  = idx0IsEven ? secIdx0 : secIdx1;
        float overIdx   = idx0IsEven ? secIdx1 : secIdx0;

        float pxSize  = 2.0 / u_resolution.y;
        float localAA = clamp(pxSize / max(flowerScale, 0.005), 0.003, 0.036);

        vec3 ringFlowerCol    = vec3(0.0);
        float ringFlowerAlpha = 0.0;
        float ringFlowerSdf   = 10.0;

        for (int n = 0; n < 2; n++) {
            float secIdx = (n == 0) ? underIdx : overIdx;
            float centerAng = ringAngleOff + secIdx * sec6;
            vec2 fCenter = vec2(cos(centerAng), sin(centerAng)) * rRing;
            vec2 delta = p - fCenter;
            float distC = length(delta);

            if (distC > flowerScale * 1.18) continue;

            float flowerSpin = centerAng + (mod(ringId, 2.0) < 0.5 ? 1.0 : -1.0) * (u_time * 0.14 + bloom * 0.34);
            vec2 localP = rot2(-flowerSpin) * (delta / max(flowerScale, 0.002));

            vec3 fCol;
            float fAlpha;
            float fSdf;
            evalSpeciesFlower(species, localP, bloom, localAA, u_treble, u_bass, fCol, fAlpha, fSdf);

            // Subtle warm golden-magenta atmospheric bloom near the infinity core; razor-vivid color in foreground
            float depthWarm = smoothstep(2.2, 5.2, depthIdx);
            fCol = mix(fCol, fCol * vec3(1.06, 0.88, 1.04) + vec3(0.18, 0.06, 0.15), depthWarm * 0.36);

            // Backlit golden-magenta rim kiss from the infinity core along inner-facing petal silhouettes
            float innerFacing = smoothstep(0.45, -0.82, dot(normalize(delta + vec2(1e-5)), normalize(fCenter + vec2(1e-5))));
            float rimEdge = smoothstep(-0.12, -0.005, fSdf) * fAlpha;
            fCol += mix(vec3(1.00, 0.76, 0.28), vec3(1.00, 0.24, 0.76), 0.42) * rimEdge * innerFacing * (0.30 + u_drum * 0.32);

            // Soft contact shadow where OVER flower touches UNDER flower
            if (n == 1 && ringFlowerAlpha > 0.01) {
                float contactShadow = smoothstep(0.14, -0.01, fSdf) * (1.0 - fAlpha);
                ringFlowerCol *= mix(1.0, 0.38, contactShadow);
            }

            ringFlowerCol   = mix(ringFlowerCol, fCol, fAlpha);
            ringFlowerAlpha = clamp(ringFlowerAlpha + fAlpha * (1.0 - ringFlowerAlpha), 0.0, 1.0);
            ringFlowerSdf   = min(ringFlowerSdf, fSdf);
        }

        if (ringFlowerAlpha > 0.001 || ringFlowerSdf < 0.24) {
            // VISUAL CLARITY RULE: Crisp dark velvet occlusion halo behind every blooming flower
            // Keeps every petal silhouette razor-sharp against the gleaming kaleidoscope mirror walls!
            if (!overlay) {
                float occHalo = smoothstep(0.22, -0.02, ringFlowerSdf) * ringVis;
                col *= mix(1.0, 0.16, occHalo * 0.86);
            } else {
                float occCut = smoothstep(0.06, -0.01, ringFlowerSdf) * ringVis;
                col *= mix(1.0, 0.10, occCut);
                if (u_blendMode == 1 && ringFlowerAlpha > 0.4) {
                    float fPeak = max(ringFlowerCol.r, max(ringFlowerCol.g, ringFlowerCol.b));
                    if (fPeak < 0.29) {
                        ringFlowerCol += vec3(0.29 - fPeak) * vec3(0.95, 0.88, 1.0);
                    }
                }
            }

            col = mix(col, ringFlowerCol, ringFlowerAlpha * ringVis);
        }
    }

    // ========================================================================
    // 4. FLOATING GOLDEN POLLEN TRAILS STREAMING PAST THE CAMERA
    // ========================================================================
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float numStreams = (layer == 0) ? 32.0 : 52.0;
        float speed      = (layer == 0) ? 1.50 : 2.30;

        float pAng    = ang + fl * 0.41 + r * (0.30 - fl * 0.14);
        float sector  = floor((pAng / TAU + 0.5) * numStreams);
        float secFrac = fract((pAng / TAU + 0.5) * numStreams) - 0.5;
        float sRnd    = hash21(vec2(sector, fl * 47.0 + 11.0));

        if (sRnd > 0.28) {
            float logStream = -log(max(r, 0.02)) * 2.10 + u_audioTime * speed + u_time * 0.55 + sRnd * 14.0;
            float pId   = floor(logStream);
            float pFrac = fract(logStream);
            float pRnd  = hash21(vec2(sector, pId + fl * 83.0));

            if (pRnd > 0.52) {
                float angOff   = (fract(pRnd * 19.3) - 0.5) * 0.48;
                float trailLen = 0.26 + u_treble * 0.30 + u_bass * 0.14;

                // Soft glowing golden pollen orb head + crisp stardust wake streaming outward
                vec2 headRel = vec2((secFrac - angOff) * max(r * 2.1, 0.32), (pFrac - 0.10) * 1.35);
                float headDist = length(headRel);
                float headCore  = exp(-headDist * (34.0 - fl * 5.0));
                float headBokeh = exp(-headDist * (11.5 - fl * 1.5)) * 0.36;
                float tailMask  = smoothstep(0.08, 0.12, pFrac) * smoothstep(0.10 + trailLen, 0.10, pFrac);
                float tailWidth = 0.019 / max(r * 1.6, 0.30);
                float tailLine  = exp(-abs(secFrac - angOff) / max(tailWidth, 0.012)) * tailMask * 0.56;

                float twinkle   = 0.65 + 0.35 * sin(u_time * 10.5 + pRnd * 40.0);
                float radialVis = smoothstep(0.08, 0.22, r) * smoothstep(2.15, 1.15, r);

                vec3 pollenCol = mix(vec3(1.00, 0.78, 0.16), vec3(1.00, 0.95, 0.64), fract(pRnd * 11.7));
                pollenCol = mix(pollenCol, vec3(1.00, 0.40, 0.84), smoothstep(0.78, 1.0, fract(pRnd * 7.1)) * 0.38);
                float pollenScale = overlay ? 0.55 : 0.88;
                col += pollenCol * (headCore * 1.30 + headBokeh + tailLine) * twinkle * radialVis * pollenScale * (0.58 + u_treble * 0.92 + u_drum * 0.28);
            }
        }
    }

    if (!overlay) {
        float vig = smoothstep(2.60, 0.78, length(uv));
        col *= mix(0.76, 1.0, vig);
    }

    return floralTonemap(col);
}
