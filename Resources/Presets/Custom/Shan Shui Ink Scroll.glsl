// Shan Shui Ink Scroll — Classical Song/Yuan Chinese Sumi-e Ink-Wash Handscroll
// Infinite procedural landscape on warm aged Xuan rice paper with multi-plane karst
// peaks & crisp anti-aliased cun contour brushwork, liubai mist bands, pagodas perched
// on crag summits, open scholar's pavilions, calligraphic gnarled sumi-e pines, misty
// cliffside waterfalls, valley pine groves, sampan fisherman, ink birds & cinnabar seal.

const float SS_PI = 3.14159265;
const float CHUNK_W = 1.48;

// --- Fast Hash & Value Noise (trig-free, OpenGL 4.1 Core safe) ---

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
    float v = 0.0;
    v += 0.64 * vnoise2(p);
    p = p * 2.09 + vec2(17.3, 9.2);
    v += 0.36 * vnoise2(p);
    return v;
}

float ridge1D(float x, float seed) {
    float n1 = vnoise2(vec2(x, seed));
    float n2 = vnoise2(vec2(x * 2.35 + 4.1, seed + 3.7));
    float r1 = 1.0 - abs(n1 * 2.0 - 1.0);
    float r2 = 1.0 - abs(n2 * 2.0 - 1.0);
    return 0.66 * r1 * r1 + 0.34 * r2;
}

// --- SDF Primitives ---

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

// Smooth tapered curved calligraphic branch via 4-segment quadratic Bezier curve
float sdCurvedBranch(vec2 p, vec2 a, vec2 c, vec2 b, float r0, float r1, out float tOut) {
    vec2 pA = 0.5625 * a + 0.375 * c + 0.0625 * b; // t = 0.25
    vec2 m1 = 0.25   * a + 0.5   * c + 0.25   * b; // t = 0.50
    vec2 pB = 0.0625 * a + 0.375 * c + 0.5625 * b; // t = 0.75

    float bestD = 1e5;
    float bestT = 0.0;

    {
        vec2 pa = p - a, ba = pA - a;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float t = h * 0.25;
        float d = length(pa - ba * h) - mix(r0, r1, t);
        if (d < bestD) { bestD = d; bestT = t; }
    }
    {
        vec2 pa = p - pA, ba = m1 - pA;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float t = 0.25 + h * 0.25;
        float d = length(pa - ba * h) - mix(r0, r1, t);
        if (d < bestD) { bestD = d; bestT = t; }
    }
    {
        vec2 pa = p - m1, ba = pB - m1;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float t = 0.5 + h * 0.25;
        float d = length(pa - ba * h) - mix(r0, r1, t);
        if (d < bestD) { bestD = d; bestT = t; }
    }
    {
        vec2 pa = p - pB, ba = b - pB;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float t = 0.75 + h * 0.25;
        float d = length(pa - ba * h) - mix(r0, r1, t);
        if (d < bestD) { bestD = d; bestT = t; }
    }
    tOut = bestT;
    return bestD;
}

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// --- Warm Aged Xuan Rice-Paper Substrate & Authentic Sumi-e Ink Palette ---

vec3 xuanPaper(vec2 wp, vec2 sp) {
    vec3 basePaper = vec3(0.918, 0.885, 0.818);

    // Organic tea-wash mottling anchored to scroll world coordinates
    float mottle = fbm2(wp * 2.2 + vec2(3.1, 1.7));
    float teaCloud = vnoise2(wp * 6.8 + vec2(11.4, 5.2));
    vec3 col = mix(vec3(0.892, 0.852, 0.782), vec3(0.935, 0.906, 0.844), mottle);
    col = mix(col, basePaper, 0.38);
    col -= vec3(0.016, 0.020, 0.026) * smoothstep(0.66, 0.94, teaCloud);

    // Handmade mulberry-bark fiber & whisper-soft laid-screen texture
    vec2 r1 = vec2(wp.x * 0.995 - wp.y * 0.095, wp.x * 0.095 + wp.y * 0.995);
    float fineLaid = vnoise2(vec2(wp.x * 16.0, wp.y * 185.0)) - 0.5;
    float mulberry = vnoise2(vec2(r1.x * 92.0, r1.y * 64.0)) - 0.5;
    float fiber = fineLaid * 0.013 + mulberry * 0.017;
    col += vec3(fiber * 0.95, fiber * 0.88, fiber * 0.78);

    // Subtle aged scroll patina near outer scroll edges
    float edgeDark = smoothstep(0.38, 0.51, abs(sp.y));
    col -= vec3(0.020, 0.024, 0.030) * edgeDark;
    return col;
}

vec3 sumiInkColor(float tone) {
    // Warm pine-soot ink: pale wash = warm taupe-grey, deep ink = warm charcoal-umber
    vec3 pale = vec3(0.61, 0.585, 0.535);
    vec3 mid  = vec3(0.295, 0.280, 0.252);
    vec3 deep = vec3(0.090, 0.083, 0.076);
    if (tone < 0.45) {
        return mix(pale, mid, clamp(tone / 0.45, 0.0, 1.0));
    }
    return mix(mid, deep, clamp((tone - 0.45) / 0.55, 0.0, 1.0));
}

void compositeInkLayer(
    inout vec3 col,
    inout float overlayLum,
    vec3 paperCol,
    float bodyMask,
    float inkDensity,
    float inkTone,
    bool isOverlay
) {
    float bm = clamp(bodyMask, 0.0, 1.0);
    float id = clamp(inkDensity, 0.0, 1.0);
    if (!isOverlay) {
        vec3 layerCol = mix(paperCol, sumiInkColor(inkTone), id);
        col = mix(col, layerCol, bm);
    } else {
        float strokeGlow = id * (0.44 + 0.56 * inkTone);
        overlayLum = mix(overlayLum * (1.0 - 0.72 * bm), max(overlayLum * 0.28, strokeGlow), bm);
    }
}

void compositeInkStroke(
    inout vec3 col,
    inout float overlayLum,
    float strokeAlpha,
    float inkTone,
    bool isOverlay
) {
    float a = clamp(strokeAlpha, 0.0, 1.0);
    if (a <= 0.001) return;
    if (!isOverlay) {
        col = mix(col, sumiInkColor(inkTone), a);
    } else {
        float lum = a * (0.46 + 0.54 * inkTone);
        overlayLum = max(overlayLum, lum);
    }
}

int chunkArchetype(float cid) {
    float m = mod(cid, 4.0);
    if (m < 0.0) m += 4.0;
    return int(floor(m + 0.1));
}

// --- Karst Mountain Peak with Crisp Anti-Aliased Flowing Cun (皴) Brushwork ---

struct PeakSpec {
    float cx;
    float baseY;
    float height;
    float wL;
    float wR;
    float bend;
    float seed;
    float shadeDir;     // +1 or -1: shadowed slope carrying rich cun hatching
    float spireSharp;   // lower = steeper Guilin spire, higher = broad Song dome
    float flatCrown;    // > 0 creates crowning rocky summit terrace for pagoda
    bool enabled;
};

float peakRidgeY(float wx, PeakSpec pk, float ridgeScale) {
    float dx = wx - pk.cx;
    float wSide = (dx < 0.0) ? pk.wL : pk.wR;
    float u = dx / max(wSide, 0.01);
    float au = abs(u);
    if (au >= 1.08) return pk.baseY - 0.1;

    float bell = pow(max(0.0, 1.0 - au * au), pk.spireSharp);
    // Keep flanking shoulder spurs slightly lower than the main summit when flatCrown is enabled
    float spurScale = (pk.flatCrown > 0.01) ? 0.45 : 1.0;
    float spur1 = 0.26 * spurScale * exp(-pow((u - 0.48 * pk.shadeDir) * 3.2, 2.0)) * (1.0 - smoothstep(0.62, 1.05, au));
    float spur2 = 0.16 * spurScale * exp(-pow((u + 0.54 * pk.shadeDir) * 3.8, 2.0)) * (1.0 - smoothstep(0.70, 1.05, au));
    float cragN = ridge1D(wx * (4.6 / max(wSide, 0.14)) + pk.seed * 7.3, pk.seed * 3.1);
    float crag = (cragN - 0.44) * 0.21 * (1.0 - au * 0.62) * ridgeScale;
    float fineEdge = (vnoise2(vec2(wx * 32.0, pk.seed * 11.7)) - 0.5) * 0.007 * ridgeScale;

    if (pk.flatCrown > 0.01) {
        // Proud dominant summit terrace right at pk.cx so pagoda crowns the peak!
        float flatEnv = smoothstep(0.22, 0.04, au) * pk.flatCrown;
        crag *= (1.0 - 0.88 * flatEnv);
        fineEdge *= (1.0 - 0.88 * flatEnv);
        bell = mix(bell, 1.02, flatEnv * 0.65);
    }

    float h = pk.height * (bell + spur1 + spur2 + crag) + fineEdge;
    return pk.baseY + max(0.0, h);
}

