// Midnight Bloom Vortex — 12-Fold Nocturnal Crystal Mirror Kaleidoscope & Blooming Exotic Wreaths (OpenGL 4.1 GLSL)
// Features 3 alternating botanical species rushing from a glowing moonlight-ultraviolet infinity core:
//   Ring A: Moonflower (Ipomoea alba) — dramatic spiral untwisting from coiled jade-pearl pinwheel bud to 5-pointed star saucer
//   Ring B: King Protea (Protea cynaroides) — layered rose-pink, crimson & silver-frosted crown bracts around a stippled ivory-gold dome
//   Ring C: Colorful Black Bat Flower (Tacca chantrieri) — scalloped iridescent obsidian-violet bat wings, rippling rainbow-teal whiskers & ruby-gold heart florets
// Reacts to: u_time & u_audioTime (continuous forward vortex zoom & physical unfurling),
//            u_bass (tunnel breathing, bloom surge & whisker ripple),
//            u_mid (iridescent wing sheen, liquid aurora glass veins & prism dispersion),
//            u_treble (bioluminescent pollen sparks, floret glints & whisker tip shimmer),
//            u_drum (chromatic dodecagonal shockwave halos & infinity core flare),
//            u_spectrum[24] (24-band crystalline spectrum spears lining the 12 mirror walls)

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
        p = m * p * 2.04 + vec2(5.7, 3.1);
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
vec3 nocturnalTonemap(vec3 c) {
    float peak = max(c.r, max(c.g, c.b));
    if (peak <= 0.0001) return vec3(0.0);
    float mapped = peak / (1.0 + peak * 0.38);
    vec3 scaled = c * (mapped / peak);
    float hot = smoothstep(2.3, 5.5, peak);
    return clamp(mix(scaled, vec3(mapped), hot * 0.32), 0.0, 1.0);
}

// Signed distance & local UV (t along bract [0..1], vNorm across [-1..1]) for a sculpted pointed bract/petal
vec3 evalBract(vec2 q, float startX, float len, float halfW, float peakBias, float pinchExp, float ruffle) {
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
        float dv = max(abs(q.y) - hw * 0.20, 0.0);
        d = length(vec2(du, dv));
    }
    d = max(d, dEnds * 0.85);
    float vNorm = clamp(q.y / max(hw, 0.004), -1.4, 1.4);
    return vec3(d, t, vNorm);
}

// Single-sector radial fold
vec3 foldRadial(vec2 p, float count, float phase) {
    float a = atan(p.y, p.x) - phase;
    float r = length(p);
    float sec = TAU / count;
    float id = floor(a / sec + 0.5);
    float da = a - id * sec;
    return vec3(cos(da) * r, sin(da) * r, id);
}

// Seam-free parity-ordered petal/bract pair (count MUST be even)
void getBractPair(vec2 p, float count, float phase, float startX, float len, float halfW,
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

    bool id0IsEven = (mod(id0 + 1024.0, 2.0) < 0.5);
    float daU = id0IsEven ? da0 : da1;
    float daO = id0IsEven ? da1 : da0;

    vec2 qU = vec2(cos(daU) * r, sin(daU) * r);
    qU.y += curl * smoothstep(startX, startX + len, qU.x) * (qU.x - startX);
    eUnder = evalBract(qU, startX, len, halfW, peakBias, pinchExp, ruffle);

    vec2 qO = vec2(cos(daO) * r, sin(daO) * r);
    qO.y += curl * smoothstep(startX, startX + len, qO.x) * (qO.x - startX);
    eOver = evalBract(qO, startX, len, halfW, peakBias, pinchExp, ruffle);
}

