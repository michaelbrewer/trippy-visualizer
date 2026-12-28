// Exotic Bloom Cycle
// BBC Planet Earth macro time-lapse visualizer cycling 3 extraordinary exotic
// hero flowers (Moonflower, King Protea, Colorful Black Bat Flower) framed by
// a color-shifting 12-fold optical kaleidoscope.

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// Macro studio key light (upper-left-front) and cool-iridescent rim backlight
const vec3 KEY_LIGHT = normalize(vec3(-0.42, 0.56, 0.71));
const vec3 RIM_LIGHT = normalize(vec3( 0.54, -0.36, 0.76));

// ---------------------------------------------------------------------------
// Hash, Value Noise, FBM & Spectral Helpers (no reserved `noise` identifiers)
// ---------------------------------------------------------------------------

float eHash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float eHash21(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float eValNoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = eHash21(i);
    float b = eHash21(i + vec2(1.0, 0.0));
    float c = eHash21(i + vec2(0.0, 1.0));
    float d = eHash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float eFbm(vec2 p) {
    float v = 0.0;
    float amp = 0.54;
    mat2 rot = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 3; i++) {
        v += amp * eValNoise(p);
        p = rot * p * 2.04 + vec2(17.1, 31.7);
        amp *= 0.48;
    }
    return v;
}

mat2 eRot(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float eSampleSpec(float t) {
    float x = clamp(t, 0.0, 1.0) * 23.0;
    int i0 = int(floor(x));
    int i1 = min(i0 + 1, 23);
    float f = fract(x);
    return mix(u_spectrum[i0], u_spectrum[i1], f);
}

float eDistSeg(vec2 p, vec2 a, vec2 b, out float tOut) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    tOut = h;
    return length(pa - ba * h);
}

