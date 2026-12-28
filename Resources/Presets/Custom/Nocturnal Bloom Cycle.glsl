// Option 2: Nocturnal Macro Bloom Cycle
// BBC Planet Earth macro time-lapse hero blooms (Night-Blooming Cereus,
// Stargazer Lily, Blue Passionflower, Royal Blue Sacred Lotus) framed by a
// 12-fold antique jewel & liquid-silk optical kaleidoscope.

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// Shared macro key light (upper-left-front) and subtle cool rim backlight
const vec3 KEY_LIGHT = normalize(vec3(-0.42, 0.56, 0.71));
const vec3 RIM_LIGHT = normalize(vec3( 0.55, -0.38, 0.74));

// ---------------------------------------------------------------------------
// Hash, Value Noise, FBM & Spectral Helpers (no reserved `noise` names)
// ---------------------------------------------------------------------------

float fHash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float fHash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

vec2 fHash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float fValNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = fHash21(i);
    float b = fHash21(i + vec2(1.0, 0.0));
    float c = fHash21(i + vec2(0.0, 1.0));
    float d = fHash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fFbm(vec2 p) {
    float v = 0.0;
    float amp = 0.54;
    mat2 rot = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 3; i++) {
        v += amp * fValNoise(p);
        p = rot * p * 2.04 + vec2(17.1, 31.7);
        amp *= 0.48;
    }
    return v;
}