// ============================================================================
// SPECIES 0: MOONFLOWER (Ipomoea alba) — DRAMATIC SPIRAL UNTWISTING!
// Tightly coiled jade-and-pearl spiral pinwheel bud near the infinity core,
// physically untwisting (twist = (1.0 - open) * 2.2) through a sweeping curved
// star-pinwheel mid-stage into a radiant pearlescent moon-white 5-pointed
// star-pleated saucer with glowing pale-emerald star ribs & warm golden-white heart!
// ============================================================================
void evalMoonflower(vec2 p, float bloom, float aa, float treble, float bass, float mid,
                    out vec3 outCol, out float outAlpha, out float outSdf) {
    float r   = length(p);
    float ang = atan(p.y, p.x);

    // Non-linear untwisting curve:
    //   inner rings -> tightly coiled jade-pearl pinwheel bud (twist ~ 2.2)
    //   mid rings   -> dramatic sweeping half-untwisted spiral star (twist ~ 1.1)
    //   foreground  -> fully unfurled 5-pointed pearlescent moon saucer (twist ~ 0.0)
    float open  = pow(clamp(smoothstep(0.12, 0.96, bloom), 0.0, 1.0), 2.35);
    float twist = (1.0 - open) * 2.2;

    float outerR = mix(0.48, 0.96, pow(clamp(smoothstep(0.04, 0.94, bloom), 0.0, 1.0), 0.78)) * (1.0 + bass * 0.04);

    vec3 col   = vec3(0.0);
    float alpha = 0.0;
    float sdf   = 10.0;

    // 1. Five Emerald-Jade Calyx Tips peeking subtly behind the star notches
    vec3 fCal = foldRadial(p, 5.0, PI / 5.0 - twist * 0.42);
    vec3 cal = evalBract(fCal.xy, 0.14 * outerR, 0.70 * outerR, 0.115 * mix(0.56, 1.0, open), 0.56, 0.80, 0.0);
    sdf = min(sdf, cal.x);
    float mCal = smoothstep(aa * 1.4, -aa * 1.4, cal.x);
    if (mCal > 0.001) {
        vec3 cLeaf = mix(vec3(0.05, 0.36, 0.25), vec3(0.28, 0.88, 0.58), smoothstep(0.08, 0.88, cal.y));
        cLeaf *= mix(1.0, 0.58, smoothstep(0.62, 1.0, abs(cal.z)));
        col = mix(col, cLeaf, mCal);
        alpha = max(alpha, mCal);
    }

    // 2. Spiraling Fused 5-Pointed Star-Pleated Corolla
    float rNorm = r / max(outerR, 0.05);
    float spiralAng = ang + twist * pow(clamp(rNorm, 0.0, 1.35), 0.80);

    float sec5  = TAU / 5.0;
    float da    = mod(spiralAng + sec5 * 0.5, sec5) - sec5 * 0.5;
    float uNorm = da / (sec5 * 0.5); // [-1, 1] across each star sector (0 = raised emerald star rib!)
    float a5    = abs(uNorm);

    // Sculpted silhouette: tight 5-blade pinwheel bud -> gracefully curved star -> radiant 5-pointed star saucer
    float budProf  = 0.48 + 0.52 * exp(-a5 * 2.45) + 0.08 * sin(uNorm * PI);
    float openProf = 0.80 + 0.22 * exp(-a5 * 3.9) + 0.068 * sin(a5 * PI) - 0.065 * pow(a5, 2.8);
    // Gentle silky ruffle along the broad saucer lobes between the 5 pointed star tips
    float rimWave  = 0.015 * sin(uNorm * PI * 4.0) * smoothstep(0.32, 0.95, open) * smoothstep(0.18, 0.86, a5);
    float corollaR = outerR * (mix(budProf, openProf, smoothstep(0.0, 0.88, open)) + rimWave);

    float twistGrad = 1.0 + twist * 0.56 * smoothstep(0.14, 1.0, rNorm);
    float dCor = (r - corollaR) / twistGrad;
    sdf = min(sdf, dCor);

    col *= mix(1.0, 0.34, smoothstep(0.06, -0.005, dCor) * alpha);

    float mCor = smoothstep(aa * 1.4, -aa * 1.4, dCor);
    if (mCor > 0.001) {
        float tR = clamp(r / max(corollaR, 0.01), 0.0, 1.0);

        // Radiant pearlescent moon-white saucer base (calibrated above 1.0 so tonemap keeps luminous moon-white!)
        vec3 warmGold  = vec3(1.26, 1.08, 0.52);
        vec3 moonPearl = vec3(1.34, 1.38, 1.42);
        vec3 opalCyan  = vec3(0.84, 1.24, 1.42);
        vec3 opalLav   = vec3(1.16, 1.06, 1.40);

        // Curved silky crepe pleats radiating outward from each of the 5 star ribs
        float silkVeins  = 0.5 + 0.5 * sin(a5 * 24.0 - tR * 5.2);
        float lobeBillow = sin(a5 * PI); // convex pillowy silk swell between consecutive star ribs

        vec3 pCol = mix(warmGold, moonPearl, smoothstep(0.07, 0.36, tR));
        float iridWave = 0.5 + 0.5 * sin(tR * 6.0 - a5 * 3.8 + mid * 2.2);
        vec3 iridTint = mix(opalCyan, opalLav, iridWave);
        pCol = mix(pCol, iridTint, smoothstep(0.38, 0.95, tR) * 0.24 + smoothstep(0.48, 0.95, a5) * 0.14);

        // Luminous sculpted 3D pillowy fold shading across each of the 5 broad pearlescent lobes
        float lobeShade = mix(0.88, 1.06, lobeBillow * smoothstep(0.14, 0.72, tR));
        pCol *= mix(1.0, lobeShade, open * 0.65);

        // 5 Iconic Sculpted Glowing Pale-Emerald Star Ribs (Plicae) — jade spiral blades when coiled,
        // translucent glowing celadon-emerald pleated star rays when open!
        float ribHalfW = mix(0.45, 0.20, open) * mix(1.22, 0.26, pow(tR, 0.80));
        float ribBody  = smoothstep(ribHalfW + 0.055, ribHalfW * 0.40, a5);
        float ribKeel  = exp(-pow(a5 / max(ribHalfW * 0.36, 0.014), 2.0));
        // Gentle cool moonlight-jade shadow bevel flanking each raised star rib for crisp 3D pleat relief
        float ribBevel = exp(-pow((a5 - ribHalfW * 1.12) / max(ribHalfW * 0.45, 0.02), 2.0)) * smoothstep(0.12, 0.78, tR);
        pCol = mix(pCol, pCol * vec3(0.80, 0.92, 0.90), ribBevel * 0.55);

        vec3 jadeDeep  = vec3(0.16, 0.96, 0.62);
        vec3 paleEmer  = vec3(0.48, 1.28, 0.86);
        vec3 mintPearl = vec3(0.92, 1.38, 1.12);
        vec3 ribCol = mix(mix(jadeDeep, paleEmer, smoothstep(0.05, 0.72, tR)),
                          mix(paleEmer, mintPearl, smoothstep(0.18, 0.88, tR)), open);
        ribCol = mix(ribCol, vec3(1.18, 1.44, 1.28) * (1.0 + treble * 0.18), ribKeel * 0.56);

        // Soft glowing pale-emerald diffusion from the 5 star ribs into the pearlescent white silk
        float ribHalo = exp(-a5 * mix(2.8, 5.0, open)) * smoothstep(0.04, 0.66, tR);
        pCol = mix(pCol, mix(pCol, paleEmer, 0.38), ribHalo * 0.56);
        pCol = mix(pCol, ribCol, ribBody * mix(0.95, 0.84, open));

        // Clean 3D helical tuck shading in bud & mid-untwisting stages (jade-emerald shadow crease, never muddy grey!)
        float foldTuck = smoothstep(0.06, 0.42, uNorm) * smoothstep(0.96, 0.52, uNorm);
        pCol = mix(pCol, pCol * vec3(0.62, 0.82, 0.78), foldTuck * (1.0 - open) * 0.72);
        float seamCrease = exp(-abs(uNorm - mix(0.46, 0.82, open)) * 18.0) * (1.0 - open * 0.92);
        pCol = mix(pCol, vec3(0.06, 0.42, 0.32), seamCrease * 0.78);

        // Trumpet-saucer depth lighting & silky fine pleat texture
        float cupShade = mix(0.86, 1.08, smoothstep(0.08, 0.50, tR))
                       * mix(1.04, 0.92, smoothstep(0.84, 1.0, tR))
                       * (0.95 + 0.07 * silkVeins);
        pCol *= cupShade;

        // Luminous moonlight rim glow tracing the 5-pointed star saucer edge
        float edgeRim = smoothstep(0.82, 0.99, tR) * (0.45 + 0.35 * open);
        pCol += mix(vec3(0.76, 0.98, 1.00), vec3(0.66, 1.00, 0.84), ribBody) * edgeRim * 0.38;

        col = mix(col, pCol, mCor);
        alpha = max(alpha, mCor);
    }

    // 3. Warm Golden-White Star Throat & Delicate Glowing Stamens
    float throatR = outerR * mix(0.18, 0.28, open);
    float throatStar = throatR * (1.0 + 0.30 * cos(spiralAng * 5.0));
    float throatGlow = smoothstep(throatStar * 1.48, 0.0, r) * alpha;
    col = mix(col, vec3(1.26, 1.08, 0.46) * (1.06 + bass * 0.16), throatGlow * (0.58 + 0.34 * open));

    float stamVis = smoothstep(0.26, 0.92, open);
    if (stamVis > 0.01) {
        vec3 fSt = foldRadial(p, 5.0, PI / 5.0 - twist * 0.25);
        float filLen = outerR * 0.22 * stamVis;
        float dFil = length(vec2(fSt.x - clamp(fSt.x, 0.03, filLen), fSt.y)) - 0.009;
        float dAnth = length((fSt.xy - vec2(filLen, 0.0)) * vec2(0.80, 1.45)) - 0.025 * stamVis;
        float mFil = smoothstep(aa * 1.4, -aa * 1.4, dFil) * stamVis;
        float mAnth = smoothstep(aa * 1.4, -aa * 1.4, dAnth) * stamVis;
        col = mix(col, vec3(0.98, 1.00, 0.88), mFil * 0.88);
        col = mix(col, vec3(1.00, 0.92, 0.46) * (1.20 + treble * 0.46), mAnth);
        alpha = max(alpha, mAnth);
    }

    float coreR = outerR * mix(0.088, 0.075, open) * (1.0 + 0.18 * cos(spiralAng * 5.0));
    float mCore = smoothstep(aa * 1.5, -aa * 1.5, r - coreR);
    col = mix(col, vec3(1.00, 0.98, 0.84) * (1.24 + bass * 0.22), mCore);
    alpha = max(alpha, mCore);

    outCol   = col;
    outAlpha = alpha;
    outSdf   = sdf;
}

// ============================================================================
// SPECIES 1: KING PROTEA (Protea cynaroides)
// Tight crimson-silver pointed crown bud flaring wide into layered tiers of
// sculpted rose-pink, magenta-crimson & silver-frosted pointed bracts around
// a radiant, stippled ivory-and-gold domed heart of silky florets!
// ============================================================================
vec3 shadeProteaBract(vec3 e, int tier, float treble) {
    float t  = e.y;
    float vn = abs(e.z);

    vec3 deepWine    = vec3(0.36, 0.012, 0.17);
    vec3 magCrim     = vec3(0.92, 0.06, 0.42);
    vec3 rosePink    = vec3(1.04, 0.38, 0.66);
    vec3 blushPink   = vec3(1.08, 0.72, 0.88);
    vec3 silverFrost = vec3(1.22, 1.18, 1.28);

    vec3 baseCol = (tier == 0) ? deepWine : ((tier == 1) ? vec3(0.52, 0.025, 0.26) : vec3(0.66, 0.04, 0.34));
    vec3 midCol  = (tier == 0) ? magCrim  : ((tier == 1) ? rosePink : blushPink);

    vec3 pCol = mix(baseCol, midCol, smoothstep(0.06, 0.62, t));
    pCol = mix(pCol, blushPink, smoothstep(0.56, 0.90, t) * (tier == 0 ? 0.34 : 0.58));

    // Fine velvety longitudinal striation fibers of a real King Protea bract
    float fibers = 0.5 + 0.5 * sin(e.z * 24.0 + t * 2.0);
    pCol *= (0.91 + 0.12 * fibers);

    // Sculpted central keel ridge
    float spine = exp(-vn * 7.0) * smoothstep(0.10, 0.85, t);
    pCol += vec3(0.28, 0.14, 0.24) * spine;

    // Signature King Protea SILVER-FROSTED silky velvety margins & frosted pointed tip!
    float frostEdge = max(smoothstep(0.64, 0.89, vn), smoothstep(0.72, 0.96, t) * 0.96);
    float ciliaFuzz = 0.84 + 0.16 * sin(t * 64.0 + e.z * 14.0);
    pCol = mix(pCol, silverFrost * (1.08 + treble * 0.24), frostEdge * 0.90 * ciliaFuzz);

    // Crisp 3D cupped bract relief shading
    float shade3D = mix(0.60, 1.14, smoothstep(0.02, 0.48, t))
                  * mix(1.06, 0.78, smoothstep(0.48, 0.95, vn) * (1.0 - frostEdge * 0.76));
    return pCol * shade3D;
}