vec3 evalKarstPeak(vec2 wp, PeakSpec pk, float px, float washBase, float washMax, float cunStrength, float mistLift, float ridgeScale, bool isOverlay) {
    if (!pk.enabled) return vec3(0.0);

    float dx = wp.x - pk.cx;
    float wSide = (dx < 0.0) ? pk.wL : pk.wR;
    if (abs(dx) > wSide * 1.15) return vec3(0.0);
    if (wp.y > pk.baseY + pk.height * 1.32 || wp.y < pk.baseY - 0.08) return vec3(0.0);

    float u = dx / max(wSide, 0.01);
    float au = abs(u);
    if (au >= 1.07) return vec3(0.0);

    float topY = peakRidgeY(wp.x, pk, ridgeScale);
    float depth = topY - wp.y;

    float silMask = smoothstep(-px * 1.5, px * 1.7, depth);
    if (silMask <= 0.001) return vec3(0.0);

    // Undulating organic mist/cloud dissolution (yunwu) at the mountain foot
    float mistCloud = fbm2(vec2(wp.x * 2.4 + pk.seed * 4.3, wp.y * 5.2 + pk.seed * 1.7));
    float mistLine = pk.baseY + mistLift + (mistCloud - 0.48) * 0.095;
    float mistFade = smoothstep(mistLine - 0.03, mistLine + 0.085 + pk.height * 0.19, wp.y);
    float bodyMask = silMask * mistFade;
    if (bodyMask <= 0.001) return vec3(0.0);

    float normDepth = clamp(depth / max(pk.height, 0.05), 0.0, 1.5);

    // Curved central ridge spine descending organically from summit
    float spineX = pk.cx + pk.bend * pow(normDepth, 1.2) * wSide * 0.50;
    float relSpine = (wp.x - spineX) / max(wSide, 0.05);
    float flankSide = smoothstep(-0.14, 0.24, relSpine * pk.shadeDir);

    // Luminous sunlit rice-paper flank vs softly washed shadowed flank
    float topGrad = exp(-normDepth * 1.70);
    float wash = mix(washBase * 0.26, washBase * 0.92, flankSide);
    wash *= (0.45 + 0.80 * topGrad);
    wash *= smoothstep(mistLine - 0.015, mistLine + 0.13, wp.y);

    float cunInk = 0.0;
    float ridgeInk = 0.0;
    float mossDots = 0.0;

    if (cunStrength > 0.01) {
        // --- Crisp Flowing Parallel Cun (皴) Contour Brush Strokes (fwidth AA!) ---
        float fan = (wp.x - spineX) / (0.20 + 0.90 * normDepth);
        float flowWarp = (vnoise2(vec2(wp.x * 6.0 + pk.seed * 3.1, wp.y * 7.8)) - 0.5) * 0.78;
        float dryBrush = vnoise2(vec2(wp.x * 46.0 + pk.seed * 2.0, wp.y * 40.0));

        // Layer A: Crisp fine parallel hemp-fiber (pima cun) ink threads curving along slopes
        float p1 = fan * 15.0 + flowWarp * 2.8;
        float fw1 = clamp(fwidth(p1), 0.04, 0.95);
        float aa1 = 1.0 - smoothstep(0.36, 0.82, fw1);
        float thinStroke1 = smoothstep(0.56 - fw1 * 0.30, 0.92 + fw1 * 0.12, sin(p1 * SS_PI)) * aa1;
        float dash1 = smoothstep(0.24, 0.72, vnoise2(vec2(fan * 5.2 + pk.seed * 9.1, wp.y * 14.5 - fan * 3.2)));
        float strokes1 = thinStroke1 * dash1 * (0.62 + 0.38 * dryBrush);

        // Layer B: Broader sweeping topographic contour folds cascading down the mountain face
        float p2 = fan * 7.4 + flowWarp * 1.9 + 0.45 * normDepth * pk.shadeDir;
        float fw2 = clamp(fwidth(p2), 0.04, 0.90);
        float aa2 = 1.0 - smoothstep(0.38, 0.84, fw2);
        float foldLine = smoothstep(0.58 - fw2 * 0.28, 0.94 + fw2 * 0.10, sin(p2 * SS_PI)) * aa2;
        float dash2 = smoothstep(0.28, 0.76, vnoise2(vec2(wp.x * 9.0 + pk.seed * 2.3, wp.y * 11.0)));
        float strokes2 = foldLine * dash2;

        // Layer C: Angled rock-facet chisel creases on steep upper cliff shelves
        float p3 = fan * 9.0 - wp.y * 18.0 + flowWarp * 2.1;
        float fw3 = clamp(fwidth(p3), 0.04, 0.90);
        float facets = smoothstep(0.62, 0.94, sin(p3 * SS_PI)) * (1.0 - smoothstep(0.38, 0.82, fw3))
                     * smoothstep(0.38, 0.78, vnoise2(vec2(wp.x * 16.0, wp.y * 14.0 + pk.seed)));

        float edgeGuard = 1.0 - smoothstep(0.80, 0.99, au);
        float cunEnv = mix(0.30, 1.0, flankSide) * smoothstep(0.0, 0.035, normDepth) * (1.0 - smoothstep(0.58, 1.06, normDepth)) * edgeGuard;
        cunInk = (strokes1 * 0.78 + strokes2 * 0.64 + facets * 0.42) * cunEnv * cunStrength;

        // Calligraphic inner ridge spine line separating sunlit & shadowed planes
        float ribDist = abs(wp.x - spineX - 0.009 * sin(wp.y * 30.0 + pk.seed));
        float ribBreak = smoothstep(0.26, 0.66, vnoise2(vec2(wp.y * 18.0, pk.seed * 6.3)));
        float ribLine = smoothstep(0.0058, 0.0012, ribDist) * ribBreak * (1.0 - smoothstep(0.38, 0.80, normDepth)) * 0.72;
        cunInk = max(cunInk, ribLine * cunStrength);

        // Calligraphic variable-pressure outer ridge outline (goule) with subtle dry-brush breaks
        float brushVar = vnoise2(vec2(wp.x * 20.0 + pk.seed * 5.0, pk.seed * 1.9));
        float lineW = mix(0.0020, 0.0060, brushVar) * (0.65 + 0.55 * flankSide);
        float feibai = smoothstep(0.12, 0.42, brushVar + 0.28 * flankSide);
        ridgeInk = smoothstep(lineW + px, px * 0.45, abs(depth - lineW * 0.42)) * silMask * feibai * (0.78 + 0.22 * cunStrength);

        // Organic clustered Dian-tai (点苔) ink-dot moss & tiny ridge shrubs along crests (irregular clusters!)
        if (depth > -0.010 && depth < 0.032 && au < 0.84) {
            float clusterMask = smoothstep(0.46, 0.72, vnoise2(vec2(wp.x * 7.5 + pk.seed * 3.1, pk.seed * 5.3)));
            if (clusterMask > 0.01) {
                float dotFreq = 52.0;
                float dotCell = floor(wp.x * dotFreq + pk.seed * 13.0);
                float dh1 = hash11(dotCell + pk.seed * 71.0);
                float dh2 = hash11(dotCell * 3.7 + pk.seed * 19.0);
                if (dh1 > 0.40) {
                    float lx = fract(wp.x * dotFreq + pk.seed * 13.0) - (0.30 + 0.40 * dh2);
                    float dotX = lx / dotFreq;
                    float dotY = depth - (-0.002 + dh2 * 0.024);
                    // Tiny upright brush-dab tuft
                    float dDot = length(vec2(dotX * 1.45, dotY * 0.72));
                    float dotR = 0.0018 + 0.0028 * hash11(dotCell * 5.3 + 2.0);
                    mossDots = smoothstep(dotR + px, dotR * 0.28, dDot) * clusterMask * 0.90 * cunStrength;
                }
            }
        }
    } else {
        // Distant pale-wash mountains: luminous atmospheric wash + crisp moonlit rim in overlay mode
        float softEdge = smoothstep(0.012, 0.001, depth) * silMask * (isOverlay ? 0.46 : 0.22);
        ridgeInk = softEdge;
    }

    float totalDensity = clamp(wash + cunInk * 0.64 + ridgeInk * 0.76 + mossDots * 0.78, 0.0, washMax);
    float tone = clamp(washBase * 0.80 + cunInk * 0.48 + ridgeInk * 0.58 + mossDots * 0.62, 0.14, 0.92);

    float finalMask = clamp(max(bodyMask, mossDots * mistFade), 0.0, 1.0);
    return vec3(finalMask, totalDensity, tone);
}

// Deterministic midground karst peak generator synchronized with the 4 story chunk archetypes
PeakSpec makeMidPeak(float cellId, float cellW) {
    PeakSpec pk;
    vec2 h = hash21(cellId * 19.37 + 5.1);
    float h3 = hash11(cellId * 43.13 + 11.7);
    float h4 = hash11(cellId * 71.91 + 2.3);

    float centerApprox = (cellId + 0.5) * cellW;
    float cid = floor(centerApprox / CHUNK_W);
    int arch = chunkArchetype(cid);
    float localInChunk = (centerApprox - cid * CHUNK_W) / CHUNK_W;

    pk.seed = cellId * 1.37 + 0.5;
    pk.cx = (cellId + 0.30 + 0.40 * h.x) * cellW;
    pk.shadeDir = (h3 > 0.5) ? 1.0 : -1.0;
    pk.bend = (h4 - 0.5) * 0.78;
    pk.flatCrown = 0.0;
    pk.enabled = true;

    if (arch == 0) {
        if (localInChunk < 0.36) {
            // Hero Pagoda Crag — tall dominant karst pinnacle with crowning summit terrace
            pk.cx = cid * CHUNK_W + 0.36 + (hash11(cid * 47.3 + 3.1) - 0.5) * 0.05;
            pk.baseY = -0.105;
            pk.height = 0.250 + 0.022 * hash11(cid * 13.7);
            pk.wL = 0.23;
            pk.wR = 0.26;
            pk.shadeDir = 1.0;
            pk.bend = 0.30;
            pk.spireSharp = 1.20;
            pk.flatCrown = 1.0;
        } else if (localInChunk < 0.72) {
            // Tall cliff peak right of pagoda carrying dramatic silky waterfall
            pk.cx = cid * CHUNK_W + 0.96 + (hash11(cid * 19.1) - 0.5) * 0.04;
            pk.baseY = -0.092;
            pk.height = 0.225 + 0.035 * h3;
            pk.wL = 0.24;
            pk.wR = 0.26;
            pk.shadeDir = -1.0;
            pk.bend = -0.28;
            pk.spireSharp = 1.24;
        } else {
            pk.baseY = -0.080 + h.y * 0.025;
            pk.height = 0.145 + h3 * 0.05;
            pk.wL = 0.24;
            pk.wR = 0.28;
            pk.spireSharp = 1.48;
        }
    } else if (arch == 1) {
        if (localInChunk < 0.38) {
            pk.baseY = -0.075 + h.y * 0.02;
            pk.height = 0.165 + h3 * 0.045;
            pk.wL = 0.25;
            pk.wR = 0.28;
            pk.spireSharp = 1.42;
        } else if (localInChunk < 0.68) {
            pk.baseY = -0.065;
            pk.height = 0.125 + h3 * 0.035;
            pk.wL = 0.26;
            pk.wR = 0.26;
            pk.spireSharp = 1.55;
        } else {
            pk.cx = cid * CHUNK_W + 1.16 + (hash11(cid * 31.3) - 0.5) * 0.04;
            pk.baseY = -0.095;
            pk.height = 0.235 + 0.04 * h3;
            pk.wL = 0.24;
            pk.wR = 0.27;
            pk.shadeDir = -1.0;
            pk.spireSharp = 1.20;
        }
    } else if (arch == 2) {
        if (localInChunk > 0.26 && localInChunk < 0.74) {
            pk.enabled = false;
            pk.baseY = 0.0;
            pk.height = 0.0;
            pk.wL = 0.1;
            pk.wR = 0.1;
            pk.spireSharp = 1.4;
        } else {
            pk.baseY = -0.068 + h.y * 0.022;
            pk.height = 0.175 + h3 * 0.065;
            pk.wL = 0.23;
            pk.wR = 0.25;
            pk.spireSharp = 1.28;
        }
    } else {
        if (localInChunk < 0.48) {
            pk.cx = cid * CHUNK_W + 0.44;
            pk.baseY = -0.105;
            pk.height = 0.275 + 0.04 * h3;
            pk.wL = 0.21;
            pk.wR = 0.24;
            pk.shadeDir = 1.0;
            pk.spireSharp = 1.10;
        } else {
            pk.cx = cid * CHUNK_W + 0.94;
            pk.baseY = -0.098;
            pk.height = 0.255 + 0.04 * h4;
            pk.wL = 0.24;
            pk.wR = 0.22;
            pk.shadeDir = -1.0;
            pk.spireSharp = 1.14;
        }
    }
    return pk;
}

