// Option 4: Bioluminescent Moonlight Conservatory
// Sculpted 3D subsurface-lit translucent porcelain/glass botanicals over a faceted origami crystal kaleidoscope.

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

// --- Utility & Procedural Helpers (never named noise/noise1..4) ---

// Standard mathematical counter-clockwise rotation (GLSL mat2 is column-major)
mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
}

float hash21(vec2 p) {
    p = fract(p * vec2(234.34, 435.345));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float specSample(float idxNorm) {
    float f = clamp(idxNorm, 0.0, 0.999) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    return mix(u_spectrum[i0], u_spectrum[i1], fract(f));
}

float sdSegment(vec2 p, vec2 a, vec2 b, out float tOut) {
    vec2 pa = p - a, ba = b - a;
    tOut = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * tOut);
}

vec3 filmicTone(vec3 x) {
    // Rich ACES-inspired rolloff preserving deep jewel chroma and luminous porcelain highlights
    vec3 a = x * (2.51 * x + 0.03);
    vec3 b = x * (2.43 * x + 0.59) + 0.14;
    return clamp(a / b, 0.0, 1.0);
}

// --- Background: Sleek Faceted Origami Crystal Kaleidoscope ---

vec2 kaleidoFold(vec2 p, float sectors, out float seamDist) {
    float a = atan(p.y, p.x);
    float r = length(p);
    float seg = TAU / sectors;
    float m = mod(a + PI, seg) - seg * 0.5;
    seamDist = abs(sin(m)) * r;
    float af = abs(m);
    return vec2(cos(af), sin(af)) * r;
}

vec3 renderOrigamiKaleidoscope(vec2 p, vec2 cHero, vec2 cLily, vec2 cLotus) {
    // Graceful crystalline prism rotation across time & audio
    float tRot = u_time * 0.13 + u_audioTime * 0.05;
    vec2 rp = rot2(tRot) * p;

    float seam12, seam6;
    vec2 kp = kaleidoFold(rp, 12.0, seam12);
    kaleidoFold(rot2(PI / 12.0) * rp, 6.0, seam6);

    // Smooth axial glide inside the mirrored origami prism chamber
    float tSlide = u_audioTime * 0.075;
    vec2 q = (kp + vec2(tSlide, 0.055 * sin(u_audioTime * 0.28))) * 3.85;

    // Exact equilateral triangular lattice (simplex barycentric facets)
    const float kSqrt3 = 1.7320508;
    vec2 s = vec2(q.x - q.y / kSqrt3, q.y * 2.0 / kSqrt3);
    vec2 cell = floor(s);
    vec2 f = fract(s);

    float upper = step(1.0, f.x + f.y);
    vec3 bary;
    vec2 triId;
    if (upper < 0.5) {
        bary = vec3(1.0 - f.x - f.y, f.x, f.y);
        triId = cell * 2.0;
    } else {
        bary = vec3(f.x + f.y - 1.0, 1.0 - f.x, 1.0 - f.y);
        triId = cell * 2.0 + 1.0;
    }

    float mainEdge = min(bary.x, min(bary.y, bary.z));

    // Subdivide each triangle into 3 folded 3D origami pyramid facets meeting at centroid
    vec3 subN;
    float subId;
    float foldCrease;
    float d01 = abs(bary.x - bary.y);
    float d12 = abs(bary.y - bary.z);
    float d20 = abs(bary.z - bary.x);
    if (bary.x <= bary.y && bary.x <= bary.z) {
        subN = vec3(0.0, -0.62, 0.78);
        subId = 0.0;
        foldCrease = min(d01, d20);
    } else if (bary.y <= bary.x && bary.y <= bary.z) {
        subN = vec3(-0.54, 0.31, 0.78);
        subId = 1.0;
        foldCrease = min(d01, d12);
    } else {
        subN = vec3(0.54, 0.31, 0.78);
        subId = 2.0;
        foldCrease = min(d12, d20);
    }
    if (upper > 0.5) subN.xy = -subN.xy;

    // Crisp nested origami bevel step inside each triangle
    float innerFace = smoothstep(0.16, 0.145, mainEdge);
    float innerSeam = smoothstep(0.009, 0.0018, abs(mainEdge - 0.155));

    vec2 rndTri = hash22(triId + vec2(3.7, 9.1));
    vec2 rndSub = hash22(triId + vec2(subId * 17.3, 11.9));
    float band = specSample(fract(rndTri.x * 0.72 + length(p) * 0.48));

    // Planar facet normal subtly tilting with u_mid & u_spectrum[24]
    float tLight = u_audioTime * 0.42;
    vec2 tiltDir = rot2(tLight * 0.35 + rndSub.y * TAU) * vec2(1.0, 0.0);
    float tiltAmt = 0.22 + 0.14 * u_mid + 0.10 * band;
    vec3 N = normalize(subN * mix(0.65, 1.15, innerFace) + vec3(tiltDir * tiltAmt, 0.0));

    // Deep luxurious midnight-conservatory jewel palette: midnight teal, deep indigo, twilight violet, rose-plum
    float rDist = length(p);
    float palT = fract(rndTri.x * 0.58 + rDist * 0.45 + 0.18 * sin(u_time * 0.16 + rndSub.x * 4.0));
    vec3 cObsidianTeal = vec3(0.008, 0.042, 0.078);
    vec3 cDeepIndigo   = vec3(0.016, 0.036, 0.122);
    vec3 cTwilightViol = vec3(0.072, 0.020, 0.152);
    vec3 cRosePlum     = vec3(0.108, 0.030, 0.092);

    vec3 baseCol = mix(cObsidianTeal, cDeepIndigo, smoothstep(0.0, 0.36, palT));
    baseCol = mix(baseCol, cTwilightViol, smoothstep(0.32, 0.72, palT));
    baseCol = mix(baseCol, cRosePlum,     smoothstep(0.70, 1.0,  palT) * 0.88);

    // Distinct crisp tonal step between adjacent folded glass planes
    float foldStep = 0.52 + 0.34 * subId + 0.22 * (1.0 - innerFace);

    vec3 V = vec3(0.0, 0.0, 1.0);
    vec3 L1 = normalize(vec3(cos(tLight), sin(tLight), 0.72));
    vec3 L2 = normalize(vec3(-cos(tLight * 0.7 + 1.5), -sin(tLight * 0.7 + 1.5), 0.68));
    vec3 L3 = normalize(vec3(-0.35, 0.75, 0.65));

    float diff1 = max(dot(N, L1), 0.0);
    float diff2 = max(dot(N, L2), 0.0);
    float spec1 = pow(max(dot(reflect(-L1, N), V), 0.0), 22.0);
    float spec2 = pow(max(dot(reflect(-L2, N), V), 0.0), 18.0);
    float spec3 = pow(max(dot(reflect(-L3, N), V), 0.0), 32.0);

    vec3 tealCaustic  = vec3(0.08, 0.80, 0.88);
    vec3 roseCaustic  = vec3(1.00, 0.56, 0.44);
    vec3 vioCaustic   = vec3(0.56, 0.30, 0.98);

    vec3 col = baseCol * foldStep * (0.44 + 0.95 * diff1 + 0.56 * diff2);

    // Soft refracted jewel caustics shimmering across angled facets
    float causticMask = smoothstep(0.02, 0.24, mainEdge);
    col += tealCaustic * spec1 * (0.34 + 0.38 * band) * causticMask;
    col += mix(roseCaustic, vioCaustic, rndTri.y) * spec2 * (0.36 + 0.32 * u_mid) * causticMask;
    col += vec3(0.95, 0.84, 0.76) * spec3 * 0.20 * (0.5 + 0.5 * u_treble);

    // Subtle internal spectral caustic sheen along prism bevels
    float prismBand = exp(-pow((bary.x - bary.y) * 5.2 + 0.6 * sin(tLight + rndTri.x * 6.0), 2.0));
    col += mix(tealCaustic, roseCaustic, rndSub.x) * prismBand * (0.045 + 0.065 * band);

    // Razor-thin metallic rose-gold & moonlit teal specular facet seams
    float bevelLight = 0.26 + 0.74 * clamp(diff1 * 0.8 + spec1 * 1.6 + spec2 * 1.5, 0.0, 1.4);
    float mainBevel  = smoothstep(0.012, 0.0022, mainEdge);
    float foldBevel  = smoothstep(0.011, 0.0018, foldCrease);

    vec3 roseGold = vec3(1.00, 0.70, 0.50);
    vec3 aquaEdge = vec3(0.22, 0.88, 0.96);
    float edgeMix = 0.5 + 0.5 * sin(rDist * 5.8 - u_audioTime * 0.55 + rndTri.x * 2.0);
    vec3 seamTint = mix(aquaEdge, roseGold, edgeMix);

    col += seamTint * mainBevel * bevelLight * (0.30 + 0.24 * band);
    col += mix(aquaEdge, vec3(0.88, 0.78, 1.0), 0.5) * foldBevel * bevelLight * 0.10;
    col += roseGold * innerSeam * bevelLight * 0.13;

    // Crisp hairline kaleidoscope mirror seams radiating from conservatory center
    float mirror6  = smoothstep(0.0038, 0.0007, seam6)  * smoothstep(0.08, 0.32, rDist);
    float mirror12 = smoothstep(0.0024, 0.0005, seam12) * smoothstep(0.10, 0.36, rDist);
    col += roseGold * mirror6  * (0.28 + 0.22 * u_drum) * (0.65 + 0.35 * sin(rDist * 14.0 - u_audioTime));
    col += aquaEdge * mirror12 * (0.12 + 0.10 * u_mid);

    // Delicate hexagonal rose-gold conservatory frame ring
    float rHex = max(abs(rp.x) * 0.866025 + abs(rp.y) * 0.5, abs(rp.y));
    float hexRing = smoothstep(0.0036, 0.0007, abs(rHex - 0.455 - 0.016 * sin(u_audioTime * 0.45)));
    col += roseGold * hexRing * (0.22 + 0.16 * u_mid);

    // Deep velvet staging shadow pocket smoothly cradling the 3 blooms for dramatic gallery contrast
    float dHero  = length(p - cHero);
    float dLily  = length(p - cLily);
    float dLotus = length(p - cLotus);
    float pocket = 1.0
        - 0.68 * exp(-dHero  * dHero  * 7.2)
        - 0.62 * exp(-dLily  * dLily  * 13.5)
        - 0.62 * exp(-dLotus * dLotus * 13.5);
    col *= clamp(pocket, 0.22, 1.0);

    // Colored floral light caught cleanly by nearby crystal bevels & facets
    float facetReflect = 0.42 + 1.55 * (mainBevel + innerSeam * 0.55 + foldBevel * 0.35);
    col += vec3(1.00, 0.72, 0.34) * exp(-dHero  * 4.5) * (0.13 + 0.08 * u_bass)   * facetReflect;
    col += vec3(0.98, 0.16, 0.54) * exp(-dLily  * 5.5) * (0.14 + 0.08 * u_mid)    * facetReflect;
    col += vec3(0.12, 0.72, 1.00) * exp(-dLotus * 5.5) * (0.15 + 0.08 * u_treble) * facetReflect;

    // Cinematic outer framing vignette
    float vig = smoothstep(1.24, 0.32, length(p * vec2(0.84, 1.0)));
    col *= mix(0.42, 1.06, vig);

    return col;
}