mat2 fRot(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float fSampleSpec(float t) {
    float x = clamp(t, 0.0, 1.0) * 23.0;
    int i0 = int(floor(x));
    int i1 = min(i0 + 1, 23);
    float f = fract(x);
    return mix(u_spectrum[i0], u_spectrum[i1], f);
}

// Distance from point p to curved segment a -> b with lateral sinusoidal bend
float fDistCurveSeg(vec2 p, vec2 a, vec2 b, float bend, out float tOut) {
    vec2 ab = b - a;
    float len = max(length(ab), 1e-5);
    vec2 dir = ab / len;
    vec2 nrm = vec2(-dir.y, dir.x);
    vec2 rel = p - a;
    float y = dot(rel, dir);
    float t = clamp(y / len, 0.0, 1.0);
    tOut = t;
    float curveX = bend * sin(t * PI);
    float x = dot(rel, nrm) - curveX;
    float dy = (y < 0.0) ? -y : ((y > len) ? (y - len) : 0.0);
    return length(vec2(x, dy));
}

// ---------------------------------------------------------------------------
// Species Palette System (for harmonized kaleidoscope + ambient glow)
// ---------------------------------------------------------------------------

struct SpeciesPalette {
    vec3 deepBg;
    vec3 jewelA;
    vec3 jewelB;
    vec3 jewelC;
    vec3 silkHi;
    vec3 filigree;
    vec3 pollen;
};

SpeciesPalette fGetPalette(int sp) {
    SpeciesPalette pal;
    if (sp == 0) {
        // Night-Blooming Cereus: midnight sapphire-indigo, nocturnal emerald, moon-silver, antique gold
        pal.deepBg   = vec3(0.010, 0.020, 0.052);
        pal.jewelA   = vec3(0.04, 0.17, 0.42);
        pal.jewelB   = vec3(0.03, 0.36, 0.34);
        pal.jewelC   = vec3(0.18, 0.24, 0.46);
        pal.silkHi   = vec3(0.62, 0.86, 0.98);
        pal.filigree = vec3(0.92, 0.77, 0.42);
        pal.pollen   = vec3(1.00, 0.92, 0.62);
    } else if (sp == 1) {
        // Stargazer Lily: deep aubergine plum, rich ruby-crimson, deep peacock-teal, warm rose-gold
        pal.deepBg   = vec3(0.038, 0.006, 0.032);
        pal.jewelA   = vec3(0.46, 0.03, 0.20);
        pal.jewelB   = vec3(0.03, 0.32, 0.36);
        pal.jewelC   = vec3(0.32, 0.04, 0.30);
        pal.silkHi   = vec3(0.96, 0.42, 0.66);
        pal.filigree = vec3(0.96, 0.74, 0.42);
        pal.pollen   = vec3(1.00, 0.66, 0.22);
    } else if (sp == 2) {
        // Blue Passionflower: deep twilight indigo, Persian turquoise, royal amethyst, sunlit brass-gold
        pal.deepBg   = vec3(0.012, 0.012, 0.056);
        pal.jewelA   = vec3(0.24, 0.06, 0.54);
        pal.jewelB   = vec3(0.03, 0.44, 0.70);
        pal.jewelC   = vec3(0.10, 0.22, 0.62);
        pal.silkHi   = vec3(0.48, 0.86, 1.00);
        pal.filigree = vec3(0.95, 0.80, 0.36);
        pal.pollen   = vec3(0.84, 0.95, 0.40);
    } else {
        // Royal Blue & Gold Sacred Lotus: deep royal lapis, Nile emerald-teal, molten amber-gold
        pal.deepBg   = vec3(0.010, 0.020, 0.068);
        pal.jewelA   = vec3(0.08, 0.20, 0.64);
        pal.jewelB   = vec3(0.58, 0.34, 0.04);
        pal.jewelC   = vec3(0.04, 0.32, 0.48);
        pal.silkHi   = vec3(0.68, 0.82, 1.00);
        pal.filigree = vec3(1.00, 0.82, 0.32);
        pal.pollen   = vec3(1.00, 0.85, 0.24);
    }
    return pal;
}

SpeciesPalette fMixPalette(SpeciesPalette a, SpeciesPalette b, float t) {
    SpeciesPalette p;
    p.deepBg   = mix(a.deepBg,   b.deepBg,   t);
    p.jewelA   = mix(a.jewelA,   b.jewelA,   t);
    p.jewelB   = mix(a.jewelB,   b.jewelB,   t);
    p.jewelC   = mix(a.jewelC,   b.jewelC,   t);
    p.silkHi   = mix(a.silkHi,   b.silkHi,   t);
    p.filigree = mix(a.filigree, b.filigree, t);
    p.pollen   = mix(a.pollen,   b.pollen,   t);
    return p;
}

// ---------------------------------------------------------------------------
// 12-Fold Antique Jewel & Liquid-Silk Optical Kaleidoscope Background
// Interlocking stained-glass rose-window ogive arches, sharp cut crystal
// facets, swirled anisotropic liquid-silk ribbons, and spun-gold filigree.
// ---------------------------------------------------------------------------

vec3 fRenderKaleidoscope(vec2 uv, float t, SpeciesPalette pal) {
    float r = length(uv);
    float rawAng = atan(uv.y, uv.x);

    // Regal slow optical tube rotation
    float rotAng = rawAng + t * 0.058 + 0.03 * sin(t * 0.27);

    // True 12-fold mirrored optical wedge (C1-continuous mirror fold)
    float seg = TAU / 12.0; // 30 deg
    float aMod = mod(rotAng + PI, seg);
    float a = abs(aMod - 0.5 * seg); // [0, PI/12]
    float aNorm = a / (0.5 * seg);   // [0, 1] across half-wedge

    vec2 kp = vec2(cos(a), sin(a)) * r;

    // Smoothly interpolated 24-band spectral shimmer
    float specR   = fSampleSpec(clamp(r * 0.88, 0.0, 1.0));
    float specAng = fSampleSpec(clamp(aNorm * 0.72 + 0.14, 0.0, 1.0));
    float specHi  = fSampleSpec(clamp(0.55 + 0.45 * fract(r * 1.9 - t * 0.07), 0.0, 1.0));

    // --- LAYER 1: Lush Iridescent Liquid-Silk Ribbons ---
    // Two-stage curved flow field creating silky draped satin waves (not blurry cloud noise!)
    float bassScale = 1.0 + 0.06 * u_bass;
    vec2 q = kp * 3.8 * bassScale;
    vec2 flowA = vec2(
        sin(q.y * 2.4 + t * 0.32) * 0.45 + fFbm(q * 1.2 + vec2(t * 0.08, -t * 0.06)) - 0.5,
        cos(q.x * 2.2 - t * 0.28) * 0.45 + fFbm(q * 1.2 + vec2(-t * 0.07, t * 0.09) + 4.3) - 0.5
    );
    vec2 silkUV = q + flowA * 1.35;

    // Layered satin folds with crisp anisotropic crests and deep velvet creases
    float fold1 = sin(silkUV.x * 5.5 + sin(silkUV.y * 3.4 - t * 0.35) * 2.1 - t * 0.42);
    float fold2 = sin(silkUV.y * 6.8 - cos(silkUV.x * 3.9 + t * 0.26) * 1.8 + t * 0.31);
    float ribbon = 0.5 + 0.5 * sin((fold1 * 0.65 + fold2 * 0.55) * 2.3 + r * 5.0 - t * 0.38);
    float satinCrest = pow(ribbon, 3.2);
    float velvetCrease = smoothstep(0.0, 0.38, ribbon);

    // Rich dark-velvet jewel base modulated by flowing liquid-silk ribbons
    vec3 col = mix(pal.deepBg * 0.65, pal.jewelA * 0.68, velvetCrease);
    col = mix(col, pal.jewelB * 0.76, smoothstep(0.24, 0.86, 0.5 + 0.5 * fold1) * velvetCrease * 0.82);
    col = mix(col, pal.jewelC * 0.64, smoothstep(0.35, 0.90, 0.5 + 0.5 * fold2) * 0.52);
    // Anisotropic liquid-silk specular highlight ribbon
    col += mix(pal.jewelB, pal.silkHi, 0.60) * satinCrest * (0.30 + 0.20 * specR + 0.14 * u_mid);

    // --- LAYER 2: Interlocking Sleek Persian/Tiffany Stained-Glass Lotus Arches ---
    // Pointed teardrop-ogive jewel arches weaving smoothly with swirled liquid silk!
    float filigree = 0.0;
    float crystalGlint = 0.0;

    for (int tier = 0; tier < 3; tier++) {
        float tf = float(tier);
        float aLoc = (tier == 1) ? (0.5 * seg - a) : a;
        float rInner = 0.38 + tf * 0.185;
        float rOuter = 0.64 + tf * 0.210;
        float rMid = 0.5 * (rInner + rOuter);
        float rSpan = 0.5 * (rOuter - rInner);

        // Sleek graceful pointed lotus-arch silhouette (NOT bulbous circles!)
        float uRad = (r - rMid) / rSpan; // [-1, 1]
        float archEnv = pow(max(0.0, 1.0 - uRad * uRad), 1.28);
        // Slightly fuller base tapering to refined gothic apex
        archEnv *= mix(1.08, 0.86, clamp(uRad * 0.5 + 0.5, 0.0, 1.0));
        float halfAng = (0.5 * seg * 0.88) * archEnv;
        float dArch = (aLoc - halfAng) * r;
        float inBand = smoothstep(1.02, 0.94, abs(uRad));
        float inPane = smoothstep(0.004, -0.004, dArch) * inBand;

        // Antique dark stained-glass lead came + double spun-gold filigree bezel
        float leadLine = smoothstep(0.012, 0.002, abs(dArch)) * inBand;
        float goldBezel = smoothstep(0.0036, 0.0005, abs(dArch)) * inBand;
        float innerGoldFil = smoothstep(0.0022, 0.0004, abs(dArch + 0.012)) * inPane;

        // Smooth cut-gemstone bevel & internal caustic luminescence (no stark white box lines!)
        float uW = aLoc / max(halfAng, 1e-4);
        float bevel = smoothstep(1.0, 0.36, uW) * smoothstep(1.0, 0.25, abs(uRad));
        float facetDiag = abs(uRad) * 0.80 + uW * 0.78;
        float facetPlane = 0.52 + 0.28 * smoothstep(0.32, 0.72, facetDiag) + 0.26 * bevel;

        float bandE = fSampleSpec(clamp(0.18 + tf * 0.28 + abs(uRad) * 0.18, 0.0, 1.0));
        float ribLight = exp(-pow(uW * 2.4, 2.0)) * (0.48 + 0.38 * cos(uRad * PI * 0.85));

        vec3 glassBase = (tier == 0) ? mix(pal.jewelA, pal.jewelB, 0.42 + 0.45 * uRad)
                       : ((tier == 1) ? mix(pal.jewelB, pal.jewelA, 0.45 - 0.35 * uRad)
                                      : mix(pal.jewelC, pal.jewelB, 0.45 + 0.40 * uRad));
        // Rich saturated translucent stained glass over flowing liquid silk!
        vec3 paneCol = mix(col * 0.55, glassBase * 1.08, 0.76) * facetPlane;
        paneCol += mix(glassBase, pal.silkHi, 0.46) * ribLight * (0.34 + 0.42 * bandE);
        // Deep jewel refraction darkening near the leaded edge
        paneCol *= mix(1.0, 0.36, smoothstep(0.58, 1.0, uW));

        // Subtle delicate central gold spine inside each jewel leaf + pinpoint diamond sparkle
        float spineGold = smoothstep(0.0022, 0.0004, aLoc * r) * inPane * smoothstep(0.95, 0.25, abs(uRad));
        filigree = max(filigree, spineGold * 0.42);
        float spark = exp(-length(vec2(uRad - 0.14, uW - 0.18)) * 12.0) * inPane * (0.30 + 0.75 * u_treble * bandE);
        crystalGlint += spark;

        col *= mix(1.0, 0.26, leadLine * 0.88);
        col = mix(col, paneCol, inPane * (0.68 - tf * 0.06));

        filigree = max(filigree, goldBezel * 0.82);
        filigree = max(filigree, innerGoldFil * 0.44);

        // Tiny spun-gold jewel pearl nestled at the outer cusp of every arch
        float cuspR = rOuter;
        float cuspA = (tier == 1) ? (0.5 * seg) : 0.0;
        vec2 cuspPos = vec2(cos(cuspA), sin(cuspA)) * cuspR;
        filigree = max(filigree, smoothstep(0.0085, 0.0036, length(kp - cuspPos)) * 0.92);
    }

    // --- LAYER 3: Delicate Concentric Spun-Gold Compass Rings & Scalloped Filigree ---
    float ring1 = 0.505 + 0.014 * cos(a * 24.0);
    float ring2 = 0.715 + 0.020 * cos(a * 24.0 + PI);
    float ring3 = 0.925 + 0.016 * cos(a * 24.0);
    filigree = max(filigree, smoothstep(0.0028, 0.0005, abs(r - ring1)) * 0.65);
    filigree = max(filigree, smoothstep(0.0025, 0.0005, abs(r - ring2)) * 0.58);
    filigree = max(filigree, smoothstep(0.0022, 0.0005, abs(r - ring3)) * 0.46);

    float radDiv0 = abs(kp.y);
    float radDiv1 = abs(sin(a - 0.5 * seg) * r);
    filigree = max(filigree, smoothstep(0.0020, 0.0004, radDiv0) * smoothstep(0.36, 0.46, r) * 0.40);
    filigree = max(filigree, smoothstep(0.0018, 0.0004, radDiv1) * smoothstep(0.48, 0.60, r) * 0.34);

    // Metallic antique gold sheen sweeping with angle + treble shimmer
    float goldSheen = 0.58 + 0.42 * sin(rawAng * 4.0 + r * 11.0 - t * 0.95) + 0.32 * specHi * u_treble;
    vec3 goldCol = pal.filigree * goldSheen + vec3(0.24, 0.20, 0.08) * pow(specHi, 2.0);
    col = mix(col, goldCol, clamp(filigree * 0.74, 0.0, 0.84));
    col += mix(pal.silkHi, vec3(1.0), 0.42) * crystalGlint * 0.80;

    // Subtle concentric spectral silk shimmer ripples expanding from center
    float specWave = sin(r * 24.0 - t * 1.4 - u_audioTime * 0.7) * 0.5 + 0.5;
    col += mix(pal.jewelB, pal.silkHi, 0.5) * pow(specWave, 4.5) * specAng * 0.13 * smoothstep(0.36, 0.84, r);

    // --- LAYER 4: Deep Museum Velvet Depth Well & Backlit Sanctuary Halo ---
    float velvetWell = smoothstep(0.24, 0.64, r);
    col *= mix(0.08, 0.88, velvetWell);

    // Subtle jewel-toned botanical backlight rim around the hero bloom
    float auraRing = exp(-pow((r - 0.43) / 0.14, 2.0));
    col += mix(pal.jewelB, pal.silkHi, 0.38) * auraRing * (0.14 + 0.09 * u_bass + 0.06 * u_drum);

    // Luxurious deep corner vignette framing the 16:9 widescreen composition
    float outerVig = 1.0 - smoothstep(0.64, 1.18, r) * 0.46;
    col *= outerVig;

    return col;
}

// ---------------------------------------------------------------------------
// Generic Botanical Petal Geometry & Velvet/Silk Lighting
// ---------------------------------------------------------------------------

// Returns vec4(d, u, v, dhdy)
vec4 fPetalEval(
    vec2 p,
    float ang,
    float r0,
    float r1,
    float maxHalfW,
    float pwrBase,
    float pwrTip,
    float bend,
    float ruffleAmp,
    float ruffleFreq,
    float rufflePhase,
    float tipAcuminate
) {
    float c = cos(ang), s = sin(ang);
    vec2 dir = vec2(c, s);
    vec2 nrm = vec2(-s, c);

    float len = max(r1 - r0, 0.002);
    float py = dot(p, dir);
    float vRaw = (py - r0) / len;
    float vc = clamp(vRaw, 0.0, 1.0);

    // Graceful lateral organic sweep along the petal spine
    float px = dot(p, nrm) - bend * vc * vc * len;

    float eBase = pow(max(vc, 1e-4), pwrBase);
    float eTip  = pow(max(1.0 - vc, 1e-4), pwrTip);
    float vPeak = pwrBase / max(pwrBase + pwrTip, 1e-4);
    float peakVal = max(pow(vPeak, pwrBase) * pow(1.0 - vPeak, pwrTip), 1e-4);
    float env = (eBase * eTip) / peakVal;

    if (tipAcuminate > 0.0) {
        float pinch = smoothstep(0.60, 0.98, vc);
        env = mix(env, env * pow(max(1.0 - vc, 0.0), tipAcuminate), pinch);
    }

    float ruffle = ruffleAmp * sin(vc * ruffleFreq + rufflePhase) * sin(vc * PI);
    float hw = max(maxHalfW * env + ruffle * env, 0.0005);

    float eps = 0.012;
    float v2 = min(vc + eps, 1.0);
    float env2 = (pow(max(v2, 1e-4), pwrBase) * pow(max(1.0 - v2, 1e-4), pwrTip)) / peakVal;
    if (tipAcuminate > 0.0) {
        float pinch2 = smoothstep(0.60, 0.98, v2);
        env2 = mix(env2, env2 * pow(max(1.0 - v2, 0.0), tipAcuminate), pinch2);
    }
    float hw2 = max(maxHalfW * env2 + ruffleAmp * sin(v2 * ruffleFreq + rufflePhase) * sin(v2 * PI) * env2, 0.0005);
    float dhdy = (hw2 - hw) / (eps * len);

    float dSide = (abs(px) - hw) / sqrt(1.0 + dhdy * dhdy);
    float d;
    if (vRaw > 1.0) {
        d = length(vec2(px, py - r1));
    } else if (vRaw < 0.0) {
        d = length(vec2(max(abs(px) - maxHalfW * 0.14, 0.0), r0 - py));
    } else {
        d = dSide;
    }

    float u = clamp(px / max(hw, 0.001), -1.2, 1.2);
    return vec4(d, u, vRaw, dhdy);
}

// Velvety/silky botanical lighting with subsurface translucency & recessed cup AO
vec3 fShadePetal(
    vec3 albedo,
    vec3 sssTint,
    float u,
    float v,
    float ang,
    float cupDepth,
    float midribGroove,
    float archSlope,
    float ruffleSlope,
    float veinBump,
    float gloss,
    float velvet,
    float sssAmt,
    float throatAO
) {
    float nx = -u * cupDepth;
    nx += midribGroove * (u / (abs(u) + 0.065)) * exp(-abs(u) * 8.5) * smoothstep(0.95, 0.10, v);
    nx += ruffleSlope * smoothstep(0.32, 0.95, abs(u));
    nx += veinBump;

    float ny = archSlope * (0.52 - v);

    float c = cos(ang), s = sin(ang);
    vec2 dir = vec2(c, s);
    vec2 nrm = vec2(-s, c);
    vec2 nXY = nrm * nx + dir * ny;
    vec3 N = normalize(vec3(nXY, 1.0));
    vec3 V = vec3(0.0, 0.0, 1.0);

    // Soft wrap diffuse for velvety epidermal light scattering
    float NdotL = dot(N, KEY_LIGHT);
    float diff = clamp((NdotL + 0.36) / 1.36, 0.0, 1.0);
    diff = pow(diff, 0.90);

    float rimDiff = clamp((dot(N, RIM_LIGHT) + 0.25) / 1.25, 0.0, 1.0);

    float NdotV = clamp(dot(N, V), 0.0, 1.0);
    float fres = pow(1.0 - NdotV, 2.5);

    vec3 H = normalize(KEY_LIGHT + V);
    float spec = pow(clamp(dot(N, H), 0.0, 1.0), 16.0) * gloss;
    float specTight = pow(clamp(dot(N, H), 0.0, 1.0), 56.0) * gloss * 0.42;

    // Backlit subsurface scattering through thin petal margins & apex
    float thinness = mix(0.28, 1.0, smoothstep(0.16, 0.95, v)) * mix(0.52, 1.0, smoothstep(0.24, 0.98, abs(u)));
    float sss = (0.35 + 0.65 * pow(clamp(1.0 - abs(NdotL), 0.0, 1.0), 1.4)) * thinness * sssAmt;

    // Deep recessed cup ambient occlusion
    float ao = mix(1.0 - throatAO, 1.0, smoothstep(0.0, 0.42, v));
    ao *= 1.0 - 0.16 * max(midribGroove, 0.0) * exp(-abs(u) * 13.0) * smoothstep(0.86, 0.06, v);

    vec3 col = albedo * (0.20 + 0.84 * diff) * ao;
    col += albedo * rimDiff * 0.22 * ao;
    col += sssTint * sss * (0.52 + 0.34 * u_bass) * mix(0.45, 1.0, ao);
    col += mix(albedo, vec3(1.0), 0.55) * fres * velvet * (0.42 + 0.58 * diff);
    col += mix(sssTint, vec3(1.0), 0.68) * (spec + specTight) * ao;

    return col;
}

// ---------------------------------------------------------------------------
// SPECIES 0: Night-Blooming Cereus (Epiphyllum oxypetalum)
// Graceful flaming bronze/carmine outer starburst -> 3 lush porcelain-white
// silk-veined acuminate whorls -> glowing moonlit chalice with 108 curved
// pale-gold stamens & radiant 11-lobed star stigma!
// ---------------------------------------------------------------------------

vec4 fRenderCereus(vec2 p, float open, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float oCalyx = smoothstep(0.00, 0.55, open);
    float oW1    = smoothstep(0.10, 0.72, open);
    float oW2    = smoothstep(0.22, 0.84, open);
    float oW3    = smoothstep(0.32, 0.94, open);
    float oCore  = smoothstep(0.44, 1.00, open);

    float breathe = 1.0 + 0.026 * u_bass + 0.010 * sin(t * 1.4);
    float twistGlobal = (1.0 - open) * 0.85;
    vec2 shDir = vec2(0.022, -0.028);

    // --- TIER 1: 16 Flaming Curved Bronze / Carmine Slender Outer Starburst Tepals ---
    // Gracefully S-swept flame blades (organic, never stiff spikes!)
    {
        float N = 16.0;
        float sec = TAU / N;
        float baseRot = 0.14 + twistGlobal * 0.45;
        float angP = atan(p.y, p.x) - baseRot;
        float idxC = floor(angP / sec + 0.5);

        for (int k = -2; k <= 2; k++) {
            float idx = idxC + float(k);
            float id = mod(idx + N * 4.0, N);
            float rnd  = fHash11(id * 13.7 + 1.3);
            float rnd2 = fHash11(id * 29.1 + 7.1);

            float pAng = baseRot + idx * sec + (rnd - 0.5) * 0.11;
            // Stagger alternating long fiery flames and shorter rose-bronze outer sepals
            float isLong = mod(id, 2.0);
            float len = mix(0.18, (isLong > 0.5 ? 0.475 : 0.420) + (rnd2 - 0.5) * 0.038, oCalyx) * breathe;
            float r0 = mix(0.0, 0.025, oCalyx);
            float wMax = mix(0.028, 0.022 + rnd * 0.007, oCalyx);
            // Pronounced graceful curved flame arc!
            float dirFlip = (rnd > 0.5) ? 1.0 : -1.0;
            float bend = dirFlip * (0.14 + 0.14 * rnd2) + 0.06 * sin(t * 0.85 + id * 1.3) * (0.4 + 0.6 * u_mid);

            vec4 ev = fPetalEval(p, pAng, r0, r0 + len, wMax, 0.42, 1.35, bend, 0.0018, 9.0, id, 0.90);
            float m = smoothstep(px * 1.2, -px * 1.2, ev.x);
            if (m > 0.001) {
                float u = ev.y, v = clamp(ev.z, 0.0, 1.0);
                // Deep crimson-mahogany base -> rich burnished copper-carmine -> glowing rose-gold flame tips!
                vec3 cBase = vec3(0.34, 0.07, 0.12);
                vec3 cMid  = vec3(0.72, 0.22, 0.19);
                vec3 cTip  = vec3(0.94, 0.48, 0.24);
                vec3 cEdge = vec3(0.99, 0.78, 0.54);
                vec3 alb = mix(cBase, cMid, smoothstep(0.10, 0.55, v));
                alb = mix(alb, cTip, smoothstep(0.55, 0.94, v));
                alb = mix(alb, cEdge, smoothstep(0.58, 0.96, abs(u)) * 0.42);

                float silkVein = fValNoise(vec2(u * 14.0, v * 5.0 + id * 2.0));
                alb *= 0.92 + 0.12 * silkVein;

                vec3 shaded = fShadePetal(
                    alb, vec3(0.96, 0.44, 0.26),
                    u, v, pAng,
                    -0.30, 0.16, 0.62, 0.0, (silkVein - 0.5) * 0.08,
                    0.38, 0.46, 0.48, 0.55
                );

                vec4 evSh = fPetalEval(p - shDir * 0.55, pAng, r0, r0 + len, wMax, 0.42, 1.35, bend, 0.0018, 9.0, id, 0.90);
                float sh = smoothstep(0.020, -0.004, evSh.x) * alpha;
                col *= mix(vec3(1.0), vec3(0.28, 0.12, 0.18), sh * 0.55);

                col = mix(col, shaded, m);
                alpha = max(alpha, m);
            }
        }
    }

    // --- TIERS 2, 3, 4: Three Lush Overlapping Pearlescent Porcelain-White Whorls ---
    for (int w = 0; w < 3; w++) {
        float wf = float(w);
        float wOpen = (w == 0) ? oW1 : ((w == 1) ? oW2 : oW3);
        float N = (w == 0) ? 11.0 : ((w == 1) ? 10.0 : 9.0);
        float sec = TAU / N;
        float baseRot = wf * 0.34 + 0.22 + twistGlobal * (0.65 + wf * 0.25);

        float angP = atan(p.y, p.x) - baseRot;
        float idxC = floor(angP / sec + 0.5);

        for (int k = -1; k <= 1; k++) {
            float idx = idxC + float(k);
            float id = mod(idx + N * 4.0, N) + wf * 17.0;
            float rnd  = fHash11(id * 11.3 + 3.1);
            float rnd2 = fHash11(id * 23.7 + 9.4);

            float pAng = baseRot + idx * sec + (rnd - 0.5) * 0.06;
            float r0 = mix(0.0, 0.022 + wf * 0.007, wOpen);
            float targetLen = (w == 0) ? 0.372 : ((w == 1) ? 0.318 : 0.256);
            float len = mix(0.115 - wf * 0.016, targetLen + (rnd2 - 0.5) * 0.020, wOpen) * breathe;
            float targetW = (w == 0) ? 0.074 : ((w == 1) ? 0.073 : 0.066);
            float wMax = mix(0.036, targetW + (rnd - 0.5) * 0.007, wOpen) * breathe;
            float bend = (rnd - 0.5) * 0.09 + (1.0 - wOpen) * 0.22;
            float rAmp = 0.0042 * wOpen;
            float rFreq = 10.5 + rnd * 4.0;
            float rPh = id * 2.1 + t * 0.32;
            // Outer/mid whorls have iconic slender acuminate drip-tips; inner whorl softly cupped boat-tips
            float tipAc = (w == 2) ? 0.45 : 0.72;

            // Cast rich cool moonlit-indigo shadows onto lower whorls & earlier adjacent petals!
            float shScale = 0.78 + wf * 0.36;
            vec4 evSh = fPetalEval(p - shDir * shScale, pAng, r0, r0 + len, wMax, 0.56, 0.88, bend, rAmp, rFreq, rPh, tipAc);
            float shBlur = 0.022 + wf * 0.008;
            float shMask = smoothstep(shBlur, -shBlur * 0.25, evSh.x) * alpha;
            vec3 shTint = mix(vec3(0.42, 0.49, 0.68), vec3(0.32, 0.39, 0.60), wf * 0.4);
            col *= mix(vec3(1.0), shTint, shMask * (0.45 + 0.08 * wf));

            vec4 ev = fPetalEval(p, pAng, r0, r0 + len, wMax, 0.56, 0.88, bend, rAmp, rFreq, rPh, tipAc);
            float m = smoothstep(px * 1.1, -px * 1.1, ev.x);
            if (m > 0.001) {
                float u = ev.y, v = clamp(ev.z, 0.0, 1.0);

                // Ultra-delicate silky porcelain venation (subtle organic curved threads, NOT corduroy stripes!)
                float veinWarp = (fValNoise(vec2(u * 4.0, v * 5.0 + id * 1.7)) - 0.5) * 0.45;
                float fineVein1 = sin((u * 9.0 * (1.0 - 0.30 * sin(v * PI)) + veinWarp) * PI) * 0.5 + 0.5;
                float fineVein2 = sin((u * 23.0 + veinWarp * 2.0) * PI) * 0.5 + 0.5;
                float silkGrain = fValNoise(vec2(u * 28.0, v * 14.0 + id * 3.0));
                float veinTex = fineVein1 * 0.55 + fineVein2 * 0.25 + silkGrain * 0.20;
                float veinRelief = (veinTex - 0.5) * 0.065;

                // Luminous moonlit ivory-pearl porcelain warming subtly to champagne-gold in the cup throat
                vec3 throatCol = vec3(0.95, 0.94, 0.76);
                vec3 bodyCol   = vec3(0.98, 0.98, 0.96);
                vec3 rimGlow   = vec3(0.88, 0.95, 1.00);

                vec3 alb = mix(throatCol, bodyCol, smoothstep(0.05, 0.40, v));
                if (w == 0) {
                    float budBlush = smoothstep(0.75, 1.0, v) * mix(0.68, 0.26, wOpen);
                    alb = mix(alb, vec3(0.88, 0.56, 0.44), budBlush);
                }
                // Very subtle translucent venation tint (soft satin, never harsh dark grooves)
                alb *= 0.965 + 0.045 * veinTex;
                alb = mix(alb, rimGlow, smoothstep(0.66, 0.98, abs(u)) * 0.35);

                float rSlope = 0.24 * cos(v * rFreq + rPh) * wOpen;

                vec3 shaded = fShadePetal(
                    alb, vec3(0.86, 0.94, 1.00),
                    u, v, pAng,
                    0.56 + wf * 0.20,
                    0.16,
                    0.76 - wf * 0.08,
                    rSlope,
                    veinRelief,
                    0.48,
                    0.66,
                    0.58,
                    0.36 + wf * 0.10
                );

                // Crisp moonlight edge catch + occasional microscopic dewdrop glint
                float edgeRim = smoothstep(-0.011, -0.001, ev.x) * smoothstep(0.15, 0.88, v);
                shaded += vec3(0.26, 0.30, 0.40) * edgeRim * (0.48 + 0.36 * u_treble);

                col = mix(col, shaded, m);
                alpha = max(alpha, m);
            }
        }
    }

    // Tight coiled inner bud cream heart prevents any center pinhole during early bud stage
    if (oCore < 0.85) {
        float budCoreM = smoothstep(0.036, 0.010, length(p)) * (1.0 - oCore);
        col = mix(col, vec3(0.92, 0.90, 0.76) * (0.55 + 0.45 * smoothstep(0.035, 0.0, length(p))), budCoreM);
        alpha = max(alpha, budCoreM);
    }

    // --- TIER 5: Luminous Moonlit-Gold Chalice + 108 Cascading Curved Stamens + Star Stigma ---
    if (oCore > 0.01) {
        float r = length(p);

        // Warm luminous golden-ivory chalice glow (rich champagne-amber depth, zero muddy olive!)
        float bowlR = 0.145 * oCore * breathe;
        float bowlCup = smoothstep(bowlR * 1.25, bowlR * 0.14, r);
        col = mix(col, col * vec3(0.72, 0.70, 0.56) + vec3(0.24, 0.22, 0.09), bowlCup * 0.52 * oCore);
        col += vec3(0.52, 0.46, 0.16) * exp(-r * 13.5) * oCore * (0.80 + 0.45 * u_bass);

        // 3 staggered tiers of 36 cascading silky curved filaments (108 filaments total!)
        for (int tier = 0; tier < 3; tier++) {
            float tf = float(tier);
            float Ns = 36.0;
            float secS = TAU / Ns;
            float swirlBase = tf * 0.21 + 0.07 * sin(t * 0.7 + tf);

            vec2 pSt = p + vec2(0.0, 0.014 * oCore);
            float aSt = atan(pSt.y, pSt.x) - swirlBase;
            float idxC = floor(aSt / secS + 0.5);

            for (int k = -1; k <= 1; k++) {
                float idx = idxC + float(k);
                float id = mod(idx + Ns * 4.0, Ns) + tf * 41.0;
                float h1 = fHash11(id * 17.3 + 2.1);
                float h2 = fHash11(id * 31.9 + 5.7);

                float sAng = swirlBase + idx * secS + (h1 - 0.5) * 0.065;
                float sLen = (0.092 + tf * 0.036 + h2 * 0.028) * oCore * breathe;
                vec2 sDir = vec2(cos(sAng), sin(sAng));
                vec2 pStart = sDir * (0.015 + tf * 0.008);
                vec2 pTip   = sDir * sLen;

                float bend = (0.022 + 0.014 * h1) * (mod(id, 2.0) > 0.5 ? 1.0 : -0.72) * oCore;
                float tSeg;
                float dFil = fDistCurveSeg(pSt, pStart, pTip, bend, tSeg);

                // Subtle warm-indigo filament shadow
                float tSh;
                float dFilSh = fDistCurveSeg(pSt - shDir * 0.32, pStart, pTip, bend, tSh);
                col *= (1.0 - smoothstep(0.0055, 0.0, dFilSh) * 0.18 * oCore);

                float filW = mix(0.0018, 0.00095, tSeg);
                float mFil = smoothstep(filW + px * 0.9, filW - px * 0.8, dFil);
                // Luminous gossamer champagne-white silk thread!
                vec3 filCol = mix(vec3(0.92, 0.90, 0.66), vec3(1.00, 0.99, 0.92), tSeg);
                filCol *= 0.86 + 0.28 * sin(sAng - 1.1);
                col = mix(col, filCol, mFil * 0.90 * oCore);
                alpha = max(alpha, mFil * oCore);

                // Delicate glowing buttercup-gold anther bean at curved tip
                vec2 dA = pSt - pTip;
                vec2 tang = normalize(sDir + vec2(-sDir.y, sDir.x) * (bend * 1.6));
                vec2 perp = vec2(-tang.y, tang.x);
                vec2 aLocal = vec2(dot(dA, tang) / 0.0072, dot(dA, perp) / 0.0036);
                float dAnth = (length(aLocal) - 1.0) * 0.0040;
                float mAnth = smoothstep(px * 1.1, -px * 1.1, dAnth);
                if (mAnth > 0.001) {
                    vec3 aNorm = normalize(vec3(aLocal.x * 0.5, aLocal.y * 0.6, 1.0));
                    float aLit = 0.48 + 0.72 * clamp(dot(aNorm, KEY_LIGHT), 0.0, 1.0);
                    vec3 anthCol = vec3(1.00, 0.88, 0.42) * aLit + vec3(0.32, 0.24, 0.06) * u_treble;
                    col = mix(col, anthCol, mAnth * oCore);
                    alpha = max(alpha, mAnth * oCore);
                }
            }
        }

        // --- Radiant Sculpted 11-Lobed Star Stigma Crown ---
        float Nlobe = 11.0;
        float secL = TAU / Nlobe;
        float stRot = 0.25 + 0.06 * sin(t * 0.8);
        float aL = atan(p.y, p.x) - stRot;
        float idxL = floor(aL / secL + 0.5);

        float rSh = length(p - shDir * 0.65);
        col *= mix(vec3(1.0), vec3(0.38, 0.34, 0.24), smoothstep(0.072 * oCore, 0.015 * oCore, rSh) * 0.48 * oCore);

        float dCore = length(p) - 0.020 * oCore * breathe;
        float mCore = smoothstep(px * 1.2, -px * 1.2, dCore);
        if (mCore > 0.001) {
            vec3 nC = normalize(vec3(p / max(0.020 * oCore, 0.001), 0.88));
            float lC = 0.46 + 0.72 * clamp(dot(nC, KEY_LIGHT), 0.0, 1.0);
            col = mix(col, vec3(0.98, 0.96, 0.78) * lC, mCore);
            alpha = max(alpha, mCore);
        }

        for (int k = -1; k <= 1; k++) {
            float idx = idxL + float(k);
            float lAng = stRot + idx * secL;
            float lLen = (0.068 + 0.008 * fHash11(idx * 9.3)) * oCore * breathe;
            vec4 evL = fPetalEval(p, lAng, 0.010 * oCore, lLen, 0.0082 * oCore, 0.35, 0.78, 0.05, 0.0, 1.0, 0.0, 0.42);
            float mL = smoothstep(px * 1.1, -px * 1.1, evL.x);
            if (mL > 0.001) {
                float u = evL.y, v = clamp(evL.z, 0.0, 1.0);
                vec3 lAlb = mix(vec3(0.96, 0.94, 0.68), vec3(1.00, 0.99, 0.88), v);
                vec3 lShd = fShadePetal(lAlb, vec3(1.0, 0.96, 0.72), u, v, lAng, -0.85, 0.0, 0.75, 0.0, 0.0, 0.58, 0.48, 0.68, 0.22);
                col = mix(col, lShd, mL * oCore);
                alpha = max(alpha, mL * oCore);
            }
        }
    }

    return vec4(col, alpha);
}

// ---------------------------------------------------------------------------
// SPECIES 1: Stargazer Lily (Lilium orientalis 'Stargazer')
// 6 huge reflexed ruffled lanceolate tepals, emerald-lime midrib star,
// velvety crimson-magenta interior with curving lateral veins & bold raised
// dark oxblood papillae/spots, crisp feathered pure snow-white margins,
// 6 sweeping jade filaments + burnt-saffron anthers + 3-lobed plum-jade stigma
// ---------------------------------------------------------------------------

vec4 fRenderStargazer(vec2 p, float open, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float oOuter = smoothstep(0.00, 0.74, open);
    float oInner = smoothstep(0.14, 0.88, open);
    float oStam  = smoothstep(0.32, 1.00, open);

    float breathe = 1.0 + 0.025 * u_bass + 0.010 * sin(t * 1.3);
    float twist = (1.0 - open) * 0.45;
    vec2 shDir = vec2(0.024, -0.030);
    float baseStarRot = 0.24 + twist;

    for (int w = 0; w < 2; w++) {
        float wf = float(w);
        float wOpen = (w == 0) ? oOuter : oInner;
        float wRot = baseStarRot + wf * (PI / 3.0);

        for (int i = 0; i < 3; i++) {
            float fi = float(i);
            float id = fi + wf * 3.0;
            float rnd  = fHash11(id * 19.7 + 4.3);
            float rnd2 = fHash11(id * 37.1 + 1.9);

            float pAng = wRot + fi * (TAU / 3.0) + (rnd - 0.5) * 0.035;
            float r0 = mix(0.0, 0.010, wOpen);
            float len  = mix(0.145, ((w == 0) ? 0.438 : 0.426) + (rnd2 - 0.5) * 0.018, wOpen) * breathe;
            float wMax = mix(0.042, ((w == 0) ? 0.120 : 0.138) + (rnd - 0.5) * 0.008, wOpen) * breathe;
            float bend = (rnd - 0.5) * 0.055 + 0.018 * sin(t * 0.8 + id * 1.7) * u_mid;

            float rAmp  = ((w == 0) ? 0.0095 : 0.0125) * wOpen;
            float rFreq = 16.5 + rnd * 3.5;
            float rPh   = id * 2.4 + 0.4;

            if (w == 1) {
                vec4 evSh = fPetalEval(p - shDir * 1.15, pAng, r0, r0 + len, wMax, 0.56, 0.78, bend, rAmp, rFreq, rPh, 0.32);
                float shM = smoothstep(0.036, -0.008, evSh.x) * alpha;
                col *= mix(vec3(1.0), vec3(0.30, 0.05, 0.15), shM * 0.68);
            }

            vec4 ev = fPetalEval(p, pAng, r0, r0 + len, wMax, 0.56, 0.78, bend, rAmp, rFreq, rPh, 0.32);
            float m = smoothstep(px * 1.1, -px * 1.1, ev.x);
            if (m > 0.001) {
                float u = ev.y;
                float v = clamp(ev.z, 0.0, 1.0);
                float au = abs(u);

                // --- 1. Organically Feathered PURE SNOW-WHITE Margin (sleeker, crisp, painterly!) ---
                float edgeNoise = (fValNoise(vec2(u * 8.0, v * 20.0 + id * 5.0)) - 0.5) * 0.075
                                + (fValNoise(vec2(u * 22.0, v * 40.0 + id * 2.0)) - 0.5) * 0.035;
                // Sleek snow-white margin (~14-17% width) softly feathering into hot rose-magenta!
                float whiteMargin = smoothstep(0.76, 0.89, au + edgeNoise);
                whiteMargin = max(whiteMargin, smoothstep(0.87, 0.97, v + edgeNoise * 0.45));

                // --- 2. Curving Fanning Botanical Veins & Velvety Crimson-Magenta Body ---
                // Veins curve gracefully outward from the central midrib toward the ruffled lip
                float fanCoord = au * 14.0 - v * 6.5 + sin(v * PI) * 1.4;
                float fineVein = sin(fanCoord * PI) * 0.5 + 0.5;
                float velvetCell = fValNoise(vec2(u * 38.0, v * 52.0 + id * 7.0));

                vec3 deepCrimson = vec3(0.46, 0.020, 0.18);
                vec3 richMagenta = vec3(0.85, 0.075, 0.35);
                vec3 blushPink   = vec3(0.96, 0.36,  0.62);
                vec3 snowWhite   = vec3(0.99, 0.985, 0.995);

                vec3 crimsonCol = mix(deepCrimson, richMagenta, smoothstep(0.05, 0.42, au) * 0.62 + smoothstep(0.18, 0.78, v) * 0.48);
                // Luminous hot-pink feathered halo immediately inside the snow-white margin!
                crimsonCol = mix(crimsonCol, blushPink, smoothstep(0.60, 0.82, au + edgeNoise) * 0.78);
                crimsonCol *= 0.93 + 0.09 * fineVein + (velvetCell - 0.5) * 0.04;

                vec3 alb = mix(crimsonCol, snowWhite, whiteMargin);

                // --- 3. Vivid Emerald-Lime Nectar Star radiating down the central midrib groove! ---
                float keelWidth = mix(0.28, 0.048, smoothstep(0.0, 0.68, v));
                float greenStar = exp(-pow(au / keelWidth, 2.0)) * smoothstep(0.70, 0.05, v);
                vec3 emerald = mix(vec3(0.28, 0.60, 0.12), vec3(0.76, 0.94, 0.34), smoothstep(0.55, 0.04, v));
                alb = mix(alb, emerald, clamp(greenStar * 0.95, 0.0, 0.97));

                // --- 4. Bold Raised Dark Oxblood / Maroon Velvety Papillae Spots! ---
                // Lush organic ovals/teardrops larger near lower mid-petal, tapering finer outward!
                float spotZone = smoothstep(0.10, 0.22, v) * smoothstep(0.78, 0.48, v)
                               * smoothstep(0.74, 0.52, au) * smoothstep(0.04, 0.13, au);
                float spotMask = 0.0;
                float spotHalo = 0.0;
                float spotBump = 0.0;
                if (spotZone > 0.01) {
                    vec2 spGrid = vec2(u * 7.6, v * 12.2 + id * 7.3);
                    vec2 cell = floor(spGrid);
                    vec2 f = fract(spGrid) - 0.5;
                    float sizeFalloff = mix(1.22, 0.65, smoothstep(0.18, 0.72, v));
                    for (int gx = -1; gx <= 1; gx++) {
                        for (int gy = -1; gy <= 1; gy++) {
                            vec2 cId = cell + vec2(float(gx), float(gy));
                            vec2 h = fHash22(cId + id * 13.1);
                            if (h.x > 0.28) {
                                vec2 off = (h - 0.5) * 0.64;
                                vec2 dSpot = (f - vec2(float(gx), float(gy)) - off);
                                float rad = (0.20 + 0.16 * fHash21(cId * 3.7)) * sizeFalloff;
                                // Realistic teardrop/oval papillae (slightly longer than wide, NOT thin needles!)
                                float dEll = length(vec2(dSpot.x * 1.18, dSpot.y * 0.85)) / rad;
                                float sm = smoothstep(1.02, 0.38, dEll);
                                float shl = smoothstep(1.55, 0.55, dEll);
                                spotMask = max(spotMask, sm);
                                spotHalo = max(spotHalo, shl);
                                spotBump += dSpot.x * exp(-dEll * dEll * 1.8) * 2.1;
                            }
                        }
                    }
                    spotMask *= spotZone;
                    spotHalo *= spotZone;
                    spotBump *= spotZone;
                    // Soft velvety ruby halo + crisp dark velvety oxblood-maroon papilla!
                    alb = mix(alb, vec3(0.42, 0.014, 0.14), spotHalo * 0.45);
                    alb = mix(alb, vec3(0.14, 0.004, 0.042), spotMask * 0.96);
                }

                float rSlope = 0.58 * cos(v * rFreq + rPh) * wOpen * smoothstep(0.28, 0.92, au);
                float microBump = (fineVein - 0.5) * 0.08 + spotBump * 0.48;
                float archSlope = 1.05 - 0.25 * smoothstep(0.65, 1.0, v);

                vec3 sssTint = mix(vec3(0.98, 0.18, 0.46), vec3(1.00, 0.97, 0.99), whiteMargin);
                sssTint = mix(sssTint, vec3(0.75, 0.96, 0.32), greenStar * 0.72);

                vec3 shaded = fShadePetal(
                    alb, sssTint,
                    u, v, pAng,
                    0.28,
                    0.82,
                    archSlope,
                    rSlope,
                    microBump,
                    0.30,
                    0.76 * (1.0 - spotMask * 0.65),
                    0.48 * (1.0 - spotMask * 0.75),
                    0.44
                );

                // Tiny crisp directional edge-glint ONLY on light-facing side of raised papillae (keeps centers velvety dark!)
                float spotEdgeGlint = clamp(spotBump, 0.0, 1.0) * smoothstep(0.2, 0.75, spotMask) * (1.0 - smoothstep(0.75, 0.98, spotMask));
                shaded += vec3(0.32, 0.08, 0.18) * spotEdgeGlint * (0.40 + 0.35 * u_treble);
                float whiteRimSpec = smoothstep(-0.011, -0.001, ev.x) * whiteMargin;
                shaded += vec3(0.24, 0.22, 0.26) * whiteRimSpec;

                col = mix(col, shaded, m);
                alpha = max(alpha, m);
            }
        }
    }

    // --- 6 Long Sweeping Pale-Green Filaments + Bold Burnt-Saffron Pollen Anthers ---
    if (oStam > 0.01) {
        float rC = length(p);
        col = mix(col, vec3(0.15, 0.36, 0.08), smoothstep(0.052 * oStam, 0.008, rC) * 0.74 * oStam);

        for (int s = 0; s < 6; s++) {
            float fs = float(s);
            float h1 = fHash11(fs * 21.3 + 6.1);
            float sAng = baseStarRot + fs * (TAU / 6.0) + 0.12 * sin(fs * 2.1 + 0.6);
            float sLen = (0.218 + 0.025 * sin(fs * 1.9)) * oStam * breathe;
            vec2 sDir = vec2(cos(sAng), sin(sAng));
            vec2 sStart = sDir * 0.012;
            vec2 sTip   = sDir * sLen;
            float bend  = (0.032 * ((mod(fs, 2.0) > 0.5) ? 1.0 : -1.0) + 0.008 * sin(t * 1.1 + fs)) * oStam;

            float anthTilt = sAng + PI * 0.42 + (h1 - 0.5) * 0.35;
            vec2 aDir = vec2(cos(anthTilt), sin(anthTilt));
            vec2 aNrm = vec2(-aDir.y, aDir.x);

            // 1. Floating 3D cast shadow of filament AND rust anther onto crimson petals beneath
            {
                vec2 pSh = p - shDir * 1.48;
                float tSh;
                float dFilSh = fDistCurveSeg(pSh, sStart, sTip, bend, tSh);
                vec2 dASh = pSh - sTip;
                float aLSh = dot(dASh, aDir);
                float aWSh = dot(dASh, aNrm);
                float dAnthSh = length(vec2(max(abs(aLSh) - 0.025 * oStam, 0.0), aWSh)) - 0.011 * oStam;
                float shComb = min(dFilSh - 0.004, dAnthSh);
                float shMask = smoothstep(0.024, -0.004, shComb) * alpha * oStam;
                col *= mix(vec3(1.0), vec3(0.22, 0.04, 0.11), shMask * 0.64);
            }

            // 2. Translucent jade-green -> blush-white filament
            float tSeg;
            float dFil = fDistCurveSeg(p, sStart, sTip, bend, tSeg);
            float filR = mix(0.0058, 0.0028, tSeg) * oStam;
            float mFil = smoothstep(filR + px, filR - px, dFil);
            if (mFil > 0.001) {
                float cyl = clamp(1.0 - (dFil / max(filR, 1e-4)), 0.0, 1.0);
                float lit = 0.42 + 0.70 * sqrt(cyl);
                vec3 filAlb = mix(vec3(0.54, 0.82, 0.34), vec3(0.96, 0.88, 0.88), smoothstep(0.25, 0.92, tSeg));
                vec3 filCol = filAlb * lit + vec3(0.24, 0.26, 0.18) * pow(cyl, 4.0);
                col = mix(col, filCol, mFil);
                alpha = max(alpha, mFil);
            }

            // 3. Sculpted boat-shaped velvety burnt-saffron / rust-cinnamon pollen anther!
            vec2 dA = p - sTip;
            float aL = dot(dA, aDir);
            float aW = dot(dA, aNrm);
            float aLen = 0.031 * oStam * breathe;
            float aWid = 0.0122 * oStam * breathe;
            // Gentle curved bean arch
            float aCurve = aW - 0.0038 * (1.0 - pow(clamp(aL / max(aLen, 0.001), -1.0, 1.0), 2.0));
            float taper = 1.0 - 0.32 * pow(clamp(abs(aL) / max(aLen, 0.001), 0.0, 1.0), 2.0);
            float dAnth = length(vec2(max(abs(aL) - aLen * 0.70, 0.0), aCurve / taper)) - aWid;
            float mAnth = smoothstep(px * 1.1, -px * 1.1, dAnth);
            if (mAnth > 0.001) {
                vec2 uvA = vec2(aL / max(aLen, 0.001), aCurve / max(aWid * taper, 0.001));
                float grain = fValNoise(uvA * 19.0 + fs * 11.3);
                float grain2 = fValNoise(uvA * 40.0 - fs * 5.1);
                float sacGroove = exp(-abs(uvA.y) * 8.5) * 0.50;
                vec3 nA = normalize(vec3(
                    (aDir * uvA.x * 0.55 + aNrm * uvA.y * 0.90) + (grain - 0.5) * 0.28,
                    0.76
                ));
                float aLit = clamp((dot(nA, KEY_LIGHT) + 0.30) / 1.30, 0.0, 1.0);
                float aRim = pow(1.0 - clamp(nA.z, 0.0, 1.0), 2.0);

                vec3 rustDeep   = vec3(0.42, 0.09, 0.015);
                vec3 burntRust  = vec3(0.84, 0.30, 0.045);
                vec3 goldPollen = vec3(1.00, 0.68, 0.16);
                vec3 aCol = mix(rustDeep, burntRust, aLit);
                aCol = mix(aCol, goldPollen, smoothstep(0.44, 0.86, grain * 0.6 + grain2 * 0.4) * (0.48 + 0.38 * aLit));
                aCol *= 1.0 - sacGroove * 0.48;
                aCol += goldPollen * aRim * 0.48;

                col = mix(col, aCol, mAnth);
                alpha = max(alpha, mAnth);
            }
        }

        // --- Sculpted Curved Style + Velvety Tri-Lobed Plum-Blushed Jade Stigma ---
        vec2 stigPos = vec2(-0.022, 0.020) * oStam * breathe;
        float tStSh;
        float dStSh = min(
            fDistCurveSeg(p - shDir * 1.65, vec2(0.0), stigPos, 0.01, tStSh) - 0.005,
            length(p - shDir * 1.65 - stigPos) - 0.024 * oStam
        );
        col *= mix(vec3(1.0), vec3(0.18, 0.05, 0.09), smoothstep(0.022, -0.004, dStSh) * 0.68 * oStam);

        float tSt;
        float dStyle = fDistCurveSeg(p, vec2(0.0), stigPos, 0.008, tSt);
        float mStyle = smoothstep(0.0078 * oStam + px, 0.0078 * oStam - px, dStyle);
        if (mStyle > 0.001) {
            float cS = clamp(1.0 - dStyle / max(0.0078 * oStam, 1e-4), 0.0, 1.0);
            vec3 stCol = mix(vec3(0.44, 0.72, 0.28), vec3(0.86, 0.95, 0.68), sqrt(cS));
            col = mix(col, stCol, mStyle);
            alpha = max(alpha, mStyle);
        }

        // Smooth unified clover-shaped velvety 3-lobed lily stigma (deep wine-rose clefts + moist jade lobes)
        vec2 dStig = p - stigPos;
        float rSt = length(dStig);
        float aSt = atan(dStig.y, dStig.x) - 0.42;
        float cloverR = (0.0195 + 0.0062 * cos(aSt * 3.0)) * oStam * breathe;
        float dClov = rSt - cloverR;
        float mClov = smoothstep(px * 1.2, -px * 1.2, dClov);
        if (mClov > 0.001) {
            // Sculpted 3-way central Y-crease + rounded dome lobes
            float lobeCrease = exp(-pow(abs(sin(aSt * 1.5)), 2.0) * 14.0) * smoothstep(cloverR, 0.002, rSt);
            vec2 uvC = dStig / max(cloverR, 1e-4);
            vec3 nC = normalize(vec3(uvC * 0.85, sqrt(max(0.08, 1.0 - dot(uvC, uvC)))));
            float litC = clamp((dot(nC, KEY_LIGHT) + 0.28) / 1.28, 0.0, 1.0);
            float specC = pow(clamp(dot(nC, normalize(KEY_LIGHT + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 26.0);
            vec3 baseLobe = mix(vec3(0.56, 0.16, 0.34), vec3(0.76, 0.88, 0.52), smoothstep(0.18, 0.82, litC));
            baseLobe = mix(baseLobe, vec3(0.32, 0.05, 0.18), lobeCrease * 0.72);
            baseLobe += vec3(0.98, 0.92, 0.96) * specC * 0.58;
            col = mix(col, baseLobe, mClov);
            alpha = max(alpha, mClov);
        }
    }

    return vec4(col, alpha);
}

// ---------------------------------------------------------------------------
// SPECIES 2: Blue Passionflower (Passiflora caerulea)
// 10 crisp alabaster-white cupped oblong-ovate tepals, dense lush multi-ring
// tri-banded corona (royal purple -> gleaming white -> deep violet ring ->
// electric sky-cobalt wavy fringe!), elevated emerald column, 5 bi-lobed
// chartreuse-gold anthers & 3 sleek curving plum-violet stigmas!
// ---------------------------------------------------------------------------

vec4 fRenderPassionflower(vec2 p, float open, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float oTepal  = smoothstep(0.00, 0.68, open);
    float oCorona = smoothstep(0.18, 0.88, open);
    float oCol    = smoothstep(0.36, 1.00, open);

    float breathe = 1.0 + 0.025 * u_bass + 0.010 * sin(t * 1.5);
    float twist = (1.0 - open) * 0.55;
    vec2 shDir = vec2(0.022, -0.028);
    float baseRot = 0.15 + twist;

    // --- TIERS 1 & 2: 10 Fuller Silk-Veined Alabaster-White Oblong-Pointed Tepals ---
    for (int w = 0; w < 2; w++) {
        float wf = float(w);
        float wRot = baseRot + wf * (PI / 5.0);
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float id = fi + wf * 5.0;
            float rnd = fHash11(id * 15.1 + 2.7);
            float pAng = wRot + fi * (TAU / 5.0) + (rnd - 0.5) * 0.025;

            float r0 = mix(0.0, 0.025, oTepal);
            float len  = mix(0.15, ((w == 0) ? 0.422 : 0.402) + (rnd - 0.5) * 0.014, oTepal) * breathe;
            // Slightly fuller boat-oblong petals (pwrBase 0.36, pwrTip 0.54) like authentic Passiflora!
            float wMax = mix(0.044, ((w == 0) ? 0.078 : 0.084), oTepal) * breathe;
            float bend = (rnd - 0.5) * 0.032;

            if (w == 1) {
                vec4 evSh = fPetalEval(p - shDir * 0.85, pAng, r0, r0 + len, wMax, 0.36, 0.54, bend, 0.002, 10.0, id, 0.22);
                float shM = smoothstep(0.026, -0.005, evSh.x) * alpha;
                col *= mix(vec3(1.0), vec3(0.44, 0.50, 0.72), shM * 0.54);
            }

            vec4 ev = fPetalEval(p, pAng, r0, r0 + len, wMax, 0.36, 0.54, bend, 0.0022, 10.0, id, 0.22);
            float m = smoothstep(px * 1.1, -px * 1.1, ev.x);
            if (m > 0.001) {
                float u = ev.y, v = clamp(ev.z, 0.0, 1.0);
                float silk = sin(u * 14.0) * 0.5 + 0.5;
                float grain = fValNoise(vec2(u * 22.0, v * 12.0 + id * 4.0));
                vec3 baseTint = (w == 0) ? vec3(0.84, 0.93, 0.82) : vec3(0.90, 0.94, 0.97);
                vec3 bodyWhite = vec3(0.97, 0.98, 0.995);
                vec3 alb = mix(baseTint, bodyWhite, smoothstep(0.05, 0.42, v));
                if (w == 0) {
                    // Authentic pale celadon-jade keel ridge on outer 5 sepals
                    alb = mix(alb, vec3(0.80, 0.90, 0.76), exp(-abs(u) * 14.0) * 0.45);
                }
                alb *= 0.96 + 0.045 * (silk * 0.6 + grain * 0.4);

                vec3 shaded = fShadePetal(
                    alb, vec3(0.76, 0.88, 1.00),
                    u, v, pAng,
                    0.58, 0.28, 0.72, 0.0, (silk - 0.5) * 0.075,
                    0.46, 0.62, 0.52, 0.40
                );
                float edgeRimP = smoothstep(-0.010, -0.001, ev.x) * smoothstep(0.18, 0.92, v);
                shaded += vec3(0.18, 0.24, 0.34) * edgeRimP;
                col = mix(col, shaded, m);
                alpha = max(alpha, m);
            }
        }
    }

    // --- TIER 3: Lush Multi-Tier Tri-Banded Radial Corona (108 + 68 + 44 filaments!) ---
    if (oCorona > 0.01) {
        float r = length(p);
        float maxCorR = 0.332 * oCorona * breathe;

        // Crisp floating radial starburst drop-shadow onto the white tepals beneath!
        {
            vec2 pSh = p - shDir * 1.25;
            float rSh = length(pSh);
            float aSh = atan(pSh.y, pSh.x);
            float combWave = 0.86 + 0.14 * sin(aSh * 108.0);
            float corShMask = smoothstep(maxCorR * 1.05, maxCorR * 0.52, rSh) * combWave * alpha * oCorona;
            col *= mix(vec3(1.0), vec3(0.24, 0.28, 0.56), corShMask * 0.66);
        }

        // Velvety dark royal-amethyst recessed nectar well directly under corona roots
        float darkDisc = smoothstep(0.155 * oCorona * breathe, 0.052 * oCorona * breathe, r);
        col = mix(col, vec3(0.10, 0.025, 0.24), darkDisc * 0.94 * oCorona);
        alpha = max(alpha, darkDisc * oCorona);

        // 3 concentric botanical corona rings:
        //   tier 0 (108 long silky outer filaments)
        //   tier 1 (68 lush mid-layer filaments filling out full botanical density!)
        //   tier 2 (44 short deep imperial-purple inner operculum collar filaments!)
        for (int tier = 0; tier < 3; tier++) {
            float tf = float(tier);
            float Nf = (tier == 0) ? 108.0 : ((tier == 1) ? 68.0 : 44.0);
            float secF = TAU / Nf;
            float rotF = baseRot + tf * 0.029 + 0.03 * sin(t * 0.5 + tf);

            float aF = atan(p.y, p.x) - rotF;
            float idxC = floor(aF / secF + 0.5);

            for (int k = -1; k <= 1; k++) {
                float idx = idxC + float(k);
                float id = mod(idx + Nf * 4.0, Nf) + tf * 113.0;
                float h1 = fHash11(id * 13.7 + 1.1);
                float h2 = fHash11(id * 29.3 + 4.9);

                float fAng = rotF + idx * secF + (h1 - 0.5) * 0.018;
                float c = cos(fAng), s = sin(fAng);
                vec2 dir = vec2(c, s);
                vec2 nrm = vec2(-s, c);

                float rStart = (tier == 2) ? 0.048 : 0.052;
                float rEndBase = (tier == 0) ? 0.324 : ((tier == 1) ? 0.268 : 0.132);
                float rEnd = rEndBase * (0.93 + 0.13 * h2) * oCorona * breathe;
                float len = max(rEnd - rStart, 0.002);

                float py = dot(p, dir);
                float vRaw = (py - rStart) / len;
                float vc = clamp(vRaw, 0.0, 1.0);

                // Botanical accuracy: taut radiating combs through purple & white inner rings,
                // flaring into sinuous wavy tendrils in the outer electric-blue fringe!
                float waveEnv = smoothstep(0.42, 0.96, vc);
                float waveAmp = (tier == 2 ? 0.0012 : (0.0038 + 0.0028 * h1)) * waveEnv * oCorona;
                float wave = waveAmp * sin(vc * (12.0 + h2 * 4.5) + id * 1.9 + t * (1.1 + 0.5 * u_mid));
                float pxLoc = dot(p, nrm) - wave;

                float dy = (vRaw < 0.0) ? (rStart - py) : ((vRaw > 1.0) ? (py - rEnd) : 0.0);
                float strandR = mix(0.0037, 0.00135, pow(vc, 1.25)) * (tier == 2 ? 0.85 : 1.0);
                float dStr = length(vec2(pxLoc, dy)) - strandR;

                float mStr = smoothstep(px * 0.95, -px * 0.95, dStr);
                if (mStr > 0.001) {
                    float uCyl = clamp(pxLoc / max(strandR, 1e-4), -1.0, 1.0);
                    float zCyl = sqrt(max(0.0, 1.0 - uCyl * uCyl));
                    vec3 nCyl = normalize(vec3(nrm * uCyl * 0.85 + dir * (0.3 - vc * 0.5), zCyl + 0.25));
                    float lit = 0.44 + 0.72 * clamp(dot(nCyl, KEY_LIGHT), 0.0, 1.0);
                    float spec = pow(clamp(dot(nCyl, normalize(KEY_LIGHT + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 22.0);

                    vec3 fCol;
                    if (tier == 2) {
                        // Deep velvety imperial-purple inner operculum collar tipped with lavender-white!
                        fCol = mix(vec3(0.14, 0.02, 0.30), vec3(0.46, 0.14, 0.72), smoothstep(0.1, 0.85, vc));
                        fCol = mix(fCol, vec3(0.95, 0.92, 1.00), smoothstep(0.84, 1.0, vc) * 0.75);
                    } else {
                        // Authentic multi-band Passiflora caerulea chromatic rings:
                        //   0.00-0.31: Deep royal imperial purple
                        //   0.31-0.49: Gleaming pure snow-white halo ring
                        //   0.49-0.57: Crisp thin indigo-violet accent collar (makes white ring POP!)
                        //   0.57-1.00: Electric cobalt -> iridescent cerulean sky-blue outer fringe!
                        float rNorm = (py - 0.052) / max(0.324 * oCorona * breathe - 0.052, 0.01);
                        float vb = rNorm + (h1 - 0.5) * 0.024;
                        vec3 bPurple = mix(vec3(0.15, 0.025, 0.34), vec3(0.38, 0.09, 0.64), smoothstep(0.0, 0.26, vb));
                        vec3 bWhite  = vec3(1.00, 1.00, 1.00);
                        vec3 bViolet = vec3(0.20, 0.10, 0.62);
                        vec3 bCobalt = vec3(0.09, 0.44, 0.98);
                        vec3 bSky    = vec3(0.34, 0.80, 1.00);

                        fCol = bPurple;
                        fCol = mix(fCol, bWhite,  smoothstep(0.28, 0.33, vb));
                        fCol = mix(fCol, bViolet, smoothstep(0.47, 0.51, vb));
                        fCol = mix(fCol, bCobalt, smoothstep(0.55, 0.61, vb));
                        fCol = mix(fCol, bSky,    smoothstep(0.72, 0.98, vb));

                        float specBand = fSampleSpec(clamp(mod(id, 24.0) / 23.0, 0.0, 1.0));
                        fCol += vec3(0.10, 0.28, 0.48) * smoothstep(0.58, 1.0, vb) * specBand * (0.28 + 0.35 * u_treble);
                    }

                    fCol = fCol * lit + vec3(0.48, 0.74, 1.0) * spec * 0.48;
                    col = mix(col, fCol, mStr * 0.96);
                    alpha = max(alpha, mStr);
                }
            }
        }
    }

    // --- TIER 4: Elevated Emerald Column, 5 Bi-Lobed Chartreuse-Gold Anthers & 3 Sleek Plum Stigmas ---
    if (oCol > 0.01) {
        vec2 pSh = p - shDir * 1.85;
        float rSh = length(pSh);
        col *= mix(vec3(1.0), vec3(0.10, 0.04, 0.22), smoothstep(0.148 * oCol, 0.045 * oCol, rSh) * 0.70 * oCol);

        // 5 Sculpted Lime-Green Stamen Arms + Rich Bi-Lobed Golden-Chartreuse Hinged Anthers
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float aArm = baseRot + fi * (TAU / 5.0) + 0.31;
            vec2 dir = vec2(cos(aArm), sin(aArm));
            vec2 nrm = vec2(-dir.y, dir.x);
            float armLen = 0.128 * oCol * breathe;

            {
                vec2 dASh = pSh - dir * armLen;
                float sArm = smoothstep(0.022, -0.004, length(vec2(dot(dASh, dir) * 1.4, dot(dASh, nrm) * 0.65)) - 0.022 * oCol);
                col *= mix(vec3(1.0), vec3(0.14, 0.05, 0.24), sArm * 0.60);
            }

            vec4 evArm = fPetalEval(p, aArm, 0.015 * oCol, armLen, 0.0145 * oCol, 0.30, 0.55, 0.0, 0.0, 1.0, 0.0, 0.0);
            float mArm = smoothstep(px * 1.1, -px * 1.1, evArm.x);
            if (mArm > 0.001) {
                vec3 aAlb = mix(vec3(0.36, 0.64, 0.18), vec3(0.76, 0.90, 0.34), clamp(evArm.z, 0.0, 1.0));
                vec3 aShd = fShadePetal(aAlb, vec3(0.84, 0.96, 0.40), evArm.y, clamp(evArm.z, 0.0, 1.0), aArm, -0.75, 0.0, 0.5, 0.0, 0.0, 0.46, 0.38, 0.42, 0.20);
                col = mix(col, aShd, mArm);
                alpha = max(alpha, mArm);
            }

            // Sculpted bi-lobed oblong golden anther with pollen-sac cleft & chartreuse rim
            vec2 dAn = p - dir * armLen;
            float ax = dot(dAn, nrm);
            float ay = dot(dAn, dir);
            float aW = 0.034 * oCol * breathe;
            float aH = 0.0145 * oCol * breathe;
            float notch = 1.0 - 0.16 * exp(-pow(ax / max(aW * 0.25, 0.001), 2.0));
            float dAnSdf = length(vec2(max(abs(ax) - aW * 0.56, 0.0), ay / notch)) - aH;
            float mAn = smoothstep(px * 1.1, -px * 1.1, dAnSdf);
            if (mAn > 0.001) {
                vec2 uvAn = vec2(ax / max(aW, 1e-4), ay / max(aH * notch, 1e-4));
                float grain = fValNoise(uvAn * 24.0 + fi * 9.0);
                // Deep longitudinal anther pollen-sac groove
                float crease = exp(-abs(uvAn.y) * 9.0) * 0.42;
                float crossCleft = exp(-abs(uvAn.x) * 8.0) * 0.18;
                vec3 nAn = normalize(vec3(nrm * uvAn.x * 0.55 + dir * (uvAn.y * 0.85 - sign(uvAn.y) * crease * 0.4), 0.76));
                float litAn = clamp((dot(nAn, KEY_LIGHT) + 0.30) / 1.30, 0.0, 1.0);
                vec3 anCol = mix(vec3(0.64, 0.50, 0.04), vec3(1.00, 0.88, 0.18), litAn);
                // Pale chartreuse connective collar along center
                anCol = mix(anCol, vec3(0.74, 0.90, 0.30), smoothstep(0.65, 1.0, abs(uvAn.y)) * 0.48);
                anCol *= (0.88 + 0.22 * grain) * (1.0 - crease - crossCleft);
                col = mix(col, anCol, mAn);
                alpha = max(alpha, mAn);
            }
        }

        // Elevated Glossy Emerald-Chartreuse Ovary Dome
        float ovR = 0.052 * oCol * breathe;
        float dOv = length(p) - ovR;
        float mOv = smoothstep(px * 1.2, -px * 1.2, dOv);
        if (mOv > 0.001) {
            vec2 uvOv = p / max(ovR, 1e-4);
            vec3 nOv = normalize(vec3(uvOv * 0.92, sqrt(max(0.05, 1.0 - dot(uvOv, uvOv)))));
            float litOv = clamp((dot(nOv, KEY_LIGHT) + 0.28) / 1.28, 0.0, 1.0);
            float specOv = pow(clamp(dot(nOv, normalize(KEY_LIGHT + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 24.0);
            float ovRib = sin(atan(p.y, p.x) * 6.0) * 0.5 + 0.5;
            vec3 ovCol = mix(vec3(0.20, 0.46, 0.11), vec3(0.70, 0.90, 0.34), litOv) * (0.93 + 0.10 * ovRib);
            ovCol += vec3(0.86, 0.98, 0.68) * specOv * 0.50;
            col = mix(col, ovCol, mOv);
            alpha = max(alpha, mOv);
        }

        // 3 Sleek Arching Maroon-Violet Styles with Sculpted Velvety Aubergine Stigmas!
        for (int s = 0; s < 3; s++) {
            float fs = float(s);
            float sAng = baseRot + fs * (TAU / 3.0) + 0.82;
            vec2 sDir = vec2(cos(sAng), sin(sAng));
            vec2 p0 = sDir * (0.010 * oCol);
            vec2 p1 = sDir * (0.106 * oCol * breathe);
            float bend = 0.018 * oCol;

            float tSh;
            float dSh = min(
                fDistCurveSeg(p - shDir * 0.95, p0, p1, bend, tSh) - 0.006,
                length(p - shDir * 0.95 - p1) - 0.021 * oCol
            );
            col *= mix(vec3(1.0), vec3(0.16, 0.06, 0.22), smoothstep(0.022, -0.004, dSh) * 0.65 * oCol);

            // Graceful tapered style: slender speckled pale-violet stalk flaring subtly to deep plum
            float tS;
            float dSt = fDistCurveSeg(p, p0, p1, bend, tS);
            float stW = mix(0.0062, 0.0110, pow(tS, 1.2)) * oCol * breathe;
            float mSt = smoothstep(stW + px, stW - px, dSt);
            if (mSt > 0.001) {
                float cS = clamp(1.0 - dSt / max(stW, 1e-4), 0.0, 1.0);
                vec3 sBase = mix(vec3(0.42, 0.18, 0.44), vec3(0.28, 0.05, 0.24), tS);
                vec3 sHi   = mix(vec3(0.76, 0.48, 0.74), vec3(0.58, 0.20, 0.52), tS);
                vec3 sCol = mix(sBase, sHi, sqrt(cS));
                sCol += vec3(0.92, 0.74, 0.96) * pow(cS, 4.5) * 0.36;
                col = mix(col, sCol, mSt);
                alpha = max(alpha, mSt);
            }

            // Sculpted velvet-aubergine kidney-pad stigma cap with glossy central dimple
            vec2 dCap = p - p1;
            vec2 sNrm = vec2(-sDir.y, sDir.x);
            float cx = dot(dCap, sNrm) / (0.023 * oCol * breathe);
            float cy = dot(dCap, sDir) / (0.0145 * oCol * breathe);
            // Subtle kidney-bean indent on inner face
            float cyKid = cy - 0.22 * exp(-cx * cx * 3.5);
            vec2 capUV = vec2(cx, cyKid);
            float dCapS = (length(capUV) - 1.0) * 0.0155 * oCol;
            float mCap = smoothstep(px * 1.1, -px * 1.1, dCapS);
            if (mCap > 0.001) {
                float r2 = clamp(dot(capUV, capUV), 0.0, 1.0);
                vec3 nCap = normalize(vec3(sNrm * capUV.x * 0.85 + sDir * capUV.y * 0.85, sqrt(max(0.06, 1.0 - r2))));
                float litC = clamp((dot(nCap, KEY_LIGHT) + 0.28) / 1.28, 0.0, 1.0);
                float specC = pow(clamp(dot(nCap, normalize(KEY_LIGHT + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 30.0);
                float velvetRim = pow(1.0 - nCap.z, 2.2);
                vec3 capCol = mix(vec3(0.18, 0.025, 0.16), vec3(0.54, 0.14, 0.44), litC);
                capCol += vec3(0.76, 0.34, 0.68) * velvetRim * 0.32;
                capCol += vec3(0.98, 0.84, 0.98) * specC * 0.65;
                col = mix(col, capCol, mCap);
                alpha = max(alpha, mCap);
            }
        }
    }

    return vec4(col, alpha);
}

// ---------------------------------------------------------------------------
// SPECIES 3: Royal Blue & Gold Sacred Lotus (Nymphaea caerulea)
// 22 slender layered sapphire-violet-to-periwinkle pointed petals fading to
// luminous ivory-cream at the throat around a blazing sunlit crown of
// golden-amber stamens!
// ---------------------------------------------------------------------------

vec4 fRenderBlueLotus(vec2 p, float open, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float oCal  = smoothstep(0.00, 0.58, open);
    float oW1   = smoothstep(0.08, 0.74, open);
    float oW2   = smoothstep(0.20, 0.86, open);
    float oW3   = smoothstep(0.32, 0.95, open);
    float oCore = smoothstep(0.42, 1.00, open);

    float breathe = 1.0 + 0.026 * u_bass + 0.010 * sin(t * 1.4);
    float twist = (1.0 - open) * 0.75;
    vec2 shDir = vec2(0.022, -0.028);

    // Outer Calyx: 4 Deep Nile-Teal & Violet-Rim Sepals
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        float pAng = 0.40 + fi * (TAU / 4.0) + twist * 0.4;
        float len = mix(0.16, 0.430, oCal) * breathe;
        vec4 ev = fPetalEval(p, pAng, 0.02, 0.02 + len, mix(0.036, 0.054, oCal), 0.48, 0.85, 0.02, 0.0, 1.0, 0.0, 0.45);
        float m = smoothstep(px * 1.1, -px * 1.1, ev.x);
        if (m > 0.001) {
            float u = ev.y, v = clamp(ev.z, 0.0, 1.0);
            vec3 alb = mix(vec3(0.10, 0.32, 0.24), vec3(0.20, 0.42, 0.34), v);
            alb = mix(alb, vec3(0.30, 0.24, 0.58), smoothstep(0.62, 1.0, abs(u)) * 0.58);
            vec3 shaded = fShadePetal(alb, vec3(0.32, 0.65, 0.52), u, v, pAng, 0.38, 0.14, 0.65, 0.0, 0.0, 0.36, 0.40, 0.35, 0.50);
            col = mix(col, shaded, m);
            alpha = max(alpha, m);
        }
    }

    // 3 Layered Whorls of 22 Slender Pointed Sapphire -> Periwinkle -> Ivory-Cream Petals
    for (int w = 0; w < 3; w++) {
        float wf = float(w);
        float wOpen = (w == 0) ? oW1 : ((w == 1) ? oW2 : oW3);
        float N = (w == 0) ? 8.0 : ((w == 1) ? 8.0 : 6.0);
        float sec = TAU / N;
        float baseRot = 0.14 + wf * 0.41 + twist * (0.55 + wf * 0.25);

        float aP = atan(p.y, p.x) - baseRot;
        float idxC = floor(aP / sec + 0.5);

        for (int k = -1; k <= 1; k++) {
            float idx = idxC + float(k);
            float id = mod(idx + N * 4.0, N) + wf * 13.0;
            float rnd = fHash11(id * 17.3 + 2.9);

            float pAng = baseRot + idx * sec + (rnd - 0.5) * 0.045;
            float r0L = mix(0.0, 0.018, wOpen);
            float targetLen = (w == 0) ? 0.440 : ((w == 1) ? 0.372 : 0.298);
            float len = mix(0.14 - wf * 0.015, targetLen + (rnd - 0.5) * 0.018, wOpen) * breathe;
            float targetW = (w == 0) ? 0.064 : ((w == 1) ? 0.060 : 0.054);
            float wMax = mix(0.032, targetW, wOpen) * breathe;
            float bend = (rnd - 0.5) * 0.06 + (1.0 - wOpen) * 0.16;

            vec4 evSh = fPetalEval(p - shDir * (0.85 + wf * 0.35), pAng, r0L, r0L + len, wMax, 0.50, 0.92, bend, 0.002, 10.0, id, 0.62);
            float shM = smoothstep(0.026 + wf * 0.006, -0.005, evSh.x) * alpha;
            col *= mix(vec3(1.0), vec3(0.16, 0.20, 0.50), shM * (0.48 + wf * 0.08));

            vec4 ev = fPetalEval(p, pAng, r0L, r0L + len, wMax, 0.50, 0.92, bend, 0.002, 10.0, id, 0.62);
            float m = smoothstep(px * 1.1, -px * 1.1, ev.x);
            if (m > 0.001) {
                float u = ev.y, v = clamp(ev.z, 0.0, 1.0);
                float vWarp = (fValNoise(vec2(u * 4.0, v * 5.0 + id)) - 0.5) * 0.4;
                float veins = sin((u * 11.0 + vWarp) * PI) * 0.5 + 0.5;

                vec3 creamBase  = vec3(0.99, 0.96, 0.80);
                vec3 periwinkle = vec3(0.46, 0.64, 0.99);
                vec3 royalSapph = vec3(0.18, 0.28, 0.88);
                vec3 violetTip  = vec3(0.38, 0.22, 0.84);

                vec3 alb = mix(creamBase, periwinkle, smoothstep(0.12, 0.55, v));
                alb = mix(alb, royalSapph, smoothstep(0.48, 0.85, v));
                alb = mix(alb, violetTip,  smoothstep(0.76, 1.00, v) * 0.78);
                alb *= 0.955 + 0.06 * veins;

                vec3 sssTint = mix(vec3(1.00, 0.88, 0.44), vec3(0.48, 0.70, 1.00), smoothstep(0.15, 0.75, v));

                vec3 shaded = fShadePetal(
                    alb, sssTint,
                    u, v, pAng,
                    0.56 + wf * 0.16,
                    0.22,
                    0.76,
                    0.0,
                    (veins - 0.5) * 0.065,
                    0.48, 0.60, 0.56, 0.36 + wf * 0.08
                );

                // Blazing golden sunlight reflected from stamen crown onto inner ivory cup
                float crownBounce = exp(-v * 4.5) * oCore;
                shaded += vec3(0.48, 0.32, 0.06) * crownBounce * (0.65 + 0.45 * u_bass);

                col = mix(col, shaded, m);
                alpha = max(alpha, m);
            }
        }
    }

    // Blazing Sunlit Crown of 60 Golden-Amber Stamens + Ribbed Golden Carpellary Cup
    if (oCore > 0.01) {
        float r = length(p);
        float coreDisc = smoothstep(0.085 * oCore * breathe, 0.015, r);
        col = mix(col, vec3(0.95, 0.52, 0.06), coreDisc * 0.85 * oCore);
        col += vec3(0.68, 0.44, 0.05) * exp(-r * 13.5) * oCore * (0.82 + 0.50 * u_bass);

        for (int tier = 0; tier < 2; tier++) {
            float tf = float(tier);
            float Ns = (tier == 0) ? 36.0 : 24.0;
            float secS = TAU / Ns;
            float rotS = tf * 0.14 + 0.06 * sin(t * 0.7);
            float aS = atan(p.y, p.x) - rotS;
            float idxC = floor(aS / secS + 0.5);

            for (int k = -1; k <= 1; k++) {
                float idx = idxC + float(k);
                float id = mod(idx + Ns * 4.0, Ns) + tf * 43.0;
                float h1 = fHash11(id * 19.1 + 3.3);
                float h2 = fHash11(id * 37.7 + 1.9);
                float sAng = rotS + idx * secS + (h1 - 0.5) * 0.07;
                float sLen = ((tier == 0) ? 0.160 : 0.112) * (0.84 + 0.28 * h1) * oCore * breathe;
                float wSt  = (tier == 0) ? 0.0095 : 0.0088;
                float sBend = (h2 - 0.5) * 0.24 + 0.08 * sin(t * 0.9 + id);

                vec4 evSh = fPetalEval(p - shDir * 0.55, sAng, 0.022 * oCore, sLen, wSt * oCore, 0.32, 0.65, sBend, 0.0, 1.0, 0.0, 0.35);
                col *= mix(vec3(1.0), vec3(0.45, 0.24, 0.08), smoothstep(0.014, -0.002, evSh.x) * 0.42 * oCore);

                vec4 evS = fPetalEval(p, sAng, 0.022 * oCore, sLen, wSt * oCore, 0.32, 0.65, sBend, 0.0, 1.0, 0.0, 0.35);
                float mS = smoothstep(px * 1.1, -px * 1.1, evS.x);
                if (mS > 0.001) {
                    float u = evS.y, v = clamp(evS.z, 0.0, 1.0);
                    vec3 stAlb = mix(vec3(0.98, 0.58, 0.06), vec3(1.00, 0.89, 0.22), smoothstep(0.05, 0.72, v));
                    if (tier == 0) {
                        stAlb = mix(stAlb, vec3(0.46, 0.60, 0.98), smoothstep(0.76, 1.0, v) * 0.56);
                    }
                    vec3 stShd = fShadePetal(stAlb, vec3(1.0, 0.84, 0.26), u, v, sAng, -0.75, 0.0, 0.75, 0.0, 0.0, 0.52, 0.45, 0.65, 0.22);
                    col = mix(col, stShd, mS * oCore);
                    alpha = max(alpha, mS * oCore);
                }
            }
        }

        float cupR = 0.042 * oCore * breathe;
        float mCup = smoothstep(cupR + px, cupR - px, r);
        if (mCup > 0.001) {
            float rays = 0.5 + 0.5 * cos(atan(p.y, p.x) * 14.0);
            float bowl = smoothstep(0.0, cupR, r);
            vec3 cCol = mix(vec3(0.82, 0.36, 0.03), vec3(1.00, 0.86, 0.24), bowl * 0.75 + rays * 0.25);
            cCol += vec3(0.45, 0.32, 0.05) * pow(1.0 - bowl, 2.0) * (0.6 + 0.5 * u_treble);
            col = mix(col, cCol, mCup);
            alpha = max(alpha, mCup);
        }
    }

    return vec4(col, alpha);
}

vec4 fRenderSpecies(int sp, vec2 p, float open, float t, float px) {
    // Tight bloom-scaled bounding circle saves ~60% of pixels normally and >92% during bud crossfade
    float maxR = mix(0.24, 0.58, clamp(open, 0.0, 1.0));
    if (dot(p, p) > maxR * maxR) return vec4(0.0);
    if (sp == 0) return fRenderCereus(p, open, t, px);
    if (sp == 1) return fRenderStargazer(p, open, t, px);
    if (sp == 2) return fRenderPassionflower(p, open, t, px);
    return fRenderBlueLotus(p, open, t, px);
}

// ---------------------------------------------------------------------------
// Floating Bioluminescent Pollen Motes & Shimmer Bokeh
// ---------------------------------------------------------------------------

vec3 fRenderPollenField(vec2 uv, float t, vec3 pollenCol, float dissolveBurst, float overlayOnly) {
    vec3 glow = vec3(0.0);

    for (int i = 0; i < 30; i++) {
        float fi = float(i);
        float h1 = fHash11(fi * 17.3 + 0.7);
        float h2 = fHash11(fi * 31.7 + 2.3);
        float h3 = fHash11(fi * 53.1 + 9.1);

        float life = fract(h1 + t * (0.045 + 0.042 * h2) + dissolveBurst * 0.22);
        float ang = h3 * TAU + t * (0.14 + 0.10 * (h1 - 0.5)) + sin(life * 5.0 + fi) * 0.35;
        float rad = mix(0.08, 0.72, pow(life, 0.78)) * (overlayOnly > 0.5 ? 0.82 : 1.15);

        vec2 pos = vec2(cos(ang), sin(ang)) * rad;
        if (overlayOnly < 0.5) pos.x *= 1.20;

        float d = length(uv - pos);
        float size = mix(0.0024, 0.010, h3 * h3);
        if (d > size * 10.0) continue;
        float fade = sin(life * PI);
        float twinkle = 0.58 + 0.42 * sin(t * (3.5 + 4.0 * h2) + fi * 4.1);
        float boost = (0.72 + 0.65 * u_treble + 0.45 * u_drum) * (1.0 + 1.4 * dissolveBurst);

        float core = exp(-pow(d / size, 2.0));
        float halo = exp(-d / (size * 3.8)) * 0.34;

        vec3 tint = mix(pollenCol, vec3(1.0, 0.98, 0.92), h2 * 0.55);
        glow += tint * (core + halo) * fade * twinkle * boost * 0.44;
    }

    return glow;
}

// ---------------------------------------------------------------------------
// Main Scene Entry Point
// ---------------------------------------------------------------------------

vec3 renderScene(vec2 fragCoord) {
    float minDim = min(u_resolution.x, u_resolution.y);
    vec2 uv = (fragCoord - 0.5 * u_resolution) / minDim;
    float px = 1.0 / minDim;

    // Smooth unified time flowing at 1s/s with both u_time and u_audioTime
    float flowT = 0.62 * u_time + 0.38 * u_audioTime;
    const float CYCLE = 9.0;

    float cycF = flowT / CYCLE;
    int spCurr = int(mod(floor(cycF), 4.0));
    int spNext = int(mod(floor(cycF) + 1.0, 4.0));
    float phase = fract(cycF);

    float transT = smoothstep(0.84, 1.00, phase);

    // BBC macro time-lapse unfurling: coiled bud -> unfurling -> full radiant bloom
    float openCurr = 0.08 + 0.92 * smoothstep(0.02, 0.54, phase);
    openCurr = clamp(openCurr + 0.04 * u_bass * smoothstep(0.25, 0.60, phase), 0.0, 1.04);
    float openNext = 0.06 + 0.12 * transT;

    SpeciesPalette pal = fMixPalette(fGetPalette(spCurr), fGetPalette(spNext), transT);

    bool isOverlay = (u_blendMode != 0);
    vec3 col = isOverlay ? vec3(0.0) : fRenderKaleidoscope(uv, flowT, pal);

    vec2 flowerUV = uv - vec2(0.007 * sin(flowT * 0.42), 0.005 * cos(flowT * 0.37));
    float slowTurn = flowT * 0.055 + 0.025 * sin(u_beatCount * 0.5);
    vec2 pCurr = fRot(-slowTurn) * flowerUV;

    vec4 bloomCurr = fRenderSpecies(spCurr, pCurr, openCurr, flowT, px);

    // Organic shimmering pollen-petal dissolve (only evaluate fbm noise during actual transition!)
    float currVis = 1.0;
    float dissolveRim = 0.0;
    if (transT > 0.001) {
        float dissolveNoise = fFbm(uv * 6.5 + vec2(flowT * 0.4, -flowT * 0.3));
        currVis = 1.0 - smoothstep(0.0, 1.0, transT * 1.25 - dissolveNoise * 0.35);
        dissolveRim = smoothstep(0.10, 0.55, transT) * (1.0 - currVis) * bloomCurr.a;
    }

    // Smooth studio macro drop-shadow behind the hero bloom (no blotchy edges!)
    if (!isOverlay) {
        float rFl = length(flowerUV - vec2(0.026, -0.034));
        float heroShadow = smoothstep(0.49, 0.14, rFl) * smoothstep(0.0, 0.45, openCurr) * currVis;
        col *= mix(1.0, 0.36, heroShadow * 0.78);
    }

    float aCurr = bloomCurr.a * currVis;
    col = mix(col, bloomCurr.rgb, aCurr);
    col += pal.pollen * dissolveRim * 0.85;

    if (transT > 0.001) {
        vec2 pNext = fRot(-(slowTurn + 0.45)) * flowerUV;
        vec4 bloomNext = fRenderSpecies(spNext, pNext, openNext, flowT, px);
        float aNext = bloomNext.a * smoothstep(0.25, 0.95, transT);
        col = mix(col, bloomNext.rgb, aNext);
    }

    float dissolveBurst = sin(transT * PI);
    col += fRenderPollenField(uv, flowT, pal.pollen, dissolveBurst, isOverlay ? 1.0 : 0.0);

    // Gentle filmic highlight protection
    if (!isOverlay) {
        col = col / (1.0 + 0.16 * col);
        col = pow(clamp(col, 0.0, 1.0), vec3(0.97));
    } else {
        col = clamp(col, 0.0, 1.0);
    }

    return col;
}