// --- Landmark 1: Multi-Tiered Pagoda (4-5 upturned eaves + finial + pale doorways) ---
vec2 evalPagoda(vec2 q, int tiers, float scale, float px, out float bodyMask) {
    bodyMask = 0.0;
    q /= scale;
    if (abs(q.x) > 0.060 || q.y < -0.024 || q.y > 0.195) return vec2(0.0);

    float ax = abs(q.x);
    float ink = 0.0;
    float tone = 0.84;
    float e = px / scale;

    // Stepped stone foundation terrace seated solidly into the crag summit
    float dPlinth = sdBox(q - vec2(0.0, -0.006), vec2(0.030, 0.010));
    float dBaseStep = sdBox(q - vec2(0.0, -0.014), vec2(0.037, 0.005));
    float mPlinth = smoothstep(e, -e, min(dPlinth, dBaseStep));
    if (mPlinth > 0.001) {
        bodyMask = max(bodyMask, mPlinth);
        ink = max(ink, mPlinth * (0.70 + 0.16 * smoothstep(-0.015, 0.004, q.y)));
    }

    float curY = 0.004;
    float baseW = 0.030;
    float curH = 0.024;

    for (int i = 0; i < 5; i++) {
        if (i >= tiers) break;
        float fi = float(i);
        float tierS = pow(0.84, fi);
        float wallW = baseW * 0.60 * tierS;
        float wallH = curH * (i == 0 ? 1.05 : 0.88) * pow(0.92, fi);
        float roofW = baseW * 1.22 * tierS;
        float roofH = 0.0125 * pow(0.94, fi);

        float wy = q.y - (curY + wallH * 0.5);
        if (abs(wy) <= wallH * 0.5 + 0.003 && ax <= wallW + 0.003) {
            float dWall = sdBox(vec2(ax, wy), vec2(wallW, wallH * 0.5));
            float mWall = smoothstep(e, -e, dWall);
            bodyMask = max(bodyMask, mWall);

            float wallInk = 0.38 + 0.40 * smoothstep(wallW * 0.56, wallW, ax);
            wallInk += 0.24 * smoothstep(wallH * 0.12, wallH * 0.48, wy);

            float doorW = wallW * 0.30;
            float doorH = wallH * 0.62;
            float dDoor = sdBox(vec2(ax, q.y - (curY + doorH * 0.5)), vec2(doorW, doorH * 0.5));
            float doorCut = smoothstep(e, -e, dDoor);
            wallInk *= (1.0 - 0.86 * doorCut);

            ink = max(ink, mWall * wallInk);
        }

        float roofBaseY = curY + wallH;
        float ry = q.y - roofBaseY;
        if (ry >= -0.005 && ry <= roofH + 0.012 && ax <= roofW + 0.005) {
            float nx = clamp(ax / roofW, 0.0, 1.05);
            float topC = roofH * pow(max(0.0, 1.0 - nx * 0.88), 1.38) + 0.0058 * pow(nx, 3.1);
            float botC = -0.0018 + 0.0050 * pow(nx, 2.7);
            float inX = smoothstep(roofW + e, roofW - 0.002, ax);
            float inY = smoothstep(botC - e, botC + 0.0015, ry) * smoothstep(topC + e, topC - 0.0015, ry);
            float mRoof = inX * inY;
            bodyMask = max(bodyMask, mRoof);

            float rib = 0.85 + 0.15 * sin(q.x * 520.0);
            float roofInk = (0.78 * rib) + 0.18 * smoothstep(topC - 0.004, topC, ry);
            ink = max(ink, mRoof * clamp(roofInk, 0.0, 0.96));
            tone = mix(tone, 0.89, mRoof);
        }

        curY += wallH + roofH * 0.72;
    }

    float spireBase = curY + 0.003;
    float spireH = 0.032;
    if (q.y >= spireBase - 0.003 && q.y <= spireBase + spireH + 0.005 && ax < 0.009) {
        float st = clamp((q.y - spireBase) / spireH, 0.0, 1.0);
        float sr = mix(0.0035, 0.0005, st);
        sr += 0.0022 * exp(-pow((st - 0.18) * 14.0, 2.0));
        sr += 0.0015 * exp(-pow((st - 0.42) * 16.0, 2.0));
        float mSpire = smoothstep(sr + e, sr * 0.38, ax) * smoothstep(spireH + 0.002, spireH - 0.002, q.y - spireBase);
        bodyMask = max(bodyMask, mSpire);
        ink = max(ink, mSpire * 0.90);
    }

    return vec2(clamp(ink, 0.0, 0.96), tone);
}

// --- Landmark 2: Open-Sided Thatched Scholar's Pavilion (Ting 亭) + Seated Scholar ---
vec2 evalPavilion(vec2 q, float scale, float px, out float bodyMask) {
    bodyMask = 0.0;
    q /= scale;
    if (abs(q.x) > 0.108 || q.y < -0.028 || q.y > 0.148) return vec2(0.0);

    float ax = abs(q.x);
    float ink = 0.0;
    float tone = 0.86;
    float e = px / scale;

    float dDeck = sdBox(q - vec2(0.0, 0.0), vec2(0.068, 0.0044));
    float mDeck = smoothstep(e, -e, dDeck);
    bodyMask = max(bodyMask, mDeck);
    ink = max(ink, mDeck * 0.88);

    if (q.y < 0.0 && q.y > -0.026) {
        float p1 = smoothstep(0.0030 + e, 0.0014, abs(ax - 0.056));
        float p2 = smoothstep(0.0026 + e, 0.0012, abs(ax - 0.022));
        float crossBar = smoothstep(0.0020 + e, 0.0009, abs(q.y + 0.011)) * step(ax, 0.058);
        float stilt = max(max(p1, p2), crossBar * 0.84);
        bodyMask = max(bodyMask, stilt);
        ink = max(ink, stilt * 0.84);
    }

    float eaveBaseY = 0.054;
    if (q.y >= 0.0 && q.y <= eaveBaseY + 0.004) {
        float colOut = smoothstep(0.0025 + e, 0.0010, abs(ax - 0.055));
        float colIn  = smoothstep(0.0019 + e, 0.0008, abs(ax - 0.024));
        float topBeam = smoothstep(0.0025 + e, 0.0009, abs(q.y - (eaveBaseY - 0.003))) * step(ax, 0.058);
        float cols = max(max(colOut, colIn * 0.84), topBeam * 0.90);
        bodyMask = max(bodyMask, cols);
        ink = max(ink, cols * 0.88);
    }

    if (q.y >= 0.003 && q.y <= 0.022 && ax >= 0.023 && ax <= 0.056) {
        float railTop = smoothstep(0.0017 + e, 0.0006, abs(q.y - 0.019));
        float railMid = smoothstep(0.0014 + e, 0.0005, abs(q.y - 0.010));
        float baluster = smoothstep(0.0013 + e, 0.0004, abs(mod(ax + 0.006, 0.011) - 0.0055)) * step(q.y, 0.019);
        float rails = max(max(railTop, railMid * 0.80), baluster * 0.72);
        bodyMask = max(bodyMask, rails);
        ink = max(ink, rails * 0.82);
    }

    // Tiny seated robed scholar contemplating the misty river
    if (q.y >= 0.002 && q.y <= 0.036 && abs(q.x + 0.003) < 0.018) {
        vec2 sq = q - vec2(-0.003, 0.004);
        float robeT = clamp(sq.y / 0.020, 0.0, 1.0);
        float robeW = mix(0.0118, 0.0040, pow(robeT, 0.85));
        float inRobe = smoothstep(robeW + e, robeW - 0.0014, abs(sq.x)) * smoothstep(-e, 0.0015, sq.y) * smoothstep(0.0205 + e, 0.0185, sq.y);
        float dHead = length(sq - vec2(0.0012, 0.0245)) - 0.0043;
        float dKnot = length(sq - vec2(-0.0006, 0.0292)) - 0.0017;
        float mHead = smoothstep(e, -e, min(dHead, dKnot));
        float foldCut = smoothstep(0.0022, 0.0004, abs(sq.x - 0.0025 + sq.y * 0.25)) * step(sq.y, 0.015) * 0.34;
        float scholar = max(inRobe * (1.0 - foldCut), mHead);
        bodyMask = max(bodyMask, max(inRobe, mHead));
        ink = max(ink, scholar * 0.90);
    }

    float roofW = 0.092;
    float roofH = 0.044;
    float ry = q.y - eaveBaseY;
    if (ry >= -0.008 && ry <= roofH + 0.022 && ax <= roofW + 0.006) {
        float nx = clamp(ax / roofW, 0.0, 1.05);
        float topCurve = roofH * pow(max(0.0, 1.0 - nx * 0.90), 1.45) + 0.0088 * pow(nx, 3.0);
        float botCurve = -0.0030 + 0.0074 * pow(nx, 2.7);
        float inX = smoothstep(roofW + e, roofW - 0.0025, ax);
        float inY = smoothstep(botCurve - e, botCurve + 0.002, ry) * smoothstep(topCurve + e, topCurve - 0.002, ry);
        float mRoof = inX * inY;
        bodyMask = max(bodyMask, mRoof);

        float fanAngle = atan(ry - roofH * 1.15, q.x);
        float thatch = 0.5 + 0.5 * sin(fanAngle * 48.0 + vnoise2(q * 65.0) * 2.8);
        float sunSide = smoothstep(-0.045, 0.050, q.x);
        float eaveShadow = smoothstep(botCurve + 0.010, botCurve, ry);
        float ridgeLine = smoothstep(0.0044, 0.001, abs(ry - topCurve)) + smoothstep(0.0030, 0.0007, ax) * 0.55;
        float roofInk = mix(0.52, 0.84, sunSide) * (0.74 + 0.26 * thatch);
        roofInk = max(roofInk, max(eaveShadow * 0.90, ridgeLine * 0.92));
        ink = max(ink, mRoof * clamp(roofInk, 0.0, 0.95));

        float dFinial = length(vec2(ax * 1.4, ry - roofH - 0.0065)) - 0.0046;
        float dTip = sdSegment(vec2(ax, ry), vec2(0.0, roofH), vec2(0.0, roofH + 0.015)) - 0.0013;
        float mFin = smoothstep(e, -e, min(dFinial, dTip));
        bodyMask = max(bodyMask, mFin);
        ink = max(ink, mFin * 0.92);
    }

    return vec2(clamp(ink, 0.0, 0.96), tone);
}

// --- Landmark 3: Calligraphic Gnarled Sumi-e Pine Tree (Curved Limbs + Lush Needle Fans) ---

vec2 pineFanCluster(vec2 p, vec2 center, float rx, float ry, float seed, float e) {
    vec2 d = p - center;
    if (abs(d.x) > rx * 1.32 || d.y < -ry * 0.60 || d.y > ry * 1.40) return vec2(0.0);

    float tiltA = (hash11(seed * 13.7) - 0.5) * 0.16;
    float ct = cos(tiltA), st = sin(tiltA);
    d = mat2(ct, -st, st, ct) * d;

    vec2 rf = d - vec2(0.0, -ry * 0.48);
    float ang = atan(rf.y, rf.x);
    float dist = length(vec2(d.x / rx, max(0.0, d.y + ry * 0.06) / ry));

    // Irregular radiating calligraphic pine-needle bursts
    float angNoise = vnoise2(vec2(ang * 9.5 + seed * 17.3, seed * 3.1));
    float fineNeedles = vnoise2(vec2(ang * 27.0 + seed * 5.7, dist * 4.2 + seed));
    float rim = 0.76 + 0.26 * angNoise + 0.18 * fineNeedles;

    float upperEnv = smoothstep(rim + e / max(ry, 0.01), rim - 0.16, dist);
    float botWave = (vnoise2(vec2(d.x * 36.0 + seed * 9.0, seed)) - 0.5) * ry * 0.22;
    float botEdge = -ry * 0.18 + ry * 0.12 * (d.x * d.x) / max(rx * rx, 1e-4) + botWave;
    float botEnv = smoothstep(botEdge - e * 1.6, botEdge + ry * 0.20, d.y);

    // Rich lush sumi core pad + crisp dark radiating needle strokes along upper fan rim!
    float corePad = upperEnv * botEnv * smoothstep(0.95, 0.22, dist) * 0.84;
    float rayBurst = smoothstep(0.26, 0.72, fineNeedles) * smoothstep(0.24, 0.70, angNoise + 0.28);
    float darkNeedles = upperEnv * botEnv * (0.58 + 0.42 * rayBurst);

    float feibai = mix(0.74 + 0.26 * fineNeedles, 1.0, smoothstep(0.86, 0.30, dist));
    float ink = max(corePad, darkNeedles * feibai) * 0.94;
    float mask = clamp(upperEnv * botEnv * smoothstep(0.12, 0.45, ink), 0.0, 1.0);
    return vec2(ink, mask);
}