// --- Sculpted Translucent Nocturnal Leaves (Deep Velvet Emerald Framing the Trio) ---

vec4 evalSculptedLeaf(vec2 p, vec2 root, float angle, float len, float wid, float bend, vec3 spillCol) {
    vec2 q = rot2(-angle) * (p - root);
    if (q.x < -0.02 || q.x > len + 0.03 || abs(q.y) > wid * 2.0 + abs(bend) * len) {
        return vec4(0.0);
    }
    float u = clamp(q.x / len, 0.0, 1.0);
    float curveY = q.y - bend * len * u * u;

    float halfW = wid * pow(sin(PI * clamp(u, 0.0001, 0.9999)), 0.82) * (1.06 - 0.34 * u);
    float dSide = abs(curveY) - halfW;
    float dEnds = max(-q.x, q.x - len);
    float d = max(dSide, dEnds);
    float mask = 1.0 - smoothstep(-0.0020, 0.0020, d);
    if (mask <= 0.001) return vec4(0.0);

    float v = clamp(curveY / max(halfW, 0.0005), -1.0, 1.0);
    float av = abs(v);

    // Smooth silky 3D leaf normal: gentle V-fold + subtle pinnate veining (no harsh ridges)
    float veins = sin((u * 14.0 - av * 5.8) * PI) * 0.5 + 0.5;
    float dzdu = cos(u * PI * 0.80) * 0.36;
    float dzdv = sign(v) * 0.38 * smoothstep(0.0, 0.25, av) + (veins - 0.5) * 0.04 * sign(v);
    vec3 nLoc = normalize(vec3(-dzdu, -dzdv, 1.0));
    vec3 N = normalize(vec3(rot2(angle) * nLoc.xy, nLoc.z));

    vec3 V = vec3(0.0, 0.0, 1.0);
    vec3 Lkey = normalize(vec3(-0.45, 0.68, 0.68));
    float diff = max(dot(N, Lkey) * 0.72 + 0.28, 0.0);
    float spec = pow(max(dot(reflect(-Lkey, N), V), 0.0), 38.0);
    float fres = pow(1.0 - max(dot(N, V), 0.0), 3.2);

    float thickness = clamp(0.90 * (1.0 - 0.64 * av) * (1.0 - 0.38 * u) + 0.32 * exp(-v * v * 35.0), 0.12, 1.0);
    float sss = pow(1.0 - thickness, 2.4);
    float midrib = exp(-v * v * 85.0) * smoothstep(1.0, 0.05, u);

    // Deep nocturnal midnight-jade so glowing cyan/white/magenta blooms pop with razor clarity!
    vec3 darkEmerald = vec3(0.006, 0.056, 0.058);
    vec3 jadeGlow    = vec3(0.06, 0.42, 0.36);
    vec3 col = darkEmerald * (0.28 + 0.90 * diff);
    col += jadeGlow * (sss * 0.32 + midrib * 0.28 + veins * 0.035 * (1.0 - av));
    col += spillCol * (0.14 * diff + 0.26 * sss + 0.22 * fres);
    col += vec3(0.45, 0.88, 0.86) * (spec * 0.24 + fres * 0.16);

    // Deep occlusion where leaf tucks underneath blooms
    col *= smoothstep(0.0, 0.32, u) * 0.86 + 0.14;

    float alpha = mask * mix(0.95, 0.78, sss);
    return vec4(col, alpha);
}

void compositeFoliage(inout vec3 col, vec2 p, vec2 cHero, vec2 cLily, vec2 cLotus) {
    float sway = sin(u_time * 0.60) * 0.025;
    vec4 leaf;

    // 5 graceful dark-jade conservatory leaves framing & unifying the 3 blooms
    leaf = evalSculptedLeaf(p, cHero + vec2(-0.08, 0.09), 2.34 + sway, 0.39, 0.058, 0.18, vec3(0.38, 0.68, 0.96));
    col = mix(col, leaf.rgb, leaf.a);

    leaf = evalSculptedLeaf(p, cHero + vec2(0.09, 0.07), 0.62 - sway * 0.8, 0.35, 0.054, -0.15, vec3(0.55, 0.24, 0.48));
    col = mix(col, leaf.rgb, leaf.a);

    leaf = evalSculptedLeaf(p, cHero + vec2(0.10, -0.09), -0.66 + sway * 0.7, 0.38, 0.058, 0.16, vec3(0.96, 0.62, 0.32));
    col = mix(col, leaf.rgb, leaf.a);

    leaf = evalSculptedLeaf(p, cLotus + vec2(0.01, -0.05), -2.44 - sway * 0.9, 0.30, 0.050, -0.18, vec3(0.12, 0.64, 0.95));
    col = mix(col, leaf.rgb, leaf.a);

    leaf = evalSculptedLeaf(p, cLotus + vec2(-0.02, 0.05), 2.00 + sway * 0.7, 0.29, 0.048, 0.15, vec3(0.16, 0.72, 0.98));
    col = mix(col, leaf.rgb, leaf.a);
}

// --- Core 3D Sculpted Petal Engine (Silky Heightfield + FD Normals + Backlit SSS + Real Stamen Point Light) ---