void evalKingProtea(vec2 p, float bloom, float aa, float treble, float bass,
                    out vec3 outCol, out float outAlpha, out float outSdf) {
    float r   = length(p);
    float ang = atan(p.y, p.x);

    float openOut  = mix(0.40, 1.04, bloom);
    float openMid  = mix(0.34, 1.00, smoothstep(0.08, 0.94, bloom));
    float openIn   = mix(0.28, 0.94, smoothstep(0.16, 1.00, bloom));
    float domeOpen = smoothstep(0.08, 0.96, bloom);

    vec3 col   = vec3(0.0);
    float alpha = 0.0;
    float sdf   = 10.0;

    // 1. Outer Crown Tier: 12 Broad Sculpted Crimson-Rose & Silver-Frosted Pointed Bracts
    vec3 oU, oO;
    getBractPair(p, 12.0, 0.0, 0.11 * openOut, 0.84 * openOut,
                 0.205 * mix(0.56, 1.0, bloom), 0.52, 0.68, 0.014, 0.0, oU, oO);
    sdf = min(sdf, min(oU.x, oO.x));

    float covOU = smoothstep(aa * 1.4, -aa * 1.4, oU.x);
    if (covOU > 0.001) {
        vec3 cOU = shadeProteaBract(oU, 0, treble) * mix(1.0, 0.50, smoothstep(0.06, -0.005, oO.x));
        col = mix(col, cOU, covOU);
        alpha = max(alpha, covOU);
    }
    float covOO = smoothstep(aa * 1.4, -aa * 1.4, oO.x);
    if (covOO > 0.001) {
        col = mix(col, shadeProteaBract(oO, 0, treble), covOO);
        alpha = max(alpha, covOO);
    }

    // 2. Mid Crown Tier: 12 Lush Rose-Pink & Silver-Frosted Overlapping Pointed Bracts
    vec3 mU, mO;
    getBractPair(p, 12.0, PI / 12.0, 0.09 * openMid, 0.72 * openMid,
                 0.192 * mix(0.54, 1.0, bloom), 0.54, 0.66, 0.016, 0.0, mU, mO);
    float dMid = min(mU.x, mO.x);
    sdf = min(sdf, dMid);
    col *= mix(1.0, 0.28, smoothstep(0.075, -0.005, dMid) * alpha);

    float covMU = smoothstep(aa * 1.4, -aa * 1.4, mU.x);
    if (covMU > 0.001) {
        vec3 cMU = shadeProteaBract(mU, 1, treble) * mix(1.0, 0.52, smoothstep(0.06, -0.005, mO.x));
        col = mix(col, cMU, covMU);
        alpha = max(alpha, covMU);
    }
    float covMO = smoothstep(aa * 1.4, -aa * 1.4, mO.x);
    if (covMO > 0.001) {
        col = mix(col, shadeProteaBract(mO, 1, treble), covMO);
        alpha = max(alpha, covMO);
    }

    // 3. Inner Collar Bracts: 12 Sculpted Blush-Rose & Frosted-Silver Crown Scales cupping the dome
    vec3 iU, iO;
    getBractPair(p, 12.0, 0.0, 0.07 * openIn, 0.56 * openIn,
                 0.162 * mix(0.52, 1.0, bloom), 0.56, 0.68, 0.012, 0.0, iU, iO);
    float dIn = min(iU.x, iO.x);
    sdf = min(sdf, dIn);
    col *= mix(1.0, 0.30, smoothstep(0.065, -0.005, dIn) * alpha);

    float covIU = smoothstep(aa * 1.4, -aa * 1.4, iU.x);
    if (covIU > 0.001) {
        vec3 cIU = shadeProteaBract(iU, 2, treble) * mix(1.0, 0.54, smoothstep(0.055, -0.005, iO.x));
        col = mix(col, cIU, covIU);
        alpha = max(alpha, covIU);
    }
    float covIO = smoothstep(aa * 1.4, -aa * 1.4, iO.x);
    if (covIO > 0.001) {
        col = mix(col, shadeProteaBract(iO, 2, treble), covIO);
        alpha = max(alpha, covIO);
    }

    // 4. Radiant Stippled Ivory-and-Gold Domed Heart of Silky Florets!
    float domeR = mix(0.11, 0.39, pow(domeOpen, 0.94)) * (1.0 + bass * 0.05);
    col *= mix(1.0, 0.22, smoothstep(domeR + 0.085, domeR - 0.02, r) * alpha);

    // Velvety silky floret-tufted dome silhouette
    float silkTuft = 1.0 + 0.042 * sin(ang * 38.0) + 0.022 * cos(ang * 62.0 + 0.8);
    float dDome = r - domeR * silkTuft;
    sdf = min(sdf, dDome);
    float mDome = smoothstep(aa * 1.5, -aa * 1.5, dDome);

    if (mDome > 0.001) {
        float rn = clamp(r / max(domeR, 0.01), 0.0, 1.0);
        float zDome = sqrt(max(0.0, 1.0 - rn * rn * 0.92));

        // Dual counter-rotating Fibonacci spiral floret stipple lattice
        float logR = sqrt(rn) * 29.0;
        float sp1 = 0.5 + 0.5 * cos(ang * 21.0 + logR * 1.85);
        float sp2 = 0.5 + 0.5 * cos(ang * 34.0 - logR * 2.15);
        float stipple = pow(sp1 * sp2, 0.62);
        float silkHair = 0.5 + 0.5 * sin(ang * 76.0 + sin(rn * 12.0) * 1.2);

        vec3 honeyGold  = vec3(1.00, 0.78, 0.24);
        vec3 creamIvory = vec3(1.00, 0.97, 0.86);
        vec3 purePearl  = vec3(1.00, 0.99, 0.96);

        vec3 pitCol = mix(vec3(0.58, 0.20, 0.22), vec3(0.92, 0.64, 0.20), zDome);
        vec3 tipCol = mix(honeyGold, purePearl, smoothstep(0.80, 0.18, rn));
        vec3 dCol   = mix(pitCol, tipCol, 0.34 + 0.66 * stipple);

        // Soft frosted-blush & silky ivory fringe collar around the outer edge of the domed cushion
        float fringeZone = smoothstep(0.64, 0.97, rn);
        dCol = mix(dCol, mix(creamIvory, vec3(1.00, 0.84, 0.92), 0.38), fringeZone * (0.38 + 0.48 * silkHair));

        float pollenRing = exp(-pow((rn - 0.56) * 7.5, 2.0)) * stipple;
        dCol += vec3(1.00, 0.82, 0.28) * pollenRing * (0.34 + treble * 0.42);
        dCol += purePearl * pow(zDome, 3.0) * (0.30 + bass * 0.18 + treble * 0.20);
        dCol *= mix(0.64, 1.15, zDome);

        col = mix(col, dCol, mDome);
        alpha = max(alpha, mDome);
    }

    outCol   = col;
    outAlpha = alpha;
    outSdf   = sdf;
}