vec2 evalGnarledPine(vec2 q, float leanDir, float scale, float seed, float sway, float px, out float bodyMask) {
    bodyMask = 0.0;
    q /= scale;
    q.x *= leanDir;

    if (q.x < -0.15 || q.x > 0.26 || q.y < -0.036 || q.y > 0.30) return vec2(0.0);

    float e = px / scale;
    float sw = sway / scale;

    vec2 p0 = vec2(0.002, -0.018);
    vec2 c0 = vec2(-0.042, 0.042);
    vec2 p1 = vec2(0.012 + sw * 0.35, 0.115);
    vec2 c1 = vec2(0.072 + sw * 0.72, 0.168);
    vec2 p2 = vec2(0.022 + sw * 1.00, 0.224);

    // Flared gnarled roots gripping the cliff rock!
    vec2 rtL = vec2(-0.026, -0.022);
    vec2 rtR = vec2(0.028, -0.020);

    vec2 b1a = vec2(0.008 + sw * 0.30, 0.105);
    vec2 b1c = vec2(0.088 + sw * 0.62, 0.084 + sw * 0.12);
    vec2 b1b = vec2(0.175 + sw * 0.95, 0.116 + sw * 0.22);

    vec2 b2a = vec2(0.026 + sw * 0.50, 0.142);
    vec2 b2c = vec2(-0.036 + sw * 0.55, 0.132);
    vec2 b2b = vec2(-0.092 + sw * 0.78, 0.156);

    vec2 b3a = vec2(0.044 + sw * 0.70, 0.174);
    vec2 b3c = vec2(0.086 + sw * 0.82, 0.164);
    vec2 b3b = vec2(0.128 + sw * 0.92, 0.184);

    vec2 tw1 = b1b + vec2(-0.042, 0.022);
    vec2 tw2 = p2 + vec2(-0.032, 0.010);

    float tA, tB, t1, t2, t3;
    float barkKnot = (vnoise2(vec2(q.y * 55.0 + seed * 5.0, q.x * 22.0)) - 0.5) * 0.0032;

    float dTrunkLo = sdCurvedBranch(q, p0, c0, p1, 0.0145, 0.0082, tA) + barkKnot;
    float dTrunkHi = sdCurvedBranch(q, p1, c1, p2, 0.0082, 0.0032, tB) + barkKnot * 0.6;
    float dBr1     = sdCurvedBranch(q, b1a, b1c, b1b, 0.0068, 0.0018, t1) + barkKnot * 0.45;
    float dBr2     = sdCurvedBranch(q, b2a, b2c, b2b, 0.0052, 0.0016, t2) + barkKnot * 0.4;
    float dBr3     = sdCurvedBranch(q, b3a, b3c, b3b, 0.0044, 0.0015, t3);
    float dTw1     = sdSegment(q, mix(b1c, b1b, 0.55), tw1) - 0.0016;
    float dTw2     = sdSegment(q, mix(c1, p2, 0.65), tw2) - 0.0015;
    float dRtL     = sdSegment(q, vec2(-0.004, -0.004), rtL) - mix(0.008, 0.0022, clamp((-q.x) / 0.026, 0.0, 1.0));
    float dRtR     = sdSegment(q, vec2(0.006, -0.006), rtR) - mix(0.007, 0.0020, clamp((q.x) / 0.028, 0.0, 1.0));

    float dWood = min(min(min(dTrunkLo, dTrunkHi), min(dRtL, dRtR)), min(min(dBr1, dBr2), min(dBr3, min(dTw1, dTw2))));
    float mWood = smoothstep(e * 1.15, -e * 1.0, dWood);

    float edgeDark = smoothstep(-0.0055, -0.0008, dWood);
    float barkTex  = vnoise2(q * 92.0 + seed * 7.0);
    float woodInk  = mWood * mix(0.70 + 0.22 * barkTex, 0.95, edgeDark);

    vec2 fans = vec2(0.0);
    vec2 f;

    f = pineFanCluster(q, b1b + vec2(0.014, 0.006), 0.050, 0.023, seed + 1.1, e); fans = max(fans, f);
    f = pineFanCluster(q, b1b + vec2(-0.026, 0.015), 0.044, 0.020, seed + 2.3, e); fans = max(fans, f * vec2(0.95, 1.0));
    f = pineFanCluster(q, mix(b1c, b1b, 0.42) + vec2(0.006, 0.017), 0.042, 0.019, seed + 3.7, e); fans = max(fans, f * vec2(0.88, 1.0));

    f = pineFanCluster(q, b2b + vec2(-0.008, 0.008), 0.046, 0.021, seed + 4.5, e); fans = max(fans, f);
    f = pineFanCluster(q, mix(b2c, b2b, 0.35) + vec2(0.004, 0.017), 0.038, 0.018, seed + 5.9, e); fans = max(fans, f * vec2(0.86, 1.0));

    f = pineFanCluster(q, b3b + vec2(0.010, 0.008), 0.048, 0.022, seed + 6.4, e); fans = max(fans, f);
    f = pineFanCluster(q, mix(b3a, b3b, 0.55) + vec2(-0.004, 0.019), 0.040, 0.019, seed + 7.8, e); fans = max(fans, f * vec2(0.90, 1.0));

    f = pineFanCluster(q, p2 + vec2(0.006, 0.008), 0.058, 0.026, seed + 8.2, e); fans = max(fans, f);
    f = pineFanCluster(q, p2 + vec2(-0.034, 0.002), 0.042, 0.020, seed + 9.6, e); fans = max(fans, f * vec2(0.88, 1.0));
    f = pineFanCluster(q, p2 + vec2(0.032, 0.018), 0.038, 0.018, seed + 10.4, e); fans = max(fans, f * vec2(0.92, 1.0));
    f = pineFanCluster(q, p2 + vec2(-0.008, 0.028), 0.040, 0.019, seed + 11.7, e); fans = max(fans, f);

    float ink = max(woodInk, fans.x);
    bodyMask = max(mWood, fans.y);
    float tone = mix(0.85, 0.94, clamp(woodInk, 0.0, 1.0));
    return vec2(clamp(ink, 0.0, 0.97), tone);
}

// --- Landmark 4: Organic Hand-Brushed Misty Midground Valley Pine Grove ---
float evalPineGrove(vec2 wp, float gx, float gy, float halfW, float treeScale, float seed, float px) {
    if (abs(wp.x - gx) > halfW || wp.y < gy - 0.018 || wp.y > gy + 0.105 * treeScale) return 0.0;

    float spacing = 0.024 * treeScale;
    float localX = wp.x - gx;
    float tid = floor(localX / spacing);
    float ink = 0.0;

    for (int o = -1; o <= 1; o++) {
        float id = tid + float(o);
        float h1 = hash11(id * 17.3 + seed * 31.0);
        if (h1 < 0.24) continue;
        float h2 = hash11(id * 39.7 + seed * 13.0);
        float h3 = hash11(id * 67.1 + seed * 7.3);
        float cx = (id + 0.20 + 0.60 * h2) * spacing;
        if (abs(cx) > halfW - 0.012) continue;

        float env = 1.0 - smoothstep(halfW * 0.42, halfW, abs(cx));
        float th = (0.044 + 0.038 * h1) * treeScale * (0.62 + 0.38 * env);
        float base = gy + (h2 - 0.5) * 0.018;
        vec2 q = vec2(localX - cx, wp.y - base);
        if (q.y < -0.004 || q.y > th + 0.010 || abs(q.x) > 0.028 * treeScale) continue;

        float lean = (h3 - 0.5) * 0.008 * treeScale;
        float yt = clamp(q.y / max(th, 0.01), 0.0, 1.0);
        float trunkX = lean * yt * yt + 0.0012 * sin(yt * 5.0 + h1 * 6.0);
        float trunk = smoothstep(0.0014 * treeScale + px, 0.0004, abs(q.x - trunkX)) * step(0.0, q.y) * step(q.y, th * 0.88);

        if (q.y > th * 0.16 && q.y < th * 1.06) {
            float ct = clamp((q.y - th * 0.18) / max(th * 0.84, 0.01), 0.0, 1.0);
            float lx = q.x - trunkX;
            float swayN = (vnoise2(vec2(q.y * 85.0 + id * 4.3, seed * 3.0)) - 0.5) * 0.009 * treeScale;
            float maxW = mix(0.017, 0.004, pow(ct, 0.85)) * treeScale;
            float dabTex = vnoise2(vec2(lx * 130.0 + id * 7.1, q.y * 230.0 + h1 * 11.0));
            float dabLayer = vnoise2(vec2(lx * 55.0 - id * 3.7, q.y * 145.0 + h2 * 13.0));
            float asymDist = abs(lx - swayN) / max(maxW * (0.65 + 0.55 * dabLayer), 0.002);
            float crown = smoothstep(1.08, 0.42, asymDist) * smoothstep(0.28, 0.72, dabTex * 0.65 + dabLayer * 0.45);
            crown *= smoothstep(1.05, 0.82, ct);
            ink = max(ink, crown * (0.64 + 0.24 * h3));
        }
        ink = max(ink, trunk * 0.68);
    }

    float mistBase = smoothstep(gy - 0.008, gy + 0.022 * treeScale, wp.y);
    return ink * mistBase;
}