struct PetalStyle {
    float count;        // petals in whorl
    float lengthMax;    // radial reach when fully open
    float widthMax;     // max half-width
    float baseStart;    // radial offset where petal emerges
    float widthPow;     // silhouette fullness
    float tipTaper;     // acuminate narrowing toward tip
    float curveSweep;   // graceful S-curve sweep
    float cupDepth;     // transverse boat cupping
    float archLift;     // vertical cup rise
    float reflex;       // outward tip curl-back as bloom opens
    float ruffleAmp;    // wavy organic margin amplitude
    float ruffleFreq;   // wavy organic margin frequency
    float midribSign;   // <0 groove, >0 raised keel
    float veinFreq;     // longitudinal vein density
    float zOffset;      // base z height of this whorl
    float sssPower;     // backlit subsurface glow strength
    float opacityBase;  // base porcelain opacity
    float innerAORad;   // radial zone shadowed by overlying inner whorl
    int   species;      // 0 = Cereus outer copper, 1 = Cereus inner porcelain, 2 = Stargazer Lily, 3 = Blue Lotus
    vec3  colBase;
    vec3  colMid;
    vec3  colTip;
    vec3  colShadow;    // chromatic shadow tint for sculpted 3D depth
    vec3  colEdgeSSS;   // luminous backlit edge transmission tint
    vec3  heartColor;   // inner stamen point light color
    float heartZ;
    float heartIntensity;
};

float petalHalfWidth(float u, PetalStyle st) {
    float uc = clamp(u, 0.0002, 0.9998);
    float env = pow(sin(PI * uc), st.widthPow);
    float taper = mix(1.0, max(0.14, 1.0 - st.tipTaper * uc), uc);
    float swell = 1.0 + 0.24 * sin(PI * uc * 0.85);
    float w = st.widthMax * env * taper * swell;
    if (st.ruffleAmp > 0.001) {
        float edgeZone = smoothstep(0.14, 0.88, uc) * smoothstep(1.0, 0.86, uc);
        w *= 1.0 + st.ruffleAmp * 0.56 * sin(uc * st.ruffleFreq) * edgeZone;
    }
    return max(w, 0.0005);
}

float petalHeight(float x, float y, float L, float bloom, float idxSeed, PetalStyle st) {
    float u = clamp(x / max(L, 0.001), 0.0, 1.0);
    float hw = petalHalfWidth(u, st);
    float v = clamp(y / hw, -1.2, 1.2);
    float av = abs(v);

    // 1. Graceful 3D longitudinal arch: cups steeply upward near base, arches out & reflexes back at tip!
    float cupRise = st.archLift * mix(1.62, 0.94, bloom);
    float zArch = cupRise * sin(u * PI * mix(0.56, 0.80, bloom));
    float reflexZone = smoothstep(0.46, 1.0, u);
    zArch -= st.reflex * mix(0.16, 1.15, bloom) * reflexZone * reflexZone;

    // 2. Smooth concave boat-cupping across width (lifted porcelain rims cradling a glossy valley)
    float cupFade = smoothstep(1.0, 0.18, u) * 0.85 + 0.15;
    float zCup = st.cupDepth * (v * v) * cupFade;

    // 3. Softly sculpted central midrib valley/keel (smooth Gaussian, silky highlight along spine)
    float zMidrib = st.midribSign * 0.015 * exp(-v * v * 14.0) * smoothstep(1.0, 0.06, u);

    // 4. Ultra-delicate silky botanical venation micro-relief (subtle shimmer, ZERO corrugation!)
    float veinCoord = av * st.veinFreq - u * 1.85;
    float zVein = 0.00048 * sin(veinCoord * PI) * smoothstep(0.08, 0.38, u) * smoothstep(1.0, 0.78, av);

    // 5. Organic sculpted 3D margin ruffles (strong on Stargazer Lily, whisper-soft porcelain wave on Cereus)
    float zRuffle = 0.0;
    if (st.ruffleAmp > 0.001) {
        float mWeight = smoothstep(0.36, 1.0, av) * smoothstep(0.14, 0.88, u);
        zRuffle = st.ruffleAmp * 0.044 * sin(u * st.ruffleFreq + idxSeed * 2.3) * mWeight;
    }

    // 6. Smooth helical imbrication tilt so neighboring petals layer cleanly in 3D
    float zImbricate = 0.011 * v;

    return st.zOffset + zArch + zCup + zMidrib + zVein + zRuffle + zImbricate;
}