// ============================================================================
// SPECIES 2: COLORFUL BLACK BAT FLOWER (Tacca chantrieri — "with some color"!)
// Lush scalloped velvet obsidian-violet bat-wing bracts rimmed in glowing
// electric orchid-magenta & luminous cyan-violet iridescence, tall dorsal hood
// bracts, gracefully rippling violet-to-turquoise-to-gold whiskers cascading
// freely outward & inward on u_bass & u_mid, and glowing ruby-gold heart stars!
// ============================================================================
void evalBatWing(vec2 qw, float wLen, float wSpanY, out float dWing, out float tOut, out float vSigned, out float edgeDist) {
    float t = clamp(qw.x / max(wLen, 1e-4), 0.0, 1.0);
    tOut = t;

    // Sweeping upper bat-wing leading edge arching gracefully out to a crisp pointed wingtip
    float topEnv = pow(max(sin(t * PI * 0.86 + 0.14), 0.0), 0.66);
    float topY = wSpanY * (0.12 + 0.88 * topEnv) * (1.0 - 0.24 * smoothstep(0.76, 1.0, t));

    // Iconic 3-arch scalloped bat-wing lower trailing edge with sculpted gothic-botanical cusps
    float botEnv = pow(max(sin(t * PI), 0.0), 0.72);
    float scPhase = fract(t * 3.0);
    float scArch  = pow(max(sin(scPhase * PI), 0.0), 0.76) * smoothstep(0.05, 0.22, t) * smoothstep(0.99, 0.82, t);
    float botY = -wSpanY * (0.10 + 0.74 * botEnv) + wSpanY * 0.34 * scArch;

    float midY  = 0.5 * (topY + botY);
    float halfH = max(0.5 * (topY - botY), 0.002);
    vSigned = clamp((qw.y - midY) / halfH, -1.5, 1.5);

    float dY = abs(qw.y - midY) - halfH;
    float dX = max(-qw.x, qw.x - wLen);

    if (qw.x >= 0.0 && qw.x <= wLen) {
        dWing = dY;
    } else {
        float dx = (qw.x < 0.0) ? -qw.x : (qw.x - wLen);
        float dy = max(abs(qw.y - midY) - halfH * 0.25, 0.0);
        dWing = length(vec2(dx, dy));
    }
    dWing = max(dWing, dX * 0.85);

    float marginX = min(t, 1.0 - t) * 2.2;
    float marginY = 1.0 - abs(vSigned);
    edgeDist = min(marginY, marginX);
}