// --- Landmark 5: River Sampan Boat & Solitary Fisherman (Douli 斗笠) ---
vec2 evalSampan(vec2 q, float faceDir, float bob, float tilt, float drumPulse, float px, out float bodyMask, out float rippleRing) {
    bodyMask = 0.0;
    rippleRing = 0.0;

    vec2 fq = vec2(q.x * faceDir, q.y);
    if (abs(fq.x) < 0.18 && abs(fq.y) < 0.090) {
        vec2 hookPt = vec2(0.104, -0.004);
        vec2 rd = (fq - hookPt) * vec2(1.0, 4.0);
        float rDist = length(rd);
        float p1 = fract(u_audioTime * 0.26);
        float p2 = fract(u_audioTime * 0.26 + 0.50);
        float r1R = 0.012 + 0.056 * p1 + 0.010 * drumPulse;
        float r2R = 0.010 + 0.048 * p2;
        float r1 = smoothstep(0.0020 + px, 0.0004, abs(rDist - r1R)) * (1.0 - p1) * smoothstep(0.0, 0.12, p1);
        float r2 = smoothstep(0.0017 + px, 0.0004, abs(rDist - r2R)) * (1.0 - p2) * smoothstep(0.0, 0.12, p2);
        float rDrum = smoothstep(0.0022 + px, 0.0004, abs(rDist - (0.014 + 0.024 * drumPulse))) * drumPulse * 0.65;
        rippleRing = clamp((r1 * 0.72 + r2 * 0.50 + rDrum) * (0.58 + 0.42 * drumPulse), 0.0, 0.78);

        if (fq.x < -0.050 && fq.x > -0.155 && abs(fq.y + 0.004) < 0.012) {
            float wt = clamp((-fq.x - 0.050) / 0.105, 0.0, 1.0);
            float w1 = smoothstep(0.0014 + px, 0.0003, abs(fq.y + 0.004 - 0.003 * wt)) * (1.0 - wt);
            float w2 = smoothstep(0.0012 + px, 0.0003, abs(fq.y + 0.007 + 0.002 * wt)) * (1.0 - wt) * 0.75;
            rippleRing = max(rippleRing, max(w1, w2) * 0.34);
        }
    }

    vec2 bq = vec2(q.x * faceDir, q.y - bob);
    float ct = cos(tilt);
    float st = sin(tilt);
    bq = mat2(ct, -st, st, ct) * bq;

    if (abs(bq.x) > 0.132 || bq.y < -0.025 || bq.y > 0.072) return vec2(0.0);

    float ink = 0.0;
    float tone = 0.89;

    float hullHalfW = 0.064;
    if (abs(bq.x) <= hullHalfW + 0.004 && bq.y >= -0.012 && bq.y <= 0.022) {
        float nx = bq.x / hullHalfW;
        float ax = abs(nx);
        float prowLift = 0.0125 * pow(ax, 2.45) + (nx > 0.0 ? 0.0032 * pow(ax, 3.0) : 0.0);
        float topY = 0.0044 + prowLift;
        float botY = -0.0052 * (1.0 - 0.84 * ax * ax) + prowLift * 0.88;
        float inHull = smoothstep(hullHalfW + px, hullHalfW - 0.002, abs(bq.x))
                     * smoothstep(botY - px, botY + 0.0012, bq.y)
                     * smoothstep(topY + px, topY - 0.0012, bq.y);
        bodyMask = max(bodyMask, inHull);
        float gunwale = smoothstep(0.0022, 0.0005, abs(bq.y - topY));
        ink = max(ink, inHull * (0.82 + 0.14 * gunwale));
    }

    if (bq.x >= -0.042 && bq.x <= -0.004 && bq.y >= 0.003 && bq.y <= 0.024) {
        float cx = (bq.x + 0.023) / 0.018;
        float archH = 0.0155 * sqrt(max(0.0, 1.0 - cx * cx * 0.82));
        float mCanopy = smoothstep(1.04, 0.90, abs(cx)) * smoothstep(0.003, 0.005, bq.y) * smoothstep(0.0045 + archH + px, 0.0045 + archH - 0.0015, bq.y);
        float weave = 0.82 + 0.18 * sin(bq.x * 380.0);
        float openFront = smoothstep(-0.010, -0.005, bq.x) * step(bq.y, 0.014) * 0.48;
        bodyMask = max(bodyMask, mCanopy);
        ink = max(ink, mCanopy * (0.76 * weave - openFront));
    }

    vec2 manQ = bq - vec2(0.022, 0.005);
    if (abs(manQ.x) < 0.022 && manQ.y >= -0.002 && manQ.y <= 0.036) {
        float rt = clamp(manQ.y / 0.020, 0.0, 1.0);
        float rw = mix(0.0098, 0.0038, rt);
        float inBody = smoothstep(rw + px, rw - 0.0012, abs(manQ.x - 0.001 * rt))
                     * smoothstep(-px, 0.0015, manQ.y)
                     * smoothstep(0.020 + px, 0.018, manQ.y);
        float hx = abs(manQ.x - 0.001);
        float hy = manQ.y - 0.019;
        float hatW = 0.0148;
        float hatTop = 0.0095 * (1.0 - hx / hatW) + 0.0014 * pow(hx / hatW, 2.2);
        float hatBot = -0.0008 + 0.0018 * pow(hx / hatW, 1.8);
        float inHat = smoothstep(hatW + px, hatW - 0.0012, hx)
                    * smoothstep(hatBot - px, hatBot + 0.001, hy)
                    * smoothstep(hatTop + px, hatTop - 0.001, hy);

        float man = max(inBody * 0.88, inHat * 0.95);
        bodyMask = max(bodyMask, max(inBody, inHat));
        ink = max(ink, man);
    }

    if (bq.x >= 0.024 && bq.x <= 0.110 && bq.y >= -0.012 && bq.y <= 0.056) {
        float tRod = clamp((bq.x - 0.027) / 0.077, 0.0, 1.0);
        float rodY = 0.016 + 0.036 * tRod - 0.020 * tRod * tRod;
        float rodThick = mix(0.0012, 0.00045, tRod);
        float dRod = abs(bq.y - rodY) - rodThick;
        float mRod = smoothstep(px * 1.1, -px * 0.4, dRod) * step(0.027, bq.x) * step(bq.x, 0.1045);
        bodyMask = max(bodyMask, mRod);
        ink = max(ink, mRod * 0.88);

        float dLine = abs(bq.x - 0.104) - 0.00028;
        float mLine = smoothstep(px * 0.95, 0.0, dLine) * step(-0.005, bq.y) * step(bq.y, 0.032);
        ink = max(ink, mLine * 0.52);
    }

    return vec2(clamp(ink, 0.0, 0.96), tone);
}

// --- Landmark 6: Misty Cliffside Waterfall with Crisp Vertical Cliff Gorge Framing ---
vec3 evalWaterfall(vec2 wp, float wx0, float yTop, float yBot, float width, float audioT, float treble, float seed) {
    if (abs(wp.x - wx0) > width * 3.4 || wp.y > yTop + 0.020 || wp.y < yBot - 0.055) return vec3(0.0);

    float t = clamp((yTop - wp.y) / max(yTop - yBot, 0.05), 0.0, 1.0);
    float bend = sin(t * 4.2 + seed * 3.0) * width * 0.18;
    float wCur = width * mix(0.54, 1.28, pow(t, 1.05));
    float dx = abs(wp.x - wx0 - bend);

    float yEnv = smoothstep(yTop + 0.008, yTop - 0.014, wp.y) * smoothstep(yBot - 0.014, yBot + 0.026, wp.y);
    float ribbonEnv = smoothstep(wCur * 1.08, wCur * 0.42, dx) * yEnv;

    // Tight vertical rocky cliff edges hugging both sides of the cascade (clean, no halo blotch!)
    float rockEdgeEnv = smoothstep(wCur * 2.15, wCur * 1.12, dx) * smoothstep(wCur * 0.82, wCur * 1.12, dx) * yEnv;
    float cliffStroke = 0.5 + 0.5 * sin(dx * 340.0 + vnoise2(vec2(wp.x * 28.0, wp.y * 22.0 + seed)) * 3.0);
    float cliffFrame = rockEdgeEnv * (0.36 + 0.42 * cliffStroke) * (1.0 - smoothstep(0.62, 0.96, t));

    float flow = vnoise2(vec2((wp.x - wx0) * 125.0, wp.y * 16.0 + audioT * 1.55 + seed * 9.0));
    float fineStream = sin(((wp.x - wx0 - bend) / max(wCur, 0.005)) * 13.0 + flow * 2.4);
    float threads = smoothstep(0.20, 0.85, fineStream) * (0.42 + 0.58 * flow);

    // Billowing warm-paper mist cloud at base of waterfall
    vec2 mistD = vec2((wp.x - wx0 - bend) / (width * 3.2), (wp.y - yBot) / 0.044);
    float mistPuff = smoothstep(1.10, 0.16, length(mistD) + (fbm2(vec2(wp.x * 16.0 - audioT * 0.16, wp.y * 20.0)) - 0.5) * 0.48);

    float paperReveal = clamp(ribbonEnv * (0.88 + 0.12 * flow) + mistPuff * 0.94, 0.0, 1.0);
    float threadInk = ribbonEnv * threads * (0.20 + 0.16 * treble) * (1.0 - mistPuff * 0.78);
    return vec3(paperReveal, threadInk, cliffFrame);
}

// --- Landmark 7: Gliding V-Winged Ink Birds ---
float evalBirds(vec2 wp, float audioT, float px) {
    if (wp.y < 0.14 || wp.y > 0.415) return 0.0;

    float cellW = 1.50;
    float cid = floor(wp.x / cellW);
    float ink = 0.0;

    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float h = hash11(id * 29.7 + 4.3);
        if (h < 0.24) continue;

        vec2 flockCenter = vec2((id + 0.25 + 0.50 * hash11(id * 13.1)) * cellW, 0.23 + 0.12 * hash11(id * 53.7));
        if (abs(wp.x - flockCenter.x) > 0.26 || abs(wp.y - flockCenter.y) > 0.10) continue;

        int count = (h > 0.65) ? 5 : 3;
        for (int b = 0; b < 5; b++) {
            if (b >= count) break;
            float fb = float(b);
            vec2 bh = hash21(id * 41.3 + fb * 7.9 + 1.2);
            vec2 off = vec2((fb - 1.5) * 0.054 + (bh.x - 0.5) * 0.022, (fb - 1.5) * 0.017 + (bh.y - 0.5) * 0.020);
            vec2 bq = wp - (flockCenter + off);
            float bScale = 0.0095 + 0.0055 * bh.y;
            if (abs(bq.x) > bScale * 1.4 || abs(bq.y) > bScale * 1.1) continue;

            float flap = sin(audioT * 3.1 + fb * 1.7 + id * 5.0);
            float ax = abs(bq.x) / bScale;
            if (ax > 1.15) continue;

            float wingArch = sin(ax * 2.55) * (0.34 + 0.22 * flap) - 0.14 * ax * ax;
            float thick = mix(0.115, 0.022, ax) * bScale;
            float dWing = abs(bq.y - wingArch * bScale) - thick;
            float mBird = smoothstep(px * 1.1, -px * 0.3, dWing) * smoothstep(1.12, 0.92, ax);
            ink = max(ink, mBird * (0.64 + 0.24 * bh.y));
        }
    }
    return ink;
}

// --- Landmark 8: Vermilion Cinnabar Artist Seal Stamp (Yinzhang 印章) ---
vec2 evalCinnabarSeal(vec2 sp, float halfW, float px) {
    vec2 center = vec2(halfW - 0.058, 0.365);
    vec2 halfSize = vec2(0.021, 0.030);
    vec2 q = sp - center;
    if (abs(q.x) > halfSize.x + 0.010 || abs(q.y) > halfSize.y + 0.010) return vec2(0.0);

    float edgeWobble = (vnoise2(q * 210.0 + vec2(3.7, 8.1)) - 0.5) * 0.0014;
    float dOuter = sdBox(q, halfSize) + edgeWobble;
    float outerMask = smoothstep(px * 1.2, -px * 0.8, dOuter);
    if (outerMask <= 0.001) return vec2(0.0);

    float dInner = sdBox(q, halfSize - vec2(0.0034, 0.0036)) + edgeWobble * 0.6;
    float border = outerMask * smoothstep(-px, px * 1.1, dInner);

    vec2 u = q / (halfSize - vec2(0.0052, 0.0052));
    float stroke = 0.0;
    float sw = 0.145;

    if (u.y > 0.04 && u.y < 0.94 && abs(u.x) < 0.90) {
        float cMid = smoothstep(sw, sw * 0.4, abs(u.x)) * step(0.14, u.y) * step(u.y, 0.86);
        float cL   = smoothstep(sw, sw * 0.4, abs(u.x + 0.58)) * step(0.14, u.y) * step(u.y, 0.64);
        float cR   = smoothstep(sw, sw * 0.4, abs(u.x - 0.58)) * step(0.14, u.y) * step(u.y, 0.64);
        float cBot = smoothstep(sw * 0.85, sw * 0.35, abs(u.y - 0.20)) * step(abs(u.x), 0.66);
        stroke = max(stroke, max(max(cMid, cBot), max(cL, cR)));
    }

    if (u.y < -0.04 && u.y > -0.94 && abs(u.x) < 0.90) {
        float wMid = smoothstep(sw, sw * 0.4, abs(u.x)) * step(-0.84, u.y) * step(u.y, -0.12);
        float sideX = abs(u.x) - 0.52;
        float wWave = 0.12 * sin((u.y + 0.48) * 6.5);
        float wSide = smoothstep(sw * 0.92, sw * 0.38, abs(sideX - wWave)) * step(-0.78, u.y) * step(u.y, -0.18);
        float wHook = smoothstep(sw * 0.82, sw * 0.35, abs(u.y + 0.46)) * step(0.18, abs(u.x)) * step(abs(u.x), 0.54);
        stroke = max(stroke, max(wMid, max(wSide, wHook)));
    }

    float paste = 0.80 + 0.20 * smoothstep(0.18, 0.72, vnoise2(q * 340.0 + vec2(12.4, 5.9)));
    float redInk = max(border, stroke * outerMask) * paste;
    return vec2(outerMask, clamp(redInk, 0.0, 1.0));
}