vec4 shadeSinglePetal(vec2 lp, float petalAngle, float idxSeed, float bloom, float whorlAO, PetalStyle st, out float zOut) {
    zOut = -10.0;
    vec2 q = rot2(-petalAngle) * lp;

    // Subtle natural organic variation per individual petal
    float pVar = 0.94 + 0.12 * hash21(vec2(idxSeed, st.zOffset * 41.0 + float(st.species) * 7.0));
    float L = st.lengthMax * pVar * mix(0.54, 1.03, bloom);
    float x = q.x - st.baseStart * mix(0.68, 1.0, bloom);
    if (x < -0.012 || x > L + 0.014) return vec4(0.0);

    float u = clamp(x / max(L, 0.001), 0.0, 1.0);
    float sweepOffset = st.curveSweep * L * u * u * (0.78 + 0.22 * sin(idxSeed * 3.7));
    float y = q.y - sweepOffset;

    float hw = petalHalfWidth(u, st);
    if (abs(y) > hw + 0.014) return vec4(0.0);

    // Crisp anti-aliased botanical silhouette
    float dSide = abs(y) - hw;
    float dTip  = x - L;
    float dBase = -x;
    float dEdge = max(dSide, max(dTip, dBase));
    float aa = max(0.0018, 1.4 / u_resolution.y);
    float mask = 1.0 - smoothstep(-aa, aa, dEdge);
    if (mask <= 0.001) return vec4(0.0);

    float v = clamp(y / max(hw, 0.0005), -1.0, 1.0);
    float av = abs(v);

    // True 3D heightfield + clean central-difference surface normal (silky smooth porcelain curvature!)
    float eps = 0.0032;
    float z0 = petalHeight(x, y, L, bloom, idxSeed, st);
    float zpx = petalHeight(x + eps, y, L, bloom, idxSeed, st);
    float zmx = petalHeight(x - eps, y, L, bloom, idxSeed, st);
    float zpy = petalHeight(x, y + eps, L, bloom, idxSeed, st);
    float zmy = petalHeight(x, y - eps, L, bloom, idxSeed, st);
    zOut = z0;

    vec3 nLoc = normalize(vec3(-(zpx - zmx) / (2.0 * eps), -(zpy - zmy) / (2.0 * eps), 1.0));
    vec3 N = normalize(vec3(rot2(petalAngle) * nLoc.xy, nLoc.z));

    // Botanical translucent thickness field: fleshy at base & midrib, gossamer porcelain at margins & vein channels
    float veinWave = 0.5 + 0.5 * sin((av * st.veinFreq - u * 1.85) * PI);
    float midribMask = exp(-v * v * 22.0);
    float thickness = clamp(
        (0.80 * (1.0 - 0.58 * u) + 0.30 * midribMask) * (1.0 - 0.76 * pow(av, 1.7))
        + 0.045 * veinWave * (1.0 - av),
        0.04, 1.0
    );
    float sss = pow(clamp(1.0 - thickness, 0.0, 1.0), 2.0);

    // Species-specific porcelain & botanical pigment
    vec3 albedo = mix(st.colBase, st.colMid, smoothstep(0.06, 0.52, u));
    albedo = mix(albedo, st.colTip, smoothstep(0.56, 0.98, u));
    vec3 sssTint = st.colEdgeSSS;

    if (st.species == 0) {
        // Cereus outer reflexed copper-rose tepals: silky burnished copper-crimson rib -> gleaming rose-gold edge
        float copperRib = exp(-v * v * 9.0) * smoothstep(0.95, 0.08, u);
        albedo = mix(albedo, vec3(0.40, 0.08, 0.13), copperRib * 0.62);
        albedo = mix(albedo, vec3(1.00, 0.56, 0.36), smoothstep(0.58, 1.0, av) * 0.65);
        albedo += vec3(0.10, 0.04, 0.02) * veinWave * (1.0 - av);
    } else if (st.species == 1) {
        // Cereus inner pearlescent moon-white porcelain: soft cool indigo-pearl valley, silky translucent glow
        float valleyTint = exp(-v * v * 5.0) * smoothstep(0.92, 0.14, u);
        albedo = mix(albedo, vec3(0.70, 0.78, 0.96), valleyTint * 0.28);
        albedo = mix(albedo, vec3(0.99, 0.995, 1.00), smoothstep(0.66, 1.0, av) * 0.30);
        // Very delicate glowing translucent longitudinal veins
        albedo += vec3(0.03, 0.04, 0.06) * veinWave * (1.0 - av);
    } else if (st.species == 2) {
        // Stargazer Lily: lush glowing crimson-magenta core, icy snow-white ruffled margins, lime throat, dark ruby spots!
        float whiteMargin = smoothstep(0.65, 0.87, av) + smoothstep(0.84, 0.98, u) * 0.90;
        whiteMargin = clamp(whiteMargin, 0.0, 1.0);
        // Deep luminous crimson-magenta central flame
        float crimsonBand = exp(-v * v * 2.6) * smoothstep(0.94, 0.08, u);
        albedo = mix(albedo, vec3(0.76, 0.02, 0.30), crimsonBand * 0.80);
        // Delicate silky magenta veins (soft color tint, never striped!)
        float magVein = veinWave * smoothstep(0.78, 0.28, av) * smoothstep(0.88, 0.14, u);
        albedo = mix(albedo, vec3(0.56, 0.015, 0.24), magVein * 0.14);
        // Crisp icy pure white border
        albedo = mix(albedo, vec3(0.97, 0.985, 1.00), whiteMargin);
        sssTint = mix(st.colEdgeSSS, vec3(0.98, 0.97, 1.00), whiteMargin * 0.85);

        // Luminous emerald-chartreuse nectar throat star along lower midrib
        float nectarStar = exp(-v * v * 22.0) * smoothstep(0.36, 0.03, u);
        albedo = mix(albedo, vec3(0.46, 0.92, 0.26), nectarStar * 0.92);

        // Prominent raised dark ruby-burgundy papillae spots radiating from throat!
        vec2 spotGrid = vec2(u * 15.5, v * 7.2 + idxSeed * 1.9);
        vec2 si = floor(spotGrid);
        vec2 sf = fract(spotGrid) - 0.5;
        vec2 jitter = (hash22(si + idxSeed * 13.7) - 0.5) * 0.42;
        float spotDist = length((sf - jitter) * vec2(0.88, 1.24));
        float spotChance = step(0.32, hash21(si * 1.43 + idxSeed * 7.1));
        float spotZone = smoothstep(0.11, 0.22, u) * smoothstep(0.68, 0.44, u) * smoothstep(0.68, 0.34, av);
        float spotMask = (1.0 - smoothstep(0.14, 0.29, spotDist)) * spotChance * spotZone;
        albedo = mix(albedo, vec3(0.14, 0.004, 0.055), spotMask * 0.96);
        // Raised glossy 3D papillae micro-bump
        N = normalize(N + vec3((sf - jitter) * spotMask * 0.72, 0.0));
    } else if (st.species == 3) {
        // Bioluminescent Sapphire Blue Lotus: deep royal violet-cobalt core -> glowing electric cyan crystalline tips!
        float violetCore = smoothstep(0.62, 0.05, u);
        albedo = mix(albedo, vec3(0.14, 0.05, 0.46), violetCore * 0.58);
        float cobaltMid = smoothstep(0.15, 0.65, u) * smoothstep(1.0, 0.55, u);
        albedo = mix(albedo, vec3(0.05, 0.36, 0.94), cobaltMid * 0.45);
        float cyanEdge = smoothstep(0.70, 1.0, av) * 0.58 + smoothstep(0.76, 1.0, u) * 0.65;
        albedo = mix(albedo, vec3(0.22, 0.92, 1.00), clamp(cyanEdge, 0.0, 0.85));
        // Subtle glowing cyan crystalline veins
        albedo += vec3(0.02, 0.16, 0.28) * veinWave * (1.0 - av * 0.65) * 0.55;
    }

    // --- 3D Sculpted Porcelain & Glass Lighting ---
    vec3 surfPos = vec3(lp, z0);
    vec3 V = vec3(0.0, 0.0, 1.0);

    // 1. Real 3D Point Light from the Luminous Stamen Heart!
    vec3 heartPos = vec3(0.0, 0.0, st.heartZ);
    vec3 toHeart = heartPos - surfPos;
    float dHeart = length(toHeart);
    vec3 Lh = toHeart / max(dHeart, 0.001);
    float heartAtten = st.heartIntensity / (1.0 + dHeart * dHeart * 38.0);
    float heartDiff = max(dot(N, Lh) * 0.85 + 0.15, 0.0);
    // Warm subsurface glow radiating from the heart through inner translucent cup
    float heartTransmit = (0.24 + 0.84 * sss) * exp(-dHeart * 8.5);
    float heartSpec = pow(max(dot(reflect(-Lh, N), V), 0.0), 32.0);

    // 2. Sculptural Moonlit Key Light + Grazing Back-Rim Light
    vec3 Lkey = normalize(vec3(-0.54, 0.66, 0.66));
    vec3 Lrim = normalize(vec3(0.65, -0.46, 0.48));
    float keyNdotL = dot(N, Lkey);
    float keyDiff = max(keyNdotL * 0.82 + 0.18, 0.0);
    float rimDiff = max(dot(N, Lrim), 0.0);

    // Crisp porcelain & silk specular sheen along curved ridges, cupped lips, and glossy midribs!
    vec3 Hkey = normalize(Lkey + V);
    float specPorcelain = pow(max(dot(N, Hkey), 0.0), 54.0);
    float specSilk      = pow(max(dot(N, Hkey), 0.0), 14.0);
    float fresnel       = pow(1.0 - max(dot(N, V), 0.0), 2.8);

    // 3. Inter-Whorl Ambient Occlusion & Directional Cast Shadow from Overlying Inner Whorl!
    vec2 shadowShift = lp - Lkey.xy * 0.022;
    float rShadow = length(shadowShift);
    float outerUnderAO = (st.innerAORad > 0.001)
        ? mix(0.34, 1.0, smoothstep(st.innerAORad * 0.42, st.innerAORad * 1.12, rShadow))
        : 1.0;
    float baseAO = mix(0.36, 1.0, smoothstep(0.0, 0.32, u));
    float ao = clamp(baseAO * whorlAO * outerUnderAO, 0.22, 1.0);

    // Rich chromatic porcelain shadow-to-key modeling (gives unmistakable 3D sculpted volume!)
    vec3 shadowBase = albedo * st.colShadow;
    vec3 lit = mix(shadowBase, albedo, smoothstep(0.10, 0.86, keyDiff)) * (0.26 + 0.82 * keyDiff + 0.15 * rimDiff) * ao;

    // Warm colored stamen heart illumination on inner concave petals
    lit += st.heartColor * mix(albedo, vec3(1.0), 0.24) * heartDiff * heartAtten * 0.66;
    lit += st.heartColor * heartTransmit * st.heartIntensity * (0.30 + 0.20 * u_bass);
    lit += st.heartColor * heartSpec * heartAtten * 0.52;

    // Warm backlit translucent Subsurface Scattering (SSS) glowing right through thin margins & fine veins!
    float edgeBacklight = sss * st.sssPower * (0.78 + 0.28 * veinWave);
    lit += sssTint * edgeBacklight * (0.56 + 0.26 * u_mid);

    // Crisp spun-glass translucent rim gleam along the very curled lip of each petal
    float lipRim = smoothstep(0.82, 1.0, av) * smoothstep(0.06, 0.35, u) + smoothstep(0.88, 1.0, u);
    lit += mix(sssTint, vec3(1.0), 0.40) * clamp(lipRim, 0.0, 1.0) * (0.30 + 0.26 * fresnel);

    // Silky porcelain specular sheen & cool moonlit Fresnel glaze
    lit += mix(vec3(0.94, 0.98, 1.0), sssTint, 0.20) * (specPorcelain * 0.68 + specSilk * 0.16);
    lit += mix(vec3(0.68, 0.90, 1.0), sssTint, 0.48) * fresnel * 0.26;

    // Translucent porcelain alpha: firmer near thick base, gossamer translucent near glowing margins
    float alpha = mask * clamp(st.opacityBase - 0.20 * sss, 0.60, 0.97);
    return vec4(lit, alpha);
}