void evalBatFlower(vec2 p, float bloom, float aa, float treble, float bass, float mid,
                   out vec3 outCol, out float outAlpha, out float outSdf) {
    float r = length(p);
    // Bilateral symmetry across Y axis:
    //   +y = tall sculpted dorsal hood bracts ("bat ears", radially outward!)
    //   +-x = wide sweeping scalloped bat wings (tangential around the wreath!)
    //   -y = long flowing iridescent whiskers cascading cleanly into the crystal tunnel!
    vec2 mp = vec2(abs(p.x), p.y);

    float open      = clamp(smoothstep(0.04, 0.96, bloom), 0.0, 1.0);
    float wingOpen  = mix(0.46, 1.04, pow(open, 0.85)) * (1.0 + bass * 0.04);
    float whiskOpen = smoothstep(0.08, 0.92, bloom);

    vec3 col   = vec3(0.0);
    float alpha = 0.0;
    float sdf   = 10.0;

    // 1. Two Tall Sculpted Dorsal Hood Bracts ("Bat Ears" rising proudly behind the wings!)
    float hoodSpread = mix(0.22, 0.52, open);
    vec2 hoodDir  = vec2(sin(hoodSpread), cos(hoodSpread));
    vec2 hoodPerp = vec2(-hoodDir.y, hoodDir.x);
    vec2 hRel     = mp - vec2(0.02, 0.02);
    vec2 qHood    = vec2(dot(hRel, hoodDir), dot(hRel, hoodPerp));
    vec3 hood     = evalBract(qHood, 0.02, 0.82 * wingOpen, 0.255 * mix(0.55, 1.0, open), 0.46, 0.66, 0.042);
    sdf = min(sdf, hood.x);

    float mHood = smoothstep(aa * 1.4, -aa * 1.4, hood.x);
    if (mHood > 0.001) {
        float t  = hood.y;
        float vn = abs(hood.z);
        vec3 obsViolet = vec3(0.09, 0.018, 0.24);
        vec3 royalInd  = vec3(0.22, 0.06, 0.48);
        vec3 cyanIrid  = vec3(0.08, 0.92, 1.00);
        vec3 orchidMag = vec3(1.00, 0.16, 0.84);

        float ribPattern = pow(0.5 + 0.5 * cos(hood.z * 16.0 - t * 4.5), 1.8);
        float sheenBand  = exp(-pow((t - 0.54 - sin(mid * 2.0) * 0.10) * 3.6, 2.0));

        vec3 hCol = mix(obsViolet, royalInd, smoothstep(0.10, 0.85, t));
        hCol += mix(cyanIrid, orchidMag, smoothstep(0.15, 0.88, t)) * ribPattern * (0.30 + mid * 0.24);
        hCol += cyanIrid * sheenBand * (0.28 + mid * 0.24);
        hCol += mix(orchidMag, cyanIrid, 0.68) * exp(-vn * 8.0) * smoothstep(0.05, 0.92, t) * 0.34;

        float hoodRim = smoothstep(0.76, 0.97, max(vn, smoothstep(0.80, 0.99, t)));
        vec3 rimCol = mix(cyanIrid, orchidMag, smoothstep(0.25, 0.85, t));
        hCol = mix(hCol, rimCol * (1.18 + treble * 0.30), hoodRim * 0.90);
        hCol *= mix(0.68, 1.12, smoothstep(0.04, 0.55, t));

        col = mix(col, hCol, mHood);
        alpha = max(alpha, mHood);
    }

    // 2. Lower Sculpted Velvet Skirt Bracts cradling the whisker fountain
    vec2 skDir  = vec2(sin(0.42), -cos(0.42));
    vec2 skPerp = vec2(-skDir.y, skDir.x);
    vec2 qSk    = vec2(dot(mp - vec2(0.02, -0.02), skDir), dot(mp - vec2(0.02, -0.02), skPerp));
    vec3 sk     = evalBract(qSk, 0.02, 0.38 * wingOpen, 0.135 * mix(0.55, 1.0, open), 0.56, 0.74, 0.03);
    sdf = min(sdf, sk.x);
    float mSk = smoothstep(aa * 1.4, -aa * 1.4, sk.x);
    if (mSk > 0.001) {
        vec3 skCol = mix(vec3(0.10, 0.02, 0.22), vec3(0.48, 0.08, 0.60), smoothstep(0.15, 0.92, sk.y));
        skCol += vec3(0.95, 0.20, 0.84) * smoothstep(0.76, 0.98, abs(sk.z)) * 0.68;
        col = mix(col, skCol, mSk);
        alpha = max(alpha, mSk);
    }

    // 3. Sweeping Scalloped Velvet Obsidian-Violet Bat-Wing Bracts!
    float wingTilt = mix(0.64, 0.08, smoothstep(0.0, 0.88, open));
    vec2 wingOrigin = vec2(0.04, 0.02);
    // Explicit right-handed rotation so wingTilt tilts the wingtips gracefully UPWARD (+y)
    float ct = cos(wingTilt), st = sin(wingTilt);
    vec2 wRel = mp - wingOrigin;
    vec2 qw = vec2(ct * wRel.x + st * wRel.y, -st * wRel.x + ct * wRel.y);

    float wLen   = 0.92 * wingOpen;
    float wSpanY = 0.43 * mix(0.52, 1.02, open);
    float dWing, wT, wV, wEdge;
    evalBatWing(qw, wLen, wSpanY, dWing, wT, wV, wEdge);
    sdf = min(sdf, dWing);

    col *= mix(1.0, 0.28, smoothstep(0.07, -0.005, dWing) * alpha);

    float mWing = smoothstep(aa * 1.4, -aa * 1.4, dWing);
    if (mWing > 0.001) {
        // Fanning corrugated bat-wing ribs radiating from the wing shoulder
        float fanAng = atan(qw.y, qw.x + 0.16);
        float ribs   = pow(0.5 + 0.5 * cos(fanAng * 18.0 - wT * 2.8), 2.1);
        float fineV  = 0.5 + 0.5 * sin(wT * 26.0 + fanAng * 6.0);

        // Deep luxurious velvet obsidian-violet valleys + vivid electric orchid-magenta & luminous cyan-violet iridescence!
        vec3 velvetObs  = vec3(0.085, 0.014, 0.20);
        vec3 royalPlum  = vec3(0.26, 0.035, 0.48);
        vec3 elecOrchid = vec3(1.00, 0.14, 0.84);
        vec3 lumCyan    = vec3(0.08, 0.94, 1.00);
        vec3 violetGlow = vec3(0.58, 0.20, 1.00);

        float iridShift = sin(wT * 4.4 - wV * 2.5 + mid * 2.4 + 0.6);
        vec3 iridHue = mix(elecOrchid, lumCyan, smoothstep(-0.62, 0.62, iridShift));
        iridHue = mix(iridHue, violetGlow, 0.20);

        vec3 wCol = mix(velvetObs, royalPlum, smoothstep(0.08, 0.74, wT) * 0.76);
        // Illuminated corrugated bat-wing ribs catching vibrant iridescent sheen
        wCol += iridHue * ribs * (0.48 + mid * 0.32) * smoothstep(0.06, 0.44, wT);
        // Silky iridescent Morpho-velvet highlight band sweeping across the wing
        float velvetSheen = exp(-pow((wV - 0.15) * 2.2, 2.0)) * smoothstep(0.14, 0.86, wT);
        wCol += mix(elecOrchid, lumCyan, smoothstep(0.20, 0.86, wT)) * velvetSheen * (0.34 + mid * 0.28);
        wCol *= (0.91 + 0.11 * fineV);

        // Razor-crisp glowing scalloped wing margin (electric orchid-magenta & luminous cyan-violet!)
        float rimBand = smoothstep(0.26, 0.0, wEdge);
        float rimCore = smoothstep(0.11, 0.0, wEdge);
        vec3 edgeGlowCol = mix(elecOrchid, lumCyan, smoothstep(0.15, 0.85, 0.5 + 0.5 * sin(wT * 5.2 + wV * 2.4)));
        wCol = mix(wCol, edgeGlowCol * (1.16 + treble * 0.28), rimBand * 0.54);
        wCol = mix(wCol, mix(edgeGlowCol, vec3(1.0, 0.88, 1.0), 0.26) * (1.28 + treble * 0.34), rimCore * 0.88);

        wCol *= mix(0.62, 1.12, smoothstep(0.04, 0.48, wT));

        col = mix(col, wCol, mWing);
        alpha = max(alpha, mWing);
    }

    // 4. Gracefully Flowing Iridescent Violet-to-Turquoise-to-Gold Whiskers (14 sinuous bracteoles!)
    // ZERO hard clip boxes and ZERO bulky halo shadow artifacts: whiskers stay strictly gossamer-crisp!
    if (whiskOpen > 0.01 && r < 1.32) {
        vec3 wAccumCol = vec3(0.0);
        float wAccumA  = 0.0;
        float wMinD    = 10.0;

        // 7 mirrored pairs = 14 long graceful cascading whiskers!
        for (int i = 0; i < 7; i++) {
            float fi = float(i);
            float uI = fi / 6.0; // 0 (inner central cascade) .. 1 (wide sweeping wing-flank streamers)

            // Launch direction fanning smoothly from downward (-y) outward toward wide graceful arcs
            float spread = (0.09 + uI * 1.18) * mix(0.45, 1.0, open);
            vec2 dir  = vec2(sin(spread), -cos(spread));
            vec2 perp = vec2(cos(spread),  sin(spread));

            float wCurveLen = mix(0.38, mix(0.98, 0.82, uI) + 0.07 * sin(fi * 2.1), whiskOpen) * (1.0 + bass * 0.06);
            vec2 wOrigin = vec2(0.022 + fi * 0.011, -0.02 - fi * 0.004);
            vec2 rel = mp - wOrigin;

            float wx = dot(rel, dir);
            float wy = dot(rel, perp);
            float wt = clamp(wx / max(wCurveLen, 0.05), 0.0, 1.0);

            // Graceful outward sweep for inner whiskers + gentle drooping arc for outer whiskers
            float sweepArch  = mix(0.10, -0.13, uI) * wt * wt;
            float bassRipple = (0.048 + bass * 0.040) * sin(wt * 6.8 - u_time * 2.6 + fi * 1.15) * smoothstep(0.04, 0.34, wt);
            float midFlutter = (0.022 + mid * 0.028) * sin(wt * 12.5 + u_audioTime * 2.2 - fi * 1.8) * smoothstep(0.18, 0.72, wt);
            float curveY = sweepArch + bassRipple + midFlutter;

            // Delicate tapering silk filament with smooth feathering at the luminous gold tip
            float thick = mix(0.013, 0.0048, pow(wt, 1.10)) * mix(0.65, 1.0, whiskOpen);
            float dLine = abs(wy - curveY) - thick;
            float dEnds = max(-wx, wx - wCurveLen);
            float dSeg  = (wx >= 0.0 && wx <= wCurveLen) ? dLine : length(vec2(max(dEnds, 0.0), max(dLine, 0.0)));

            wMinD = min(wMinD, dSeg);
            float tipFade = smoothstep(1.0, 0.90, wt);
            float mW = smoothstep(aa * 1.45, -aa * 1.45, dSeg) * whiskOpen * (0.35 + 0.65 * tipFade);
            if (mW > 0.001) {
                // Iconic iridescent whisker gradient: luminous violet-orchid -> electric turquoise -> shimmering moon-gold tip!
                vec3 wViolet = vec3(0.92, 0.28, 1.08);
                vec3 wTurq   = vec3(0.08, 1.08, 1.04);
                vec3 wGold   = vec3(1.18, 0.96, 0.30);

                vec3 wc = mix(wViolet, wTurq, smoothstep(0.14, 0.56, wt));
                wc = mix(wc, wGold, smoothstep(0.58, 0.94, wt));
                wc *= (1.12 + treble * 0.45 * smoothstep(0.38, 1.0, wt));

                wAccumCol = mix(wAccumCol, wc, mW);
                wAccumA   = max(wAccumA, mW);
            }
        }

        // Keep outSdf strictly on solid bat body so whiskers never cast giant dark fog halos onto behind-rings!
        col *= mix(1.0, 0.26, smoothstep(0.024, -0.002, wMinD) * (1.0 - wAccumA) * alpha);
        col = mix(col, wAccumCol, wAccumA);
        alpha = max(alpha, wAccumA);
    }

    // 5. Glowing Ruby-Gold Bell-Floret Stars nestled in the Heart!
    float heartR = 0.26 * mix(0.42, 1.0, open);
    col = mix(col, vec3(0.09, 0.01, 0.16), smoothstep(heartR * 1.15, heartR * 0.25, r) * 0.72 * alpha);

    float floretScale = mix(0.45, 1.0, open);
    for (int f = 0; f < 5; f++) {
        vec2 fPos;
        float fSize;
        if (f == 0)      { fPos = vec2( 0.000,  0.012); fSize = 0.110 * floretScale; }
        else if (f == 1) { fPos = vec2(-0.116, -0.032); fSize = 0.088 * floretScale; }
        else if (f == 2) { fPos = vec2( 0.116, -0.032); fSize = 0.088 * floretScale; }
        else if (f == 3) { fPos = vec2(-0.088,  0.098); fSize = 0.084 * floretScale; }
        else             { fPos = vec2( 0.088,  0.098); fSize = 0.084 * floretScale; }

        vec2 fp = p - fPos;
        float fr = length(fp);
        if (fr > fSize * 1.45) continue;

        float fa = atan(fp.y, fp.x) + float(f) * 0.45;
        float starR = fSize * (0.70 + 0.34 * pow(0.5 + 0.5 * cos(fa * 6.0), 1.35));
        float dFl = fr - starR;
        sdf = min(sdf, dFl);
        float mFl = smoothstep(aa * 1.45, -aa * 1.45, dFl);

        if (mFl > 0.001) {
            float fn = clamp(fr / max(starR, 0.005), 0.0, 1.0);
            vec3 deepRuby  = vec3(0.76, 0.02, 0.24);
            vec3 brightRub = vec3(1.00, 0.14, 0.48);
            vec3 moltGold  = vec3(1.00, 0.86, 0.24);
            vec3 starWhite = vec3(1.00, 0.98, 0.78);

            vec3 fCol = mix(moltGold, brightRub, smoothstep(0.18, 0.62, fn));
            fCol = mix(fCol, deepRuby, smoothstep(0.68, 0.98, fn) * 0.45);
            fCol = mix(fCol, moltGold * 1.20, smoothstep(0.80, 0.98, fn) * 0.65);
            fCol = mix(fCol, starWhite * (1.24 + treble * 0.52), smoothstep(0.36, 0.06, fn));

            col = mix(col, fCol, mFl);
            alpha = max(alpha, mFl);
        }
    }

    outCol   = col;
    outAlpha = alpha;
    outSdf   = sdf;
}