// --- Foreground Rocky Promontories (Seamless Across Chunk Boundaries + Crisp Axe-Cut Fupi Cun!) ---

// Evaluates a single chunk's rocky headland profile cleanly (continuous across boundaries!)
vec2 evalSingleChunkBank(float wx, float cid) {
    float lx = (wx - cid * CHUNK_W) / CHUNK_W;
    if (lx < -0.18 || lx > 1.18) return vec2(-0.52, 0.0);

    int arch = chunkArchetype(cid);
    float h = hash11(cid * 31.7 + 2.1);

    float env = 0.0;
    float peakRise = 0.0;
    float subEnv = 0.0;

    if (arch == 0) {
        // Asymmetric stepped craggy foreground left headland framing the Pagoda vista
        float u1 = (lx - 0.23) / 0.22;
        float u2 = (lx - 0.36) / 0.14;
        env = pow(max(0.0, 1.0 - u1 * u1), 0.74);
        subEnv = pow(max(0.0, 1.0 - u2 * u2), 0.85) * 0.68;
        env = max(env, subEnv);
        peakRise = 0.188;
    } else if (arch == 1) {
        // Broad layered scenic promontory for the Scholar's Pavilion & Arching Pine
        float u1 = (lx - 0.38) / 0.32;
        float u2 = (lx - 0.22) / 0.16;
        env = pow(max(0.0, 1.0 - u1 * u1), 0.60);
        subEnv = pow(max(0.0, 1.0 - u2 * u2), 0.80) * 0.86;
        env = max(env, subEnv);
        peakRise = 0.214;
    } else if (arch == 2) {
        // Wide open river vista: low delicate shoreline spit near right edge
        float u1 = (lx - 0.85) / 0.13;
        env = pow(max(0.0, 1.0 - u1 * u1), 0.82);
        peakRise = 0.112;
    } else {
        // Bold right craggy headland for foreground gnarled pine
        float u1 = (lx - 0.74) / 0.24;
        float u2 = (lx - 0.59) / 0.13;
        env = pow(max(0.0, 1.0 - u1 * u1), 0.68);
        subEnv = pow(max(0.0, 1.0 - u2 * u2), 0.85) * 0.64;
        env = max(env, subEnv);
        peakRise = 0.205;
    }

    if (env <= 0.001) return vec2(-0.52, 0.0);

    // Craggy angular boulder outline (with smooth pavilion terrace leveling at arch == 1)
    float crag = (ridge1D(wx * 5.8 + h * 9.0, cid * 2.3) - 0.42) * 0.042;
    if (arch == 1) {
        float flatM = exp(-pow((lx - 0.42) / 0.12, 2.0));
        crag *= (1.0 - 0.82 * flatM);
    }

    float yH = -0.455 + peakRise * env + crag * smoothstep(0.08, 0.45, env);
    return vec2(yH, env);
}

// Seamless union across neighboring chunks — ZERO chunk-boundary vertical cuts ever!
float foregroundBankHeight(float wx, out float headlandEnv) {
    float cid = floor(wx / CHUNK_W);
    vec2 b0 = evalSingleChunkBank(wx, cid - 1.0);
    vec2 b1 = evalSingleChunkBank(wx, cid);
    vec2 b2 = evalSingleChunkBank(wx, cid + 1.0);

    vec2 best = (b0.x > b1.x) ? b0 : b1;
    best = (b2.x > best.x) ? b2 : best;
    headlandEnv = best.y;
    return best.x;
}

// Paints foreground rocky headlands with authentic Xia Gui axe-cut (fupi cun) stepped boulder ledges
vec3 evalForegroundRock(vec2 fgWP, float px) {
    float env = 0.0;
    float topY = foregroundBankHeight(fgWP.x, env);
    if (env <= 0.001 || fgWP.y > topY + 0.015) return vec3(0.0);

    float depth = topY - fgWP.y;
    float mBank = smoothstep(-px * 1.5, px * 1.6, depth);
    if (mBank <= 0.001) return vec3(0.0);

    // Three irregular overlapping stepped boulder shelves inside each headland
    float shelf1 = topY - 0.032 - 0.028 * ridge1D(fgWP.x * 5.2 + 1.3, 4.1);
    float shelf2 = topY - 0.088 - 0.030 * ridge1D(fgWP.x * 6.0 + 3.7, 8.9);
    float shelf3 = topY - 0.145 - 0.026 * ridge1D(fgWP.x * 5.6 + 7.1, 2.7);

    float dS1 = shelf1 - fgWP.y;
    float dS2 = shelf2 - fgWP.y;
    float dS3 = shelf3 - fgWP.y;

    // Under-ledge cliff shadows tucking tightly beneath each horizontal boulder lip (authentic Song granite!)
    float underTop = smoothstep(0.034, 0.0, depth) * smoothstep(0.0, 0.006, depth);
    float underS1  = smoothstep(0.052, 0.0, dS1) * smoothstep(-0.003, 0.007, dS1);
    float underS2  = smoothstep(0.056, 0.0, dS2) * smoothstep(-0.003, 0.007, dS2);
    float underS3  = smoothstep(0.050, 0.0, dS3) * smoothstep(-0.003, 0.007, dS3);

    // Short irregular axe-cut (fupi cun) dry-brush chisel texture (multi-scale, NO even candy-stripes!)
    float warp = (vnoise2(vec2(fgWP.x * 9.5, fgWP.y * 12.0)) - 0.5) * 1.6;
    float chiselA = vnoise2(vec2(fgWP.x * 44.0 - fgWP.y * 62.0 + warp * 3.0, fgWP.y * 16.0 + fgWP.x * 8.0));
    float chiselB = vnoise2(vec2(fgWP.x * 26.0 + fgWP.y * 34.0 - warp * 2.2, fgWP.y * 28.0));
    float dryGrain = vnoise2(vec2(fgWP.x * 82.0, fgWP.y * 68.0));
    float axeBrush = smoothstep(0.26, 0.78, chiselA * 0.66 + chiselB * 0.34) * (0.58 + 0.42 * dryGrain);

    // Crisp calligraphic variable-pressure dark brush outlines along boulder ridges & cracks
    float brushW = mix(0.0026, 0.0066, vnoise2(vec2(fgWP.x * 22.0, 1.7)));
    float topContour = smoothstep(brushW + px, px * 0.45, abs(depth - brushW * 0.42));
    float subC1 = smoothstep(0.0046 + px, 0.0010, abs(dS1)) * smoothstep(0.18, 0.58, vnoise2(vec2(fgWP.x * 11.0, 2.3)));
    float subC2 = smoothstep(0.0044 + px, 0.0010, abs(dS2)) * smoothstep(0.22, 0.62, vnoise2(vec2(fgWP.x * 13.0, 6.1)));
    float subC3 = smoothstep(0.0040 + px, 0.0010, abs(dS3)) * smoothstep(0.26, 0.68, vnoise2(vec2(fgWP.x * 12.0, 9.4)));

    // Combine airy sunlit boulder shelves with crisp dark axe-cut cliff shadows right beneath each ledge!
    float ledgeShade = clamp(underTop * 0.28 + underS1 * 0.72 + underS2 * 0.80 + underS3 * 0.84, 0.0, 1.0);
    float baseMass = smoothstep(0.015, 0.17, depth) * 0.44;
    float rockInk = (0.14 + baseMass + ledgeShade * 0.52) * (0.48 + 0.66 * axeBrush);
    // Keep top sunlit boulder table airy & luminous so pine roots & pavilion pillars pop cleanly!
    float onTopTable = smoothstep(-0.004, 0.014, fgWP.y - shelf1);
    rockInk = mix(rockInk, (0.12 + 0.24 * axeBrush) * smoothstep(0.0, 0.018, depth), onTopTable * 0.78);
    // Ground bottom of cliff slightly darker toward scroll border
    rockInk = mix(rockInk, 0.82 * (0.65 + 0.35 * dryGrain), smoothstep(-0.375, -0.435, fgWP.y) * 0.48);

    rockInk = max(rockInk, max(topContour * 0.94, max(subC1 * 0.88, max(subC2 * 0.84, subC3 * 0.76))));

    float tipInk = mix(0.76, 1.0, smoothstep(0.04, 0.26, env));
    return vec3(mBank, clamp(rockInk * tipInk, 0.0, 0.95), 0.88);
}