void renderPetalWhorl(inout vec3 col, vec2 lp, float whorlRot, float bloom, float whorlAO, PetalStyle st) {
    float seg = TAU / st.count;
    float a = atan(lp.y, lp.x) - whorlRot;
    float baseIdx = floor(a / seg + 0.5);

    vec4 p0, p1, p2;
    float z0, z1, z2;

    float i0 = baseIdx - 1.0;
    float i1 = baseIdx;
    float i2 = baseIdx + 1.0;

    p0 = shadeSinglePetal(lp, whorlRot + i0 * seg, mod(i0, st.count), bloom, whorlAO, st, z0);
    p1 = shadeSinglePetal(lp, whorlRot + i1 * seg, mod(i1, st.count), bloom, whorlAO, st, z1);
    p2 = shadeSinglePetal(lp, whorlRot + i2 * seg, mod(i2, st.count), bloom, whorlAO, st, z2);

    // Sort 3 overlapping neighbors strictly back-to-front by 3D z-height
    if (z0 > z1) { vec4 tp = p0; p0 = p1; p1 = tp; float tz = z0; z0 = z1; z1 = tz; }
    if (z1 > z2) { vec4 tp = p1; p1 = p2; p2 = tp; float tz = z1; z1 = z2; z2 = tz; }
    if (z0 > z1) { vec4 tp = p0; p0 = p1; p1 = tp; float tz = z0; z0 = z1; z1 = tz; }

    // Soft cast shadow from overlapping front petal onto back petal!
    if (p0.a > 0.001) col = mix(col, p0.rgb * (1.0 - 0.28 * p1.a), p0.a);
    if (p1.a > 0.001) col = mix(col, p1.rgb * (1.0 - 0.26 * p2.a), p1.a);
    if (p2.a > 0.001) col = mix(col, p2.rgb, p2.a);
}

// --- Luminous 3D Stamen Filaments & Glowing Anthers ---

void renderCereusStamens(inout vec3 col, vec2 lp, float bloom, float tSpin) {
    float r = length(lp);
    if (r > 0.24) return;

    float pulse = 0.85 + 0.24 * u_bass + 0.24 * u_drum;
    float fadeOut = smoothstep(0.24, 0.11, r);

    // Subtle deep warm-honey chalice recess right behind the filaments so incandescent gold filaments POP!
    float recess = exp(-r * r * 220.0);
    col = mix(col, vec3(0.46, 0.20, 0.04), recess * 0.52);

    // Rich golden-honey inner chalice warmth (amber-rich, never bleached flat white!)
    float innerMist = exp(-r * r * 80.0) * fadeOut;
    col += vec3(1.00, 0.58, 0.10) * innerMist * 0.42 * pulse;
    col += vec3(1.00, 0.80, 0.32) * exp(-r * r * 360.0) * 0.56 * pulse;

    // 2 concentric rings of gracefully curving incandescent golden-honey filaments (full 360 deg!)
    for (int ring = 0; ring < 2; ring++) {
        float count = (ring == 0) ? 32.0 : 20.0;
        float rReach = ((ring == 0) ? 0.130 : 0.086) * mix(0.66, 1.06, bloom);
        float seg = TAU / count;
        float rotR = tSpin * ((ring == 0) ? 0.14 : -0.20) + float(ring) * 0.16;
        float a = atan(lp.y, lp.x) - rotR;
        float idx = floor(a / seg + 0.5);

        for (int k = -1; k <= 1; k++) {
            float fi = idx + float(k);
            float ang = rotR + fi * seg;
            float rnd = hash21(vec2(mod(fi, count), float(ring) * 19.3));
            float len = rReach * (0.82 + 0.34 * rnd);
            float bend = (rnd - 0.5) * 0.28 + ((ring == 0) ? 0.15 : -0.12);

            vec2 q = rot2(-ang) * lp;
            float uRaw = q.x / max(len, 0.001);
            if (uRaw < -0.04 || uRaw > 1.25) continue;
            float u = clamp(uRaw, 0.0, 1.0);
            float cy = bend * len * u * u;

            float dFil = abs(q.y - cy);
            float filW = mix(0.0034, 0.0017, u);
            float filMask = smoothstep(filW + 0.0014, filW - 0.0009, dFil) * smoothstep(0.0, 0.12, uRaw) * smoothstep(1.01, 0.93, uRaw);
            vec3 filCol = mix(vec3(0.96, 0.48, 0.06), vec3(1.00, 0.88, 0.42), u);
            col = mix(col, filCol, filMask * 0.90);
            col += vec3(1.00, 0.72, 0.18) * exp(-dFil * 280.0) * smoothstep(0.0, 0.12, uRaw) * smoothstep(1.02, 0.88, uRaw) * 0.22 * (0.7 + 0.3 * u_treble);

            // Crisp luminous golden-amber pollen anther bead at filament tip
            vec2 tipPos = vec2(len, bend * len);
            vec2 dt = q - tipPos;
            float dAnth = length(dt * vec2(0.75, 1.35));
            float anthCore = smoothstep(0.0066, 0.0018, dAnth);
            float anthGlow = exp(-dAnth * dAnth * 11000.0);
            vec3 beadCol = mix(vec3(0.95, 0.52, 0.06), vec3(1.00, 0.94, 0.58), smoothstep(0.0066, 0.0012, dAnth));
            col = mix(col, beadCol, anthCore * 0.96);
            col += vec3(1.00, 0.70, 0.16) * anthGlow * 0.78 * pulse;
        }
    }

    // Authentic 7-rayed sculpted pearlescent-gold Cereus stigma star at the very heart
    float aStig = atan(lp.y, lp.x) + tSpin * 0.08;
    float rayAngle = mod(aStig + PI / 7.0, TAU / 7.0) - PI / 7.0;
    float stigR = 0.040 * mix(0.78, 1.06, bloom);
    vec2 sp = vec2(cos(rayAngle), sin(rayAngle)) * r;
    float tSeg;
    float dRay = sdSegment(sp, vec2(0.0), vec2(stigR, 0.0), tSeg);
    float rayW = mix(0.0052, 0.0020, tSeg);
    float rayMask = smoothstep(rayW + 0.0014, rayW - 0.0011, dRay);
    // Warm amber depth halo immediately behind stigma star for crisp porcelain readability
    col = mix(col, vec3(0.76, 0.42, 0.08), exp(-dRay * 110.0) * smoothstep(stigR + 0.016, 0.0, r) * 0.34);
    vec3 stigCol = mix(vec3(1.00, 0.92, 0.64), vec3(1.00, 1.00, 0.98), tSeg);
    col = mix(col, stigCol, rayMask * 0.98);
    col += vec3(1.00, 0.95, 0.78) * exp(-dRay * 180.0) * smoothstep(stigR + 0.014, 0.0, r) * 0.32;
}

void renderLilyStamens(inout vec3 col, vec2 lp, float bloom, float baseRot) {
    float r = length(lp);
    if (r > 0.23) return;

    float pulse = 0.85 + 0.24 * u_mid + 0.28 * u_drum;
    float fadeOut = smoothstep(0.23, 0.11, r);

    // Subtle deep emerald-ruby throat depth + localized warm amber glow (preserves ruby spots!)
    col *= 1.0 - 0.25 * exp(-r * r * 280.0);
    col += vec3(0.42, 0.90, 0.24) * exp(-r * r * 380.0) * 0.34;
    col += vec3(1.00, 0.38, 0.08) * exp(-r * r * 145.0) * 0.26 * pulse * fadeOut;

    // 6 prominent arching lily stamens tipped with glowing elongated burnt-tangerine anthers!
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float ang = baseRot + fi * (TAU / 6.0) + 0.24;
        float len = 0.108 * mix(0.66, 1.06, bloom) * (0.92 + 0.14 * sin(fi * 2.4));
        float bend = 0.19 * sin(fi * 1.9 + 0.6);

        vec2 q = rot2(-ang) * lp;
        float uRaw = q.x / max(len, 0.001);
        float u = clamp(uRaw, 0.0, 1.0);
        float cy = bend * len * u * u;

        // Sculpted translucent pale-jade-to-pearl filament stalk (cleanly terminates at anther!)
        float dFil = abs(q.y - cy);
        float filW = mix(0.0046, 0.0024, u);
        float filMask = smoothstep(filW + 0.0014, filW - 0.0011, dFil) * smoothstep(0.0, 0.12, uRaw) * smoothstep(1.01, 0.94, uRaw);
        vec3 filCol = mix(vec3(0.52, 0.90, 0.38), vec3(0.98, 0.90, 0.94), u);
        col = mix(col, filCol, filMask * 0.94);

        // Unmistakable sculpted glowing burnt-amber / fiery tangerine-orange T-bar pollen anther!
        vec2 tipPos = vec2(len, bend * len);
        vec2 ap = rot2(0.32 * sin(fi * 2.1)) * (q - tipPos);
        float tA;
        float dAnth = sdSegment(ap, vec2(0.0, -0.0175), vec2(0.0, 0.0175), tA);
        float anthR = 0.0072 * (0.82 + 0.34 * sin(tA * PI));
        float anthMask = smoothstep(anthR + 0.0016, anthR - 0.0012, dAnth);
        float anthGlow = exp(-dAnth * dAnth * 2400.0);

        // Deep fiery velvet-rust edge -> incandescent molten orange-amber ridge
        vec3 anthCol = mix(vec3(0.54, 0.08, 0.01), vec3(1.00, 0.42, 0.04), smoothstep(anthR, 0.0, dAnth));
        anthCol += vec3(1.00, 0.78, 0.24) * smoothstep(anthR * 0.52, 0.0, dAnth) * 0.62;
        col = mix(col, anthCol, anthMask * 0.99);
        col += vec3(1.00, 0.36, 0.04) * anthGlow * 0.64 * pulse;
    }

    // Central graceful style & 3-lobed crimson-ruby stigma
    vec2 pistTip = rot2(baseRot + 0.65) * vec2(0.036, 0.016);
    float tP;
    float dPist = sdSegment(lp, vec2(0.0), pistTip, tP);
    float pistMask = smoothstep(0.0044, 0.0014, dPist);
    col = mix(col, mix(vec3(0.54, 0.92, 0.42), vec3(0.96, 0.64, 0.82), tP), pistMask * 0.95);
    float dStig = length(lp - pistTip);
    col = mix(col, vec3(0.68, 0.05, 0.28), smoothstep(0.0105, 0.0045, dStig));
    col += vec3(1.00, 0.54, 0.76) * exp(-dStig * dStig * 9500.0) * 0.48;
}