void evalSpeciesFlower(int species, vec2 localP, float bloom, float aa, float treble, float bass, float mid,
                       out vec3 col, out float alpha, out float sdf) {
    if (species == 0) {
        evalMoonflower(localP, bloom, aa, treble, bass, mid, col, alpha, sdf);
    } else if (species == 1) {
        evalKingProtea(localP, bloom, aa, treble, bass, col, alpha, sdf);
    } else {
        evalBatFlower(localP, bloom, aa, treble, bass, mid, col, alpha, sdf);
    }
}

vec3 speciesTint(int species) {
    if (species == 0) return vec3(0.56, 0.98, 0.80); // Moonflower Moonlight-Emerald
    if (species == 1) return vec3(1.00, 0.34, 0.66); // King Protea Rose-Crimson
    return vec3(0.28, 0.84, 1.00);                   // Bat Flower Iridescent Cyan-Violet
}

// ============================================================================
// MAIN RENDER: 12-FOLD NOCTURNAL CRYSTAL MIRROR CHAMBER + BLOOMING WREATHS
// ============================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / (0.5 * u_resolution.y);
    bool overlay = (u_blendMode != 0);

    // Subtle bass-breathing FOV zoom & graceful nocturnal vortex roll
    float breath  = 1.0 - u_bass * 0.050 - u_drum * 0.022;
    float camRoll = u_time * 0.060 + u_audioTime * 0.022;
    vec2 p = rot2(camRoll) * (uv * breath);

    float r     = length(p);
    float ang   = atan(p.y, p.x);
    float ang01 = fract(ang / TAU + 0.5);

    // Synchronized forward zoom coordinate (12 mirror bays & 3 alternating species wreaths in lockstep!)
    float travel  = u_audioTime * 0.36 + u_time * 0.12;
    float zRatio  = 1.80;
    float logStep = log(zRatio);

    // ========================================================================
    // 1. TRUE 12-FOLD NOCTURNAL CRYSTAL MIRROR CHAMBER (BACKGROUND)
    // ========================================================================
    float sec12    = TAU / 12.0;
    float facAng   = mod(ang + sec12 * 0.5, sec12) - sec12 * 0.5;
    float facNorm  = facAng / (sec12 * 0.5); // [-1, 1] across each flat crystal mirror panel
    float prismR   = r * cos(facAng);        // Exact perpendicular distance to 12-sided flat prism wall
    float curDepth = -log(max(prismR, 0.006)) / logStep;
    float logDepth = curDepth + travel;

    // 24-band radial spectrum lookup around the 12 mirror walls (2 EQ bands per mirror panel)
    float bandF      = ang01 * 24.0;
    int bandIdx      = int(clamp(floor(bandF), 0.0, 23.0));
    float bandFrac   = fract(bandF);
    float specVal    = u_spectrum[bandIdx];
    float specSmooth = sampleSpec(ang01);

    // Pure black void in overlay mode; deep midnight amethyst / emerald-teal / obsidian-indigo crystal walls standalone
    vec3 col = vec3(0.0);

    float bayFrac   = fract(logDepth);
    float bayId     = floor(logDepth);
    int wallSpecies = int(mod(bayId + 300.0, 3.0));
    int nextSpecies = int(mod(bayId + 301.0, 3.0));
    vec3 wallTint   = mix(speciesTint(wallSpecies), speciesTint(nextSpecies), smoothstep(0.30, 0.85, bayFrac));

    // Domain-warped nocturnal aurora-silk veins inside the 12-fold mirror panels
    vec2 mirrorUV = vec2(abs(facNorm) * 2.1, logDepth * 0.82 - u_audioTime * 0.28);
    vec2 qWarp = vec2(
        fbm2(mirrorUV + vec2(u_time * 0.09, -u_audioTime * 0.13)),
        fbm2(mirrorUV + vec2(-u_time * 0.11 + 4.1, u_audioTime * 0.12 + 2.3))
    );
    float veinField   = fbm2(mirrorUV * 1.40 + qWarp * (1.30 + u_mid * 0.78));
    float auroraVeins = pow(1.0 - abs(veinField * 2.0 - 1.0), 7.6);
    float fineSilk    = pow(1.0 - abs(fbm2(mirrorUV * 3.0 + qWarp * 2.0) * 2.0 - 1.0), 9.5);

    float wallMask = smoothstep(0.055, 0.18, r);

    if (!overlay) {
        // Fresh nocturnal jewel chamber palette: Midnight Amethyst, Emerald-Teal & Obsidian-Indigo
        float jewelWave  = sin(logDepth * 1.25 + abs(facNorm) * 2.1);
        vec3 midnightAme = vec3(0.040, 0.011, 0.084);
        vec3 emeraldTeal = vec3(0.007, 0.048, 0.058);
        vec3 obsidianInd = vec3(0.011, 0.015, 0.068);

        vec3 wallBase = mix(obsidianInd, midnightAme, 0.5 + 0.5 * jewelWave);
        wallBase = mix(wallBase, emeraldTeal, smoothstep(0.20, 0.90, abs(facNorm)) * 0.64);

        // Cathedral-chevron beveled crystal facets catching moonlit gold-prism sheen
        float chevCut    = abs(abs(facNorm) * 0.82 + fract(logDepth + u_time * 0.04) - 0.92);
        float facetPlane = smoothstep(0.42, 0.04, chevCut) * (0.35 + 0.65 * abs(facNorm));
        float glassSheen = pow(1.0 - abs(facNorm), 3.2) * 0.44 + pow(abs(facNorm), 4.2) * 0.74;
        col += wallBase;
        col += mix(wallTint, vec3(1.00, 0.88, 0.56), 0.32) * (facetPlane * 0.115 + glassSheen * 0.095) * (0.74 + u_mid * 0.46) * wallMask;

        // Soft optical reflections of the 3 blooming nocturnal species bouncing off the 12 mirrors
        float reflLobe = exp(-pow((bayFrac - 0.5) * 3.0, 2.0)) * (0.55 + 0.45 * cos(facNorm * PI));
        col += wallTint * reflLobe * (0.12 + specSmooth * 0.09) * wallMask;

        // Nocturnal aurora veins (emerald-teal -> amethyst-orchid -> moonlit gold)
        vec3 veinCol = mix(vec3(0.04, 0.86, 0.76), vec3(0.68, 0.18, 1.00), smoothstep(0.22, 0.78, qWarp.x));
        veinCol = mix(veinCol, vec3(1.00, 0.86, 0.42), smoothstep(0.64, 1.0, auroraVeins));
        col += veinCol * auroraVeins * 0.54 * (0.52 + u_mid * 0.70) * wallMask;
        col += mix(vec3(0.32, 0.96, 0.88), vec3(1.00, 0.82, 0.48), qWarp.y) * fineSilk * 0.28 * (0.45 + u_treble * 0.60) * wallMask;
    }

    // Chromatic Moonlit-Gold & Ultraviolet Crystal Prism Edges
    float disp = 0.034 + u_mid * 0.020 + u_drum * 0.022;
    float seamSharp = overlay ? 72.0 : 44.0;
    float seamGld = exp(-abs(abs(facNorm) - (1.0 - disp * 1.4)) * seamSharp);
    float seamEmr = exp(-abs(abs(facNorm) - (1.0 - disp * 0.35)) * (seamSharp + 6.0));
    float seamVio = exp(-abs(abs(facNorm) - 1.0) * (seamSharp + 4.0));
    vec3 longPrism = vec3(1.00, 0.86, 0.44) * seamGld * 0.88
                   + vec3(0.18, 0.94, 0.82) * seamEmr * 0.70
                   + vec3(0.64, 0.28, 1.00) * seamVio * 0.96;

    // Transverse dodecagonal beveled crystal bay rings
    float baySharp = overlay ? 68.0 : 42.0;
    float bayA = exp(-abs(fract(logDepth + disp * 0.58) - 0.5) * baySharp);
    float bayB = exp(-abs(fract(logDepth) - 0.5) * (baySharp + 6.0));
    float bayC = exp(-abs(fract(logDepth - disp * 0.58) - 0.5) * baySharp);
    vec3 ringPrism = vec3(1.00, 0.86, 0.50) * bayA * 0.78
                   + vec3(0.24, 0.94, 0.88) * bayB * 0.68
                   + vec3(0.74, 0.26, 1.00) * bayC * 0.84;

    // Nested Gothic-Chevron Crystal Cross-Facets inside each mirror panel
    float cutPhase = fract(logDepth + sin(u_time * 0.22) * 0.06);
    float chev1 = abs(abs(facNorm) * 0.88 - cutPhase);
    float chev2 = abs(abs(facNorm) * 0.88 - (1.0 - cutPhase));
    float chevMin = min(chev1, chev2);
    vec3 chevPrism = vec3(1.00, 0.86, 0.48) * exp(-abs(chevMin - disp * 0.38) * 46.0)
                   + vec3(0.14, 0.94, 0.88) * exp(-chevMin * 48.0)
                   + vec3(0.68, 0.26, 1.00) * exp(-abs(chevMin + disp * 0.38) * 46.0);

    float prismStrength = (overlay ? 0.26 : 0.86) * (0.74 + u_treble * 0.42 + u_bass * 0.20) * wallMask;
    col += longPrism * 0.62 * prismStrength;
    col += ringPrism * mix(vec3(0.86, 0.90, 1.0), wallTint, 0.40) * 0.52 * prismStrength;
    if (!overlay) {
        col += chevPrism * 0.40 * prismStrength;
    }

    // 24-Band Radial Spectrum Crystal Ribs (u_spectrum[24])
    float eqGap = smoothstep(0.18, 0.28, bandFrac) * smoothstep(0.82, 0.72, bandFrac);
    float eqBay = abs(bayFrac - 0.5) * 2.0;
    float eqLen = 0.08 + specVal * 0.64;
    float eqSeg = smoothstep(0.24, 0.36, fract(eqBay * 7.0));
    float eqBar = smoothstep(eqLen + 0.025, eqLen - 0.025, eqBay) * eqGap * (0.25 + 0.75 * eqSeg);
    float eqTip = exp(-abs(eqBay - eqLen) * 44.0) * eqGap;
    float bandU = float(bandIdx) / 23.0;
    vec3 eqCol = mix(vec3(0.06, 0.94, 0.84), vec3(0.56, 0.22, 1.00), smoothstep(0.0, 0.46, bandU));
    eqCol = mix(eqCol, vec3(1.00, 0.24, 0.72), smoothstep(0.42, 0.78, bandU));
    eqCol = mix(eqCol, vec3(1.00, 0.88, 0.42), smoothstep(0.74, 1.0, bandU) * 0.78 + smoothstep(0.72, 1.0, specVal) * 0.34);
    if (!overlay) {
        col += eqCol * (eqBar * 0.42 + eqTip * 0.98) * wallMask * (0.66 + specVal * 0.58);
    } else {
        col += eqCol * eqTip * 0.36 * wallMask * (0.58 + specVal * 0.48);
    }

    // Chromatic Drum Shockwave Halos sweeping down the 12-sided midnight crystal chamber (u_drum)
    float swPhase = fract(u_audioTime * 0.46 + u_beatCount * 0.16);
    float sw1Pos  = 4.6 - swPhase * 4.6;
    float sw2Pos  = 4.6 - fract(swPhase + 0.5) * 4.6;
    float sw1Env  = smoothstep(4.5, 3.6, sw1Pos) * smoothstep(-0.15, 0.65, sw1Pos);
    float sw2Env  = smoothstep(4.5, 3.6, sw2Pos) * smoothstep(-0.15, 0.65, sw2Pos);
    float swSharp = overlay ? 10.5 : 8.4;
    float sw1UV   = exp(-abs(curDepth - sw1Pos) * swSharp) * sw1Env;
    float sw2UV   = exp(-abs(curDepth - sw2Pos) * swSharp) * sw2Env;
    float sw1Teal = exp(-abs(curDepth - (sw1Pos + 0.082)) * (swSharp + 0.6)) * sw1Env;
    float sw2Teal = exp(-abs(curDepth - (sw2Pos + 0.082)) * (swSharp + 0.6)) * sw2Env;
    float sw1Gold = exp(-abs(curDepth - (sw1Pos - 0.065)) * (swSharp + 1.4)) * sw1Env;
    float sw2Gold = exp(-abs(curDepth - (sw2Pos - 0.065)) * (swSharp + 1.4)) * sw2Env;
    vec3 swCol = vec3(0.76, 0.22, 1.00) * (sw1UV + sw2UV) * 0.86
               + vec3(0.08, 0.96, 0.88) * (sw1Teal + sw2Teal) * 0.74
               + vec3(1.00, 0.86, 0.42) * (sw1Gold + sw2Gold) * 0.74;
    col += swCol * (overlay ? 0.30 : 0.84) * (0.28 + u_drum * 1.08) * (0.72 + 0.28 * cos(facAng * 12.0));

    // ========================================================================
    // 2. LUMINOUS MOONLIGHT-GOLD & ULTRAVIOLET INFINITY CORE (TIGHT & JEWEL-CRISP)
    // ========================================================================
    float corePulse = 1.0 + u_bass * 0.14 + u_drum * 0.20;
    float coreRays  = pow(0.5 + 0.5 * cos(ang * 12.0 - u_time * 0.80), 9.0) * exp(-r * 9.4);
    float coreHalo  = exp(-r * (11.8 / corePulse));
    float corePin   = exp(-r * (31.0 / corePulse));
    float coreRing1 = exp(-abs(r - (0.078 * corePulse)) * 84.0);
    float coreRing2 = exp(-abs(r - (0.118 * corePulse)) * 72.0) * (0.55 + 0.45 * cos(ang * 12.0));

    vec3 coreAura = vec3(0.54, 0.14, 1.00) * coreHalo * (overlay ? 0.26 : 0.74)
                  + vec3(1.00, 0.86, 0.42) * (corePin * 1.34 + coreRays * (overlay ? 0.38 : 0.68 + u_drum * 0.52))
                  + vec3(1.00, 0.98, 0.90) * pow(corePin, 2.2) * (0.88 + u_drum * 0.68)
                  + vec3(0.84, 0.62, 1.00) * coreRing1 * (0.72 + u_drum * 0.62)
                  + vec3(0.24, 0.98, 0.86) * coreRing2 * (overlay ? 0.22 : 0.40 + u_treble * 0.44);
    col += coreAura;

    // ========================================================================
    // 3. BACK-TO-FRONT DEPTH RINGS OF 3 ALTERNATING NOCTURNAL SPECIES
    // ========================================================================
    float ringBase = floor(travel);
    float fracT    = fract(travel);
    float R0       = 2.12;
    float sec6     = TAU / 6.0;

    for (int k = 5; k >= 0; k--) {
        float depthIdx = float(k) + (1.0 - fracT); // 0.0 (exiting corners) .. 6.0 (emerging from core)
        float ringId   = ringBase + float(k);
        int species    = int(mod(ringId + 300.0, 3.0));

        // Perspective ring radius in screen space
        float rRing = R0 * pow(zRatio, -depthIdx);

        // Pronounced physical unfurling from tightly coiled core buds -> wide lush foreground blooms
        float bloomRaw = smoothstep(4.55, 1.15, depthIdx);
        float bloom = clamp(0.04 + 0.96 * pow(bloomRaw, 1.20) + u_bass * 0.065 + u_drum * 0.040, 0.04, 1.06);

        // Balanced flower scale: massive detailed blossoms with gleaming crystal mirror corridors visible between wreaths!
        float flowerScale = rRing * mix(0.30, 0.45, smoothstep(4.8, 0.95, depthIdx));
        // Generous bounding pad on Bat Flowers so all 14 long flowing iridescent whiskers never clip!
        float cullPad = (species == 2) ? 1.48 : 1.24;

        // Fast annular bounding cull (skips ~3-4 rings per pixel for effortless 60fps!)
        if (r < rRing - flowerScale * cullPad || r > rRing + flowerScale * cullPad) {
            continue;
        }

        float farFade  = smoothstep(5.85, 4.30, depthIdx);
        float nearFade = smoothstep(0.04, 0.34, depthIdx);
        float ringVis  = farFade * nearFade;
        if (ringVis <= 0.002) continue;

        // Alternating 30-degree stagger between consecutive rings -> 12-fold kaleidoscopic wreath!
        float ringAngleOff = ringId * (PI / 6.0) + sin(u_time * 0.20 + ringId * 0.7) * 0.045;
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

            if (distC > flowerScale * cullPad) continue;

            vec2 localP;
            if (species == 2) {
                // Bilateral Bat Flower exact radial-tangent frame:
                //   localP.y = radially OUTWARD (tall sculpted dorsal hood "bat ears")
                //   localP.x = tangentially around wreath (sweeping scalloped bat wings)
                //   -localP.y = radially INWARD (14 long flowing iridescent whiskers cascading cleanly into the crystal tunnel!)
                float sway = sin(u_time * 0.55 + secIdx * 1.05 + ringId) * 0.065;
                float aRad = centerAng + sway;
                vec2 radDir  = vec2(cos(aRad), sin(aRad));
                vec2 tangDir = vec2(radDir.y, -radDir.x);
                localP = vec2(dot(delta, tangDir), dot(delta, radDir)) / max(flowerScale, 0.002);
            } else {
                float flowerSpin = centerAng + (mod(ringId, 2.0) < 0.5 ? 1.0 : -1.0) * (u_time * 0.13 + bloom * 0.28);
                localP = rot2(-flowerSpin) * (delta / max(flowerScale, 0.002));
            }

            vec3 fCol;
            float fAlpha;
            float fSdf;
            evalSpeciesFlower(species, localP, bloom, localAA, u_treble, u_bass, u_mid, fCol, fAlpha, fSdf);

            // Subtle nocturnal ultraviolet-moonlight atmospheric depth blend near the core; razor-vivid color in foreground
            float depthWarm = smoothstep(2.4, 5.2, depthIdx);
            fCol = mix(fCol, fCol * vec3(0.96, 0.94, 1.10) + vec3(0.08, 0.05, 0.16), depthWarm * 0.30);

            // Backlit moonlight-gold & ultraviolet rim kiss from the infinity core along inner-facing silhouettes
            float innerFacing = smoothstep(0.45, -0.82, dot(normalize(delta + vec2(1e-5)), normalize(fCenter + vec2(1e-5))));
            float rimEdge = smoothstep(-0.12, -0.005, fSdf) * fAlpha;
            fCol += mix(vec3(1.00, 0.88, 0.48), vec3(0.62, 0.28, 1.00), 0.40) * rimEdge * innerFacing * (0.26 + u_drum * 0.28);

            // Soft contact shadow where OVER flower touches UNDER flower
            if (n == 1 && ringFlowerAlpha > 0.01) {
                float contactShadow = smoothstep(0.14, -0.01, fSdf) * (1.0 - fAlpha);
                ringFlowerCol *= mix(1.0, 0.36, contactShadow);
            }

            ringFlowerCol   = mix(ringFlowerCol, fCol, fAlpha);
            ringFlowerAlpha = clamp(ringFlowerAlpha + fAlpha * (1.0 - ringFlowerAlpha), 0.0, 1.0);
            ringFlowerSdf   = min(ringFlowerSdf, fSdf);
        }

        if (ringFlowerAlpha > 0.001 || ringFlowerSdf < 0.24) {
            // Crisp dark velvet occlusion halo behind every bloom so silhouettes pop off the gleaming crystal mirrors!
            if (!overlay) {
                float occHalo = smoothstep(0.22, -0.02, ringFlowerSdf) * ringVis;
                col *= mix(1.0, 0.16, occHalo * 0.85);
            } else {
                float occCut = smoothstep(0.06, -0.01, ringFlowerSdf) * ringVis;
                col *= mix(1.0, 0.10, occCut);
                if (u_blendMode == 1 && ringFlowerAlpha > 0.4) {
                    float fPeak = max(ringFlowerCol.r, max(ringFlowerCol.g, ringFlowerCol.b));
                    if (fPeak < 0.29) {
                        ringFlowerCol += vec3(0.29 - fPeak) * vec3(0.82, 0.72, 1.0);
                    }
                }
            }

            col = mix(col, ringFlowerCol, ringFlowerAlpha * ringVis);
        }
    }

    // ========================================================================
    // 4. STREAMING BIOLUMINESCENT POLLEN SPARKS (u_treble)
    // ========================================================================
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float numStreams = (layer == 0) ? 32.0 : 54.0;
        float speed      = (layer == 0) ? 1.48 : 2.26;

        float pAng    = ang + fl * 0.41 + r * (0.28 - fl * 0.13);
        float sector  = floor((pAng / TAU + 0.5) * numStreams);
        float secFrac = fract((pAng / TAU + 0.5) * numStreams) - 0.5;
        float sRnd    = hash21(vec2(sector, fl * 47.0 + 13.0));

        if (sRnd > 0.28) {
            float logStream = -log(max(r, 0.02)) * 2.10 + u_audioTime * speed + u_time * 0.55 + sRnd * 14.0;
            float pId   = floor(logStream);
            float pFrac = fract(logStream);
            float pRnd  = hash21(vec2(sector, pId + fl * 83.0));

            if (pRnd > 0.52) {
                float angOff   = (fract(pRnd * 19.3) - 0.5) * 0.48;
                float trailLen = 0.25 + u_treble * 0.30 + u_bass * 0.14;

                vec2 headRel  = vec2((secFrac - angOff) * max(r * 2.1, 0.32), (pFrac - 0.10) * 1.35);
                float headDist = length(headRel);
                float headCore  = exp(-headDist * (34.0 - fl * 5.0));
                float headBokeh = exp(-headDist * (11.5 - fl * 1.5)) * 0.36;
                float tailMask  = smoothstep(0.08, 0.12, pFrac) * smoothstep(0.10 + trailLen, 0.10, pFrac);
                float tailWidth = 0.018 / max(r * 1.6, 0.30);
                float tailLine  = exp(-abs(secFrac - angOff) / max(tailWidth, 0.012)) * tailMask * 0.54;

                float twinkle   = 0.65 + 0.35 * sin(u_time * 10.5 + pRnd * 40.0);
                float radialVis = smoothstep(0.08, 0.22, r) * smoothstep(2.15, 1.15, r);

                // Bioluminescent midnight pollen palette: moonlight gold, pale-emerald glow, electric cyan-orchid!
                float cPick = fract(pRnd * 11.7);
                vec3 pollenCol = mix(vec3(1.00, 0.88, 0.40), vec3(0.42, 1.00, 0.78), smoothstep(0.25, 0.65, cPick));
                pollenCol = mix(pollenCol, vec3(0.22, 0.94, 1.00), smoothstep(0.68, 0.88, cPick));
                pollenCol = mix(pollenCol, vec3(1.00, 0.36, 0.88), smoothstep(0.86, 1.0, cPick));

                float pollenScale = overlay ? 0.52 : 0.86;
                col += pollenCol * (headCore * 1.28 + headBokeh + tailLine) * twinkle * radialVis * pollenScale * (0.56 + u_treble * 0.92 + u_drum * 0.28);
            }
        }
    }

    if (!overlay) {
        float vig = smoothstep(2.60, 0.78, length(uv));
        col *= mix(0.76, 1.0, vig);
    }

    return nocturnalTonemap(col);
}