float eDistCurveSeg(vec2 p, vec2 a, vec2 b, float bend, out float tOut) {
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
// Harmonizing Species Palettes (for 12-fold kaleidoscope & ambient aura)
// ---------------------------------------------------------------------------

struct ExoticPalette {
    vec3 deepBg;
    vec3 jewelA;
    vec3 jewelB;
    vec3 jewelC;
    vec3 silkHi;
    vec3 filigree;
    vec3 pollen;
};

ExoticPalette eGetPalette(int sp) {
    ExoticPalette pal;
    if (sp == 0) {
        // Moonflower: deep midnight indigo, moonlight silver-aqua, luminous sea-emerald, spun silver-gold
        pal.deepBg   = vec3(0.008, 0.016, 0.052);
        pal.jewelA   = vec3(0.04, 0.13, 0.44);
        pal.jewelB   = vec3(0.03, 0.39, 0.36);
        pal.jewelC   = vec3(0.14, 0.24, 0.48);
        pal.silkHi   = vec3(0.70, 0.94, 1.00);
        pal.filigree = vec3(0.92, 0.90, 0.74);
        pal.pollen   = vec3(0.96, 0.97, 0.76);
    } else if (sp == 1) {
        // King Protea: deep royal burgundy, burnished rose-gold, warm copper-amber, velvet plum
        pal.deepBg   = vec3(0.044, 0.008, 0.026);
        pal.jewelA   = vec3(0.48, 0.05, 0.18);
        pal.jewelB   = vec3(0.58, 0.24, 0.08);
        pal.jewelC   = vec3(0.34, 0.06, 0.28);
        pal.silkHi   = vec3(0.98, 0.66, 0.70);
        pal.filigree = vec3(0.96, 0.78, 0.54);
        pal.pollen   = vec3(1.00, 0.86, 0.54);
    } else {
        // Colorful Black Bat Flower: deep gothic ultraviolet, glowing magenta-orchid, electric teal-cyan, obsidian-gold
        pal.deepBg   = vec3(0.020, 0.006, 0.046);
        pal.jewelA   = vec3(0.30, 0.05, 0.56);
        pal.jewelB   = vec3(0.03, 0.44, 0.56);
        pal.jewelC   = vec3(0.52, 0.04, 0.40);
        pal.silkHi   = vec3(0.78, 0.44, 1.00);
        pal.filigree = vec3(0.96, 0.78, 0.34);
        pal.pollen   = vec3(1.00, 0.48, 0.88);
    }
    return pal;
}

ExoticPalette eMixPalette(ExoticPalette a, ExoticPalette b, float t) {
    ExoticPalette p;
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
// 12-Fold Optical Jewel & Liquid-Silk Kaleidoscope Background
// ---------------------------------------------------------------------------

vec3 eRenderKaleidoscope(vec2 uv, float t, ExoticPalette pal, float batBoost) {
    float r = length(uv);
    float rawAng = atan(uv.y, uv.x);

    float rotAng = rawAng + t * 0.056 + 0.028 * sin(t * 0.25);

    // 12-fold mirrored optical wedge (30 deg segments)
    float seg = TAU / 12.0;
    float aMod = mod(rotAng + PI, seg);
    float a = abs(aMod - 0.5 * seg);
    float aNorm = a / (0.5 * seg);

    vec2 kp = vec2(cos(a), sin(a)) * r;

    float specR   = eSampleSpec(clamp(r * 0.88, 0.0, 1.0));
    float specAng = eSampleSpec(clamp(aNorm * 0.72 + 0.14, 0.0, 1.0));
    float specHi  = eSampleSpec(clamp(0.55 + 0.45 * fract(r * 1.9 - t * 0.07), 0.0, 1.0));

    // Layer 1: Liquid-silk draped velvet ribbons
    float bassScale = 1.0 + 0.055 * u_bass;
    vec2 q = kp * 3.8 * bassScale;
    vec2 flowA = vec2(
        sin(q.y * 2.4 + t * 0.32) * 0.44 + eFbm(q * 1.2 + vec2(t * 0.08, -t * 0.06)) - 0.5,
        cos(q.x * 2.2 - t * 0.28) * 0.44 + eFbm(q * 1.2 + vec2(-t * 0.07, t * 0.09) + 4.3) - 0.5
    );
    vec2 silkUV = q + flowA * 1.32;

    float fold1 = sin(silkUV.x * 5.5 + sin(silkUV.y * 3.4 - t * 0.35) * 2.1 - t * 0.42);
    float fold2 = sin(silkUV.y * 6.8 - cos(silkUV.x * 3.9 + t * 0.26) * 1.8 + t * 0.31);
    float ribbon = 0.5 + 0.5 * sin((fold1 * 0.65 + fold2 * 0.55) * 2.3 + r * 5.0 - t * 0.38);
    float satinCrest = pow(ribbon, 3.2);
    float velvetCrease = smoothstep(0.0, 0.38, ribbon);

    vec3 col = mix(pal.deepBg * 0.65, pal.jewelA * 0.68, velvetCrease);
    col = mix(col, pal.jewelB * 0.78, smoothstep(0.24, 0.86, 0.5 + 0.5 * fold1) * velvetCrease * 0.84);
    col = mix(col, pal.jewelC * 0.66, smoothstep(0.35, 0.90, 0.5 + 0.5 * fold2) * 0.54);
    col += mix(pal.jewelB, pal.silkHi, 0.58) * satinCrest * (0.30 + 0.20 * specR + 0.14 * u_mid);

    // Layer 2: Interlocking stained-glass ogive jewel arches
    float filigree = 0.0;
    float crystalGlint = 0.0;

    for (int tier = 0; tier < 3; tier++) {
        float tf = float(tier);
        float aLoc = (tier == 1) ? (0.5 * seg - a) : a;
        float rInner = 0.38 + tf * 0.185;
        float rOuter = 0.64 + tf * 0.210;
        float rMid = 0.5 * (rInner + rOuter);
        float rSpan = 0.5 * (rOuter - rInner);

        float uRad = (r - rMid) / rSpan;
        float archEnv = pow(max(0.0, 1.0 - uRad * uRad), 1.28);
        archEnv *= mix(1.08, 0.86, clamp(uRad * 0.5 + 0.5, 0.0, 1.0));
        float halfAng = (0.5 * seg * 0.88) * archEnv;
        float dArch = (aLoc - halfAng) * r;
        float inBand = smoothstep(1.02, 0.94, abs(uRad));
        float inPane = smoothstep(0.004, -0.004, dArch) * inBand;

        float leadLine = smoothstep(0.012, 0.002, abs(dArch)) * inBand;
        float goldBezel = smoothstep(0.0036, 0.0005, abs(dArch)) * inBand;
        float innerGoldFil = smoothstep(0.0022, 0.0004, abs(dArch + 0.012)) * inPane;

        float uW = aLoc / max(halfAng, 1e-4);
        float bevel = smoothstep(1.0, 0.36, uW) * smoothstep(1.0, 0.25, abs(uRad));
        float facetDiag = abs(uRad) * 0.80 + uW * 0.78;
        float facetPlane = 0.52 + 0.28 * smoothstep(0.32, 0.72, facetDiag) + 0.26 * bevel;

        float bandE = eSampleSpec(clamp(0.18 + tf * 0.28 + abs(uRad) * 0.18, 0.0, 1.0));
        float ribLight = exp(-pow(uW * 2.4, 2.0)) * (0.48 + 0.38 * cos(uRad * PI * 0.85));

        vec3 glassBase = (tier == 0) ? mix(pal.jewelA, pal.jewelB, 0.42 + 0.45 * uRad)
                       : ((tier == 1) ? mix(pal.jewelB, pal.jewelC, 0.45 - 0.35 * uRad)
                                      : mix(pal.jewelC, pal.jewelB, 0.45 + 0.40 * uRad));
        vec3 paneCol = mix(col * 0.55, glassBase * 1.08, 0.76) * facetPlane;
        paneCol += mix(glassBase, pal.silkHi, 0.46) * ribLight * (0.34 + 0.42 * bandE);
        paneCol *= mix(1.0, 0.36, smoothstep(0.58, 1.0, uW));

        float spineGold = smoothstep(0.0022, 0.0004, aLoc * r) * inPane * smoothstep(0.95, 0.25, abs(uRad));
        filigree = max(filigree, spineGold * 0.42);
        float spark = exp(-length(vec2(uRad - 0.14, uW - 0.18)) * 12.0) * inPane * (0.30 + 0.75 * u_treble * bandE);
        crystalGlint += spark;

        col *= mix(1.0, 0.26, leadLine * 0.88);
        col = mix(col, paneCol, inPane * (0.68 - tf * 0.06));

        filigree = max(filigree, goldBezel * 0.82);
        filigree = max(filigree, innerGoldFil * 0.44);

        float cuspR = rOuter;
        float cuspA = (tier == 1) ? (0.5 * seg) : 0.0;
        vec2 cuspPos = vec2(cos(cuspA), sin(cuspA)) * cuspR;
        filigree = max(filigree, smoothstep(0.0085, 0.0036, length(kp - cuspPos)) * 0.92);
    }

    // Layer 3: Concentric spun-silver/gold compass rings & optical filigree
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

    float goldSheen = 0.58 + 0.42 * sin(rawAng * 4.0 + r * 11.0 - t * 0.95) + 0.32 * specHi * u_treble;
    vec3 goldCol = pal.filigree * goldSheen + vec3(0.22, 0.20, 0.12) * pow(specHi, 2.0);
    col = mix(col, goldCol, clamp(filigree * 0.74, 0.0, 0.84));
    col += mix(pal.silkHi, vec3(1.0), 0.42) * crystalGlint * 0.80;

    float specWave = sin(r * 24.0 - t * 1.4 - u_audioTime * 0.7) * 0.5 + 0.5;
    col += mix(pal.jewelB, pal.silkHi, 0.5) * pow(specWave, 4.5) * specAng * 0.14 * smoothstep(0.36, 0.84, r);

    // Layer 4: Museum velvet contrast well + backlit sanctuary halo
    float velvetWell = smoothstep(0.24, 0.64, r);
    col *= mix(0.08, 0.88, velvetWell);

    float auraRing = exp(-pow((r - 0.43) / 0.15, 2.0));
    col += mix(pal.jewelB, pal.silkHi, 0.38) * auraRing * (0.14 + 0.09 * u_bass + 0.06 * u_drum);

    // Luminous teal-ultraviolet cathedral backlight halo behind the dark velvet Bat Flower
    // so its obsidian-plum wings silhouette cleanly with dramatic contrast!
    if (batBoost > 0.001) {
        vec2 ellP = vec2(uv.x * 0.74, (uv.y - 0.04) * 1.05);
        float halo = exp(-pow(length(ellP) / 0.42, 2.0));
        float outerRim = exp(-pow((length(ellP) - 0.34) / 0.14, 2.0));
        vec3 batGlow = mix(vec3(0.30, 0.06, 0.54), vec3(0.05, 0.44, 0.56), 0.5 + 0.5 * sin(rawAng * 2.0 + t * 0.25));
        col += batGlow * (halo * 0.56 + outerRim * 0.34) * batBoost * (0.85 + 0.22 * u_bass);
    }

    float outerVig = 1.0 - smoothstep(0.64, 1.18, r) * 0.46;
    col *= outerVig;

    return col;
}

// ---------------------------------------------------------------------------
// Generic Botanical Bract/Petal SDF & Macro Velvet/Silk Shading
// ---------------------------------------------------------------------------

vec4 ePetalEval(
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

vec3 eShadePetal(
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

    float NdotL = dot(N, KEY_LIGHT);
    float diff = clamp((NdotL + 0.36) / 1.36, 0.0, 1.0);
    diff = pow(diff, 0.90);

    float rimDiff = clamp((dot(N, RIM_LIGHT) + 0.25) / 1.25, 0.0, 1.0);

    float NdotV = clamp(dot(N, V), 0.0, 1.0);
    float fres = pow(1.0 - NdotV, 2.5);

    vec3 H = normalize(KEY_LIGHT + V);
    float spec = pow(clamp(dot(N, H), 0.0, 1.0), 16.0) * gloss;
    float specTight = pow(clamp(dot(N, H), 0.0, 1.0), 56.0) * gloss * 0.42;

    float thinness = mix(0.28, 1.0, smoothstep(0.16, 0.95, v)) * mix(0.52, 1.0, smoothstep(0.24, 0.98, abs(u)));
    float sss = (0.35 + 0.65 * pow(clamp(1.0 - abs(NdotL), 0.0, 1.0), 1.4)) * thinness * sssAmt;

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
// SPECIES 0: Moonflower (Ipomoea alba)
// Smooth, seamless 5-fold corkscrew pinwheel bud -> dramatic counter-rotating
// spiral untwist with velvety overlapping celadon-pleated sectors -> wide
// luminous translucent 5-pointed star-pleated moon-white trumpet saucer with
// pearlescent pale-emerald/mint raised midrib star rays, sculpted pleated
// depth (zero blown-out flat white!), iridescent blue-silver moonlight sheen,
// moonlight-gold throat & 5 arched white stamens!
// ---------------------------------------------------------------------------

// Smooth unified outer silhouette radius for one Moonflower sector at local angle phi in [-PI/5, PI/5]
float eMoonRimRadius(float phi, float maxR, float coil, float t) {
    float sec = TAU / 5.0;
    float phiN = phi / (0.5 * sec); // [-1, +1], 0 = star ray midrib
    float aPhi = abs(phiN);

    // Graceful 5-pointed star-scalloped trumpet saucer silhouette when open (coil = 0):
    // Broad sweeping translucent snow-white saucer lobes crowned by 5 delicate pointed star cusps!
    float openStar = 0.805
                   + 0.105 * pow(0.5 + 0.5 * cos(phiN * PI), 1.05)
                   + 0.095 * exp(-pow(aPhi / 0.145, 2.0))         // crisp delicate pointed star tip!
                   - 0.024 * exp(-pow((1.0 - aPhi) / 0.24, 2.0))  // graceful shallow inter-ray scallop
                   + 0.006 * cos(phiN * PI * 4.0) * smoothstep(0.18, 0.85, aPhi);

    // Tight, plush, folded 5-pleat spiral pinwheel/corkscrew bud contour when coiled (coil = 1):
    // Rounded overlapping spiral folds (authentic untwisting Moonflower bud — NOT skinny starfish arms!)
    float pinPhase = phiN * PI;
    float pinBlade = 0.78
                   + 0.16 * cos(pinPhase - 0.52)
                   + 0.055 * cos(2.0 * pinPhase - 1.15)
                   + 0.050 * exp(-pow((phiN - 0.18) / 0.28, 2.0));

    float breatheWave = 0.004 * sin(phi * 10.0 - t * 0.45) * (1.0 - 0.6 * coil);
    return maxR * (mix(openStar, pinBlade, coil) + breatheWave);
}

vec4 eRenderMoonflower(vec2 p, float bloom, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float breathe = 1.0 + 0.022 * u_bass + 0.008 * sin(t * 1.25);

    // Opening choreography:
    // 0.00..0.35: tightly twisted 5-fold spiral pinwheel cone
    // 0.35..0.85: dramatic counter-rotating spiral untwist (twistAngle = (1 - open) * 2.1)
    // 0.85..1.00: wide luminous translucent 5-pointed star-pleated moon-white saucer
    float budExpand = smoothstep(0.00, 0.36, bloom);
    float untwist   = smoothstep(0.24, 0.88, bloom);
    float fullEase  = smoothstep(0.72, 1.00, bloom);
    float oCore     = smoothstep(0.46, 0.96, bloom);

    float coil = 1.0 - smoothstep(0.18, 0.86, bloom);
    float twistAngle = (1.0 - untwist) * 2.10;
    float spiralCurl = mix(0.0, 1.88, pow(coil, 0.86));

    float maxR = mix(0.20, 0.325, budExpand);
    maxR = mix(maxR, 0.452, untwist) * breathe;

    float baseRot = 0.30 + twistAngle;
    vec2 shDir = vec2(0.020, -0.026);

    // --- LAYER 0: 5 Delicate Emerald-Jade Calyx Sepals behind the bud/base ---
    {
        float calVis = mix(0.95, 0.36, fullEase);
        float sec = TAU / 5.0;
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float cAng = baseRot + (fi + 0.5) * sec + spiralCurl * 0.22;
            float cLen = mix(0.20, 0.23, budExpand) * mix(1.0, 0.70, untwist) * breathe;
            vec4 evC = ePetalEval(p, cAng, 0.01, cLen, 0.028, 0.45, 1.15, coil * 0.22, 0.0, 1.0, 0.0, 0.85);
            float mC = smoothstep(px * 1.2, -px * 1.2, evC.x) * calVis;
            if (mC > 0.001) {
                float u = evC.y, v = clamp(evC.z, 0.0, 1.0);
                vec3 calAlb = mix(vec3(0.16, 0.42, 0.24), vec3(0.48, 0.76, 0.50), v);
                vec3 calShd = eShadePetal(calAlb, vec3(0.46, 0.84, 0.56), u, v, cAng, -0.35, 0.14, 0.55, 0.0, 0.0, 0.32, 0.45, 0.38, 0.50);
                col = mix(col, calShd, mC);
                alpha = max(alpha, mC);
            }
        }
    }

    // --- LAYER 1: Unified Seamless 5-Fold Spiraling & Unfurling Pleated Corolla ---
    // Single coherent continuous geometry -> ZERO jagged double-contour glitches during untwist,
    // and ZERO harsh vertical seam discontinuities in full bloom!
    float r = length(p);
    float rawAng = atan(p.y, p.x);

    {
        float rn = clamp(r / max(maxR, 0.001), 0.0, 1.5);
        // Smooth logarithmic pinwheel spiral curving cleanly into the central aperture
        float angSp = rawAng - baseRot - spiralCurl * pow(rn + 0.015, 0.80);
        float sec = TAU / 5.0;
        float phi = mod(angSp + 0.5 * sec, sec) - 0.5 * sec; // [-PI/5, +PI/5]
        float phiN = phi / (0.5 * sec);                       // [-1, +1], 0 = raised green star ray
        float aPhi = abs(phiN);

        float rRim = eMoonRimRadius(phi, maxR, coil, t);

        // Compute exact smooth SDF using analytical slope normalization for ultra-crisp edges
        float epsA = 0.015;
        float rRim2 = eMoonRimRadius(phi + epsA, maxR, coil, t);
        float drdA = (rRim2 - rRim) / (epsA * max(rRim, 0.02));
        float dSaucer = (r - rRim) / sqrt(1.0 + drdA * drdA);

        float mSaucer = smoothstep(px * 1.4, -px * 1.4, dSaucer);
        if (mSaucer > 0.001) {
            float v = clamp(r / max(rRim, 0.001), 0.0, 1.0);
            float sectorIdx = floor((angSp + 0.5 * sec) / sec);

            // 1. Crisp Raised Pearlescent Pale-Emerald / Mint Star Midrib Rays (5 iconic star bands!)
            // Broad & velvety near the throat, tapering cleanly into the 5 acuminate star points!
            float ribHalfW = mix(0.26, 0.095, pow(v, 0.68));
            float ribBand  = smoothstep(ribHalfW * 1.50, ribHalfW * 0.20, aPhi);
            float ribSpine = exp(-pow(aPhi / (ribHalfW * 0.36), 2.0));
            // Delicate twin translucent flanking vein ridges bordering each mint star ray
            float ribFlank = exp(-pow((aPhi - ribHalfW * 0.82) / 0.048, 2.0)) * smoothstep(0.05, 0.25, v);

            // 2. Smooth C1-Continuous Silky Accordion Pleats (ZERO hard seam line at phiN = ±1!)
            // cos(phiN * PI) is +1 at ray, -1 at inter-ray valley, derivative = 0 at BOTH ray & valley!
            float macroArch   = 0.5 + 0.5 * cos(phiN * PI); // 1 along green ray, 0 in broad translucent valley
            float valleyTrough = pow(1.0 - macroArch, 1.55) * smoothstep(0.10, 0.92, v);
            // Smooth undulating silky pleated ripples radiating through the translucent white membrane
            float silkPleat   = cos(phiN * PI * 3.0) * smoothstep(0.14, 0.94, v) * (1.0 - ribBand * 0.78);
            float silkVeinWarp = (eValNoise(vec2(phiN * 4.5 + sectorIdx * 3.1, v * 6.5)) - 0.5) * 0.32;
            float fineSilk    = sin((aPhi * 20.0 * (1.0 - 0.24 * v) + silkVeinWarp) * PI) * 0.5 + 0.5;
            float microPearl  = eValNoise(vec2(phiN * 32.0 + sectorIdx * 4.3, v * 28.0));

            // 3. Convolute Overlapping Spiral Pleat Step (dramatic during bud & mid-spiral untwisting!)
            // Crisp curved overlap lip & rich tucked spiral shadow so the 5 pleated sectors visibly uncoil!
            float seamPhi = mod(phiN + 1.0 + 0.42, 2.0) - 1.0;
            float curlLip = exp(-pow((seamPhi - 0.12) / 0.13, 2.0)) * coil * smoothstep(0.02, 0.20, v);
            float curlShadow = smoothstep(-0.74, -0.01, seamPhi) * smoothstep(0.06, -0.04, seamPhi) * coil;
            // Subtle crisp spiral crease right along the fold tuck
            float tuckLine = exp(-pow((seamPhi + 0.02) / 0.055, 2.0)) * coil * smoothstep(0.02, 0.16, v);
            float budCeladon = smoothstep(-0.04, 0.22, seamPhi) * smoothstep(0.86, 0.22, seamPhi) * coil;

            // 4. Sculpted 3D Pleated Trumpet-Saucer Normal (C1-continuous everywhere!)
            vec2 radDir = vec2(cos(rawAng), sin(rawAng));
            vec2 tanDir = vec2(-sin(rawAng), cos(rawAng));

            float funnelSlope = mix(1.32, 0.96, untwist) * exp(-v * 2.90) - 0.32 * smoothstep(0.48, 0.98, v);
            float coneSlope   = coil * 0.95 * (1.0 - 0.40 * v);

            // Refined gentle silky sector billow (eliminates harsh plastic specular blobs!)
            float dArchN   = sin(phiN * PI) * 0.26 * smoothstep(0.08, 0.92, v);
            float dRibN    = -(phiN / (aPhi + 0.045)) * ribBand * (1.0 - ribSpine) * 0.58;
            float dPleatN  = sin(phiN * PI * 3.0) * 0.18 * smoothstep(0.14, 0.94, v) * (1.0 - ribBand * 0.72);
            float dCurlN   = -(seamPhi - 0.12) * 6.2 * curlLip * 1.25;
            float dSilkN   = (fineSilk - 0.5) * 0.065;

            vec2 nXY = radDir * (-(funnelSlope + coneSlope))
                     + tanDir * (dArchN + dRibN + dPleatN + dCurlN + dSilkN);
            vec3 N = normalize(vec3(nXY, 1.0));
            vec3 V = vec3(0.0, 0.0, 1.0);

            // 5. Balanced Luminous Moonflower Albedo (silky pearl tonal range, zero flat white clipping!)
            vec3 pearlWhite  = vec3(0.87, 0.91, 0.96);
            vec3 coolValley  = vec3(0.68, 0.79, 0.92);
            vec3 paleMint    = vec3(0.52, 0.86, 0.62);
            vec3 jadeCeladon = vec3(0.30, 0.66, 0.44);
            vec3 throatGold  = vec3(0.96, 0.94, 0.50);
            vec3 throatLime  = vec3(0.56, 0.85, 0.40);

            vec3 alb = mix(pearlWhite, coolValley, valleyTrough * 0.46 + (0.5 - 0.5 * silkPleat) * 0.20);

            // Pearlescent pale-emerald/mint raised star midrib rays with crisp luminous flanking veins!
            vec3 rayCol = mix(paleMint, jadeCeladon, coil * 0.56 + ribSpine * 0.24);
            alb = mix(alb, rayCol, ribBand * mix(0.80, 0.95, coil));
            alb = mix(alb, vec3(0.76, 0.96, 0.80), ribFlank * 0.62);

            // Outer pale-jade celadon pleats wrapping the corkscrew pinwheel bud!
            alb = mix(alb, mix(jadeCeladon, vec3(0.54, 0.85, 0.62), v), budCeladon * 0.76);

            // Glowing moonlight-gold & pale chartreuse-lime throat center!
            float throatMask = exp(-pow(v / mix(0.22, 0.35, untwist), 1.55)) * mix(0.45, 1.0, untwist);
            vec3 throatTint = mix(throatLime, throatGold, smoothstep(0.03, 0.26, v));
            alb = mix(alb, throatTint, throatMask * 0.90);

            alb *= 0.94 + 0.07 * fineSilk + (microPearl - 0.5) * 0.03;

            // 6. Museum-Grade Macro Lighting (velvety backlit silk — refined sheen, zero vinyl hotspots!)
            float NdotL = dot(N, KEY_LIGHT);
            float diff = pow(clamp((NdotL + 0.38) / 1.38, 0.0, 1.0), 0.92);
            float rimDiff = clamp((dot(N, RIM_LIGHT) + 0.24) / 1.24, 0.0, 1.0);
            float NdotV = clamp(dot(N, V), 0.0, 1.0);
            float fres = pow(1.0 - NdotV, 2.35);

            vec3 H = normalize(KEY_LIGHT + V);
            float spec = pow(clamp(dot(N, H), 0.0, 1.0), 20.0) * 0.16;
            float specTight = pow(clamp(dot(N, H), 0.0, 1.0), 64.0) * 0.14;

            float throatAO = mix(0.54, 1.0, smoothstep(0.03, 0.34, v));
            float pleatAO  = 1.0 - valleyTrough * 0.14 - curlShadow * 0.66 - tuckLine * 0.32;
            float ao = throatAO * clamp(pleatAO, 0.22, 1.0);

            vec3 shadowMoon = vec3(0.24, 0.36, 0.60);
            vec3 litCol = alb * mix(shadowMoon, vec3(1.01, 1.01, 1.03), diff) * ao;
            litCol += alb * vec3(0.62, 0.84, 1.00) * rimDiff * 0.18 * ao;

            float thinness = smoothstep(0.16, 0.94, v) * (1.0 - ribBand * 0.48);
            vec3 sssTint = mix(vec3(0.64, 0.88, 1.00), vec3(0.74, 0.96, 0.80), ribBand * 0.65);
            float sss = (0.30 + 0.70 * pow(1.0 - abs(NdotL), 1.4)) * thinness * 0.26;
            litCol += sssTint * sss * (0.50 + 0.24 * u_bass);

            // Subtle iridescent blue-silver moonlight rim sheen along the scalloped edges & curled spiral lips!
            float rimEdge = smoothstep(-0.026, -0.001, dSaucer);
            vec3 iridMoon = mix(vec3(0.46, 0.78, 1.00), vec3(0.74, 0.96, 0.98), 0.5 + 0.5 * sin(rawAng * 5.0 + v * 5.0));
            litCol += iridMoon * (fres * 0.30 + rimEdge * 0.40 + curlLip * 0.52) * (0.68 + 0.32 * u_treble);
            litCol += vec3(0.94, 0.98, 1.00) * (spec + specTight) * ao;

            // Warm glowing moonlight-gold throat radiance illuminating inner funnel walls
            float throatGlow = exp(-v * 5.4) * mix(0.42, 1.0, untwist);
            litCol += vec3(0.44, 0.46, 0.14) * throatGlow * (0.65 + 0.35 * u_bass);

            // Luminous uncoiling heart in early-to-mid spiral untwisting
            float vortexCore = exp(-r * 24.0) * coil;
            vec3 vortexTint = mix(vec3(0.34, 0.60, 0.40) * (0.45 + 0.55 * diff), vec3(0.86, 0.90, 0.46), smoothstep(0.22, 0.65, untwist));
            litCol = mix(litCol, vortexTint, vortexCore * 0.82);

            col = mix(col, litCol, mSaucer);
            alpha = max(alpha, mSaucer);
        }
    }

    // --- LAYER 2: Glowing Moonlight-Gold Throat Core, 5 Arched White Stamens & Central Stigma ---
    if (oCore > 0.01) {
        float tubeR = 0.048 * oCore * breathe;
        float mTube = smoothstep(tubeR * 1.45, tubeR * 0.18, r);
        vec3 deepThroat = mix(vec3(0.36, 0.56, 0.18), vec3(0.96, 0.94, 0.48), smoothstep(0.0, tubeR * 1.35, r));
        col = mix(col, deepThroat, mTube * 0.66 * oCore);
        col += vec3(0.52, 0.56, 0.20) * exp(-r * 18.0) * oCore * (0.72 + 0.40 * u_bass);

        // 5 Delicate Arched White Stamens nestled between the 5 emerald star rays
        float secS = TAU / 5.0;
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float sAng = baseRot + (fi + 0.5) * secS + 0.05 * sin(t * 0.85 + fi * 1.4);
            float sLen = (0.126 + 0.010 * eHash11(fi * 7.3)) * oCore * breathe;
            vec2 sDir = vec2(cos(sAng), sin(sAng));
            vec2 pA = sDir * 0.010;
            vec2 pB = sDir * sLen;
            float sBend = 0.022 * sin(fi * 2.1 + 0.5) + 0.008 * sin(t * 1.1 + fi) * u_mid;

            float tSh;
            float dFilSh = eDistCurveSeg(p - shDir * 0.48, pA, pB, sBend, tSh);
            col *= (1.0 - smoothstep(0.011, 0.0, dFilSh) * 0.34 * oCore);

            float tSeg;
            float dFil = eDistCurveSeg(p, pA, pB, sBend, tSeg);
            float wFil = mix(0.0040, 0.0021, tSeg);
            float mFil = smoothstep(wFil + px, wFil - px, dFil);
            vec3 filCol = mix(vec3(0.76, 0.90, 0.62), vec3(0.98, 0.99, 1.00), smoothstep(0.12, 0.82, tSeg));
            col = mix(col, filCol, mFil * oCore);
            alpha = max(alpha, mFil * oCore);

            // Elongated pearlescent cream-gold bilobed anther with sculpted highlight
            vec2 dA = p - pB;
            vec2 tang = normalize(sDir + vec2(-sDir.y, sDir.x) * (sBend * 2.2));
            vec2 perp = vec2(-tang.y, tang.x);
            vec2 aLoc = vec2(dot(dA, tang) / 0.0165, dot(dA, perp) / 0.0062);
            float dAnth = (length(aLoc) - 1.0) * 0.0064;
            float mAnth = smoothstep(px * 1.2, -px * 1.2, dAnth);
            if (mAnth > 0.001) {
                vec3 aN = normalize(vec3(aLoc.x * 0.45, aLoc.y * 0.74, 1.0));
                float aLit = 0.44 + 0.70 * clamp(dot(aN, KEY_LIGHT), 0.0, 1.0);
                float groove = 1.0 - 0.22 * exp(-pow(aLoc.y * 3.5, 2.0));
                vec3 anthCol = vec3(1.00, 0.94, 0.60) * aLit * groove + vec3(0.22, 0.22, 0.10) * u_treble;
                col = mix(col, anthCol, mAnth * oCore);
                alpha = max(alpha, mAnth * oCore);
            }
        }

        // Central sculpted 2-lobed pearlescent capitate stigma with soft throat shadow
        vec2 stigPos = vec2(0.004 * sin(t * 0.7), 0.005 * cos(t * 0.6)) * oCore;
        col *= mix(vec3(1.0), vec3(0.45, 0.56, 0.36), smoothstep(0.028 * oCore, 0.004 * oCore, length(p - stigPos - shDir * 0.42)) * 0.45 * oCore);

        vec2 dSt = p - stigPos;
        float dLobe1 = length(dSt - vec2(-0.007, 0.004) * oCore) - 0.013 * oCore * breathe;
        float dLobe2 = length(dSt - vec2( 0.007,-0.004) * oCore) - 0.013 * oCore * breathe;
        float dStig = min(dLobe1, dLobe2);
        float mStig = smoothstep(px * 1.2, -px * 1.2, dStig);
        if (mStig > 0.001) {
            vec3 nSt = normalize(vec3(dSt / max(0.016 * oCore, 0.001), 0.82));
            float lSt = 0.42 + 0.72 * clamp(dot(nSt, KEY_LIGHT), 0.0, 1.0);
            float gran = eValNoise(dSt * 220.0);
            vec3 stCol = mix(vec3(0.86, 0.96, 0.82), vec3(1.00, 1.00, 0.95), gran * 0.5 + 0.5) * lSt;
            stCol += vec3(0.24, 0.34, 0.30) * pow(1.0 - clamp(nSt.z, 0.0, 1.0), 2.0);
            col = mix(col, stCol, mStig);
            alpha = max(alpha, mStig);
        }
    }

    return vec4(col, alpha);
}

// ---------------------------------------------------------------------------
// SPECIES 1: King Protea (Protea cynaroides)
// 3 overlapping sculptural tiers of broad stiff pointed involucral bracts in
// rich burgundy-rose, warm coral-pink & cream-gold with plush silvery-white
// velvety frosted margins -> huge densely textured FUZZY silky ivory-white &
// champagne-gold domed core with rose-silver floret fringe & bract shadows!
// ---------------------------------------------------------------------------

vec4 eRenderKingProtea(vec2 p, float bloom, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float oOuter = smoothstep(0.00, 0.62, bloom);
    float oMid   = smoothstep(0.14, 0.78, bloom);
    float oInner = smoothstep(0.28, 0.92, bloom);
    float oDome  = smoothstep(0.32, 0.98, bloom);

    float breathe = 1.0 + 0.020 * u_bass + 0.007 * sin(t * 1.15);
    float budTwist = (1.0 - bloom) * 0.35;
    vec2 shDir = vec2(0.022, -0.028);

    // --- TIERS 1, 2, 3: Three Sculptural Sunburst Crown Tiers of Broad Pointed Bracts ---
    for (int tier = 0; tier < 3; tier++) {
        float tf = float(tier);
        float tOpen = (tier == 0) ? oOuter : ((tier == 1) ? oMid : oInner);
        float N = (tier == 0) ? 14.0 : ((tier == 1) ? 13.0 : 12.0);
        float sec = TAU / N;
        float baseRot = 0.12 + tf * 0.27 + budTwist * (0.4 + tf * 0.25);

        float aP = atan(p.y, p.x) - baseRot;
        float idxC = floor(aP / sec + 0.5);

        for (int k = -1; k <= 1; k++) {
            float idx = idxC + float(k);
            float id = mod(idx + N * 4.0, N) + tf * 19.0;
            float h1 = eHash11(id * 13.7 + 2.3);
            float h2 = eHash11(id * 29.3 + 6.1);

            float bAng = baseRot + idx * sec + (h1 - 0.5) * 0.05;

            // Broader sculptural shield-lanceolate Protea bracts (stiff pointed tips, NOT hair needles!)
            float r0 = mix(0.015, 0.052 + tf * 0.022, tOpen);
            float targetLen = (tier == 0) ? 0.340 : ((tier == 1) ? 0.386 : 0.282);
            float len = mix(0.155 - tf * 0.012, targetLen + (h2 - 0.5) * 0.020, tOpen) * breathe;
            float targetW = (tier == 0) ? 0.076 : ((tier == 1) ? 0.072 : 0.062);
            float wMax = mix(0.048, targetW + (h1 - 0.5) * 0.005, tOpen) * breathe;
            float bend = (h2 - 0.5) * 0.026;

            // Deep inter-tier cast shadow onto lower bracts
            vec4 evSh = ePetalEval(p - shDir * (0.80 + tf * 0.36), bAng, r0, r0 + len, wMax, 0.44, 0.92, bend, 0.0010, 8.0, id, 0.24);
            float shM = smoothstep(0.026 + tf * 0.006, -0.005, evSh.x) * alpha;
            col *= mix(vec3(1.0), vec3(0.24, 0.06, 0.12), shM * (0.58 + tf * 0.08));

            vec4 ev = ePetalEval(p, bAng, r0, r0 + len, wMax, 0.44, 0.92, bend, 0.0010, 8.0, id, 0.24);
            float m = smoothstep(px * 1.1, -px * 1.1, ev.x);
            if (m > 0.001) {
                float u = ev.y;
                float v = clamp(ev.z, 0.0, 1.0);
                float au = abs(u);

                // Fine longitudinal silky-leathery ridges + velvety downy epidermis
                float ridge = sin((u * (14.0 + h1 * 4.0) + (eValNoise(vec2(u * 4.0, v * 6.0 + id)) - 0.5) * 0.40) * PI) * 0.5 + 0.5;
                float velvetFuzz = eValNoise(vec2(u * 48.0 + id * 3.0, v * 68.0));

                // Plush Feathery Silvery-White Velvety Frosted Margins & Pubescent Apex Tip!
                float fuzzNoise = (eValNoise(vec2(u * 18.0, v * 48.0 + id * 7.0)) - 0.5) * 0.13
                                + (eValNoise(vec2(u * 40.0, v * 90.0 + id * 2.0)) - 0.5) * 0.06;
                float frostMargin = smoothstep(0.68, 0.93, au + fuzzNoise);
                float frostTip    = smoothstep(0.80, 0.99, v + fuzzNoise * 0.6);
                float silverFrost = clamp(max(frostMargin, frostTip * 0.92), 0.0, 1.0);

                vec3 alb;
                vec3 sssTint;
                if (tier == 0) {
                    // Outer bracts: rich deep royal burgundy-crimson -> warm velvety coral-rose
                    vec3 cBase = vec3(0.28, 0.025, 0.09);
                    vec3 cMid  = vec3(0.66, 0.12,  0.24);
                    vec3 cUp   = vec3(0.84, 0.30,  0.40);
                    alb = mix(cBase, cMid, smoothstep(0.08, 0.52, v));
                    alb = mix(alb,   cUp,  smoothstep(0.48, 0.92, v));
                    sssTint = vec3(0.92, 0.32, 0.38);
                } else if (tier == 1) {
                    // Main crown bracts: rich coral-pink & dusty rose with deep burgundy-rose keel blush!
                    vec3 cBase = vec3(0.80, 0.46, 0.38);
                    vec3 cMid  = vec3(0.84, 0.22, 0.36);
                    vec3 cUp   = vec3(0.94, 0.42, 0.54);
                    alb = mix(cBase, cMid, smoothstep(0.06, 0.42, v));
                    alb = mix(alb,   cUp,  smoothstep(0.42, 0.90, v));
                    alb = mix(alb, vec3(0.52, 0.08, 0.22), smoothstep(0.48, 0.92, v) * exp(-au * 3.4) * 0.46);
                    sssTint = vec3(0.98, 0.46, 0.56);
                } else {
                    // Inner crown bracts: warm cream-champagne gold base grading to luminous blush-pink!
                    vec3 cBase = vec3(0.96, 0.85, 0.62);
                    vec3 cMid  = vec3(0.95, 0.56, 0.62);
                    vec3 cUp   = vec3(0.92, 0.34, 0.48);
                    alb = mix(cBase, cMid, smoothstep(0.06, 0.44, v));
                    alb = mix(alb,   cUp,  smoothstep(0.44, 0.90, v));
                    sssTint = vec3(1.00, 0.72, 0.66);
                }

                alb *= 0.91 + 0.11 * ridge + (velvetFuzz - 0.5) * 0.06;

                // Silvery-white velvety frosted margins with downy micro-texture!
                vec3 silverVelvet = mix(vec3(0.86, 0.86, 0.92), vec3(1.00, 0.98, 0.98), velvetFuzz * 0.6 + 0.4);
                alb = mix(alb, silverVelvet, silverFrost * 0.86);

                float cupD = 0.72 + tf * 0.16;
                vec3 shaded = eShadePetal(
                    alb, sssTint,
                    u, v, bAng,
                    cupD,
                    -0.16,
                    0.80 - tf * 0.06,
                    0.0,
                    (ridge - 0.5) * 0.15,
                    0.26,
                    0.82,
                    0.44,
                    0.46 + tf * 0.06
                );

                // Luminous downy silver rim light along the frosted pubescent edges
                float rimLine = smoothstep(-0.016, -0.001, ev.x) * smoothstep(0.14, 0.95, v);
                shaded += vec3(0.38, 0.36, 0.42) * (rimLine * 0.75 + silverFrost * 0.24) * (0.72 + 0.28 * u_treble);

                col = mix(col, shaded, m);
                alpha = max(alpha, m);
            }
        }
    }

    // --- TIER 4: Iconic Plush Fuzzy Silky Ivory-White & Champagne-Gold Domed Core ---
    // Built from densely packed, overlapping silky tubular florets with downy radial hair fibers
    // (plush tactile botanical velvet fuzz — NEVER cracked flat Voronoi tiles!)
    if (oDome > 0.01) {
        float domeR = mix(0.068, 0.200, oDome) * breathe;
        float r = length(p);
        float a = atan(p.y, p.x);

        // Lush fine spiky-silky downy floret fringe around the dome silhouette!
        float fringeNoise = (eValNoise(vec2(a * 42.0, 2.3)) - 0.5) * 0.010
                          + (eValNoise(vec2(a * 96.0, 7.9)) - 0.5) * 0.006;
        float dDome = r - (domeR + fringeNoise);

        // Deep shadowed chalice pocket where the dome sits inside the stiff inner bracts
        float collarAO = smoothstep(domeR + 0.042, domeR - 0.008, r) * alpha;
        col *= mix(vec3(1.0), vec3(0.28, 0.08, 0.14), collarAO * 0.66 * oDome);

        float mDome = smoothstep(px * 2.2, -px * 2.2, dDome);
        if (mDome > 0.001) {
            float rn = clamp(r / max(domeR, 0.001), 0.0, 1.0);

            // 1. Dense Spiraling Phyllotaxis Tuft Stippling (soft overlapping furry tubular floret tufts!)
            // 14 concentric staggered golden-angle rings (~480 densely packed silky florets!)
            const float RINGS = 14.5;
            float rScaled = pow(rn, 0.92) * RINGS;
            float ringIdx = floor(rScaled);

            float tuftAccum = 0.0;
            float bestD = 10.0;
            vec2  bestRel = vec2(0.0);
            float bestId  = 0.0;

            vec2 pNorm = p / max(domeR, 0.001);

            for (int dr = -1; dr <= 1; dr++) {
                float rI = ringIdx + float(dr);
                if (rI < 0.0 || rI > RINGS + 1.0) continue;

                float rCenter = (rI + 0.5) / RINGS;
                float nInRing = max(1.0, floor(6.283 * max(rI, 0.55) + 0.5));
                float dTheta  = TAU / nInRing;
                float ringPhase = rI * 2.39996323; // Golden angle Fibonacci phyllotaxis!

                float aRel = a - ringPhase;
                float kCenter = floor(aRel / dTheta + 0.5);

                for (int dk = -1; dk <= 1; dk++) {
                    float kI = kCenter + float(dk);
                    float kWrap = mod(kI + nInRing * 4.0, nInRing);
                    float fId = rI * 113.0 + kWrap;

                    float jR = (eHash11(fId * 17.3 + 1.1) - 0.5) * 0.30 / RINGS;
                    float jA = (eHash11(fId * 31.7 + 4.7) - 0.5) * 0.32 * dTheta;

                    float fR = clamp(rCenter + jR, 0.0, 1.02);
                    float fA = ringPhase + kI * dTheta + jA;
                    vec2 fPos = vec2(cos(fA), sin(fA)) * fR;

                    vec2 diffV = pNorm - fPos;
                    vec2 radD = (fR > 0.02) ? normalize(fPos) : vec2(1.0, 0.0);
                    vec2 tanD = vec2(-radD.y, radD.x);
                    // Tubular florets stretch gracefully outward along the curved dome slope!
                    float elong = mix(1.0, 1.75, smoothstep(0.10, 0.96, fR));
                    vec2 localD = vec2(dot(diffV, radD) / elong, dot(diffV, tanD)) * RINGS;
                    float dCell = length(localD);

                    // Soft overlapping silky plume contribution (plush cottony tuft, NOT sharp polygon tile!)
                    tuftAccum = max(tuftAccum, exp(-dCell * dCell * 2.1));

                    if (dCell < bestD) {
                        bestD = dCell;
                        bestRel = localD;
                        bestId  = fId;
                    }
                }
            }

            float floretRnd = eHash11(bestId * 23.1 + 7.9);
            // Soft rounded velvety floret head (no dark cracked grid lines!)
            float softTuft = smoothstep(0.88, 0.15, bestD);
            float softPocket = mix(0.58, 1.0, tuftAccum);

            // 2. Ultra-Fine Radially Brushed Silky Fur/Fuzz Bristle Texture!
            // Real Protea cores shimmer with thousands of fine silky radial hairs brushing over the florets!
            float brushA = a + (eValNoise(vec2(p.x * 38.0, p.y * 38.0)) - 0.5) * 0.08;
            float silkyFur1 = eValNoise(vec2(brushA * 95.0, rn * 24.0));
            float silkyFur2 = eValNoise(vec2(brushA * 180.0 + 3.1, rn * 46.0));
            float fuzzMicro = eValNoise(vec2(p.x * 190.0, p.y * 190.0));
            float furStrand = silkyFur1 * 0.50 + silkyFur2 * 0.30 + fuzzMicro * 0.20;

            // Subtle dual Fibonacci spiral macro-shimmer across the dome (21 & 34 parastichies)
            float spiralHint = 0.5 + 0.5 * sin(a * 21.0 + rn * 18.0) * sin(a * 34.0 - rn * 26.0);

            // 3. Sculpted 3D Conical-Hemispherical Dome Normal + Soft Velvety Tuft Normal
            vec2 domeXY = p / max(domeR, 0.001);
            float domeZ = sqrt(max(0.05, 1.0 - dot(domeXY, domeXY) * 0.90));
            // Prominent sculptural conical dome peak characteristic of King Protea!
            vec3 Nmacro = normalize(vec3(domeXY * 1.28, domeZ * 0.78));
            vec3 Ntuft  = normalize(vec3(bestRel * 0.65 + (furStrand - 0.5) * 0.32, 0.95));
            vec3 N = normalize(mix(Nmacro, Ntuft, 0.34));
            vec3 V = vec3(0.0, 0.0, 1.0);

            // 4. Authentic King Protea Plush Core Palette:
            // Luminous honey-champagne central tuft peak -> velvety pearl-ivory silk dome -> rose-silver downy floret collar!
            vec3 honeyPeak   = vec3(0.96, 0.80, 0.44);
            vec3 champCream  = vec3(0.95, 0.90, 0.78);
            vec3 velvetIvory = vec3(0.94, 0.92, 0.90);
            vec3 roseFuzzTip = vec3(0.92, 0.54, 0.64);
            vec3 deepPlush   = vec3(0.56, 0.32, 0.36);

            vec3 domeAlb = mix(honeyPeak, champCream, smoothstep(0.04, 0.36, rn));
            domeAlb = mix(domeAlb, velvetIvory, smoothstep(0.30, 0.74, rn));
            // Soft rosy-pink & silver-frosted outer tubular floret collar!
            float outerCollar = smoothstep(0.68, 0.97, rn);
            domeAlb = mix(domeAlb, mix(roseFuzzTip, vec3(0.96, 0.86, 0.90), furStrand), outerCollar * 0.74);

            // Silky downy tuft highlight & soft warm rose-gold velvet shadow pockets + subtle spiral floret stippling!
            domeAlb = mix(deepPlush, domeAlb, 0.40 + 0.60 * softPocket);
            domeAlb = mix(domeAlb, vec3(1.00, 0.98, 0.95), softTuft * (0.28 + 0.18 * floretRnd) * (0.55 + 0.45 * furStrand));
            domeAlb *= 0.84 + 0.24 * furStrand + 0.07 * spiralHint;

            // 5. Lush 3D Macro Lighting + Crisp Cast Shadows from Surrounding Crown Bracts!
            float NdotL = dot(N, KEY_LIGHT);
            float diff = pow(clamp((NdotL + 0.36) / 1.36, 0.0, 1.0), 0.92);
            float rimDiff = clamp((dot(N, RIM_LIGHT) + 0.28) / 1.28, 0.0, 1.0);
            float fres = pow(1.0 - clamp(dot(Nmacro, V), 0.0, 1.0), 1.85);

            // Crisp scalloped cast shadow from the tall inner crown bracts onto the dome's shoulder!
            float lightSide = clamp(dot(normalize(p + vec2(1e-5)), normalize(KEY_LIGHT.xy)), -1.0, 1.0);
            float bractScallop = 0.5 + 0.5 * cos((a - (0.12 + 2.0 * 0.27)) * 12.0);
            float bractCast = smoothstep(0.62, 0.98, rn) * smoothstep(-0.30, 0.85, lightSide) * (0.50 + 0.50 * bractScallop);
            float edgeCupAO = mix(1.0, 0.48, smoothstep(0.72, 1.00, rn));

            // Warm rosy-taupe shadow floor on the shadowed side of the dome gives massive 3D volume!
            vec3 domeShadow = vec3(0.36, 0.22, 0.28);
            vec3 litDome = domeAlb * mix(domeShadow, vec3(1.04, 1.02, 1.00), diff) * edgeCupAO;
            litDome *= mix(vec3(1.0), vec3(0.42, 0.18, 0.26), bractCast * 0.68);
            litDome += domeAlb * vec3(1.00, 0.92, 0.90) * rimDiff * 0.20;

            // Radiant backlit silvery-ivory velvet fur halo wrapping the curved dome rim!
            litDome += vec3(0.98, 0.90, 0.94) * fres * (0.48 + 0.36 * furStrand) * (0.72 + 0.28 * u_treble);

            // Soft warm golden-honey glow emanating subtly from the silky dome apex
            float apexGlow = exp(-rn * 3.6);
            litDome += vec3(0.46, 0.30, 0.08) * apexGlow * (0.36 + 0.28 * u_bass);

            col = mix(col, litDome, mDome);
            alpha = max(alpha, mDome);
        }
    }

    return vec4(col, alpha);
}

// ---------------------------------------------------------------------------
// SPECIES 2: Colorful Black Bat Flower (Tacca chantrieri — with vivid color!)
// Lush DEEP VELVET OBSIDIAN-AUBERGINE & MIDNIGHT PLUM broad scalloped bat-wing
// bracts with 7 gracefully curved radial pleated ribs igniting in IRIDESCENT
// ROYAL VIOLET, HOT ORCHID-MAGENTA & ELECTRIC TEAL-CYAN specular sheen +
// 2 upright ruffled obsidian-violet dorsal hood bracts + 26 ultra-smooth
// flowing silk whiskers rippling to u_bass & u_mid + central glowing umbel
// cluster of ruby-amber & electric fuchsia bell florets!
// ---------------------------------------------------------------------------

// Evaluates one of the two massive sweeping bat-wing bracts (side = -1.0 left, +1.0 right)
// Returns vec4(sdf, uSpan, scVert, curvedRibPhase)
vec4 eBatWingEval(vec2 p, float side, float open, float t, float breathe) {
    vec2 q = vec2(p.x * side, p.y);

    // Subtle organic breathing sweep
    float flutter = (0.014 * sin(t * 1.1 + side * 0.7) + 0.020 * u_bass) * open;
    float rAng = (1.0 - open) * 0.56 - flutter * 0.45;
    q = eRot(rAng) * q;

    float wingLen = mix(0.14, 0.500, open) * breathe;
    vec2 wOrig = vec2(0.014, 0.012);
    vec2 rel = q - wOrig;

    float r = length(rel);
    float ang = atan(rel.y, rel.x);

    // Sweeping botanical bat-wing angular fan: gracefully arched above, scalloped bays below
    float topLim = mix(0.32, 0.78, open);
    float botLim = mix(-0.42, -0.92, open);

    float angMid  = 0.5 * (topLim + botLim);
    float angHalf = max(0.5 * (topLim - botLim), 0.05);
    float s  = (ang - angMid) / angHalf; // [-1 (lower bay), +1 (upper arch)]
    float sc = clamp(s, -1.0, 1.0);

    // 7 gracefully CURVING radial pleated ribs!
    // As r increases, ribs arch softly upward near the wing crest and drape gently downward below!
    float rNormApprox = clamp(r / max(wingLen, 0.01), 0.0, 1.2);
    float ribBend = -0.18 * rNormApprox * rNormApprox * (sc + 0.15);
    float ribCoord = (clamp(sc + ribBend, -1.0, 1.0) * 0.5 + 0.5) * 6.0; // 7 curved ribs: 0..6

    // Smooth scalloped margin between rib tips (botanical silk bat-wing bays!)
    float scallop = 0.5 + 0.5 * cos(ribCoord * TAU); // 1 at every curved rib tip, 0 in bay center!
    float scallopShaped = pow(scallop, 0.65);

    // Dramatic sweeping bat-wing silhouette:
    // Broad sweeping upper-outer arch reaching out to a graceful pointed wingtip,
    // tapering cleanly along the scalloped lower trailing membrane!
    float fanArc = sin(clamp((sc + 1.0) * 0.5, 0.0, 1.0) * PI);
    float upperSweep = mix(0.72, 1.10, smoothstep(-0.75, 0.55, sc));
    float wingTipPeak = exp(-pow((sc - 0.34) / 0.44, 2.0)) * 0.20;
    float scallopDepth = mix(0.028, 0.092, smoothstep(0.60, -0.88, sc)) * open;
    float wave = 0.012 * sin(sc * 8.0 + t * 0.60 * side) * open;

    float rOuter = wingLen * (0.44 + 0.44 * pow(max(fanArc, 0.001), 0.54) * upperSweep
                            + wingTipPeak - scallopDepth * (1.0 - scallopShaped) + wave);

    float dRad = r - rOuter;
    float dAng = (abs(s) - 1.0) * max(r * angHalf, 0.04);
    float d = max(dRad, dAng);
    d = max(d, -rel.x - 0.025);

    float uSpan = clamp(r / max(rOuter, 0.001), 0.0, 1.0);
    return vec4(d, uSpan, sc, ribCoord);
}

// Evaluates a single smooth flowing silk whisker tendril (9 analytic segments + fast AABB early-out)
vec2 eBatWhiskerEval(vec2 p, vec2 p0, vec2 dir0, float len, float droop, float curlS, float wavePh, float t, float open) {
    float curLen = len * open;
    if (curLen < 0.01) return vec2(10.0, 0.0);

    vec2 approxMid = p0 + dir0 * (curLen * 0.46) + vec2(0.0, -droop * curLen * 0.38);
    vec2 diffM = p - approxMid;
    float boundR = curLen * 0.70 + 0.04;
    if (dot(diffM, diffM) > boundR * boundR) return vec2(10.0, 0.0);

    vec2 perp0 = vec2(-dir0.y, dir0.x);
    float beatRipple = (0.014 + 0.024 * u_mid + 0.016 * u_bass) * open;

    float bestD = 10.0;
    float bestT = 0.0;
    vec2 prev = p0;

    const int SEGS = 14;
    for (int i = 1; i <= SEGS; i++) {
        float s = float(i) / float(SEGS);
        float s2 = s * s;
        float sTip = max(0.0, s - 0.55) * 2.2222;
        float ripple = beatRipple * sin(s * 4.4 - t * 2.1 + wavePh) * s * sqrt(s);
        float sCurve = curlS * curLen * sin(s * PI * 1.48 + 0.0525 * wavePh) * sqrt(s);
        float tipHook = sign(curlS + 0.001) * 0.042 * curLen * (sTip * sTip);
        vec2 pt = p0
                + dir0 * (s * curLen)
                + vec2(0.0, -droop * curLen * (s2 * 0.72 + s * s2 * 0.28))
                + perp0 * (sCurve + ripple + tipHook);

        float tLoc;
        float d = eDistSeg(p, prev, pt, tLoc);
        if (d < bestD) {
            bestD = d;
            bestT = (float(i - 1) + tLoc) / float(SEGS);
        }
        prev = pt;
    }

    return vec2(bestD, bestT);
}

vec4 eRenderBatFlower(vec2 p, float bloom, float t, float px) {
    vec3 col = vec3(0.0);
    float alpha = 0.0;

    float oWings    = smoothstep(0.02, 0.74, bloom);
    float oHoods    = smoothstep(0.12, 0.82, bloom);
    float oWhiskers = smoothstep(0.24, 0.94, bloom);
    float oUmbel    = smoothstep(0.32, 0.96, bloom);

    float breathe = 1.0 + 0.022 * u_bass + 0.008 * sin(t * 1.2);
    vec2 shDir = vec2(0.022, -0.026);

    // Lift bloom slightly above center so the 26 cascading silk whiskers drape majestically below!
    vec2 bp = p - vec2(0.0, 0.068);

    // --- LAYER 1: Two Huge Broad Undulating Scalloped VELVET OBSIDIAN-AUBERGINE Bat-Wing Bracts ---
    for (int sideI = 0; sideI < 2; sideI++) {
        float side = (sideI == 0) ? -1.0 : 1.0;

        vec4 evW = eBatWingEval(bp, side, oWings, t, breathe);
        float mW = smoothstep(px * 1.4, -px * 1.4, evW.x);
        if (mW > 0.001) {
            float uR    = evW.y; // [0..1] base -> scalloped outer wing rim
            float sc    = evW.z; // [-1..+1] lower scalloped bay -> upper wing arch
            float ribPh = evW.w; // [0..6] across 7 curved radial pleated ribs

            // Smooth C1-continuous slender botanical rib spines & lush deep velvet billowing bays!
            float ribCos   = cos(ribPh * TAU);
            float ribSin   = sin(ribPh * TAU);
            float ribDist  = abs(fract(ribPh + 0.5) - 0.5) * 2.0; // 0 right along each of the 7 curved ribs
            float ribSpine = exp(-pow(ribDist / mix(0.24, 0.11, uR), 2.0)) * smoothstep(0.03, 0.14, uR);
            float bayBowl  = 0.5 - 0.5 * ribCos;

            // Delicate transverse reticulate venation & fine dark velvet sheen micro-grain
            float crossVein = sin((uR * 28.0 + ribCos * 0.42) * PI) * 0.5 + 0.5;
            float velvetNap = eValNoise(vec2(uR * 36.0, ribPh * 18.0 + side * 4.0));

            // 3D Sculpted Pleated Wing Normal (refined organic billow, zero harsh zebra stripe glare!)
            vec2 wingDir  = normalize(vec2(side * (0.86 + 0.14 * uR), sc * 0.62));
            vec2 wingPerp = vec2(-wingDir.y, wingDir.x) * side;

            float nPleat = -ribSin * (0.44 + 0.22 * ribSpine) * smoothstep(0.04, 0.22, uR);
            float nArch  = (0.46 - uR) * 0.64 + (crossVein - 0.5) * 0.08;
            float nCup   = -sc * 0.40;

            vec3 N = normalize(vec3(wingPerp * (nPleat + nCup) + wingDir * nArch, 0.94));
            vec3 V = vec3(0.0, 0.0, 1.0);

            // AUTHENTIC VELVET OBSIDIAN-AUBERGINE & MIDNIGHT PLUM BASE!
            vec3 velvetObsidian = vec3(0.032, 0.011, 0.062);
            vec3 midnightPlum   = vec3(0.105, 0.024, 0.175);
            vec3 deepAubergine  = vec3(0.22,  0.034, 0.23);

            vec3 alb = mix(velvetObsidian, midnightPlum, 0.30 + 0.52 * (1.0 - bayBowl) + 0.24 * velvetNap);
            alb = mix(alb, deepAubergine, exp(-uR * 2.8) * 0.62 + ribSpine * 0.42);
            alb *= 0.86 + 0.18 * crossVein;

            // Sculptural Studio Macro Lighting + Multi-Band Thin-Film Iridescent Velvet Sheen!
            float NdotL = dot(N, KEY_LIGHT);
            float diff  = pow(clamp((NdotL + 0.28) / 1.28, 0.0, 1.0), 1.12);
            float rimL  = clamp((dot(N, RIM_LIGHT) + 0.24) / 1.24, 0.0, 1.0);
            float NdotV = clamp(dot(N, V), 0.0, 1.0);
            float fres  = pow(1.0 - NdotV, 2.30);

            vec3 H1 = normalize(KEY_LIGHT + V);
            vec3 H2 = normalize(RIM_LIGHT + V);
            float specBroad = pow(clamp(dot(N, H1), 0.0, 1.0), 14.0);
            float specCrisp = pow(clamp(dot(N, H1), 0.0, 1.0), 46.0);
            float specRim   = pow(clamp(dot(N, H2), 0.0, 1.0), 14.0);

            // Thin-film iridescent specular palette shifting naturally from royal violet & electric teal
            // on the upper wing arches to hot orchid-magenta along the inner throat ribs & lower folds!
            vec3 iridViolet  = vec3(0.52, 0.18, 1.00);
            vec3 iridMagenta = vec3(0.96, 0.14, 0.64);
            vec3 iridTeal    = vec3(0.06, 0.90, 0.98);

            float upperZone = smoothstep(-0.35, 0.72, sc + 0.25 * uR);
            vec3 iridSheen = mix(iridMagenta, iridViolet, smoothstep(0.10, 0.75, upperZone));
            iridSheen = mix(iridSheen, iridTeal, smoothstep(0.32, 0.92, fres * 0.95 + upperZone * 0.48 * smoothstep(0.45, 1.0, uR)));

            float pleatAO = mix(0.46, 1.0, 1.0 - bayBowl * 0.60);
            vec3 lit = alb * (0.28 + 0.82 * diff) * pleatAO;
            lit += alb * vec3(0.46, 0.26, 0.84) * rimL * 0.30 * pleatAO;

            // Sleek iridescent velvet sheen gliding along the curved ridges & sleek curved ribs!
            lit += iridSheen * (specBroad * 0.26 + specCrisp * 0.56 + specRim * 0.32) * (0.50 + 0.85 * ribSpine);
            // Crisp gleaming iridescent curved rib veins (finer botanical veins, not thick neon stripes!)
            vec3 ribVeinCol = mix(iridMagenta, mix(iridViolet, iridTeal, upperZone * 0.55), smoothstep(0.18, 0.88, uR));
            lit += ribVeinCol * ribSpine * (0.28 + 0.30 * diff + 0.18 * u_treble);

            // Iridescent peacock-teal & royal-violet velvet grazing Fresnel on curved wing shoulders
            lit += mix(iridViolet, iridTeal, smoothstep(0.22, 0.90, uR * 0.7 + upperZone * 0.4)) * fres * (0.52 + 0.30 * u_treble);

            // Subtle deep orchid-ruby translucency in the thinnest outer scalloped bays
            float thinBay = smoothstep(0.54, 0.98, uR) * bayBowl;
            lit += vec3(0.38, 0.04, 0.26) * thinBay * (0.18 + 0.14 * u_bass);

            // Razor-crisp electric teal-cyan & hot orchid-magenta rim light tracing the scalloped bat-wing outline!
            float edgeRim = smoothstep(-0.015, -0.001, evW.x) * smoothstep(0.12, 0.95, uR);
            vec3 edgeCol = mix(iridMagenta, iridTeal, smoothstep(-0.45, 0.55, sc));
            lit += edgeCol * edgeRim * (0.84 + 0.36 * u_treble);

            // Warm glowing ruby-magenta bounce near the central bell-floret umbel
            lit += vec3(0.54, 0.09, 0.34) * exp(-uR * 5.2) * oUmbel * (0.42 + 0.28 * u_bass);

            col = mix(col, lit, mW);
            alpha = max(alpha, mW);
        }
    }

    // --- LAYER 2: Two Upright Ruffled Velvet Obsidian-Plum Dorsal Hood Bracts ---
    for (int h = 0; h < 2; h++) {
        float hSide = (h == 0) ? -1.0 : 1.0;
        float hAng = PI * 0.5 + hSide * mix(0.14, 0.33, oHoods) + 0.025 * sin(t * 0.9 + hSide);
        float hLen = mix(0.12, 0.355, oHoods) * breathe;
        float hW   = mix(0.055, 0.110, oHoods) * breathe;
        float hBend = -hSide * 0.085;

        // Deep dramatic drop shadow cast onto the inner upper bat wings
        vec4 evHsh = ePetalEval(bp - shDir * 1.05, hAng, 0.01, hLen, hW, 0.48, 0.92, hBend, 0.0095 * oHoods, 14.0, hSide * 2.0, 0.48);
        float shHM = smoothstep(0.034, -0.006, evHsh.x) * alpha;
        col *= mix(vec3(1.0), vec3(0.16, 0.04, 0.24), shHM * 0.74);

        vec4 evH = ePetalEval(bp, hAng, 0.01, hLen, hW, 0.48, 0.92, hBend, 0.0095 * oHoods, 14.0, hSide * 2.0, 0.48);
        float mH = smoothstep(px * 1.2, -px * 1.2, evH.x);
        if (mH > 0.001) {
            float u = evH.y, v = clamp(evH.z, 0.0, 1.0);
            float au = abs(u);

            // Sculpted curved longitudinal velvet pleats fanning up the gothic cathedral hood bracts!
            float hPleat = 0.5 + 0.5 * cos((u * 7.0 * (1.0 - 0.22 * v)) * PI);
            float hTex   = eValNoise(vec2(u * 26.0, v * 36.0 + hSide * 5.0));

            // Deep obsidian-aubergine velvet hood grading smoothly to glowing royal violet & orchid-magenta tips!
            vec3 hBase = vec3(0.055, 0.015, 0.105);
            vec3 hMid  = vec3(0.18,  0.032, 0.28);
            vec3 hTip  = vec3(0.44,  0.07,  0.48);
            vec3 hAlb  = mix(hBase, hMid, smoothstep(0.08, 0.60, v));
            hAlb = mix(hAlb, hTip, smoothstep(0.55, 0.98, v));
            hAlb *= 0.78 + 0.30 * hPleat + (hTex - 0.5) * 0.08;

            float rSlope = 0.32 * cos(v * 14.0 + hSide * 2.0) * oHoods;
            vec3 hShd = eShadePetal(
                hAlb, vec3(0.76, 0.14, 0.62),
                u, v, hAng,
                0.68,
                0.20,
                0.70,
                rSlope,
                (hPleat - 0.5) * 0.18,
                0.56,
                0.68,
                0.42,
                0.44
            );

            // Electric cyan-teal & glowing orchid-violet iridescent rim highlighting the ruffled hood crest!
            float edgeH = smoothstep(-0.014, -0.001, evH.x) * smoothstep(0.14, 0.96, v);
            vec3 hoodRim = mix(vec3(0.86, 0.18, 0.72), vec3(0.08, 0.92, 0.98), smoothstep(0.32, 0.94, v));
            hShd += hoodRim * (edgeH * 0.85 + pow(hPleat, 3.0) * smoothstep(0.35, 0.95, v) * 0.18) * (0.72 + 0.34 * u_treble);

            col = mix(col, hShd, mH);
            alpha = max(alpha, mH);
        }
    }

    // --- LAYER 3: 24 Flowing Threadlike Whiskers (side-culled & Y-bounded for rock-solid 60+ fps!) ---
    if (oWhiskers > 0.01 && bp.y < 0.28 && abs(bp.x) < 0.74) {
        const int NUM_WHISKERS = 24;
        vec3 whiskGlow = vec3(0.0);

        for (int i = 0; i < NUM_WHISKERS; i++) {
            float fi = float(i);
            float side = (mod(fi, 2.0) < 0.5) ? -1.0 : 1.0;
            // Skip whiskers on the opposite side of the bloom immediately (halves loop work per pixel!)
            if (side * bp.x < -0.07) continue;

            float h1 = eHash11(fi * 17.3 + 1.9);
            float h2 = eHash11(fi * 31.1 + 5.3);
            float h3 = eHash11(fi * 47.7 + 8.7);
            float pairIdx = floor(fi * 0.5) / 11.0;

            // Launch gracefully upward/outward on outer pairs so whiskers arch over the dark wings before cascading!
            float launchA = mix(0.46, -1.32, pairIdx) + (h1 - 0.5) * 0.14;
            vec2 dir0 = vec2(side * cos(launchA), sin(launchA));
            vec2 p0   = vec2(side * (0.018 + 0.028 * h2), -0.006 + 0.024 * (h1 - 0.5));

            float wLen   = mix(0.42, 0.64, h2) * mix(0.92, 1.08, sin(pairIdx * PI)) * breathe;
            float droop  = mix(0.40, 0.62, h3) * mix(1.20, 0.44, pairIdx);
            float curlS  = side * (mix(0.16, 0.26, h1) * (mod(floor(fi * 0.5), 2.0) < 0.5 ? 1.0 : -0.78) + 0.08 * sin(fi * 1.9));
            float wavePh = fi * 1.31 + h3 * TAU;

            vec2 wRes = eBatWhiskerEval(bp, p0, dir0, wLen, droop, curlS, wavePh, t, oWhiskers);
            float dW = wRes.x;
            float tW = wRes.y;

            if (dW < 0.022) {
                float radW  = mix(0.0031, 0.00072, pow(tW, 0.78));
                float coreM = smoothstep(radW + px * 1.15, radW - px * 0.65, dW);
                float haloM = exp(-dW / (radW * 3.4)) * 0.42;

                // Shifting iridescent streamer palette: amethyst -> electric magenta -> turquoise-cyan -> warm gold tips!
                vec3 cAmethyst = vec3(0.60, 0.22, 1.00);
                vec3 cMagenta  = vec3(1.00, 0.18, 0.70);
                vec3 cCyan     = vec3(0.10, 0.94, 0.98);
                vec3 cGoldTip  = vec3(1.00, 0.86, 0.34);

                vec3 wCol = mix(cAmethyst, cMagenta, smoothstep(0.04, 0.38, tW));
                wCol = mix(wCol, cCyan, smoothstep(0.36, 0.76, tW));
                wCol = mix(wCol, cGoldTip, smoothstep(0.74, 0.98, tW));

                float pulse = 0.80 + 0.36 * sin(tW * 10.0 - t * 3.4 + fi * 1.5) * (0.45 + 0.55 * u_treble);
                wCol *= pulse;

                col = mix(col, wCol * 1.12, coreM * 0.95 * oWhiskers);
                whiskGlow += wCol * haloM * (0.62 + 0.44 * u_treble) * oWhiskers;
                alpha = max(alpha, clamp(coreM + haloM * 0.58, 0.0, 1.0) * oWhiskers);
            }
        }
        col += whiskGlow * 0.56;
    }

    // --- LAYER 4: Central Glowing Umbel Cluster of Dark Maroon-Purple & Ruby-Amber Bell Florets ---
    if (oUmbel > 0.01) {
        float umbR = 0.115 * oUmbel * breathe;
        float rC = length(bp);
        float mCush = smoothstep(umbR * 1.25, umbR * 0.48, rC);
        col = mix(col, vec3(0.09, 0.012, 0.12), mCush * 0.72 * oUmbel);
        col += vec3(0.62, 0.10, 0.42) * exp(-rC * 14.5) * oUmbel * (0.56 + 0.34 * u_bass);

        // 9 Glossy Dark Maroon-Purple & Electric Fuchsia Bell-Star Florets nestled in a lush umbel!
        for (int f = 0; f < 9; f++) {
            float ff = float(f);
            vec2 fPos;
            float fScale;
            if (f == 0) {
                fPos = vec2(0.0, 0.008);
                fScale = 1.10;
            } else {
                float fAng = (ff - 1.0) * (TAU / 8.0) + 0.22 + 0.05 * sin(t * 0.65 + ff);
                float fRad = (0.062 + 0.012 * eHash11(ff * 11.7)) * oUmbel * breathe;
                fPos = vec2(cos(fAng), sin(fAng) * 0.86) * fRad;
                fScale = 0.82 + 0.16 * eHash11(ff * 19.3);
            }

            vec2 fp = bp - fPos;
            float fr = length(fp);
            float fa = atan(fp.y, fp.x);
            float fRadOuter = 0.042 * fScale * oUmbel * breathe;

            // 6-lobed glossy maroon-obsidian & fuchsia bell-floret star
            float lobeStar = 0.70 + 0.30 * cos((fa + ff * 0.7) * 6.0);
            float dBell = fr - fRadOuter * lobeStar;

            float shF = smoothstep(fRadOuter * 1.28, fRadOuter * 0.28, length(fp - shDir * 0.42));
            col *= mix(vec3(1.0), vec3(0.18, 0.02, 0.12), shF * 0.55 * oUmbel);

            float mBell = smoothstep(px * 1.2, -px * 1.2, dBell);
            if (mBell > 0.001) {
                float fn = clamp(fr / max(fRadOuter * lobeStar, 0.001), 0.0, 1.0);
                vec3 nB = normalize(vec3(fp / max(fRadOuter, 0.001) * 0.90, 0.72));
                float dB = pow(clamp((dot(nB, KEY_LIGHT) + 0.38) / 1.38, 0.0, 1.0), 0.86);
                float spB = pow(clamp(dot(nB, normalize(KEY_LIGHT + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 32.0);

                // Dark glossy maroon-purple outer bell rim -> electric fuchsia -> glowing ruby-amber throat!
                vec3 bellOuter  = vec3(0.20, 0.02, 0.16);
                vec3 bellFuchs  = vec3(0.96, 0.12, 0.56);
                vec3 bellAmber  = vec3(1.00, 0.56, 0.12);
                vec3 bAlb = mix(bellAmber, bellFuchs, smoothstep(0.16, 0.62, fn));
                bAlb = mix(bAlb, bellOuter, smoothstep(0.60, 1.00, fn));

                vec3 bLit = bAlb * (0.34 + 0.88 * dB);
                bLit += vec3(1.00, 0.62, 0.90) * spB * 0.82;
                bLit += vec3(0.95, 0.32, 0.16) * exp(-fn * 3.4) * (0.48 + 0.34 * u_bass);

                // Tiny blazing golden pollen anther cluster at the center of each bell floret!
                float mAnth = smoothstep(0.0090 * fScale * oUmbel + px, 0.0040 * fScale * oUmbel - px, fr);
                vec3 anthGold = vec3(1.00, 0.92, 0.32) * (0.86 + 0.42 * u_treble);
                bLit = mix(bLit, anthGold, mAnth);

                col = mix(col, bLit, mBell);
                alpha = max(alpha, mBell);
            }
        }
    }

    return vec4(col, alpha);
}

// ---------------------------------------------------------------------------
// Species Dispatch & Floating Bioluminescent Pollen Field
// ---------------------------------------------------------------------------

vec4 eRenderSpecies(int sp, vec2 p, float bloom, float t, float px) {
    if (sp != 2) {
        float maxR = mix(0.24, 0.58, clamp(bloom, 0.0, 1.0));
        if (dot(p, p) > maxR * maxR) return vec4(0.0);
    } else {
        float bx = mix(0.26, 0.76, clamp(bloom, 0.0, 1.0));
        if (abs(p.x) > bx || p.y > 0.50 || p.y < -0.62) return vec4(0.0);
    }
    if (sp == 0) return eRenderMoonflower(p, bloom, t, px);
    if (sp == 1) return eRenderKingProtea(p, bloom, t, px);
    return eRenderBatFlower(p, bloom, t, px);
}

vec3 eRenderPollenField(vec2 uv, float t, vec3 pollenCol, float dissolveBurst, float overlayOnly) {
    vec3 glow = vec3(0.0);

    for (int i = 0; i < 30; i++) {
        float fi = float(i);
        float h1 = eHash11(fi * 17.3 + 0.7);
        float h2 = eHash11(fi * 31.7 + 2.3);
        float h3 = eHash11(fi * 53.1 + 9.1);

        float life = fract(h1 + t * (0.044 + 0.040 * h2) + dissolveBurst * 0.22);
        float ang = h3 * TAU + t * (0.14 + 0.10 * (h1 - 0.5)) + sin(life * 5.0 + fi) * 0.35;
        float rad = mix(0.08, 0.72, pow(life, 0.78)) * (overlayOnly > 0.5 ? 0.82 : 1.15);

        vec2 pos = vec2(cos(ang), sin(ang)) * rad;
        if (overlayOnly < 0.5) pos.x *= 1.20;

        float size = mix(0.0024, 0.010, h3 * h3);
        vec2 dp = uv - pos;
        float maxD = size * 10.0;
        if (dot(dp, dp) > maxD * maxD) continue;
        float d = length(dp);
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

    float flowT = 0.62 * u_time + 0.38 * u_audioTime;
    const float CYCLE = 9.0;

    float cycF = flowT / CYCLE;
    int spCurr = int(mod(floor(cycF), 3.0));
    int spNext = int(mod(floor(cycF) + 1.0, 3.0));
    float phase = fract(cycF);

    float transT = smoothstep(0.84, 1.00, phase);

    float bloomCurr = 0.04 + 0.96 * smoothstep(0.02, 0.56, phase);
    bloomCurr = clamp(bloomCurr + 0.035 * u_bass * smoothstep(0.28, 0.62, phase), 0.0, 1.0);
    float bloomNext = 0.04 + 0.14 * transT;

    ExoticPalette pal = eMixPalette(eGetPalette(spCurr), eGetPalette(spNext), transT);

    float batWeightCurr = (spCurr == 2) ? 1.0 : 0.0;
    float batWeightNext = (spNext == 2) ? 1.0 : 0.0;
    float batBoost = mix(batWeightCurr, batWeightNext, transT);

    bool isOverlay = (u_blendMode != 0);
    vec3 col = isOverlay ? vec3(0.0) : eRenderKaleidoscope(uv, flowT, pal, batBoost);

    vec2 flowerUV = uv - vec2(0.007 * sin(flowT * 0.42), 0.005 * cos(flowT * 0.37));
    float slowTurn = flowT * 0.052 + 0.022 * sin(u_beatCount * 0.5);
    float batSway  = 0.065 * sin(flowT * 0.45) + 0.020 * sin(u_beatCount * 0.5);

    float currAng = (spCurr == 2) ? batSway : slowTurn;
    vec2 pCurr = eRot(-currAng) * flowerUV;
    vec4 bloomRes = eRenderSpecies(spCurr, pCurr, bloomCurr, flowT, px);

    // In Layer 2 Overlay mode, gently lift deep dark-velvet areas of the Bat Flower above the
    // alpha-cutout threshold (0.08..0.28) so its obsidian-plum wings float cleanly with full silhouette!
    if (isOverlay && spCurr == 2 && bloomRes.a > 0.01) {
        bloomRes.rgb = max(bloomRes.rgb, vec3(0.11, 0.035, 0.16) * bloomRes.a);
    }

    float currVis = 1.0;
    float dissolveRim = 0.0;
    if (transT > 0.001) {
        float dissolveNoise = eFbm(uv * 6.5 + vec2(flowT * 0.4, -flowT * 0.3));
        currVis = 1.0 - smoothstep(0.0, 1.0, transT * 1.25 - dissolveNoise * 0.35);
        dissolveRim = smoothstep(0.10, 0.55, transT) * (1.0 - currVis) * bloomRes.a;
    }

    if (!isOverlay) {
        float rFl = length(flowerUV - vec2(0.026, -0.034));
        float heroShadow = smoothstep(0.49, 0.14, rFl) * smoothstep(0.0, 0.45, bloomCurr) * currVis;
        col *= mix(1.0, 0.36, heroShadow * 0.78);
    }

    float aCurr = bloomRes.a * currVis;
    col = mix(col, bloomRes.rgb, aCurr);
    col += pal.pollen * dissolveRim * 0.85;

    if (transT > 0.001) {
        float nextAng = (spNext == 2) ? batSway : (slowTurn + 0.45);
        vec2 pNext = eRot(-nextAng) * flowerUV;
        vec4 nextRes = eRenderSpecies(spNext, pNext, bloomNext, flowT, px);
        if (isOverlay && spNext == 2 && nextRes.a > 0.01) {
            nextRes.rgb = max(nextRes.rgb, vec3(0.11, 0.035, 0.16) * nextRes.a);
        }
        float aNext = nextRes.a * smoothstep(0.25, 0.95, transT);
        col = mix(col, nextRes.rgb, aNext);
    }

    float dissolveBurst = sin(transT * PI);
    col += eRenderPollenField(uv, flowT, pal.pollen, dissolveBurst, isOverlay ? 1.0 : 0.0);

    if (!isOverlay) {
        col = col / (1.0 + 0.15 * col);
        col = pow(clamp(col, 0.0, 1.0), vec3(0.97));
    } else {
        col = clamp(col, 0.0, 1.0);
    }

    return col;
}