void renderLotusStamens(inout vec3 col, vec2 lp, float bloom, float tSpin) {
    float r = length(lp);
    if (r > 0.21) return;

    float pulse = 0.88 + 0.26 * u_bass + 0.28 * u_drum;
    float fadeOut = smoothstep(0.21, 0.09, r);

    // Rich deep amber recess behind the golden crown so every fiery gold filament pops cleanly!
    col = mix(col, vec3(0.32, 0.14, 0.02), exp(-r * r * 260.0) * 0.58);
    col += vec3(1.00, 0.48, 0.04) * exp(-r * r * 170.0) * 0.54 * pulse * fadeOut;
    col += vec3(1.00, 0.82, 0.26) * exp(-r * r * 520.0) * 0.58 * pulse;

    // Dense 360-degree molten-gold stamen crown (34 fiery glowing filaments!)
    float count = 34.0;
    float seg = TAU / count;
    float a = atan(lp.y, lp.x) - tSpin * 0.14;
    float idx = floor(a / seg + 0.5);

    for (int k = -1; k <= 1; k++) {
        float fi = idx + float(k);
        float ang = tSpin * 0.14 + fi * seg;
        float rnd = hash21(vec2(mod(fi, count), 41.7));
        float len = (0.068 + 0.024 * rnd) * mix(0.70, 1.06, bloom);

        vec2 q = rot2(-ang) * lp;
        float uRaw = (q.x - 0.012) / max(len - 0.012, 0.001);
        if (uRaw < -0.06 || uRaw > 1.25) continue;
        float u = clamp(uRaw, 0.0, 1.0);
        float cy = (rnd - 0.5) * 0.012 * u * u;
        float dFil = abs(q.y - cy);

        float filW = mix(0.0038, 0.0019, u);
        float filMask = smoothstep(filW + 0.0013, filW - 0.0009, dFil) * smoothstep(0.0, 0.10, uRaw) * smoothstep(1.01, 0.92, uRaw);
        vec3 goldFil = mix(vec3(0.96, 0.44, 0.02), vec3(1.00, 0.90, 0.38), u);
        col = mix(col, goldFil, filMask * 0.97);
        col += vec3(1.00, 0.68, 0.12) * exp(-dFil * 280.0) * smoothstep(0.0, 0.12, uRaw) * smoothstep(1.02, 0.88, uRaw) * 0.24 * pulse;

        // Luminous molten-gold anther tip
        float dTip = length(q - vec2(len, cy));
        col = mix(col, vec3(1.00, 0.94, 0.58), smoothstep(0.0046, 0.0014, dTip) * 0.96);
        col += vec3(1.00, 0.72, 0.14) * exp(-dTip * dTip * 12000.0) * 0.76 * pulse;
    }

    // Sculpted 3D molten-gold lotus receptacle dome at the exact center
    float domeR = 0.028 * mix(0.82, 1.04, bloom);
    float domeMask = 1.0 - smoothstep(domeR - 0.002, domeR + 0.002, r);
    if (domeMask > 0.001) {
        float domeZ = sqrt(max(domeR * domeR - r * r, 0.0)) / domeR;
        vec3 dN = normalize(vec3(lp / domeR, domeZ));
        float dLit = max(dot(dN, normalize(vec3(-0.35, 0.55, 0.82))) * 0.65 + 0.35, 0.0);
        vec3 domeCol = mix(vec3(0.76, 0.30, 0.02), vec3(1.00, 0.88, 0.34), domeZ * 0.68 + 0.32 * dLit);
        float dimples = 0.5 + 0.5 * sin(lp.x * 260.0) * sin(lp.y * 260.0);
        domeCol *= 0.80 + 0.24 * dimples;
        col = mix(col, domeCol, domeMask * 0.98);
    }
}

// --- The 3 Hero Sculpted Blooms ---

void renderCereus(inout vec3 col, vec2 p, vec2 center, float bloom, float rotBase) {
    vec2 dp = p - center;
    if (length(dp) > 0.46) return;

    vec2 lp = rot2(-rotBase) * dp;
    lp.y *= 1.05;

    float heartPulse = 1.18 + 0.36 * u_bass + 0.30 * u_drum;
    vec3 heartHoney = vec3(1.00, 0.66, 0.16);

    // Whorl 0: Outer slender reflexed copper-rose tepals curving backward in 3D
    PetalStyle stOuter;
    stOuter.count = 13.0;
    stOuter.lengthMax = 0.390;
    stOuter.widthMax = 0.032;
    stOuter.baseStart = 0.030;
    stOuter.widthPow = 0.78;
    stOuter.tipTaper = 0.44;
    stOuter.curveSweep = 0.24;
    stOuter.cupDepth = 0.036;
    stOuter.archLift = 0.076;
    stOuter.reflex = 0.135;
    stOuter.ruffleAmp = 0.014;
    stOuter.ruffleFreq = 12.0;
    stOuter.midribSign = -0.65;
    stOuter.veinFreq = 6.0;
    stOuter.zOffset = 0.00;
    stOuter.sssPower = 0.74;
    stOuter.opacityBase = 0.92;
    stOuter.innerAORad = 0.27 * mix(0.60, 1.0, bloom);
    stOuter.species = 0;
    stOuter.colBase = vec3(0.38, 0.08, 0.12);
    stOuter.colMid  = vec3(0.76, 0.24, 0.22);
    stOuter.colTip  = vec3(1.00, 0.58, 0.38);
    stOuter.colShadow = vec3(0.36, 0.16, 0.28);
    stOuter.colEdgeSSS = vec3(1.00, 0.54, 0.30);
    stOuter.heartColor = heartHoney;
    stOuter.heartZ = 0.16;
    stOuter.heartIntensity = heartPulse * 0.50;
    renderPetalWhorl(col, lp, 0.06, bloom, 0.70, stOuter);

    // Whorl 1: Second gleaming copper-rose tepal ring (counter-swept)
    stOuter.lengthMax = 0.352;
    stOuter.widthMax = 0.037;
    stOuter.curveSweep = -0.22;
    stOuter.zOffset = 0.03;
    stOuter.colBase = vec3(0.48, 0.12, 0.16);
    stOuter.colMid  = vec3(0.86, 0.32, 0.28);
    stOuter.colTip  = vec3(1.00, 0.68, 0.46);
    renderPetalWhorl(col, lp, 0.06 + PI / 13.0, bloom, 0.76, stOuter);

    // Whorl 2: Outer sculpted pearlescent moon-white porcelain cup petals
    PetalStyle stInner;
    stInner.count = 10.0;
    stInner.lengthMax = 0.292;
    stInner.widthMax = 0.063;
    stInner.baseStart = 0.022;
    stInner.widthPow = 0.70;
    stInner.tipTaper = 0.30;
    stInner.curveSweep = 0.04;
    stInner.cupDepth = 0.072;
    stInner.archLift = 0.106;
    stInner.reflex = 0.078;
    stInner.ruffleAmp = 0.040;
    stInner.ruffleFreq = 13.0;
    stInner.midribSign = -0.95;
    stInner.veinFreq = 8.0;
    stInner.zOffset = 0.07;
    stInner.sssPower = 0.58;
    stInner.opacityBase = 0.93;
    stInner.innerAORad = 0.215 * mix(0.60, 1.0, bloom);
    stInner.species = 1;
    stInner.colBase = vec3(0.72, 0.76, 0.92);
    stInner.colMid  = vec3(0.82, 0.89, 0.98);
    stInner.colTip  = vec3(0.96, 0.98, 1.00);
    stInner.colShadow = vec3(0.30, 0.38, 0.66); // deep cool moonlit indigo-porcelain shadow!
    stInner.colEdgeSSS = vec3(0.78, 0.92, 1.00);
    stInner.heartColor = heartHoney;
    stInner.heartZ = 0.19;
    stInner.heartIntensity = heartPulse * 0.72;
    renderPetalWhorl(col, lp, 0.18, bloom, 0.82, stInner);

    // Whorl 3: Middle deeply cupped translucent porcelain petals
    stInner.count = 9.0;
    stInner.lengthMax = 0.232;
    stInner.widthMax = 0.059;
    stInner.baseStart = 0.016;
    stInner.cupDepth = 0.088;
    stInner.archLift = 0.126;
    stInner.reflex = 0.052;
    stInner.zOffset = 0.115;
    stInner.opacityBase = 0.90;
    stInner.innerAORad = 0.150 * mix(0.60, 1.0, bloom);
    stInner.colBase = vec3(0.94, 0.78, 0.54);
    stInner.colMid  = vec3(0.88, 0.93, 1.00);
    stInner.colShadow = vec3(0.36, 0.42, 0.68);
    stInner.colEdgeSSS = vec3(1.00, 0.88, 0.70);
    stInner.heartIntensity = heartPulse * 0.90;
    renderPetalWhorl(col, lp, 0.18 + PI / 9.0, bloom, 0.88, stInner);

    // Whorl 4: Innermost sculpted chalice petals cradling the incandescent honey-gold heart
    stInner.count = 8.0;
    stInner.lengthMax = 0.162;
    stInner.widthMax = 0.047;
    stInner.baseStart = 0.010;
    stInner.cupDepth = 0.098;
    stInner.archLift = 0.144;
    stInner.reflex = 0.026;
    stInner.zOffset = 0.160;
    stInner.opacityBase = 0.86;
    stInner.innerAORad = 0.0;
    stInner.colBase = vec3(0.98, 0.70, 0.30);
    stInner.colMid  = vec3(0.94, 0.93, 0.96);
    stInner.colShadow = vec3(0.48, 0.40, 0.58);
    stInner.colEdgeSSS = vec3(1.00, 0.78, 0.40);
    stInner.heartIntensity = heartPulse * 1.08;
    renderPetalWhorl(col, lp, 0.40, bloom, 0.95, stInner);

    // Full 360-degree incandescent stamen filament sunburst & 7-rayed pearlescent stigma
    renderCereusStamens(col, lp, bloom, u_audioTime * 0.22);
}