// =========================================================================
// MAIN SCENE RENDERER
// =========================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    float aspect = res.x / res.y;
    float halfW = 0.5 * aspect;
    vec2 sp = (fragCoord - 0.5 * res) / res.y;

    bool isOverlay = (u_blendMode != 0);

    // Organic musical reactivity (constant-indexed u_spectrum only — ZERO dynamic loops!)
    float bass = clamp(u_bass, 0.0, 1.2);
    float mid  = clamp(u_mid, 0.0, 1.2);
    float treb = clamp(u_treble, 0.0, 1.2);
    float drum = clamp(u_drum, 0.0, 1.2);
    float spLow  = u_spectrum[2];
    float spMid  = u_spectrum[8];
    float spHigh = u_spectrum[14];
    float spAir  = u_spectrum[20];

    // Smooth contemplative left-to-right unrolling scroll (+0.52 opens cleanly on Pagoda Crag)
    float scrollX = 0.52 + u_time * 0.065 + u_audioTime * 0.042;

    // Warm Xuan rice-paper substrate anchored to scroll world coordinates
    vec2 paperWP = vec2(sp.x + scrollX, sp.y);
    vec3 paperCol = xuanPaper(paperWP, sp);
    vec3 col = isOverlay ? vec3(0.0) : paperCol;
    float overlayLum = 0.0;

    float scrollLimit = 0.435;
    bool insideScroll = (abs(sp.y) <= scrollLimit);

    if (insideScroll) {
        vec2 farWP = vec2(sp.x + scrollX * 0.88, sp.y);
        vec2 midWP = vec2(sp.x + scrollX * 0.96, sp.y);
        vec2 fgWP  = vec2(sp.x + scrollX * 1.00, sp.y);

        // -----------------------------------------------------------------
        // 1. FAR DISTANT MOUNTAIN RANGE (Pale Wash 14-24% ink, mist-dissolved)
        // -----------------------------------------------------------------
        if (sp.y > -0.05 && sp.y < 0.39) {
            float farCellW = 0.48;
            float fcid = floor(farWP.x / farCellW);
            float midLift = 0.016 * mid;

            for (int o = -1; o <= 1; o++) {
                float id = fcid + float(o);
                vec2 fh = hash21(id * 23.17 + 7.3);
                float fh3 = hash11(id * 59.3 + 1.9);
                if (fh.x < 0.18) continue;

                PeakSpec fpk;
                fpk.enabled = true;
                fpk.seed = id * 2.13 + 11.0;
                fpk.cx = (id + 0.24 + 0.52 * fh.y) * farCellW;
                fpk.baseY = 0.012 + 0.036 * fh3;
                fpk.height = 0.13 + 0.17 * pow(fh.x, 0.82) + midLift;
                fpk.wL = 0.25 + 0.11 * fh3;
                fpk.wR = 0.27 + 0.10 * fh.y;
                fpk.bend = (fh3 - 0.5) * 0.65;
                fpk.shadeDir = (fh.y > 0.5) ? 1.0 : -1.0;
                fpk.spireSharp = 1.38;
                fpk.flatCrown = 0.0;
                fpk.height = min(fpk.height, 0.315 - fpk.baseY);

                vec3 resPk = evalKarstPeak(farWP, fpk, px, 0.17 + 0.05 * mid, 0.26 + 0.05 * mid, 0.0, 0.025, 0.72, isOverlay);
                if (resPk.x > 0.001) {
                    compositeInkLayer(col, overlayLum, paperCol, resPk.x, resPk.y, resPk.z * (isOverlay ? 0.92 : 0.72), isOverlay);
                }
            }
        }

        // -----------------------------------------------------------------
        // 2. GLIDING V-WINGED INK BIRDS (High Open Rice-Paper Sky)
        // -----------------------------------------------------------------
        if (sp.y > 0.14 && sp.y < 0.415) {
            vec2 birdWP = vec2(sp.x + scrollX * 0.86 - u_time * 0.024 - u_audioTime * 0.012, sp.y);
            float birdInk = evalBirds(birdWP, u_audioTime, px);
            if (birdInk > 0.001) {
                compositeInkStroke(col, overlayLum, birdInk, 0.78, isOverlay);
            }
        }

        // -----------------------------------------------------------------
        // 3. HORIZONTAL CLOUD / MIST VEIL #1 (Organic Floating Liubai Band)
        // -----------------------------------------------------------------
        if (sp.y > -0.05 && sp.y < 0.16) {
            float drift = u_audioTime * 0.030 + spMid * 0.08;
            float cloudH = 0.038 + 0.022 * sin(farWP.x * 1.4) + 0.010 * bass;
            float mistNoise = fbm2(vec2(farWP.x * 2.0 - drift, sp.y * 10.5));
            float bandEnv = exp(-pow((sp.y - cloudH) / 0.060, 2.0));
            float mistMask = bandEnv * smoothstep(0.26, 0.80, mistNoise) * (0.58 + 0.16 * mid);
            if (!isOverlay) {
                col = mix(col, paperCol, mistMask);
            } else {
                overlayLum *= (1.0 - 0.30 * mistMask);
            }
        }

        // -----------------------------------------------------------------
        // 4. MIDGROUND KARST PEAKS (Crisp Anti-Aliased Cun Brushwork)
        // -----------------------------------------------------------------
        float midCellW = CHUNK_W / 3.0;
        if (sp.y > -0.22 && sp.y < 0.36) {
            float mcid = floor(midWP.x / midCellW);
            PeakSpec pks[3];
            pks[0] = makeMidPeak(mcid - 1.0, midCellW);
            pks[1] = makeMidPeak(mcid,       midCellW);
            pks[2] = makeMidPeak(mcid + 1.0, midCellW);

            if (pks[0].baseY < pks[1].baseY) { PeakSpec tmp = pks[0]; pks[0] = pks[1]; pks[1] = tmp; }
            if (pks[1].baseY < pks[2].baseY) { PeakSpec tmp = pks[1]; pks[1] = pks[2]; pks[2] = tmp; }
            if (pks[0].baseY < pks[1].baseY) { PeakSpec tmp = pks[0]; pks[0] = pks[1]; pks[1] = tmp; }

            for (int k = 0; k < 3; k++) {
                vec3 resPk = evalKarstPeak(midWP, pks[k], px, 0.34, 0.70, 1.0, 0.022 + 0.010 * bass, 1.0, isOverlay);
                if (resPk.x > 0.001) {
                    compositeInkLayer(col, overlayLum, paperCol, resPk.x, resPk.y, resPk.z, isOverlay);
                }
            }
        }

        // -----------------------------------------------------------------
        // 5. MIDGROUND CHUNK LANDMARKS: PAGODAS, WATERFALLS & VALLEY PINES
        // -----------------------------------------------------------------
        float midChunkId = floor(midWP.x / CHUNK_W);
        for (int co = -1; co <= 1; co++) {
            float cid = midChunkId + float(co);
            int arch = chunkArchetype(cid);
            float chunkX0 = cid * CHUNK_W;
            float ch = hash11(cid * 47.3 + 3.1);

            if (arch == 0) {
                float pagCellId = cid * 3.0;
                PeakSpec pagPk = makeMidPeak(pagCellId, midCellW);
                float pagX = pagPk.cx;
                float pagY = peakRidgeY(pagX, pagPk, 1.0) - 0.004;
                int tiers = (ch > 0.45) ? 5 : 4;
                if (abs(midWP.x - pagX) < 0.085 && midWP.y > pagY - 0.032 && midWP.y < pagY + 0.22) {
                    float pagBody = 0.0;
                    vec2 pagRes = evalPagoda(midWP - vec2(pagX, pagY), tiers, 0.92, px, pagBody);
                    if (pagBody > 0.001 || pagRes.x > 0.001) {
                        compositeInkLayer(col, overlayLum, paperCol, pagBody, pagRes.x, pagRes.y, isOverlay);
                    }
                }

                float wfX = chunkX0 + 0.89 + (hash11(cid * 19.1) - 0.5) * 0.04;
                vec3 wf = evalWaterfall(midWP, wfX, 0.105, -0.078, 0.019, u_audioTime, treb, cid + 1.0);
                if (wf.z > 0.001) {
                    compositeInkStroke(col, overlayLum, wf.z * 0.70, 0.74, isOverlay);
                }
                if (wf.x > 0.001) {
                    if (!isOverlay) {
                        col = mix(col, paperCol, wf.x * 0.94);
                        col = mix(col, sumiInkColor(0.58), wf.y);
                    } else {
                        overlayLum = max(overlayLum, wf.x * 0.52 + wf.y * 0.90);
                    }
                }

                float groveInk = evalPineGrove(midWP, chunkX0 + 0.68, -0.052, 0.15, 0.96, cid + 2.0, px);
                if (groveInk > 0.001) {
                    compositeInkStroke(col, overlayLum, groveInk * 0.78, 0.70, isOverlay);
                }
            } else if (arch == 1) {
                float wfX = chunkX0 + 1.11 + (hash11(cid * 31.3) - 0.5) * 0.04;
                vec3 wf = evalWaterfall(midWP, wfX, 0.115, -0.072, 0.018, u_audioTime, treb, cid + 3.0);
                if (wf.z > 0.001) {
                    compositeInkStroke(col, overlayLum, wf.z * 0.66, 0.72, isOverlay);
                }
                if (wf.x > 0.001) {
                    if (!isOverlay) {
                        col = mix(col, paperCol, wf.x * 0.93);
                        col = mix(col, sumiInkColor(0.56), wf.y);
                    } else {
                        overlayLum = max(overlayLum, wf.x * 0.48 + wf.y * 0.86);
                    }
                }

                float groveInk = evalPineGrove(midWP, chunkX0 + 0.94, -0.042, 0.16, 0.88, cid + 4.0, px);
                if (groveInk > 0.001) {
                    compositeInkStroke(col, overlayLum, groveInk * 0.68, 0.64, isOverlay);
                }
            } else if (arch == 2) {
                float groveInk = evalPineGrove(midWP, chunkX0 + 0.18, -0.045, 0.14, 0.84, cid + 7.0, px);
                if (groveInk > 0.001) {
                    compositeInkStroke(col, overlayLum, groveInk * 0.65, 0.62, isOverlay);
                }
            } else {
                float wfX = chunkX0 + 0.70;
                vec3 wf = evalWaterfall(midWP, wfX, 0.155, -0.088, 0.025, u_audioTime, treb, cid + 5.0);
                if (wf.z > 0.001) {
                    compositeInkStroke(col, overlayLum, wf.z * 0.72, 0.76, isOverlay);
                }
                if (wf.x > 0.001) {
                    if (!isOverlay) {
                        col = mix(col, paperCol, wf.x * 0.95);
                        col = mix(col, sumiInkColor(0.60), wf.y);
                    } else {
                        overlayLum = max(overlayLum, wf.x * 0.54 + wf.y * 0.92);
                    }
                }

                float groveInk = evalPineGrove(midWP, chunkX0 + 0.34, -0.062, 0.15, 0.92, cid + 9.0, px);
                if (groveInk > 0.001) {
                    compositeInkStroke(col, overlayLum, groveInk * 0.72, 0.66, isOverlay);
                }
            }
        }

        // -----------------------------------------------------------------
        // 6. UNDULATING LOWER MIST STRATA & CALLIGRAPHIC RIVER CHANNEL
        // -----------------------------------------------------------------
        if (sp.y < -0.03) {
            float mistWave = 0.022 * sin(midWP.x * 1.85) + 0.014 * cos(midWP.x * 3.9);
            float riverHorizon = -0.088 + mistWave;
            float mistCollar = exp(-pow((sp.y - riverHorizon) / 0.048, 2.0));
            float mTex = fbm2(vec2(midWP.x * 2.2 - u_audioTime * 0.024, sp.y * 11.0));
            float collarMask = mistCollar * smoothstep(0.18, 0.84, mTex) * 0.86;
            if (!isOverlay) {
                col = mix(col, paperCol, collarMask);
            }

            if (sp.y < riverHorizon + 0.012) {
                float waterDepth = clamp((riverHorizon - sp.y) / 0.35, 0.0, 1.0);

                float echoMask = exp(-waterDepth * 4.8) * (0.5 + 0.5 * sin(midWP.x * 4.2 + 0.6));
                float echoBreak = 0.5 + 0.5 * sin(sp.y * 220.0 + fgWP.x * 12.0 + u_audioTime * 1.1);
                float shoreEcho = echoMask * echoBreak * 0.065 * smoothstep(0.02, 0.16, waterDepth);
                if (!isOverlay && shoreEcho > 0.001) {
                    col = mix(col, sumiInkColor(0.32), shoreEcho);
                }

                float rippleGroup = vnoise2(vec2(fgWP.x * 1.8, sp.y * 6.5));
                float rippleDrift = u_audioTime * 0.040 + spLow * 0.045;
                float ryScale = mix(64.0, 32.0, waterDepth);
                float rowId = floor((sp.y + 0.5) * ryScale);
                float rowFrac = fract((sp.y + 0.5) * ryScale) - 0.5;
                float rh = hash11(rowId * 19.7 + 3.1);

                float segFreq = mix(2.4, 1.55, waterDepth);
                float rx = (fgWP.x + rh * 5.0 + rippleDrift * (0.35 + 0.65 * rh)) * segFreq;
                float segId = floor(rx);
                float segU = fract(rx) - 0.5;
                float sh = hash12(vec2(segId, rowId));

                if (sh > 0.56 && rippleGroup > 0.34) {
                    float dashHalfLen = 0.16 + 0.28 * hash12(vec2(segId + 7.1, rowId * 2.3));
                    float taper = max(0.0, 1.0 - (segU * segU) / (dashHalfLen * dashHalfLen));
                    float waveY = 0.10 * sin(segU * 6.5 + u_audioTime * 1.3 + rowId) * (0.45 + 0.75 * bass);
                    float strokeThick = (0.018 + 0.036 * taper * taper) * (0.85 + 0.38 * bass);
                    float dRip = abs(rowFrac - waveY) - strokeThick;
                    float ripMask = smoothstep(0.045, -0.015, dRip) * smoothstep(0.0, 0.30, taper);
                    float ripInk = ripMask * (0.14 + 0.16 * waterDepth + 0.09 * bass + 0.06 * treb * spHigh);
                    ripInk *= smoothstep(0.03, 0.18, waterDepth);
                    compositeInkStroke(col, overlayLum, ripInk, 0.48 + 0.18 * spAir, isOverlay);
                }

                float row2Id = floor((sp.y + 0.5) * 48.0 + 0.41);
                float row2Frac = fract((sp.y + 0.5) * 48.0 + 0.41) - 0.5;
                float rx2 = (fgWP.x - rippleDrift * 0.55 + row2Id * 1.63) * 2.35;
                float sh2 = hash12(vec2(floor(rx2), row2Id + 19.0));
                if (sh2 > 0.72 && rippleGroup > 0.28) {
                    float u2 = fract(rx2) - 0.5;
                    float tap2 = max(0.0, 1.0 - u2 * u2 * 7.8);
                    float m2 = smoothstep(0.038, -0.010, abs(row2Frac) - 0.018 * tap2 * tap2) * tap2;
                    compositeInkStroke(col, overlayLum, m2 * (0.11 + 0.11 * treb) * smoothstep(0.04, 0.20, waterDepth), 0.42, isOverlay);
                }
            }
        }

        // -----------------------------------------------------------------
        // 7. RIVER SAMPAN BOAT & SOLITARY FISHERMAN (with Drum Ripples!)
        // -----------------------------------------------------------------
        float fgChunkId = floor(fgWP.x / CHUNK_W);
        if (sp.y > -0.34 && sp.y < -0.08) {
            for (int co = -1; co <= 1; co++) {
                float cid = fgChunkId + float(co);
                int arch = chunkArchetype(cid);
                bool hasBoat = (arch == 2) || (arch == 0 && hash11(cid * 17.1) > 0.25);
                if (!hasBoat) continue;

                float bh = hash11(cid * 61.3 + 9.2);
                float bx = cid * CHUNK_W + ((arch == 2) ? (0.68 + (bh - 0.5) * 0.12) : (1.14 + (bh - 0.5) * 0.06));
                bx += sin(u_time * 0.24 + cid) * 0.022;
                float by = (arch == 2) ? (-0.215 + (bh - 0.5) * 0.022) : (-0.190 + (bh - 0.5) * 0.018);
                float boatScale = (arch == 2) ? 1.08 : 0.76;
                float faceDir = (arch == 2) ? -1.0 : 1.0;

                vec2 bq = (fgWP - vec2(bx, by)) / boatScale;
                if (abs(bq.x) < 0.19 && abs(bq.y) < 0.095) {
                    float bob = sin(u_time * 1.55 + cid * 3.0) * 0.0032 * (1.0 + 0.85 * bass);
                    float tilt = cos(u_time * 1.15 + cid * 2.1) * 0.024 * (1.0 + 0.75 * bass);
                    float boatBody = 0.0;
                    float ringInk = 0.0;
                    vec2 boatRes = evalSampan(bq, faceDir, bob, tilt, drum, px / boatScale, boatBody, ringInk);

                    if (bq.y < -0.003 && bq.y > -0.026 && abs(bq.x) < 0.072) {
                        float reflEnv = smoothstep(0.072, 0.015, abs(bq.x)) * smoothstep(-0.026, -0.005, bq.y);
                        float reflBreak = 0.5 + 0.5 * sin(bq.y * 420.0 + fgWP.x * 22.0 + u_audioTime * 2.2);
                        compositeInkStroke(col, overlayLum, reflEnv * reflBreak * 0.24, 0.55, isOverlay);
                    }
                    if (ringInk > 0.001) {
                        compositeInkStroke(col, overlayLum, ringInk, 0.62, isOverlay);
                    }
                    if (boatBody > 0.001 || boatRes.x > 0.001) {
                        compositeInkLayer(col, overlayLum, paperCol, boatBody, boatRes.x, boatRes.y, isOverlay);
                    }
                }
            }
        }

        // -----------------------------------------------------------------
        // 8. FOREGROUND ROCKY HEADLANDS, PAVILIONS & GNARLED SUMI-E PINES
        // -----------------------------------------------------------------
        if (sp.y < -0.18) {
            vec3 rockRes = evalForegroundRock(fgWP, px);
            if (rockRes.x > 0.001) {
                compositeInkLayer(col, overlayLum, paperCol, rockRes.x, rockRes.y, rockRes.z, isOverlay);
            }

            // Graceful arching shoreline reed clusters (luwei) nestled ONLY near the low water's edge!
            float bankEnv = 0.0;
            float bankTop = foregroundBankHeight(fgWP.x, bankEnv);
            float depth = bankTop - sp.y;
            if (bankEnv > 0.04 && bankEnv < 0.52 && depth > -0.068 && depth < 0.015) {
                float reedCell = floor(fgWP.x * 24.0);
                float rh = hash11(reedCell * 27.3 + 5.7);
                if (rh > 0.42) {
                    float rx0 = (reedCell + 0.35 + 0.30 * hash11(reedCell * 11.1)) / 24.0;
                    float rEnv;
                    float ry0 = foregroundBankHeight(rx0, rEnv) - 0.008;
                    if (rEnv > 0.05 && rEnv < 0.50) {
                        vec2 rq = vec2(fgWP.x - rx0, sp.y - ry0);
                        float swayR = sin(u_time * 1.85 + reedCell * 1.4) * 0.0055 * (1.0 + 0.9 * bass);
                        float reedInk = 0.0;
                        // 5 slender curving varied-height reeds fanning gently over the water
                        for (int rb = 0; rb < 5; rb++) {
                            float fb = float(rb) - 2.0;
                            float brh = hash11(reedCell * 9.1 + float(rb) * 4.3);
                            float bh = 0.022 + 0.032 * brh;
                            float tR = clamp(rq.y / bh, 0.0, 1.0);
                            float leanX = (fb * 0.010 + (brh - 0.5) * 0.008 + swayR) * pow(tR, 1.85);
                            float thick = mix(0.0012, 0.00022, tR);
                            float dBlade = abs(rq.x - leanX - fb * 0.0022) - thick;
                            float mBlade = smoothstep(px * 1.05, -px * 0.25, dBlade) * step(0.0, rq.y) * step(rq.y, bh);
                            reedInk = max(reedInk, mBlade * (0.64 + 0.24 * brh));
                        }
                        if (reedInk > 0.001) {
                            compositeInkStroke(col, overlayLum, reedInk, 0.85, isOverlay);
                        }
                    }
                }
            }
        }

        // Foreground Hero Landmarks: Scholar's Pavilion (Ting) & Calligraphic Gnarled Sumi-e Pines
        for (int co = -1; co <= 1; co++) {
            float cid = fgChunkId + float(co);
            int arch = chunkArchetype(cid);
            float chunkX0 = cid * CHUNK_W;
            float ch = hash11(cid * 53.1 + 7.4);
            float pineSway = sin(u_time * 1.15 + cid * 2.7) * 0.0045 * (1.0 + 0.95 * bass);

            if (arch == 0) {
                float px0 = chunkX0 + 0.29;
                float dummyEnv;
                float py0 = foregroundBankHeight(px0, dummyEnv) - 0.006;
                if (abs(fgWP.x - px0) < 0.30 && sp.y > py0 - 0.04 && sp.y < py0 + 0.32) {
                    float pBody = 0.0;
                    vec2 pRes = evalGnarledPine(fgWP - vec2(px0, py0), 1.0, 0.88, cid + 1.0, pineSway, px, pBody);
                    if (pBody > 0.001 || pRes.x > 0.001) {
                        compositeInkLayer(col, overlayLum, paperCol, pBody, pRes.x, pRes.y, isOverlay);
                    }
                }
            } else if (arch == 1) {
                float pavX = chunkX0 + 0.62;
                float dummyEnv;
                float pavY = foregroundBankHeight(pavX, dummyEnv) - 0.002;
                if (abs(fgWP.x - pavX) < 0.14 && sp.y > pavY - 0.04 && sp.y < pavY + 0.18) {
                    float pavBody = 0.0;
                    vec2 pavRes = evalPavilion(fgWP - vec2(pavX, pavY), 1.04, px, pavBody);
                    if (pavBody > 0.001 || pavRes.x > 0.001) {
                        compositeInkLayer(col, overlayLum, paperCol, pavBody, pavRes.x, pavRes.y, isOverlay);
                    }
                }

                float pineX = chunkX0 + 0.34;
                float pineY = foregroundBankHeight(pineX, dummyEnv) - 0.006;
                if (abs(fgWP.x - pineX) < 0.34 && sp.y > pineY - 0.04 && sp.y < pineY + 0.36) {
                    float pBody = 0.0;
                    vec2 pRes = evalGnarledPine(fgWP - vec2(pineX, pineY), 1.0, 1.08, cid + 3.0, pineSway, px, pBody);
                    if (pBody > 0.001 || pRes.x > 0.001) {
                        compositeInkLayer(col, overlayLum, paperCol, pBody, pRes.x, pRes.y, isOverlay);
                    }
                }
            } else if (arch == 3) {
                float pineX = chunkX0 + 1.08 + (ch - 0.5) * 0.05;
                float dummyEnv;
                float pineY = foregroundBankHeight(pineX, dummyEnv) - 0.006;
                if (abs(fgWP.x - pineX) < 0.34 && sp.y > pineY - 0.04 && sp.y < pineY + 0.35) {
                    float pBody = 0.0;
                    vec2 pRes = evalGnarledPine(fgWP - vec2(pineX, pineY), -1.0, 1.04, cid + 6.0, -pineSway, px, pBody);
                    if (pBody > 0.001 || pRes.x > 0.001) {
                        compositeInkLayer(col, overlayLum, paperCol, pBody, pRes.x, pRes.y, isOverlay);
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 9. HANDSCROLL HORIZONTAL HAIRLINE BORDERS (y = ±0.435)
    // -----------------------------------------------------------------
    float borderWobble = (vnoise2(vec2(paperWP.x * 16.0, sign(sp.y) * 5.0)) - 0.5) * 0.00045;
    float dBorder = abs(abs(sp.y) - scrollLimit + borderWobble);
    float dOuterMount = abs(abs(sp.y) - (scrollLimit + 0.0085));
    float innerRule = smoothstep(px * 1.45, px * 0.35, dBorder);
    float outerRule = smoothstep(px * 1.15, px * 0.25, dOuterMount) * 0.34;
    float ruleAlpha = max(innerRule * 0.62, outerRule);

    if (!isOverlay) {
        vec3 borderInk = vec3(0.32, 0.295, 0.262);
        col = mix(col, borderInk, ruleAlpha);
    } else {
        overlayLum = max(overlayLum, ruleAlpha * 0.58);
    }

    if (isOverlay) {
        vec3 moonInk = vec3(0.84, 0.89, 0.96);
        col = moonInk * clamp(overlayLum, 0.0, 1.0);
    }

    // -----------------------------------------------------------------
    // 10. VERMILION CINNABAR ARTIST SEAL STAMP (#B82B24) — Upper-Right
    // -----------------------------------------------------------------
    vec2 seal = evalCinnabarSeal(sp, halfW, px);
    if (seal.x > 0.001 || seal.y > 0.001) {
        vec3 cinnabar = vec3(0.722, 0.169, 0.141) + vec3(0.16, 0.055, 0.035) * drum;
        if (!isOverlay) {
            col = mix(col, cinnabar, seal.y * (0.90 + 0.08 * drum));
        } else {
            vec3 moonSeal = vec3(0.92, 0.28, 0.22) * (0.85 + 0.25 * drum);
            col = max(col, moonSeal * seal.y);
        }
    }

    vec2 sealDelta = sp - vec2(halfW - 0.058, 0.365);
    float sealHalo = exp(-dot(sealDelta * vec2(22.0, 16.0), sealDelta * vec2(22.0, 16.0))) * drum * 0.08;
    if (!isOverlay) {
        col = mix(col, vec3(0.84, 0.30, 0.24), sealHalo);
    } else {
        col += vec3(0.65, 0.16, 0.12) * sealHalo * 1.4;
    }

    return clamp(col, 0.0, 1.0);
}