void renderStargazerLily(inout vec3 col, vec2 p, vec2 center, float bloom, float rotBase) {
    vec2 dp = p - center;
    if (length(dp) > 0.35) return;

    vec2 lp = rot2(-rotBase) * dp;
    lp = vec2(lp.x * 1.06, lp.y * 0.98);

    float heartPulse = 1.08 + 0.34 * u_mid + 0.32 * u_drum;
    vec3 heartAmber = vec3(1.00, 0.42, 0.08);

    // Outer Whorl: 3 sculpted ruffled Stargazer sepals
    PetalStyle stLily;
    stLily.count = 3.0;
    stLily.lengthMax = 0.264;
    stLily.widthMax = 0.072;
    stLily.baseStart = 0.010;
    stLily.widthPow = 0.72;
    stLily.tipTaper = 0.35;
    stLily.curveSweep = 0.03;
    stLily.cupDepth = 0.070;
    stLily.archLift = 0.104;
    stLily.reflex = 0.102;
    stLily.ruffleAmp = 0.135;
    stLily.ruffleFreq = 19.0;
    stLily.midribSign = -0.95;
    stLily.veinFreq = 7.0;
    stLily.zOffset = 0.03;
    stLily.sssPower = 0.68;
    stLily.opacityBase = 0.94;
    stLily.innerAORad = 0.17 * mix(0.60, 1.0, bloom);
    stLily.species = 2;
    stLily.colBase = vec3(0.74, 0.025, 0.30);
    stLily.colMid  = vec3(0.92, 0.08, 0.44);
    stLily.colTip  = vec3(0.98, 0.97, 1.00);
    stLily.colShadow = vec3(0.32, 0.07, 0.28); // rich deep velvety plum shadow
    stLily.colEdgeSSS = vec3(1.00, 0.22, 0.60);
    stLily.heartColor = heartAmber;
    stLily.heartZ = 0.16;
    stLily.heartIntensity = heartPulse * 0.72;
    renderPetalWhorl(col, lp, 0.0, bloom, 0.80, stLily);

    // Inner Whorl: 3 wider, luxuriously ruffled Stargazer petals offset by 60 deg
    stLily.lengthMax = 0.250;
    stLily.widthMax = 0.084;
    stLily.cupDepth = 0.082;
    stLily.archLift = 0.120;
    stLily.reflex = 0.088;
    stLily.ruffleAmp = 0.165;
    stLily.zOffset = 0.090;
    stLily.opacityBase = 0.92;
    stLily.innerAORad = 0.0;
    stLily.heartIntensity = heartPulse * 0.90;
    renderPetalWhorl(col, lp, PI / 3.0, bloom, 0.94, stLily);

    // 6 blazing burnt-amber anthers & ruby-tipped central pistil
    renderLilyStamens(col, lp, bloom, 0.0);
}

void renderBlueLotus(inout vec3 col, vec2 p, vec2 center, float bloom, float rotBase) {
    vec2 dp = p - center;
    if (length(dp) > 0.34) return;

    vec2 lp = rot2(-rotBase) * dp;
    lp = vec2(lp.x * 1.04, lp.y * 1.00);

    float heartPulse = 1.05 + 0.34 * u_bass + 0.32 * u_drum;
    vec3 heartGold = vec3(1.00, 0.62, 0.06);

    // Outer Whorl: 10 sleek pointed sapphire-violet crystalline petals
    PetalStyle stLotus;
    stLotus.count = 10.0;
    stLotus.lengthMax = 0.264;
    stLotus.widthMax = 0.045;
    stLotus.baseStart = 0.015;
    stLotus.widthPow = 0.76;
    stLotus.tipTaper = 0.38;
    stLotus.curveSweep = 0.04;
    stLotus.cupDepth = 0.064;
    stLotus.archLift = 0.092;
    stLotus.reflex = 0.062;
    stLotus.ruffleAmp = 0.018;
    stLotus.ruffleFreq = 12.0;
    stLotus.midribSign = 0.75;
    stLotus.veinFreq = 8.0;
    stLotus.zOffset = 0.02;
    stLotus.sssPower = 0.72;
    stLotus.opacityBase = 0.92;
    stLotus.innerAORad = 0.195 * mix(0.60, 1.0, bloom);
    stLotus.species = 3;
    stLotus.colBase = vec3(0.10, 0.04, 0.38);
    stLotus.colMid  = vec3(0.04, 0.28, 0.86);
    stLotus.colTip  = vec3(0.16, 0.88, 1.00);
    stLotus.colShadow = vec3(0.12, 0.08, 0.42);
    stLotus.colEdgeSSS = vec3(0.14, 0.88, 1.00);
    stLotus.heartColor = heartGold;
    stLotus.heartZ = 0.16;
    stLotus.heartIntensity = heartPulse * 0.50;
    renderPetalWhorl(col, lp, 0.05, bloom, 0.78, stLotus);

    // Middle Whorl: 9 luminous electric cobalt-sapphire cupped petals
    stLotus.count = 9.0;
    stLotus.lengthMax = 0.220;
    stLotus.widthMax = 0.044;
    stLotus.baseStart = 0.012;
    stLotus.cupDepth = 0.080;
    stLotus.archLift = 0.114;
    stLotus.reflex = 0.042;
    stLotus.zOffset = 0.078;
    stLotus.opacityBase = 0.89;
    stLotus.innerAORad = 0.140 * mix(0.60, 1.0, bloom);
    stLotus.colBase = vec3(0.12, 0.08, 0.54);
    stLotus.colMid  = vec3(0.06, 0.40, 0.96);
    stLotus.colTip  = vec3(0.30, 0.95, 1.00);
    stLotus.heartIntensity = heartPulse * 0.72;
    renderPetalWhorl(col, lp, 0.05 + PI / 9.0, bloom, 0.86, stLotus);

    // Inner Whorl: 8 steeply cupped crystal-sapphire chalice petals catching warm golden stamen bounce!
    stLotus.count = 8.0;
    stLotus.lengthMax = 0.158;
    stLotus.widthMax = 0.039;
    stLotus.baseStart = 0.008;
    stLotus.cupDepth = 0.094;
    stLotus.archLift = 0.138;
    stLotus.reflex = 0.020;
    stLotus.zOffset = 0.130;
    stLotus.opacityBase = 0.86;
    stLotus.innerAORad = 0.0;
    stLotus.colBase = vec3(0.12, 0.20, 0.68);
    stLotus.colMid  = vec3(0.08, 0.58, 0.98);
    stLotus.colEdgeSSS = vec3(0.38, 0.96, 1.00);
    stLotus.heartIntensity = heartPulse * 1.04;
    renderPetalWhorl(col, lp, 0.34, bloom, 0.95, stLotus);

    // Molten-gold 360-degree stamen crown & central receptacle dome
    renderLotusStamens(col, lp, bloom, -u_audioTime * 0.20);
}

// --- Bioluminescent Firefly Pollen Motes (Delicate Pinpoints Drifting on Treble + Radial Drum Burst) ---

vec3 renderFireflies(vec2 p, vec2 cHero, vec2 cLily, vec2 cLotus) {
    vec3 glow = vec3(0.0);

    // 1. Delicate bioluminescent firefly motes drifting upward on u_treble
    for (int layer = 0; layer < 2; layer++) {
        float sc = (layer == 0) ? 5.2 : 8.8;
        float speed = (layer == 0) ? 0.11 : 0.17;
        vec2 drift = vec2(sin(u_time * 0.24 + float(layer) * 1.7) * 0.16, -u_time * speed - u_treble * 0.14);
        vec2 q = p * sc + drift;
        vec2 id = floor(q);
        vec2 f = fract(q) - 0.5;

        vec2 rnd = hash22(id + float(layer) * 37.3);
        if (rnd.x > 0.54) {
            vec2 off = (rnd - 0.5) * 0.58 + 0.12 * vec2(
                sin(u_time * (1.1 + rnd.y) + rnd.x * TAU),
                cos(u_time * (0.85 + rnd.x) + rnd.y * TAU)
            );
            float d = length(f - off);
            float twinkle = 0.45 + 0.55 * sin(u_time * (2.4 + rnd.y * 3.8) + rnd.x * 20.0);
            float energy = twinkle * (0.50 + 0.72 * u_treble);
            float core = exp(-d * d * 1100.0);
            float halo = exp(-d * d * 115.0);

            vec3 mCol = (rnd.y < 0.44) ? vec3(1.00, 0.78, 0.28)
                      : (rnd.y < 0.74) ? vec3(0.24, 0.94, 1.00)
                                       : vec3(1.00, 0.40, 0.74);
            float weight = (layer == 0) ? 0.88 : 0.58;
            glow += (mCol * halo * 0.28 + mix(mCol, vec3(1.0), 0.70) * core * 1.25) * energy * weight;
        }
    }

    // 2. Radial pollen sparks bursting outward from the 3 bloom hearts on u_drum!
    vec2 centers[3];
    centers[0] = cHero;
    centers[1] = cLily;
    centers[2] = cLotus;
    vec3 burstCols[3];
    burstCols[0] = vec3(1.00, 0.80, 0.30);
    burstCols[1] = vec3(1.00, 0.48, 0.12);
    burstCols[2] = vec3(0.26, 0.94, 1.00);

    float drumBoost = smoothstep(0.18, 0.90, u_drum);
    for (int b = 0; b < 3; b++) {
        vec2 dp = p - centers[b];
        float r = length(dp);
        if (r > 0.46) continue;
        float ang = atan(dp.y, dp.x);
        float spokes = (b == 0) ? 20.0 : 14.0;
        float seg = TAU / spokes;
        float idx = floor((ang + PI) / seg);
        float aCenter = (idx + 0.5) * seg - PI;
        float rnd = hash21(vec2(idx + float(b) * 23.0, floor(u_beatCount * 0.5) + 3.1));

        float phase = fract(u_audioTime * (0.26 + 0.14 * rnd) + rnd + drumBoost * 0.24);
        float pr = mix(0.06, (b == 0) ? 0.40 : 0.29, phase);
        float driftA = aCenter + sin(phase * 4.5 + rnd * 6.0) * 0.09;
        vec2 motePos = vec2(cos(driftA), sin(driftA)) * pr;
        float d = length(dp - motePos);
        float life = sin(phase * PI);
        float spark = (exp(-d * d * 34000.0) * 1.35 + exp(-d * d * 4600.0) * 0.38) * life * (0.35 + 1.05 * drumBoost);
        glow += mix(burstCols[b], vec3(1.0), 0.35) * spark;
    }

    return glow;
}

// --- Main Entry Point ---

vec3 renderScene(vec2 fragCoord) {
    vec2 p = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Gallery-balanced asymmetric diagonal 3-bloom arrangement
    vec2 cHero  = vec2(-0.01, -0.02) + 0.008 * vec2(sin(u_time * 0.45), cos(u_time * 0.38));
    vec2 cLily  = vec2( 0.49,  0.14) + 0.010 * vec2(cos(u_time * 0.52), sin(u_time * 0.44));
    vec2 cLotus = vec2(-0.50, -0.11) + 0.010 * vec2(sin(u_time * 0.48 + 1.4), cos(u_time * 0.41));

    // Choreographed continuous opening lifecycle (bud/chalice -> unfurl -> radiant full bloom -> glow-shift)
    // Staggered across the 3 blooms so Shot A (t=3.0) and Shot B (t=8.5) showcase shifted opening choreography!
    float tCycle = u_audioTime * 0.42;
    float bHero  = 0.44 + 0.52 * (0.5 + 0.5 * sin(tCycle + 0.25)) + 0.06 * u_bass;
    float bLily  = 0.42 + 0.54 * (0.5 + 0.5 * sin(tCycle - 2.00)) + 0.06 * u_mid;
    float bLotus = 0.40 + 0.54 * (0.5 + 0.5 * sin(u_audioTime * 0.45 + 0.85)) + 0.06 * u_treble;

    bHero  = clamp(bHero,  0.34, 1.0);
    bLily  = clamp(bLily,  0.34, 1.0);
    bLotus = clamp(bLotus, 0.34, 1.0);

    // Background: sleek faceted origami crystal kaleidoscope (cleanly omitted in Layer 2 Overlay mode)
    vec3 col = (u_blendMode == 0) ? renderOrigamiKaleidoscope(p, cHero, cLily, cLotus) : vec3(0.0);

    // Sculpted backlit nocturnal botanical leaves framing & unifying the trio
    compositeFoliage(col, p, cHero, cLily, cLotus);

    // Soft bioluminescent aura halo behind each bloom
    float dHero  = length(p - cHero);
    float dLily  = length(p - cLily);
    float dLotus = length(p - cLotus);
    if (u_blendMode == 0) {
        col += vec3(0.95, 0.68, 0.32) * exp(-dHero  * dHero  * 11.0) * 0.13;
        col += vec3(0.96, 0.16, 0.52) * exp(-dLily  * dLily  * 20.0) * 0.14;
        col += vec3(0.10, 0.70, 1.00) * exp(-dLotus * dLotus * 20.0) * 0.15;
    } else {
        col += vec3(0.95, 0.68, 0.32) * exp(-dHero  * dHero  * 20.0) * 0.14;
        col += vec3(0.96, 0.16, 0.52) * exp(-dLily  * dLily  * 30.0) * 0.14;
        col += vec3(0.10, 0.70, 1.00) * exp(-dLotus * dLotus * 30.0) * 0.14;
    }

    // Render companions first, then center hero slightly foregrounded for lush overlapping depth
    renderBlueLotus(col, p, cLotus, bLotus, -0.32 + u_audioTime * 0.032);
    renderStargazerLily(col, p, cLily, bLily, 0.30 - u_audioTime * 0.026);
    renderCereus(col, p, cHero, bHero, 0.05 + u_audioTime * 0.022);

    // Floating bioluminescent firefly pollen motes & radial drum bursts
    col += renderFireflies(p, cHero, cLily, cLotus);

    // Filmic luminous rolloff preserving deep jewel saturation and silky porcelain highlights
    col = filmicTone(col * 1.14);
    return col;
}
