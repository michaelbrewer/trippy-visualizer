// Ukiyo-e Woodblock Coast — Edo Japanese Nishiki-e Coastal Woodblock Print
// Infinite multi-plane parallax coast on warm handmade washi paper with bokashi twilight sky,
// warm suyari-gasumi mist ribbons, radiant vermilion sun, snow-capped volcanic cone,
// gliding red-crowned cranes, hashed coastal motifs (floating vermilion Torii gates, craggy
// pine-crowned sea stacks, cliff lantern shrines, ribbed-sail wasen sailboats, sea arches),
// Hokusai-style curling clawed Prussian-blue waves, drifting pink sakura petals, hand-carved
// sumi keyblock outlines, and carved vermilion artist seal.

const float UK_PI = 3.14159265;
const float UK_MID_CHUNK = 1.06;

// --- Fast Trig-Free Hashes & Value Noise (OpenGL 4.1 Core safe, no noise* builtins) ---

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
    v += 0.36 * vnoise2(p * 2.07 + vec2(13.7, 7.1));
    return v;
}

// --- SDF Primitives & Smooth Booleans ---

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdTaperedSeg(vec2 p, vec2 a, vec2 b, float r0, float r1) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h) - mix(r0, r1, h);
}

float sdQuadBranch(vec2 p, vec2 a, vec2 c, vec2 b, float r0, float r1) {
    vec2 p1 = 0.5625 * a + 0.375 * c + 0.0625 * b;
    vec2 p2 = 0.25   * a + 0.50  * c + 0.25   * b;
    vec2 p3 = 0.0625 * a + 0.375 * c + 0.5625 * b;

    float d = 1e5;
    {
        vec2 pa = p - a, ba = p1 - a;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        d = min(d, length(pa - ba * h) - mix(r0, r1, h * 0.25));
    }
    {
        vec2 pa = p - p1, ba = p2 - p1;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        d = min(d, length(pa - ba * h) - mix(r0, r1, 0.25 + h * 0.25));
    }
    {
        vec2 pa = p - p2, ba = p3 - p2;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        d = min(d, length(pa - ba * h) - mix(r0, r1, 0.50 + h * 0.25));
    }
    {
        vec2 pa = p - p3, ba = b - p3;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        d = min(d, length(pa - ba * h) - mix(r0, r1, 0.75 + h * 0.25));
    }
    return d;
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / max(k, 1e-4), 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

// --- Edo Nishiki-e Woodblock Palette ---

const vec3 COL_SUMI        = vec3(0.058, 0.084, 0.136); // Deep indigo-black keyblock ink
const vec3 COL_INDIGO_DEEP = vec3(0.048, 0.118, 0.252); // Deep wave trough indigo
const vec3 COL_PRUSSIAN    = vec3(0.104, 0.262, 0.464); // Bero-ai Prussian blue
const vec3 COL_PRUSSIAN_LT = vec3(0.285, 0.488, 0.654); // Mid cerulean-slate wash
const vec3 COL_SEA_MIST    = vec3(0.642, 0.748, 0.794); // Pale atmospheric blue-grey
const vec3 COL_FOAM        = vec3(0.978, 0.948, 0.882); // Warm washi foam cream
const vec3 COL_VERMILION   = vec3(0.848, 0.220, 0.140); // Classic shu-iro vermilion
const vec3 COL_VERMILION_D = vec3(0.535, 0.115, 0.084); // Lacquered vermilion shadow
const vec3 COL_GOLD_GLOW   = vec3(0.968, 0.725, 0.365); // Warm twilight & lantern gold
const vec3 COL_PINE_DARK   = vec3(0.088, 0.215, 0.198); // Deep kuromatsu pine green
const vec3 COL_PINE_MID    = vec3(0.168, 0.342, 0.278); // Mid woodblock pine needle green
const vec3 COL_PINE_LIT    = vec3(0.285, 0.455, 0.325); // Sunlit woodblock pine highlight
const vec3 COL_ROCK_LIT    = vec3(0.618, 0.542, 0.422); // Warm ochre coastal tuff
const vec3 COL_ROCK_MID    = vec3(0.415, 0.394, 0.368); // Weathered coastal granite
const vec3 COL_ROCK_SHADE  = vec3(0.215, 0.258, 0.330); // Indigo-slate cliff shadow
const vec3 COL_CEDAR       = vec3(0.705, 0.530, 0.332); // Warm cedar wood (wasen hull)
const vec3 COL_CEDAR_DARK  = vec3(0.415, 0.290, 0.175); // Shaded hull planks

// --- Handmade Washi Paper & Cherry-Woodblock Mokume Grain ---

vec3 evalWashiPaper(vec2 sp, float scrollX) {
    vec2 wp = vec2(sp.x + scrollX * 0.05, sp.y);
    float mottle = fbm2(wp * 2.8 + vec2(4.2, 1.9));
    float mokume = vnoise2(vec2(wp.x * 6.5, sp.y * 155.0 + sin(wp.x * 2.4) * 1.8)) - 0.5;
    float kozo   = vnoise2(vec2(wp.x * 74.0 + sp.y * 18.0, sp.y * 92.0 - wp.x * 14.0)) - 0.5;

    vec3 paper = mix(vec3(0.918, 0.872, 0.782), vec3(0.958, 0.922, 0.842), mottle);
    paper += vec3(0.018, 0.015, 0.011) * mokume + vec3(0.018, 0.015, 0.012) * kozo;
    float edgeAge = smoothstep(0.40, 0.52, abs(sp.y));
    paper -= vec3(0.024, 0.026, 0.030) * edgeAge;
    return paper;
}

// --- Bokashi Twilight Sky & Graceful Suyari-gasumi Mist Ribbons ---

vec3 evalBokashiSky(vec2 sp, float scrollX, float midEnergy, float spMid, vec3 paperCol) {
    float tY = clamp((sp.y + 0.06) / 0.51, 0.0, 1.0);

    float mokume = (vnoise2(vec2((sp.x + scrollX * 0.14) * 7.5, sp.y * 130.0 + sin(sp.x * 3.0) * 1.4)) - 0.5) * 0.032;
    float t = clamp(tY + mokume, 0.0, 1.0);

    vec3 colHoriz   = mix(paperCol, vec3(0.972, 0.896, 0.762), 0.64);
    vec3 colTwi     = mix(vec3(0.942, 0.625, 0.425), vec3(0.958, 0.525, 0.335), 0.35 + 0.45 * midEnergy);
    vec3 colMidSky  = vec3(0.905, 0.868, 0.788);
    vec3 colPrusMid = vec3(0.242, 0.435, 0.598);
    vec3 colPrusTop = vec3(0.088, 0.220, 0.408);

    vec3 sky = colHoriz;
    float twiBand = exp(-pow((t - 0.17) / 0.155, 2.0));
    sky = mix(sky, colTwi, twiBand * (0.50 + 0.18 * midEnergy + 0.08 * spMid));
    sky = mix(sky, colMidSky, smoothstep(0.28, 0.49, t) * 0.45);

    float bokashi = smoothstep(0.45, 0.86, t);
    float deepTop = smoothstep(0.73, 0.99, t);
    sky = mix(sky, mix(colPrusMid, colPrusTop, deepTop), bokashi * 0.93);

    float barenRib = vnoise2(vec2((sp.x + scrollX * 0.12) * 12.0, sp.y * 98.0)) - 0.5;
    sky += vec3(0.018, 0.025, 0.032) * barenRib * (0.35 + 0.65 * bokashi);
    return sky;
}

// Warm softly feathered Edo suyari-gasumi mist bands catching twilight gold
void addWoodblockClouds(inout vec3 col, inout vec3 ovCol, vec2 sp, float scrollX, float midEnergy, float px, bool isOverlay) {
    if (sp.y < 0.04 || sp.y > 0.395) return;

    float cwx = sp.x + scrollX * 0.21;
    float cellW = 1.38;
    float cid = floor(cwx / cellW);

    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        vec2 h = hash21(id * 31.7 + 5.3);
        float h3 = hash11(id * 67.3 + 2.1);

        float cx = (id + 0.24 + 0.52 * h.x) * cellW;
        float cy = 0.145 + 0.195 * h.y;
        float halfLen = 0.24 + 0.14 * h3;

        vec2 q = vec2(cwx - cx, sp.y - cy);
        if (abs(q.x) > halfLen + 0.18 || abs(q.y) > 0.070) continue;

        float rMain = 0.0086 + 0.0030 * h3;
        float d1 = sdTaperedSeg(q, vec2(-halfLen, 0.004), vec2(halfLen * 0.78, 0.004), rMain * 0.42, rMain * 0.94);
        float d2 = sdTaperedSeg(q, vec2(-halfLen * 0.42, -0.014), vec2(halfLen * 1.12, -0.014), rMain * 0.84, rMain * 0.38);
        float d3 = sdTaperedSeg(q, vec2(-halfLen * 0.78, 0.020), vec2(halfLen * 0.18, 0.020), rMain * 0.32, rMain * 0.64);
        float dBridge = sdSegment(q, vec2(-halfLen * 0.22, 0.002), vec2(halfLen * 0.10, -0.013)) - rMain * 0.66;
        float dCloud = smin(smin(d1, d2, 0.012), smin(d3, dBridge, 0.013), 0.011);

        float endFade = 1.0 - smoothstep(halfLen * 0.55, halfLen * 1.12, abs(q.x));
        // Soft bokashi feathered print edge
        float mCloud = smoothstep(0.0055, -0.0035, dCloud);
        if (mCloud <= 0.001) continue;

        if (!isOverlay) {
            float belly = smoothstep(0.024, -0.022, q.y);
            float grain = (vnoise2(vec2(cwx * 14.0, sp.y * 125.0)) - 0.5) * 0.024;
            // Warm sunlit washi-ivory & sunset-apricot cloud glaze (harmonizes cleanly with Prussian top sky!)
            vec3 mistTop = vec3(0.968, 0.932, 0.848);
            vec3 mistBot = mix(vec3(0.978, 0.892, 0.768), vec3(0.968, 0.755, 0.585), 0.38 + 0.22 * midEnergy);
            vec3 cCol = mix(mistTop, mistBot, belly) + grain;
            col = mix(col, cCol, mCloud * (0.36 + 0.26 * endFade));
        } else {
            float wisp = smoothstep(0.0045, -0.002, dCloud) * smoothstep(-0.007, 0.002, dCloud) * endFade;
            ovCol = max(ovCol, vec3(0.28, 0.48, 0.76) * wisp * 0.22);
        }
    }
}

// --- Radiant Vermilion Sun Disc (0.18x Parallax, Seamless Halo, Drum-Reactive) ---

void addVermilionSun(inout vec3 col, inout vec3 ovCol, vec2 sp, float scrollX, float drum, float midEnergy, float px, bool isOverlay) {
    if (sp.y < 0.02) return;

    float sunX = mod(-0.02 - scrollX * 0.18 + 1.175, 2.35) - 1.175;
    float sunY = 0.268 + 0.005 * sin(u_time * 0.5);
    vec2 q = sp - vec2(sunX, sunY);
    float dist = length(q);
    float rSun = 0.068 + 0.0055 * drum;

    if (dist > 0.42) return;

    float haloFade = smoothstep(0.42, 0.09, dist);
    float halo = exp(-pow(dist / (0.175 + 0.032 * drum), 1.55)) * haloFade;
    if (!isOverlay) {
        vec3 haloCol = mix(vec3(0.975, 0.735, 0.475), vec3(0.955, 0.455, 0.275), exp(-dist * 8.5));
        col = mix(col, haloCol, halo * (0.34 + 0.18 * drum + 0.08 * midEnergy));
    } else {
        float ovHalo = smoothstep(0.26, 0.055, dist);
        ovHalo = ovHalo * ovHalo * (0.38 + 0.28 * drum);
        ovCol += vec3(0.96, 0.26, 0.14) * ovHalo;
    }

    if (dist < rSun + 0.012) {
        float edgeWobble = (vnoise2(q * 115.0 + vec2(3.1, 7.4)) - 0.5) * 0.0012;
        float dDisc = dist - rSun + edgeWobble;
        float mDisc = smoothstep(px * 1.4, -px * 1.2, dDisc);
        if (mDisc > 0.001) {
            float gradY = clamp((q.y / rSun) * 0.5 + 0.5, 0.0, 1.0);
            float grain = (vnoise2(vec2(q.x * 42.0, q.y * 135.0)) - 0.5) * 0.048;
            vec3 sunCore = mix(vec3(0.950, 0.355, 0.185), vec3(0.790, 0.152, 0.122), gradY) + grain;
            sunCore += vec3(0.10, 0.045, 0.015) * drum;
            float rimInk = smoothstep(0.0022 + px, px * 0.3, abs(dDisc));
            if (!isOverlay) {
                sunCore = mix(sunCore, vec3(0.62, 0.11, 0.09), rimInk * 0.42);
                col = mix(col, sunCore, mDisc * 0.94);
            } else {
                vec3 ovSun = mix(vec3(1.0, 0.40, 0.18), vec3(1.0, 0.18, 0.12), gradY) * (0.96 + 0.22 * drum);
                ovSun += vec3(0.32, 0.15, 0.05) * (smoothstep(rSun, 0.0, dist) + rimInk * 0.55);
                ovCol = max(ovCol, ovSun * mDisc);
            }
        }
    }
}

// --- Iconic Snow-Capped Volcanic Cone (Mt. Fuji, 0.24x Parallax) ---

void addMountFuji(inout vec3 col, inout vec3 ovCol, vec2 sp, float scrollX, float midEnergy, float px, vec3 paperCol, bool isOverlay) {
    if (sp.y < -0.075 || sp.y > 0.335) return;

    float fwx = sp.x + scrollX * 0.24;
    float cellW = 2.48;
    float cid = floor((fwx + 0.72) / cellW);

    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float h1 = hash11(id * 37.3 + 4.1);
        float h2 = hash11(id * 83.7 + 9.2);

        float cx = (abs(id) < 0.5) ? 0.52 : (id * cellW + 0.42 + (h1 - 0.5) * 0.38);
        float baseY = -0.062;
        float peakH = (abs(id) < 0.5) ? 0.305 : (0.245 + 0.075 * h2);
        peakH += 0.008 * midEnergy;
        float halfSpan = peakH * (1.82 + 0.18 * h1);

        float dx = fwx - cx;
        if (abs(dx) > halfSpan * 1.15) continue;

        float ax = abs(dx);
        float u = ax / halfSpan;

        float uEff = max(0.0, u - 0.048) / 0.952;
        float cone = exp(-pow(uEff * 2.18, 1.38));
        float caldera = -0.011 * exp(-pow(u * 26.0, 2.0));
        float hoeiShoulder = 0.014 * exp(-pow((dx / halfSpan - 0.30) * 6.5, 2.0));
        float edgeRuff = (vnoise2(vec2(fwx * 24.0 + id * 7.0, 2.3)) - 0.5) * 0.0032 * smoothstep(0.06, 0.45, u);

        float ridgeY = baseY + peakH * max(0.0, cone + caldera + hoeiShoulder) + edgeRuff;
        float depth = ridgeY - sp.y;
        float silMask = smoothstep(-px * 1.4, px * 1.4, depth);
        if (silMask <= 0.001) continue;

        float hNorm = clamp((sp.y - baseY) / max(peakH, 0.05), 0.0, 1.0);
        float gullyAngle = dx / max(peakH * 0.95 - (sp.y - baseY) * 0.70, 0.045);
        float fingers = 0.058 * sin(gullyAngle * 14.5 + id * 2.7)
                      + 0.036 * sin(gullyAngle * 27.0 - 1.1 + id * 5.3)
                      + 0.020 * (vnoise2(vec2(gullyAngle * 9.0 + id * 3.1, sp.y * 8.0)) - 0.5);
        float snowLine = 0.625 + fingers - 0.035 * smoothstep(0.0, 0.25, u);
        float snowDist = hNorm - snowLine;
        float mSnow = smoothstep(-0.014, 0.012, snowDist);

        float ribShade = 0.5 + 0.5 * sin(gullyAngle * 18.0 + id * 1.7);
        float sunFlank = smoothstep(-0.18, 0.24, dx / halfSpan);
        float baseMist = smoothstep(0.02, 0.34, hNorm);
        float slopeOutline = smoothstep(0.0028 + px, px * 0.4, abs(depth));
        float snowEdge = smoothstep(0.014, 0.001, abs(snowDist)) * smoothstep(0.004, 0.02, depth);

        if (!isOverlay) {
            vec3 flankCol = mix(COL_PRUSSIAN, COL_INDIGO_DEEP, 0.32 + 0.48 * sunFlank);
            flankCol = mix(flankCol, COL_PRUSSIAN_LT, ribShade * 0.16 * (1.0 - sunFlank * 0.5));
            flankCol += (vnoise2(vec2(fwx * 16.0, sp.y * 120.0)) - 0.5) * 0.022;
            vec3 mistFoot = mix(paperCol, COL_SEA_MIST, 0.42);
            flankCol = mix(mistFoot, flankCol, baseMist);

            vec3 snowCol = mix(COL_FOAM, vec3(0.76, 0.84, 0.89), 0.34 * sunFlank + 0.16 * (1.0 - ribShade));
            vec3 mtCol = mix(flankCol, snowCol, mSnow);
            mtCol = mix(mtCol, COL_SUMI, max(slopeOutline * 0.86 * baseMist, snowEdge * 0.48));
            col = mix(col, mtCol, silMask * smoothstep(-0.008, 0.045, sp.y - baseY));
        } else {
            float ovEdge = slopeOutline * baseMist;
            float ovSnowContour = snowEdge * 0.92;
            float ovSummitRim = smoothstep(0.016, 0.0, depth) * mSnow * 0.72;
            float ovRibs = smoothstep(0.84, 0.98, ribShade) * mSnow * 0.28;
            vec3 fujiGlow = vec3(0.38, 0.72, 0.98) * ovEdge * 0.88
                          + vec3(0.86, 0.95, 1.00) * (ovSnowContour + ovSummitRim + ovRibs) * silMask;
            ovCol = max(ovCol, fujiGlow);
        }
    }
}

// --- Far Misty Coastal Headlands (0.42x Parallax) ---

void addFarHeadlands(inout vec3 col, inout vec3 ovCol, vec2 sp, float scrollX, float px, vec3 paperCol, bool isOverlay) {
    if (sp.y < -0.075 || sp.y > 0.095) return;

    float hwx = sp.x + scrollX * 0.42;
    float baseY = -0.060;
    float bayGate = smoothstep(-0.15, 0.35, sin(hwx * 1.15 + 0.7) + 0.45 * sin(hwx * 2.45 - 0.8));
    float hill = (0.042 + 0.036 * vnoise2(vec2(hwx * 1.9, 3.7)) + 0.018 * vnoise2(vec2(hwx * 5.2, 8.1))) * bayGate;
    float topY = baseY + hill;
    float depth = topY - sp.y;
    float mask = smoothstep(-px * 1.4, px * 1.4, depth);
    if (mask <= 0.001) return;

    float mist = smoothstep(0.0, 0.045, sp.y - baseY);
    float rim = smoothstep(0.0020 + px, px * 0.35, abs(depth));
    if (!isOverlay) {
        vec3 landCol = mix(mix(paperCol, COL_SEA_MIST, 0.55), vec3(0.30, 0.45, 0.56), 0.38 + 0.48 * mist);
        landCol = mix(landCol, COL_PRUSSIAN, rim * 0.45 * mist);
        col = mix(col, landCol, mask * 0.82);
    } else {
        ovCol = max(ovCol, vec3(0.24, 0.48, 0.74) * rim * mist * 0.48);
    }
}

// --- Graceful Red-Crowned Cranes (Tancho-zuru) Gliding Across Sky ---

void addRedCrownedCranes(inout vec3 col, inout vec3 ovCol, vec2 sp, float scrollX, float audioT, float midEnergy, float px, bool isOverlay) {
    if (sp.y < 0.11 || sp.y > 0.415) return;

    float cwx = sp.x + scrollX * 0.52 - u_time * 0.032 - audioT * 0.012;
    float cellW = 1.42;
    float cid = floor(cwx / cellW);

    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float h = hash11(id * 29.3 + 6.7);
        if (h < 0.22) continue;

        vec2 flockC = vec2((id + 0.28 + 0.44 * hash11(id * 17.1)) * cellW, 0.21 + 0.125 * hash11(id * 43.9));
        if (abs(cwx - flockC.x) > 0.32 || abs(sp.y - flockC.y) > 0.11) continue;

        int nCranes = (h > 0.62) ? 3 : 2;
        for (int b = 0; b < 3; b++) {
            if (b >= nCranes) break;
            float fb = float(b);
            vec2 bh = hash21(id * 53.1 + fb * 11.7);
            vec2 off = vec2((fb - 1.0) * 0.095 + (bh.x - 0.5) * 0.025, (fb - 1.0) * 0.030 + (bh.y - 0.5) * 0.018);
            float sc = 0.035 + 0.010 * bh.y;

            vec2 q = (vec2(cwx, sp.y) - (flockC + off)) / sc;
            if (abs(q.x) > 1.35 || abs(q.y) > 1.05) continue;

            float flapPhase = audioT * 2.4 + fb * 1.45 + id * 4.1;
            float flap = sin(flapPhase) * (0.38 + 0.16 * midEnergy);
            float e = px / sc;

            float dBody = sdQuadBranch(q, vec2(-0.32, -0.02), vec2(0.02, 0.05), vec2(0.32, 0.08), 0.065, 0.085);
            float dNeck = sdQuadBranch(q, vec2(0.28, 0.07), vec2(0.56, 0.11), vec2(0.84, 0.18), 0.052, 0.046);
            float dBeak = sdTaperedSeg(q, vec2(0.84, 0.18), vec2(1.06, 0.155), 0.024, 0.005);
            float dLegs = min(
                sdSegment(q, vec2(-0.28, -0.03), vec2(-0.92, -0.10)) - 0.014,
                sdSegment(q, vec2(-0.26, -0.06), vec2(-0.84, -0.16)) - 0.012
            );

            vec2 w1Tip = vec2(-0.26, 0.56 + 0.42 * flap);
            vec2 w1Ctrl = vec2(0.14, 0.44 + 0.24 * flap);
            float dWing1 = sdQuadBranch(q, vec2(0.08, 0.07), w1Ctrl, w1Tip, 0.115, 0.042);

            vec2 w2Tip = vec2(-0.46, 0.26 + 0.28 * flap);
            vec2 w2Ctrl = vec2(-0.08, 0.28 + 0.16 * flap);
            float dWing2 = sdQuadBranch(q, vec2(0.04, 0.04), w2Ctrl, w2Tip, 0.095, 0.036);

            float dWhite = min(min(dBody, dNeck), min(dWing1, dWing2));
            float dAll = min(dWhite, min(dBeak, dLegs));
            float mAll = smoothstep(e * 1.4, -e * 1.1, dAll);
            if (mAll <= 0.001) continue;

            float blackTips = smoothstep(0.05, -0.18, q.x) * smoothstep(0.18, 0.42, length(q - vec2(0.08, 0.06)));
            float mDarkParts = max(smoothstep(e, -e, min(dLegs, dBeak)), blackTips * smoothstep(e, -e, min(dWing1, dWing2)));
            float dCrown = length(q - vec2(0.81, 0.228)) - 0.040;
            float mCrown = smoothstep(e, -e, dCrown);
            float outline = smoothstep(0.028 + e, e * 0.4, abs(dWhite));

            if (!isOverlay) {
                vec3 crCol = mix(COL_FOAM, COL_SUMI, clamp(mDarkParts * 0.92 + outline * 0.85, 0.0, 1.0));
                crCol = mix(crCol, COL_VERMILION, mCrown);
                col = mix(col, crCol, mAll);
            } else {
                vec3 ovCr = mix(vec3(0.92, 0.96, 1.0), vec3(0.32, 0.56, 0.88), mDarkParts * 0.65);
                ovCr = mix(ovCr, vec3(1.0, 0.28, 0.18), mCrown);
                ovCol = max(ovCol, ovCr * mAll * 0.92);
            }
        }
    }
}

// --- Midground Helper: Sculpted Edo Woodblock Coastal Black Pine (Kuromatsu) ---

void evalEdoPine(vec2 q, float leanDir, float scale, float seed, float sway, float px, out float bodyMask, out vec3 fillCol, out float lineMask) {
    bodyMask = 0.0;
    fillCol = COL_PINE_MID;
    lineMask = 0.0;

    q /= scale;
    q.x *= leanDir;
    if (q.x < -0.19 || q.x > 0.25 || q.y < -0.025 || q.y > 0.25) return;

    float e = px / scale;
    float sw = sway / scale;

    vec2 p0 = vec2(0.0, -0.012);
    vec2 c0 = vec2(-0.036, 0.046);
    vec2 p1 = vec2(0.024 + sw * 0.45, 0.106);
    vec2 c1 = vec2(0.070 + sw * 0.75, 0.146);
    vec2 p2 = vec2(0.030 + sw, 0.176);

    vec2 br1c = vec2(0.095 + sw * 0.6, 0.086);
    vec2 br1b = vec2(0.158 + sw * 0.9, 0.102);
    vec2 br2c = vec2(-0.042 + sw * 0.5, 0.118);
    vec2 br2b = vec2(-0.098 + sw * 0.8, 0.132);

    float barkBump = (vnoise2(vec2(q.y * 55.0 + seed * 3.0, q.x * 24.0)) - 0.5) * 0.0028;
    float dWood = sdQuadBranch(q, p0, c0, p1, 0.0155, 0.0085) + barkBump;
    dWood = min(dWood, sdQuadBranch(q, p1, c1, p2, 0.0085, 0.0038) + barkBump * 0.6);
    dWood = min(dWood, sdQuadBranch(q, vec2(0.018 + sw * 0.35, 0.094), br1c, br1b, 0.0068, 0.0024));
    dWood = min(dWood, sdQuadBranch(q, vec2(0.020 + sw * 0.45, 0.122), br2c, br2b, 0.0056, 0.0022));

    float mWood = smoothstep(e * 1.2, -e * 0.9, dWood);
    float woodOut = smoothstep(0.0028 + e, e * 0.35, abs(dWood));

    float dPads = 1e5;
    float needleStripe = 0.0;
    float topSun = 0.0;

    vec2 padCenters[6] = vec2[6](
        br1b + vec2(0.006, 0.011),
        br2b + vec2(-0.004, 0.010),
        p2 + vec2(0.006, 0.016),
        p2 + vec2(-0.044, 0.003),
        vec2(0.088 + sw * 0.65, 0.136),
        p2 + vec2(0.042, 0.004)
    );
    vec2 padSizes[6] = vec2[6](
        vec2(0.056, 0.022),
        vec2(0.050, 0.020),
        vec2(0.062, 0.026),
        vec2(0.042, 0.018),
        vec2(0.048, 0.019),
        vec2(0.036, 0.016)
    );

    for (int i = 0; i < 6; i++) {
        vec2 pq = q - padCenters[i];
        vec2 sz = padSizes[i];
        if (abs(pq.x) > sz.x * 1.38 || pq.y < -sz.y * 0.85 || pq.y > sz.y * 1.48) continue;

        float nx = pq.x / sz.x;
        float tufts = 0.0052 * abs(sin(nx * 5.2 + float(i) * 1.9 + seed))
                    + 0.0026 * sin(nx * 16.0 - float(i) * 3.1);
        float domeTop = sz.y * (0.94 - 0.82 * nx * nx) + tufts * (1.0 - smoothstep(0.65, 1.05, abs(nx)));
        float flatBot = -sz.y * 0.24 + 0.0022 * sin(nx * 9.0 + float(i));
        float dPad = max(abs(pq.x) - sz.x, max(pq.y - domeTop, flatBot - pq.y));
        float dEll = (length(vec2(pq.x / (sz.x * 1.02), (pq.y - sz.y * 0.18) / (sz.y * 0.96))) - 1.0) * sz.y;
        dPad = smax(dPad, dEll - 0.003, 0.005);

        if (dPad < dPads) {
            dPads = dPad;
            float ang = atan(pq.y + sz.y * 0.55, pq.x);
            needleStripe = 0.5 + 0.5 * sin(ang * 26.0 + float(i) * 2.7);
            topSun = smoothstep(-sz.y * 0.15, sz.y * 0.85, pq.y);
        }
    }

    float mPads = smoothstep(e * 1.3, -e * 1.0, dPads);
    float padOut = smoothstep(0.0028 + e, e * 0.35, abs(dPads));

    if (mWood <= 0.001 && mPads <= 0.001) return;

    vec3 barkCol = mix(COL_CEDAR_DARK, vec3(0.32, 0.21, 0.14), smoothstep(-0.008, 0.004, dWood));
    vec3 foliageCol = mix(COL_PINE_DARK, COL_PINE_MID, 0.28 + 0.45 * needleStripe);
    foliageCol = mix(foliageCol, COL_PINE_LIT, topSun * (0.28 + 0.26 * needleStripe));
    foliageCol = mix(foliageCol, COL_SUMI, padOut * 0.88);

    bodyMask = max(mWood, mPads);
    fillCol = mix(barkCol, foliageCol, mPads);
    fillCol = mix(fillCol, COL_SUMI, woodOut * mWood * (1.0 - mPads) * 0.88);
    lineMask = max(padOut * mPads, woodOut * mWood * (1.0 - mPads));
}

// --- Motif A: Vermilion Floating Torii Gate (Myojin / Miyajima Style + Shimmering Reflection) ---

void evalFloatingTorii(vec2 q, float scale, float audioT, float treble, float drum, float px,
                       inout vec3 col, inout vec3 ovCol, bool isOverlay) {
    q /= scale;
    if (abs(q.x) > 0.18 || q.y < -0.10 || q.y > 0.24) return;

    float e = px / scale;
    float ax = abs(q.x);

    // Shimmering broken horizontal vermilion reflections dancing in the bay water below the Torii!
    if (q.y < 0.002 && q.y > -0.090 && ax < 0.145) {
        float rd = max(0.0, -q.y);
        float rippleRow = sin(rd * 260.0 + audioT * 3.4 + q.x * 16.0) * 0.5 + 0.5;
        float waveShift = sin(rd * 85.0 - audioT * 2.2) * (0.008 + 0.006 * treble);
        float rx = abs(q.x + waveShift);
        float pilRefl  = smoothstep(0.017, 0.005, abs(rx - 0.068)) + smoothstep(0.011, 0.003, abs(rx - 0.098)) * 0.65;
        float beamRefl = smoothstep(0.118, 0.072, rx) * smoothstep(0.022, 0.044, rd) * smoothstep(0.085, 0.048, rd);
        float refl = clamp(pilRefl * 0.85 + beamRefl * 0.62, 0.0, 1.0)
                   * smoothstep(0.088, 0.004, rd) * smoothstep(0.28, 0.72, rippleRow);
        if (refl > 0.005) {
            if (!isOverlay) {
                col = mix(col, mix(COL_VERMILION, COL_VERMILION_D, 0.26), refl * 0.68);
            } else {
                ovCol = max(ovCol, vec3(1.0, 0.30, 0.16) * refl * 0.82);
            }
        }
    }

    if (q.y < -0.014) return;

    // 1. Dark lacquered stone bases (nemaki) standing in the bay surf
    float dNemaki   = sdBox(vec2(ax - 0.070, q.y - 0.014), vec2(0.0148, 0.020));
    float dButtBase = sdBox(vec2(ax - 0.098, q.y - 0.006), vec2(0.0092, 0.012));
    float dDarkBase = min(dNemaki, dButtBase);

    // 2. Main inward-battered vermilion pillars (hashira)
    float pilX = mix(0.070, 0.062, clamp(q.y / 0.178, 0.0, 1.0));
    float dHashira = sdBox(vec2(ax - pilX, q.y - 0.092), vec2(0.0108, 0.086));

    // 3. Miyajima flanking outer brace posts + cross-ties + caps
    float dBracePost = sdBox(vec2(ax - 0.098, q.y - 0.044), vec2(0.0058, 0.042));
    float dBraceTie  = sdBox(vec2(ax - 0.084, q.y - 0.056), vec2(0.020, 0.0046));
    float dBraceCap  = sdBox(vec2(ax - 0.098, q.y - 0.088), vec2(0.0115, 0.0038));

    // 4. Lower tie-beam (nuki) + central inscribed plaque (gakuzuka)
    float dNuki     = sdBox(q - vec2(0.0, 0.132), vec2(0.118, 0.0084));
    float dGakuzuka = sdBox(q - vec2(0.0, 0.155), vec2(0.0128, 0.0178));

    // 5. Gracefully upturned upper lintel (kasagi + shimaki)
    float nx = clamp(ax / 0.148, 0.0, 1.1);
    float curveLift = 0.027 * pow(nx, 2.35);
    float kasagiY = 0.178 + curveLift;
    float kasagiHalfH = mix(0.0095, 0.0138, pow(nx, 1.8));
    float eaveX = 0.148 + (q.y - kasagiY) * 0.55;
    float dShimaki   = max(ax - (eaveX - 0.004), abs(q.y - (kasagiY - 0.0055)) - 0.0068);
    float dKasagiCap = max(ax - eaveX, abs(q.y - (kasagiY + 0.0065)) - kasagiHalfH * 0.55);

    float dRed = min(min(dHashira, dNuki), min(dShimaki, min(dBracePost, dBraceTie)));
    float dBlack = min(min(dDarkBase, dKasagiCap), min(dBraceCap, dGakuzuka));
    float dAll = min(dRed, dBlack);

    float mAll = smoothstep(e * 1.4, -e * 1.0, dAll);
    if (mAll <= 0.001) return;

    float mBlack = smoothstep(e * 1.1, -e * 0.8, dBlack);
    float mGaku  = smoothstep(e, -e, dGakuzuka);
    float outline = smoothstep(0.0028 + e, e * 0.35, min(abs(dRed), abs(dBlack)));

    float sideShade = smoothstep(-0.008, 0.009, q.x - sign(q.x) * pilX);
    vec3 redPaint = mix(COL_VERMILION, COL_VERMILION_D, 0.22 + 0.35 * sideShade);
    redPaint += vec3(0.09, 0.03, 0.01) * drum;
    float underShadow = smoothstep(0.128, 0.114, q.y) * smoothstep(0.110, 0.122, q.y) * 0.28;
    redPaint *= (1.0 - underShadow);

    float goldMark = mGaku * smoothstep(0.0032, 0.0010, abs(q.x)) * step(0.145, q.y) * step(q.y, 0.165);
    // Crisp gentle waterline foam ring around stone footings
    float surfCollar = smoothstep(0.008, 0.001, abs(q.y + 0.004)) * smoothstep(0.122, 0.048, ax)
                     * (0.55 + 0.45 * sin(q.x * 165.0 + audioT * 2.5));

    if (!isOverlay) {
        vec3 tCol = mix(redPaint, COL_SUMI, mBlack * 0.94);
        tCol = mix(tCol, COL_GOLD_GLOW, goldMark * 0.84);
        tCol = mix(tCol, COL_SUMI, outline * 0.92);
        col = mix(col, tCol, mAll);
        col = mix(col, COL_FOAM, surfCollar * 0.72);
    } else {
        vec3 ovTorii = mix(vec3(1.0, 0.30, 0.16), vec3(0.42, 0.72, 0.98), mBlack * 0.72);
        ovTorii = mix(ovTorii, vec3(1.0, 0.84, 0.42), goldMark);
        ovTorii *= (0.92 + 0.26 * drum + 0.22 * outline);
        ovCol = max(ovCol, ovTorii * mAll);
        ovCol = max(ovCol, vec3(0.84, 0.94, 1.0) * surfCollar * 0.58);
    }
}

// --- Motif B: Craggy Faceted Volcanic Sea Stacks (Seamless Lighting, Submerged Base, Pines) ---

void evalSeaStack(vec2 q, float scale, float seed, bool isTwin, float sway, float px,
                  inout vec3 col, inout vec3 ovCol, bool isOverlay) {
    q /= scale;
    if (abs(q.x) > 0.34 || q.y < -0.090 || q.y > 0.33) return;

    float e = px / scale;

    float rockX = isTwin ? (q.x + 0.058) : q.x;
    float u1 = rockX / 0.118;
    float crag1 = 0.022 * abs(sin(rockX * 28.0 + seed * 3.1))
                + (vnoise2(vec2(rockX * 36.0 + seed * 5.0, 1.7)) - 0.5) * 0.026;
    float shoulderL = 0.058 * exp(-pow((rockX + 0.076) / 0.044, 2.0));
    float shoulderR = 0.042 * exp(-pow((rockX - 0.068) / 0.038, 2.0));
    float h1 = max(0.118 * pow(max(0.0, 1.0 - u1 * u1 * 0.85), 0.62), max(shoulderL, shoulderR))
             + crag1 * smoothstep(0.15, 0.85, 1.0 - abs(u1));
    float dRock1 = max(abs(rockX) - (0.122 + 0.015 * smoothstep(0.06, -0.04, q.y)), max(q.y - h1, -q.y - 0.085));
    float dRock = dRock1;

    float dRock2 = 1e5;
    if (isTwin) {
        float rx2 = q.x - 0.122;
        float u2 = rx2 / 0.068;
        float crag2 = 0.014 * abs(sin(rx2 * 38.0 + seed * 7.0))
                    + (vnoise2(vec2(rx2 * 42.0 + seed * 9.0, 4.3)) - 0.5) * 0.016;
        float h2 = 0.076 * pow(max(0.0, 1.0 - u2 * u2 * 0.88), 0.65) + crag2;
        dRock2 = max(abs(rx2) - (0.066 + 0.012 * smoothstep(0.04, -0.04, q.y)), max(q.y - h2, -q.y - 0.085));
        dRock = min(dRock1, dRock2);

        // Sacred braided shimenawa rope + white shide zigzags draped between twin stacks!
        if (q.x > -0.02 && q.x < 0.13 && q.y > 0.028 && q.y < 0.12) {
            float rt = clamp((q.x + 0.004) / 0.116, 0.0, 1.0);
            float ropeY = mix(0.088, 0.064, rt) - 0.026 * sin(rt * UK_PI);
            float dRope = abs(q.y - ropeY) - (0.0024 + 0.0012 * sin(rt * UK_PI));
            float mRope = smoothstep(e * 1.1, -e * 0.6, dRope) * step(-0.004, q.x) * step(q.x, 0.112);
            float shide = 0.0;
            for (int si = 0; si < 3; si++) {
                float sx = 0.026 + float(si) * 0.029;
                float syt = (sx + 0.004) / 0.116;
                float sy = mix(0.088, 0.064, syt) - 0.026 * sin(syt * UK_PI) - 0.0075;
                float dS = sdBox(q - vec2(sx, sy), vec2(0.0025, 0.0068));
                shide = max(shide, smoothstep(e, -e, dS));
            }
            if (!isOverlay) {
                col = mix(col, vec3(0.78, 0.63, 0.36), mRope * 0.92);
                col = mix(col, COL_FOAM, shide * 0.95);
            } else {
                ovCol = max(ovCol, vec3(0.96, 0.80, 0.44) * max(mRope, shide) * 0.82);
            }
        }
    }

    float mRock = smoothstep(e * 1.4, -e * 1.1, dRock);
    if (mRock > 0.001) {
        // Seamless per-rock sunlit-left / shadowed-right facet shading (ZERO seam between twin stacks!)
        float isSecond = isTwin ? smoothstep(-0.004, 0.004, dRock1 - dRock2) : 0.0;
        float ridgeX = mix(rockX, q.x - 0.122, isSecond);
        float spine = 0.014 * sin(q.y * 34.0 + seed * 4.0);
        float planeSide = smoothstep(-0.018, 0.024, ridgeX - spine);
        float chisel = vnoise2(vec2(q.x * 36.0 - q.y * 14.0 + seed * 3.1, q.y * 22.0));
        float fissure = smoothstep(0.0040 + e, e * 0.4, abs(fract((q.x * 13.5 - q.y * 4.5 + chisel * 0.35)) - 0.5) / 13.5)
                      * smoothstep(0.35, 0.72, chisel);
        float topLedge = smoothstep(0.022, 0.0, -dRock) * (1.0 - planeSide * 0.55);
        // Dark wet intertidal stone base blending naturally behind the mid-bay ocean swells!
        float wetTide = smoothstep(0.006, -0.048, q.y);
        float outline = smoothstep(0.0034 + e, e * 0.35, abs(dRock));
        float twinSeam = isTwin ? smoothstep(0.0032 + e, e * 0.35, abs(dRock1 - dRock2)) * step(dRock, 0.002) : 0.0;

        if (!isOverlay) {
            vec3 rCol = mix(COL_ROCK_LIT, COL_ROCK_MID, 0.28 + 0.42 * chisel);
            rCol = mix(rCol, COL_ROCK_SHADE, clamp(planeSide * 0.85 + wetTide * 0.45, 0.0, 1.0));
            rCol = mix(rCol, COL_ROCK_LIT * 1.12, topLedge * 0.42);
            rCol = mix(rCol, COL_SUMI, clamp(outline * 0.92 + twinSeam * 0.75 + fissure * 0.52, 0.0, 1.0));
            col = mix(col, rCol, mRock);
        } else {
            ovCol = max(ovCol, vec3(0.42, 0.74, 0.98) * max(outline, max(twinSeam * 0.65, fissure * 0.48)) * mRock * 0.84);
        }
    }

    vec2 pineBase = isTwin ? vec2(-0.062, 0.112) : vec2(-0.014, 0.114);
    float pMask, pLine;
    vec3 pFill;
    evalEdoPine(q - pineBase, 1.0, 0.82, seed + 1.3, sway, e, pMask, pFill, pLine);
    if (pMask > 0.001) {
        if (!isOverlay) col = mix(col, pFill, pMask);
        else ovCol = max(ovCol, vec3(0.32, 0.80, 0.76) * (0.28 + 0.72 * pLine) * pMask);
    }

    vec2 pine2Base = isTwin ? vec2(0.118, 0.072) : vec2(0.056, 0.084);
    evalEdoPine(q - pine2Base, -1.0, 0.50, seed + 5.7, -sway * 0.7, e, pMask, pFill, pLine);
    if (pMask > 0.001) {
        if (!isOverlay) col = mix(col, pFill, pMask);
        else ovCol = max(ovCol, vec3(0.32, 0.80, 0.76) * (0.25 + 0.75 * pLine) * pMask);
    }
}

// --- Motif C: Coastal Cliff Lantern Shrine (Submerged Crag + Stairs + Hokora + Glowing Toro + Pine) ---

void evalLanternShrine(vec2 q, float scale, float seed, float drum, float midEnergy, float sway, float px,
                       inout vec3 col, inout vec3 ovCol, bool isOverlay) {
    q /= scale;
    if (abs(q.x) > 0.34 || q.y < -0.090 || q.y > 0.31) return;

    float e = px / scale;

    float uR = q.x / 0.185;
    float crag = 0.016 * abs(sin(q.x * 26.0 + seed * 4.0))
               + (vnoise2(vec2(q.x * 28.0 + seed * 4.0, 2.9)) - 0.5) * 0.020;
    float flatTerrace = smoothstep(0.55, 0.20, abs(uR));
    float baseCliff = 0.074 * pow(max(0.0, 1.0 - uR * uR * 0.86), 0.52);
    float leftCrag  = 0.098 * exp(-pow((q.x + 0.105) / 0.058, 2.0));
    float plateau   = max(baseCliff, leftCrag) + crag * (1.0 - 0.78 * flatTerrace);
    float dCliff    = max(abs(q.x) - (0.188 + 0.018 * smoothstep(0.05, -0.04, q.y)), max(q.y - plateau, -q.y - 0.085));
    float mCliff    = smoothstep(e * 1.4, -e * 1.0, dCliff);

    if (mCliff > 0.001) {
        float cOut = smoothstep(0.0034 + e, e * 0.35, abs(dCliff));
        float planeSide = smoothstep(-0.04, 0.085, q.x - 0.015 * sin(q.y * 30.0));
        float chisel = vnoise2(vec2(q.x * 32.0 - q.y * 12.0, q.y * 24.0 + seed));
        float fissure = smoothstep(0.0040 + e, e * 0.4, abs(fract(q.x * 12.0 - q.y * 3.5 + chisel * 0.3) - 0.5) / 12.0)
                      * smoothstep(0.38, 0.75, chisel);
        float wetTide = smoothstep(0.006, -0.048, q.y);

        // Tapered stone shrine stairway with carved stone side kerbs leading cleanly up to the hokora!
        float stairCenter = -0.016 + (0.068 - q.y) * 0.18;
        float stairHalfW  = mix(0.017, 0.025, clamp((0.068 - q.y) / 0.085, 0.0, 1.0));
        float stairZone   = smoothstep(stairHalfW + e, stairHalfW - e, abs(q.x - stairCenter))
                          * step(-0.015, q.y) * step(q.y, 0.068);
        float stairKerb   = smoothstep(0.0024 + e, e * 0.3, abs(abs(q.x - stairCenter) - stairHalfW))
                          * step(-0.015, q.y) * step(q.y, 0.068);
        float stairStep   = smoothstep(0.0018 + e, e * 0.3, abs(fract(q.y * 86.0) - 0.5) / 86.0) * stairZone;

        if (!isOverlay) {
            vec3 cCol = mix(COL_ROCK_LIT, COL_ROCK_MID, 0.25 + 0.40 * chisel);
            cCol = mix(cCol, COL_ROCK_SHADE, clamp(planeSide * 0.80 + wetTide * 0.45, 0.0, 1.0));
            // Sunlit carved stone path for the temple stairs
            cCol = mix(cCol, vec3(0.68, 0.62, 0.52), stairZone * 0.75);
            cCol = mix(cCol, COL_SUMI, clamp(cOut * 0.92 + fissure * 0.46 + stairStep * 0.58 + stairKerb * 0.78, 0.0, 1.0));
            col = mix(col, cCol, mCliff);
        } else {
            ovCol = max(ovCol, vec3(0.40, 0.72, 0.96) * max(cOut, max(fissure * 0.46, stairKerb * 0.65)) * 0.80);
        }
    }

    // Coastal Hokora Shrine Pavilion
    vec2 sq = q - vec2(-0.016, 0.072);
    if (abs(sq.x) < 0.090 && sq.y > -0.012 && sq.y < 0.125) {
        float sax = abs(sq.x);
        float dPlinth = sdBox(sq - vec2(0.0, 0.004), vec2(0.048, 0.0075));
        float dWall   = sdBox(sq - vec2(0.0, 0.028), vec2(0.038, 0.019));
        float dDoor   = sdBox(sq - vec2(0.0, 0.024), vec2(0.012, 0.014));
        float rnx = clamp(sax / 0.072, 0.0, 1.05);
        float rTop = 0.047 + 0.036 * pow(max(0.0, 1.0 - rnx * 0.92), 1.35) + 0.008 * pow(rnx, 2.8);
        float rBot = 0.043 + 0.007 * pow(rnx, 2.5);
        float dRoof = max(sax - 0.072, max(sq.y - rTop, rBot - sq.y));

        float dShrine = min(min(dPlinth, dWall), dRoof);
        float mShrine = smoothstep(e * 1.2, -e * 0.9, dShrine);
        if (mShrine > 0.001) {
            float mRoof = smoothstep(e, -e, dRoof);
            float mDoor = smoothstep(e, -e, dDoor);
            float mPlinth = smoothstep(e, -e, dPlinth);
            float outl = smoothstep(0.0026 + e, e * 0.35, min(abs(dRoof), abs(dWall)));
            float tiles = 0.85 + 0.15 * sin(sq.x * 360.0);
            if (!isOverlay) {
                vec3 sCol = mix(COL_FOAM, COL_VERMILION, 0.82 * smoothstep(0.020, 0.032, sax));
                sCol = mix(sCol, vec3(1.0, 0.78, 0.32), mDoor * (0.78 + 0.22 * drum));
                sCol = mix(sCol, COL_ROCK_SHADE, mPlinth * 0.88);
                sCol = mix(sCol, mix(COL_INDIGO_DEEP, COL_PRUSSIAN, 0.38) * tiles, mRoof);
                sCol = mix(sCol, COL_SUMI, outl * 0.92);
                col = mix(col, sCol, mShrine);
            } else {
                vec3 ovS = mix(vec3(1.0, 0.34, 0.18), vec3(0.48, 0.78, 1.0), mRoof);
                ovS = mix(ovS, vec3(1.0, 0.84, 0.38) * (1.0 + 0.3 * drum), mDoor);
                ovCol = max(ovCol, ovS * (0.35 + 0.65 * max(outl, mDoor)) * mShrine);
            }
        }
    }

    // Carved Stone Coastal Lantern (Ishi-doro)
    vec2 lq = q - vec2(0.088, 0.064);
    if (abs(lq.x) < 0.085 && lq.y > -0.025 && lq.y < 0.125) {
        float lax = abs(lq.x);
        float dBase = sdBox(lq - vec2(0.0, 0.005), vec2(0.016, 0.006));
        float dPost = sdBox(lq - vec2(0.0, 0.027), vec2(0.0068, 0.019));
        float dMid  = sdBox(lq - vec2(0.0, 0.046), vec2(0.0145, 0.0046));
        float dBoxL = sdBox(lq - vec2(0.0, 0.058), vec2(0.011, 0.0095));
        float dWin  = sdBox(lq - vec2(0.0, 0.058), vec2(0.0056, 0.0062));
        float lnx = clamp(lax / 0.026, 0.0, 1.05);
        float dCap = max(lax - 0.026, max(lq.y - (0.068 + 0.0135 * (1.0 - lnx * 0.85) + 0.003 * lnx * lnx), 0.066 - lq.y));
        float dFin = length(lq - vec2(0.0, 0.084)) - 0.0048;

        float dLantern = min(min(min(dBase, dPost), min(dMid, dBoxL)), min(dCap, dFin));
        float mLantern = smoothstep(e * 1.1, -e * 0.8, dLantern);
        float mWin = smoothstep(e, -e, dWin);
        float lDist = length(lq - vec2(0.0, 0.058));
        float glow = exp(-lDist * 24.0) * smoothstep(0.085, 0.010, lDist) * (0.60 + 0.45 * drum + 0.20 * midEnergy);

        if (!isOverlay) {
            col = mix(col, COL_GOLD_GLOW, glow * 0.42);
            if (mLantern > 0.001) {
                float lOut = smoothstep(0.0022 + e, e * 0.3, abs(dLantern));
                vec3 lCol = mix(vec3(0.62, 0.58, 0.50), COL_SUMI, lOut * 0.88);
                lCol = mix(lCol, vec3(1.0, 0.86, 0.38), mWin);
                col = mix(col, lCol, mLantern);
            }
        } else {
            ovCol += vec3(1.0, 0.72, 0.26) * glow * 0.80;
            if (mLantern > 0.001) {
                float lOut = smoothstep(0.0022 + e, e * 0.3, abs(dLantern));
                vec3 ovL = mix(vec3(0.54, 0.80, 1.0) * lOut, vec3(1.0, 0.88, 0.42), mWin);
                ovCol = max(ovCol, ovL * mLantern);
            }
        }
    }

    float pMask, pLine;
    vec3 pFill;
    evalEdoPine(q - vec2(-0.102, 0.086), 1.0, 0.76, seed + 8.3, sway, e, pMask, pFill, pLine);
    if (pMask > 0.001) {
        if (!isOverlay) col = mix(col, pFill, pMask);
        else ovCol = max(ovCol, vec3(0.32, 0.80, 0.76) * (0.28 + 0.72 * pLine) * pMask);
    }
}

// --- Motif D: Traditional Edo Wooden Sailboat (Wasen / Kitamaebune with Ribbed Sail) ---

void evalWasenBoat(vec2 q, float faceDir, float scale, float bob, float tilt, float audioT, float px,
                   inout vec3 col, inout vec3 ovCol, bool isOverlay) {
    q = (q - vec2(0.0, bob)) / scale;
    q.x *= faceDir;
    float ct = cos(tilt), st = sin(tilt);
    q = mat2(ct, -st, st, ct) * q;

    if (abs(q.x) > 0.16 || q.y < -0.045 || q.y > 0.24) return;
    float e = px / scale;

    float dMast = sdBox(q - vec2(0.004, 0.105), vec2(0.0032, 0.098));
    float dYard = sdBox(q - vec2(0.004, 0.184), vec2(0.056, 0.0028));
    float penWave = 0.005 * sin(q.x * 75.0 - audioT * 4.5);
    float dPennant = max(abs(q.y - (0.200 + penWave)) - 0.0045 * clamp(1.0 - (-q.x) / 0.045, 0.0, 1.0),
                         max(q.x - 0.004, -0.042 - q.x));

    float sailT = clamp((q.y - 0.042) / 0.142, 0.0, 1.0);
    float billow = 0.022 * sin(sailT * UK_PI);
    float sailHalfW = mix(0.044, 0.050, sailT);
    float sx = q.x - (0.006 + billow);
    float dSail = max(abs(sx) - sailHalfW, max(q.y - 0.183, 0.042 - q.y));

    float hullHalfW = 0.092;
    float hnx = q.x / hullHalfW;
    float prowLift = (hnx > 0.0) ? (0.036 * pow(hnx, 2.25)) : (0.018 * pow(-hnx, 2.1));
    float hullTop = 0.020 + prowLift;
    float hullBot = -0.012 * (1.0 - 0.72 * hnx * hnx) + prowLift * 0.78;
    float dHull = max(abs(q.x) - hullHalfW, max(q.y - hullTop, hullBot - q.y));

    float dMan = min(
        sdBox(q - vec2(-0.056, 0.032), vec2(0.007, 0.011)),
        length(q - vec2(-0.055, 0.047)) - 0.0055
    );

    float mMast = smoothstep(e * 1.1, -e * 0.7, min(dMast, dYard));
    float mPen  = smoothstep(e * 1.1, -e * 0.7, dPennant);
    float mSail = smoothstep(e * 1.3, -e * 0.9, dSail);
    float mHull = smoothstep(e * 1.3, -e * 0.9, dHull);
    float mMan  = smoothstep(e * 1.1, -e * 0.8, dMan);

    if (mMast + mPen + mSail + mHull + mMan <= 0.001) return;

    float vSeam = smoothstep(0.0018 + e, e * 0.3, abs(fract((sx + sailHalfW) / 0.022) - 0.5) * 0.022);
    float hRib  = smoothstep(0.0016 + e, e * 0.3, abs(fract((q.y - 0.042) / 0.034) - 0.5) * 0.034);
    float sailOut = smoothstep(0.0028 + e, e * 0.35, abs(dSail));
    float hullOut = smoothstep(0.0030 + e, e * 0.35, abs(dHull));

    if (!isOverlay) {
        if (mMast > 0.001) col = mix(col, COL_CEDAR_DARK, mMast);
        if (mPen > 0.001)  col = mix(col, COL_VERMILION, mPen);
        if (mMan > 0.001)  col = mix(col, COL_INDIGO_DEEP, mMan);

        if (mSail > 0.001) {
            float billowShade = smoothstep(-0.045, 0.045, sx);
            vec3 sCol = mix(vec3(0.905, 0.855, 0.758), COL_FOAM, 0.32 + 0.65 * billowShade);
            sCol = mix(sCol, vec3(0.54, 0.50, 0.44), max(vSeam * 0.48, hRib * 0.42));
            sCol = mix(sCol, COL_SUMI, sailOut * 0.90);
            col = mix(col, sCol, mSail);
        }

        if (mHull > 0.001) {
            float plank = smoothstep(0.0018 + e, e * 0.3, abs(q.y - (hullBot + 0.012 + prowLift * 0.75)));
            float waterBand = smoothstep(hullBot + 0.010, hullBot + 0.004, q.y);
            vec3 hCol = mix(COL_CEDAR, COL_CEDAR_DARK, 0.25 + 0.55 * waterBand + 0.35 * plank);
            hCol = mix(hCol, COL_INDIGO_DEEP, waterBand * 0.72);
            hCol = mix(hCol, COL_SUMI, hullOut * 0.92);
            col = mix(col, hCol, mHull);
        }
    } else {
        vec3 ovBoat = vec3(0.0);
        ovBoat = max(ovBoat, vec3(1.0, 0.30, 0.18) * mPen);
        ovBoat = max(ovBoat, vec3(0.86, 0.94, 1.0) * (sailOut * 0.90 + max(vSeam, hRib) * 0.48) * mSail);
        ovBoat = max(ovBoat, vec3(0.96, 0.76, 0.46) * (hullOut * 0.92 + 0.24) * mHull);
        ovCol = max(ovCol, ovBoat);
    }
}

// --- Motif E: Sculpted Coastal Sea Arch & Pine Overhang (Submerged Rooted Base!) ---

void evalSeaArch(vec2 q, float scale, float seed, float sway, float px,
                 inout vec3 col, inout vec3 ovCol, bool isOverlay) {
    q /= scale;
    if (abs(q.x) > 0.32 || q.y < -0.090 || q.y > 0.30) return;
    float e = px / scale;

    float u = q.x / 0.162;
    float crag = 0.018 * abs(sin(q.x * 26.0 + seed * 6.0))
               + (vnoise2(vec2(q.x * 24.0 + seed * 6.0, 3.3)) - 0.5) * 0.020;
    float topY = 0.122 * pow(max(0.0, 1.0 - u * u * 0.88), 0.62) + crag;
    float dOuter = max(abs(q.x) - (0.164 + 0.014 * smoothstep(0.05, -0.04, q.y)), max(q.y - topY, -q.y - 0.085));

    vec2 aq = vec2((q.x - 0.012) / 0.058, (max(q.y, -0.018) + 0.018) / 0.082);
    float dHole = 0.058 * (1.0 - length(aq));
    float dArch = max(dOuter, dHole);

    float mArch = smoothstep(e * 1.4, -e * 1.0, dArch);
    if (mArch > 0.001) {
        float outl = smoothstep(0.0034 + e, e * 0.35, abs(dArch));
        float planeSide = smoothstep(-0.04, 0.08, q.x) + smoothstep(0.020, 0.0, -dHole) * 0.50;
        float tex = vnoise2(vec2(q.x * 28.0, q.y * 22.0 + seed));
        float wetTide = smoothstep(0.006, -0.048, q.y);
        if (!isOverlay) {
            vec3 rCol = mix(COL_ROCK_LIT, COL_ROCK_MID, 0.28 + 0.35 * tex);
            rCol = mix(rCol, COL_ROCK_SHADE, clamp(planeSide * 0.85 + wetTide * 0.45, 0.0, 1.0));
            rCol = mix(rCol, COL_SUMI, outl * 0.92);
            col = mix(col, rCol, mArch);
        } else {
            ovCol = max(ovCol, vec3(0.42, 0.74, 0.98) * outl * 0.84);
        }
    }

    float pMask, pLine;
    vec3 pFill;
    evalEdoPine(q - vec2(-0.052, 0.108), 1.0, 0.76, seed + 2.9, sway, e, pMask, pFill, pLine);
    if (pMask > 0.001) {
        if (!isOverlay) col = mix(col, pFill, pMask);
        else ovCol = max(ovCol, vec3(0.32, 0.80, 0.76) * (0.28 + 0.72 * pLine) * pMask);
    }
}

// Deterministic non-repeating coastal motif selector across 6 motifs
int coastalMotifForChunk(float cid) {
    if (abs(cid + 1.0) < 0.2) return 3; // Hero Wasen sailboat + pine crag (t=2 left)
    if (abs(cid - 0.0) < 0.2) return 1; // Craggy twin pine sea stacks + shimenawa (t=2 center-right)
    if (abs(cid - 1.0) < 0.2) return 0; // HERO Vermilion Floating Torii Gate + sailboat (t=16 & overlay!)
    if (abs(cid - 2.0) < 0.2) return 2; // Coastal Cliff Lantern Shrine + stone toro (t=30 center!)
    if (abs(cid - 3.0) < 0.2) return 4; // Sculpted Coastal Sea Arch + sailboat (t=30 right!)

    float block = floor(cid / 5.0);
    float h = hash11(cid * 37.7 + block * 13.1 + 5.7);
    int m = int(floor(h * 6.0));
    float hp = hash11((cid - 1.0) * 37.7 + floor((cid - 1.0) / 5.0) * 13.1 + 5.7);
    int mp = int(floor(hp * 6.0));
    if (m == mp) m = (m + 1) % 6;
    return m;
}

// --- Iconic Hokusai-Style Layered Curling Woodblock Ocean Waves ---
// Solid rising Prussian-blue water mountain + deep indigo concave hollow scoop
// + sculpted frothy cream-white curling crest & talons (tsume) + flowing silk striations!

float asymSwellY(float wx, float freq, float phase) {
    float ph = wx * freq + phase;
    float w1 = sin(ph - 0.42 * sin(ph));
    float w2 = sin(ph * 1.73 + 1.2 - 0.28 * sin(ph * 1.73 + 1.2));
    return 0.68 * w1 + 0.32 * w2;
}

vec4 waveBreakerSpec(float id, float cellW, float layerSeed, float curlScale, float bass, float spLow) {
    float h1 = hash11(id * 29.7 + layerSeed * 19.3);
    float h2 = hash11(id * 61.3 + layerSeed * 7.1);

    bool isFgHero = (layerSeed > 7.0);
    float fracX = 0.28 + 0.36 * h2;
    float hasCurl = (h1 > 0.34) ? 1.0 : 0.0;
    float sizeMul = 0.84 + 0.36 * h1;

    if (isFgHero) {
        if (abs(id + 1.0) < 0.2)      { fracX = 0.64; hasCurl = 1.0; sizeMul = 1.18; }
        else if (abs(id - 0.0) < 0.2) { fracX = 0.68; hasCurl = 1.0; sizeMul = 0.90; }
        else if (abs(id - 1.0) < 0.2) { fracX = 0.14; hasCurl = 1.0; sizeMul = 1.28; }
        else if (abs(id - 2.0) < 0.2) { fracX = 0.44; hasCurl = 1.0; sizeMul = 1.16; }
        else if (abs(id - 3.0) < 0.2) { fracX = 0.48; hasCurl = 1.0; sizeMul = 0.92; }
    }

    float cx = (id + fracX) * cellW;
    float S = curlScale * sizeMul * (1.0 + 0.22 * bass + 0.08 * spLow);
    float peakH = S * 1.38;
    return vec4(cx, peakH, S, hasCurl);
}

void addWoodblockWaveLayer(
    inout vec3 col, inout vec3 ovCol,
    vec2 sp, float scrollX,
    float parallax, float baseY, float amp, float cellW,
    float layerSeed, float curlScale, float stripeFreq,
    float bass, float treble, float spLow, float spHigh, float audioT, float px,
    bool isOverlay
) {
    float maxPossibleY = baseY + amp * (2.2 + 0.5 * bass) + curlScale * 2.55;
    if (sp.y > maxPossibleY) return;

    float wx = sp.x + scrollX * parallax;
    float wavePhase = audioT * (0.44 + 0.12 * parallax) + layerSeed * 4.3;
    float swellLift = 1.0 + 0.24 * bass + 0.08 * spLow;

    float roll = asymSwellY(wx, UK_PI * 2.0 / cellW, wavePhase * 0.42);
    float ySwell = baseY + amp * swellLift * (0.38 + 0.62 * roll);

    // Smooth additive elevation beneath breaker crests (ZERO kinks in flow stripes!)
    float cid = floor(wx / cellW);
    float hillSum = 0.0;
    float flowLift = 0.0;

    if (curlScale > 0.001) {
        for (int o = -1; o <= 1; o++) {
            vec4 spc = waveBreakerSpec(cid + float(o), cellW, layerSeed, curlScale, bass, spLow);
            if (spc.w < 0.5) continue;
            float dx = wx - spc.x;
            float wSide = (dx < 0.0) ? (spc.z * 2.95) : (spc.z * 1.35);
            float u = dx / max(wSide, 0.02);
            float hHill = spc.y * exp(-u * u * 1.65);
            hillSum += hHill;
            flowLift += hHill * 0.72;
        }
    }

    float surfaceY = ySwell + hillSum;
    float dWave = sp.y - surfaceY;

    float clawFoamMask = 0.0;
    float scoopSuppress = 0.0;
    float foamInnerCurl = 0.0;
    float sprayMask = 0.0;
    float sprayOut = 0.0;

    if (curlScale > 0.001) {
        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            vec4 spc = waveBreakerSpec(id, cellW, layerSeed, curlScale, bass, spLow);
            if (spc.w < 0.5) continue;

            float cx = spc.x;
            float S  = spc.z;
            float crestRoll = asymSwellY(cx, UK_PI * 2.0 / cellW, wavePhase * 0.42);
            float crestY = baseY + amp * swellLift * (0.38 + 0.62 * crestRoll) + spc.y;

            vec2 q = vec2(wx - cx, sp.y - crestY);
            if (abs(q.x) > S * 2.65 || q.y < -S * 1.65 || q.y > S * 1.55) continue;

            float h3 = hash11(id * 89.1 + layerSeed * 3.7);
            float curlExt = 0.14 * bass + 0.08 * h3;

            // A. Concave hollow breaking barrel scoop on right face (clean solid base beneath!)
            vec2 scoopC = vec2(0.56 * S, -0.47 * S);
            vec2 sq = q - scoopC;
            vec2 rsq = mat2(0.96, 0.28, -0.28, 0.96) * sq;
            vec2 scoopR = vec2(0.50 * S, 0.32 * S);
            float dScoop = (length(rsq / scoopR) - 1.0) * 0.40 * S;
            dWave = smax(dWave, -dScoop, 0.062 * S);

            // Crisp mask along the concave hollow underside so white foam stops cleanly at the lip!
            float nearHollowWall = smoothstep(0.14 * S, 0.04 * S, dScoop) * smoothstep(0.02 * S, -0.10 * S, q.y);
            scoopSuppress = max(scoopSuppress, nearHollowWall);

            // B. Sweeping overhanging curling crest arm emerging organically from the solid rising peak
            vec2 lip0 = vec2(-0.34 * S, -0.18 * S);
            vec2 lipC = vec2( 0.24 * S,  0.34 * S);
            vec2 lip1 = vec2((0.84 + curlExt) * S, (-0.04 - 0.12 * curlExt) * S);
            float dLip = sdQuadBranch(q, lip0, lipC, lip1, 0.25 * S, 0.075 * S);
            dWave = smin(dWave, dLip, 0.075 * S);

            // C. Plump, sculpted, curved Hokusai frothy foam head & short hooked dragon-claw talons!
            float dFoamHead = sdQuadBranch(q,
                vec2(-0.04 * S, 0.06 * S),
                vec2(0.42 * S, 0.30 * S),
                vec2((0.80 + curlExt * 0.6) * S, 0.05 * S),
                0.145 * S, 0.110 * S);

            float dC1 = sdQuadBranch(q,
                vec2(0.24 * S, 0.18 * S),
                vec2(0.56 * S, 0.36 * S),
                vec2(0.84 * S, 0.28 * S),
                0.088 * S, 0.024 * S);
            float dC2 = sdQuadBranch(q,
                vec2(0.56 * S, 0.14 * S),
                vec2(0.88 * S, 0.22 * S),
                vec2((1.10 + curlExt * 0.6) * S, 0.06 * S),
                0.085 * S, 0.022 * S);
            float dC3 = sdQuadBranch(q,
                lip1 - vec2(0.08 * S, -0.04 * S),
                lip1 + vec2(0.22 * S, -0.04 * S),
                lip1 + vec2(0.26 * S, -0.26 * S),
                0.082 * S, 0.020 * S);
            float dC4 = sdQuadBranch(q,
                lip1 - vec2(0.14 * S, 0.02 * S),
                lip1 + vec2(0.02 * S, -0.18 * S),
                lip1 + vec2(-0.10 * S, -0.32 * S),
                0.070 * S, 0.018 * S);
            float dC5 = sdQuadBranch(q,
                lip1 - vec2(0.02 * S, -0.02 * S),
                lip1 + vec2(0.24 * S, -0.14 * S),
                lip1 + vec2(0.38 * S, -0.20 * S),
                0.064 * S, 0.018 * S);

            float dClaws = smin(dFoamHead, min(min(dC1, dC2), min(dC3, min(dC4, dC5))), 0.036 * S);
            dWave = smin(dWave, dClaws, 0.032 * S);

            // Crisp frothy cream-white foam cap along the curling outer crest & sculpted talons!
            float clawCover = smoothstep(0.022 * S, -0.008 * S, dClaws);
            float scallopLip = 0.026 * S * sin(q.x / max(S, 0.01) * 18.0 + h3 * 6.0);
            float upperCrestFoam = smoothstep(0.012 * S, -0.012 * S, dLip + 0.042 * S + scallopLip)
                                 * smoothstep(-0.34 * S, 0.16 * S, q.x)
                                 * smoothstep(-0.18 * S, 0.04 * S, q.y)
                                 * (1.0 - nearHollowWall);
            clawFoamMask = max(clawFoamMask, max(clawCover, upperCrestFoam));

            // Delicate Hokusai carved indigo foam-curl strokes inside the billowy white crest head
            if (clawCover > 0.25) {
                float cStroke1 = smoothstep(0.0022 + px, px * 0.35, abs(sdQuadBranch(q,
                    vec2(0.38 * S, 0.14 * S), vec2(0.68 * S, 0.18 * S), vec2(0.92 * S, 0.05 * S), 0.002, 0.001)));
                float cStroke2 = smoothstep(0.0020 + px, px * 0.35, abs(sdQuadBranch(q,
                    vec2(0.56 * S, 0.02 * S), vec2(0.76 * S, -0.04 * S), vec2(0.86 * S, -0.18 * S), 0.002, 0.001)));
                foamInnerCurl = max(foamInnerCurl, max(cStroke1, cStroke2) * 0.72);
            }

            // Crisp varied airborne foam spray beads arcing gracefully ahead of the claws!
            float sprLift = 0.016 * treble * sin(audioT * 4.4 + id * 3.1);
            for (int si = 0; si < 9; si++) {
                float fsi = float(si);
                vec2 sh = hash21(id * 73.1 + fsi * 17.9 + layerSeed * 11.0);
                float arcT = fsi / 8.0;
                vec2 dropP = vec2(
                    (0.68 + 0.88 * arcT + (sh.x - 0.5) * 0.32) * S,
                    (0.36 - 0.66 * arcT * arcT + (sh.y - 0.5) * 0.28) * S + sprLift * (0.4 + sh.x)
                );
                float dropR = (0.0016 + 0.0034 * pow(sh.x, 1.45)) * (0.90 + 0.32 * treble + 0.14 * spHigh);
                vec2 dq = q - dropP;
                dq = vec2(dq.x * 0.88 + dq.y * 0.32, -dq.x * 0.32 + dq.y * 1.12);
                float dDrop = length(dq) - dropR;
                sprayMask = max(sprayMask, smoothstep(px * 1.25, -px * 0.8, dDrop));
                sprayOut  = max(sprayOut,  smoothstep(0.0015 + px, px * 0.3, abs(dDrop)));
            }
        }
    }

    if (sprayMask > 0.001 || sprayOut > 0.001) {
        if (!isOverlay) {
            vec3 spCol = mix(COL_FOAM, COL_SUMI, sprayOut * 0.86);
            col = mix(col, spCol, max(sprayMask, sprayOut * 0.82));
        } else {
            vec3 ovSp = vec3(0.92, 0.97, 1.0) * (0.88 + 0.32 * treble);
            ovCol = max(ovCol, ovSp * max(sprayMask, sprayOut));
        }
    }

    float mWave = smoothstep(px * 1.35, -px * 1.2, dWave);
    if (mWave <= 0.001) return;

    float depth = max(0.0, -dWave);

    // Seamless sweeping flow coordinate following rising wave peaks without kinks!
    float flowRefY = ySwell + flowLift;
    float flow = (flowRefY - sp.y) / max(amp * 1.55 + curlScale * 0.35, 0.032)
               + 0.10 * sin(wx * 8.0 + (flowRefY - sp.y) * 12.0 + layerSeed * 5.0);

    // Frothy scalloped foam fringe ONLY along upper water crest & sculpted claws (ZERO hollow underside smudge!)
    float foamScallop = 0.0062 * sin(wx * 40.0 + layerSeed * 11.0) + 0.0034 * sin(wx * 82.0 - 2.0);
    float crestBoost  = smoothstep(-0.10, 0.85, roll) + smoothstep(0.01, 0.08, hillSum) * 0.55;
    float foamThick   = (0.0095 + 0.0125 * crestBoost + 0.0065 * bass) + foamScallop;
    float topDepth    = surfaceY - sp.y;
    float topFoamMask = smoothstep(foamThick + px * 1.6, foamThick - px * 2.2, topDepth)
                      * smoothstep(-0.006, 0.002, topDepth) * (1.0 - scoopSuppress);
    float mFoam       = max(topFoamMask, clawFoamMask);
    // Razor-crisp hand-carved woodblock contour separating cream foam from Prussian-blue wave!
    float topFoamEdge = smoothstep(0.0026 + px, px * 0.35, abs(topDepth - foamThick))
                      * (1.0 - clawFoamMask) * (1.0 - scoopSuppress);
    float clawFoamEdge = smoothstep(0.28, 0.05, abs(clawFoamMask - 0.5)) * (1.0 - topFoamMask);
    float foamEdgeLine = max(topFoamEdge, clawFoamEdge * 0.82);

    // Authentic Edo Prussian-blue & midnight-indigo curving striation ribbons (fwidth AA!)
    float bandP = flow * stripeFreq;
    float fw = clamp(fwidth(bandP), 0.02, 0.65);
    float aaFade = 1.0 - smoothstep(0.32, 0.62, fw);
    float bandWave = sin(bandP * UK_PI);
    float lightBand = smoothstep(-0.12, 0.34, bandWave) * aaFade;
    float fineLine  = smoothstep(0.80 - fw * 0.25, 0.97, abs(cos(bandP * UK_PI * 0.5))) * aaFade;
    float highlightRib = smoothstep(0.74, 0.95, sin((bandP - 0.14) * UK_PI)) * aaFade;

    float troughDepth = clamp((baseY - sp.y + amp * 0.65 + hillSum * 0.35) / max(amp * 2.3 + curlScale * 0.5, 0.085), 0.0, 1.0);
    float keyblockW = 0.0028 + 0.0010 * (1.0 - parallax * 0.25);
    float outerKeyblock = smoothstep(keyblockW + px, px * 0.35, abs(dWave));

    float wGrain = (vnoise2(vec2(wx * 16.0, sp.y * 125.0)) - 0.5) * 0.032;

    if (!isOverlay) {
        vec3 midBlue = mix(COL_PRUSSIAN, COL_PRUSSIAN_LT, 0.26 + 0.58 * lightBand * (1.0 - troughDepth * 0.62));
        midBlue = mix(midBlue, vec3(0.50, 0.68, 0.80), highlightRib * 0.28 * (1.0 - troughDepth * 0.72));
        vec3 waveCol = mix(midBlue, COL_INDIGO_DEEP, smoothstep(0.22, 0.92, troughDepth) * 0.86);
        waveCol += wGrain * vec3(0.45, 0.65, 0.85);

        waveCol = mix(waveCol, COL_INDIGO_DEEP * 0.68, fineLine * 0.54 * (1.0 - mFoam));

        float foamShade = clamp(topDepth / max(foamThick, 0.004), 0.0, 1.0) * (1.0 - clawFoamMask * 0.75);
        vec3 foamCol = mix(COL_FOAM, vec3(0.84, 0.90, 0.93), foamShade * 0.24);
        foamCol = mix(foamCol, COL_PRUSSIAN, foamInnerCurl * 0.78);
        waveCol = mix(waveCol, foamCol, mFoam);

        waveCol = mix(waveCol, COL_SUMI, clamp(outerKeyblock * 0.94 + foamEdgeLine * 0.78, 0.0, 1.0));
        col = mix(col, waveCol, mWave);
    } else {
        // Layer 2 Overlay: ultra-crisp carved cyan-white keyblock outlines, delicate claw strokes & cobalt flow lines!
        float ovOuter   = outerKeyblock;
        float ovFoamRim = foamEdgeLine * 0.84 + foamInnerCurl * 0.88 + clawFoamMask * smoothstep(0.018, 0.0, depth) * 0.42;
        float ovRibs    = (fineLine * 0.78 + highlightRib * 0.42) * (1.0 - mFoam) * smoothstep(0.92, 0.08, troughDepth);

        vec3 ovWave = vec3(0.94, 0.98, 1.00) * ovOuter
                    + vec3(0.68, 0.93, 1.00) * clamp(ovFoamRim, 0.0, 1.0) * 0.90
                    + vec3(0.20, 0.56, 0.98) * ovRibs * 0.82;

        ovCol = mix(ovCol, ovWave, mWave);
    }
}

// --- Drifting Foreground Pink Sakura Petals (Single-Cell Fast Hash Grid!) ---

void addSakuraPetals(inout vec3 col, inout vec3 ovCol, vec2 sp, float scrollX, float audioT, float treble, float spAir, float px, bool isOverlay) {
    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float cell = (layer == 0) ? 0.28 : 0.36;
        vec2 wind = vec2(-scrollX * (1.08 + 0.18 * fl) - audioT * (0.14 + 0.06 * fl),
                         audioT * (0.055 + 0.025 * fl) + 0.018 * sin(u_time * 1.4 + fl * 2.0));
        vec2 p = sp + wind;
        vec2 id = floor(p / cell);
        vec2 f = fract(p / cell);

        float spawn = hash12(id * 19.3 + fl * 41.7);
        if (spawn < 0.66) continue;

        vec2 h = hash22(id * 37.1 + vec2(7.3, 13.9) + fl * 17.0);
        vec2 jitter = 0.24 + 0.52 * h;
        float swayX = 0.045 * sin(audioT * 2.1 + h.x * 12.0 + treble * 2.0);
        float swayY = 0.038 * cos(audioT * 1.7 + h.y * 10.0);
        vec2 q = (f - (jitter + vec2(swayX, swayY))) * cell;

        float pSize = (layer == 0 ? 0.0128 : 0.0165) * (0.82 + 0.36 * h.y) * (1.0 + 0.16 * treble + 0.10 * spAir);
        if (abs(q.x) > pSize * 1.45 || abs(q.y) > pSize * 1.45) continue;

        float rot = audioT * (1.1 + 0.9 * h.x + 0.6 * treble) + h.y * 6.283;
        float cr = cos(rot), sr = sin(rot);
        vec2 rq = mat2(cr, -sr, sr, cr) * q;
        float tumble = 0.52 + 0.48 * abs(cos(audioT * 1.6 + h.x * 9.0));
        rq /= vec2(pSize * tumble, pSize);

        float ty = clamp((rq.y + 0.95) / 1.90, 0.0, 1.0);
        float halfW = 0.72 * sin(pow(ty, 0.72) * UK_PI);
        float notch = 0.24 * exp(-pow(rq.x * 5.2, 2.0)) * smoothstep(0.55, 1.0, ty);
        float dPet = max(abs(rq.x) - halfW, max(rq.y - (0.95 - notch), -0.95 - rq.y));
        float e = px / (pSize * max(tumble, 0.35));
        float mPet = smoothstep(e * 1.3, -e * 0.9, dPet);
        if (mPet <= 0.001) continue;

        float petRim = smoothstep(0.11 + e, e * 0.3, abs(dPet));
        vec3 baseRose = vec3(0.920, 0.485, 0.595);
        vec3 tipBlush = vec3(0.990, 0.805, 0.850);
        vec3 pCol = mix(baseRose, tipBlush, smoothstep(0.05, 0.85, ty));

        if (!isOverlay) {
            pCol = mix(pCol, vec3(0.60, 0.22, 0.32), petRim * 0.45);
            col = mix(col, pCol, mPet * 0.94);
        } else {
            vec3 ovPet = mix(vec3(1.0, 0.52, 0.68), vec3(1.0, 0.82, 0.88), ty) * (0.95 + 0.25 * treble);
            ovCol = max(ovCol, ovPet * mPet);
        }
    }
}

// --- Carved Vermilion Artist Seal Stamp (Rakkan 落款) ---

vec2 evalWoodblockSeal(vec2 sp, float halfW, float px) {
    vec2 center = vec2(halfW - 0.095, 0.362);
    vec2 hSize  = vec2(0.022, 0.032);
    vec2 q = sp - center;
    if (abs(q.x) > hSize.x + 0.008 || abs(q.y) > hSize.y + 0.008) return vec2(0.0);

    float wob = (vnoise2(q * 210.0 + vec2(4.1, 7.8)) - 0.5) * 0.0012;
    float dOuter = sdBox(q, hSize) + wob;
    float mOuter = smoothstep(px * 1.2, -px * 0.8, dOuter);
    if (mOuter <= 0.001) return vec2(0.0);

    vec2 u = q / (hSize - vec2(0.0038, 0.0040));
    float carve = 0.0;
    float sw = 0.120;

    if (u.y > 0.06 && u.y < 0.88 && abs(u.x) < 0.84) {
        float bar1 = smoothstep(sw, sw * 0.35, abs(u.y - 0.68)) * step(abs(u.x), 0.68);
        float bar2 = smoothstep(sw, sw * 0.35, abs(u.y - 0.34)) * step(abs(u.x), 0.58);
        float stem = smoothstep(sw, sw * 0.35, abs(u.x)) * step(0.14, u.y) * step(u.y, 0.82);
        float dropL = smoothstep(sw, sw * 0.35, abs(u.x + 0.58)) * step(0.18, u.y) * step(u.y, 0.68);
        float dropR = smoothstep(sw, sw * 0.35, abs(u.x - 0.58)) * step(0.18, u.y) * step(u.y, 0.68);
        carve = max(carve, max(max(bar1, bar2), max(stem, max(dropL, dropR))));
    }
    if (u.y < -0.06 && u.y > -0.88 && abs(u.x) < 0.84) {
        float w1 = smoothstep(sw, sw * 0.35, abs(u.y + 0.24 - 0.09 * sin(u.x * 5.0))) * step(abs(u.x), 0.72);
        float w2 = smoothstep(sw, sw * 0.35, abs(u.y + 0.56 - 0.09 * sin(u.x * 5.0 + 1.4))) * step(abs(u.x), 0.72);
        float v1 = smoothstep(sw, sw * 0.35, abs(u.x + 0.34)) * step(-0.78, u.y) * step(u.y, -0.14);
        float v2 = smoothstep(sw, sw * 0.35, abs(u.x - 0.34)) * step(-0.78, u.y) * step(u.y, -0.14);
        carve = max(carve, max(max(w1, w2), max(v1, v2)));
    }

    float pasteTex = 0.84 + 0.16 * smoothstep(0.18, 0.72, vnoise2(q * 320.0 + vec2(9.2, 3.4)));
    float redMask = mOuter * (1.0 - carve * 0.82) * pasteTex;
    return vec2(mOuter, clamp(redMask, 0.0, 1.0));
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

    // Constant-indexed audio bands (OpenGL 4.1 Core compliant)
    float bass = clamp(u_bass, 0.0, 1.2);
    float mid  = clamp(u_mid, 0.0, 1.2);
    float treb = clamp(u_treble, 0.0, 1.2);
    float drum = clamp(u_drum, 0.0, 1.2);
    float spLow  = u_spectrum[2];
    float spMid  = u_spectrum[8];
    float spHigh = u_spectrum[14];
    float spAir  = u_spectrum[20];

    // Smooth continuous left-to-right parallax scroll
    float scrollX = u_time * 0.065 + u_audioTime * 0.045;

    float frameHalfY = 0.442;
    float frameHalfX = halfW - 0.044;
    float borderWob = (vnoise2(vec2(sp.x * 22.0, sp.y * 22.0)) - 0.5) * 0.00055;
    float dFrame = sdBox(sp, vec2(frameHalfX, frameHalfY)) + borderWob;
    bool insidePrint = (dFrame <= px * 2.0);

    vec3 paperCol = isOverlay ? vec3(0.0) : evalWashiPaper(sp, scrollX);
    vec3 col = paperCol;
    vec3 ovCol = vec3(0.0);

    if (insidePrint) {
        // -----------------------------------------------------------------
        // 1. BOKASHI TWILIGHT SKY & DISTANT HORIZON SEA BASE
        // -----------------------------------------------------------------
        float horizonY = -0.056;
        if (!isOverlay) {
            if (sp.y >= horizonY - 0.015) {
                col = evalBokashiSky(sp, scrollX, mid, spMid, paperCol);
            } else {
                float seaD = clamp((horizonY - sp.y) / 0.24, 0.0, 1.0);
                vec3 seaBase = mix(mix(paperCol, COL_SEA_MIST, 0.52), COL_PRUSSIAN_LT, smoothstep(0.0, 0.45, seaD));
                seaBase = mix(seaBase, COL_PRUSSIAN, smoothstep(0.35, 0.95, seaD));
                float farRip = sin((sp.y * 165.0) + sin((sp.x + scrollX * 0.62) * 8.0) * 1.1);
                float ripLine = smoothstep(0.75, 0.96, farRip) * smoothstep(0.02, 0.16, seaD) * 0.16;
                col = mix(seaBase, COL_INDIGO_DEEP, ripLine);
            }
        }

        // -----------------------------------------------------------------
        // 2. FAR SKY: RADIANT VERMILION SUN, CLOUDS, MT. FUJI & FAR HEADLANDS
        // -----------------------------------------------------------------
        addVermilionSun(col, ovCol, sp, scrollX, drum, mid, px, isOverlay);
        addWoodblockClouds(col, ovCol, sp, scrollX, mid, px, isOverlay);
        addMountFuji(col, ovCol, sp, scrollX, mid, px, paperCol, isOverlay);
        addFarHeadlands(col, ovCol, sp, scrollX, px, paperCol, isOverlay);

        // -----------------------------------------------------------------
        // 3. GLIDING RED-CROWNED CRANES (Tancho-zuru)
        // -----------------------------------------------------------------
        addRedCrownedCranes(col, ovCol, sp, scrollX, u_audioTime, mid, px, isOverlay);

        // -----------------------------------------------------------------
        // 4. DISTANT HORIZON SEA SWELL BAND (0.68x — behind midground islets)
        // -----------------------------------------------------------------
        if (sp.y < -0.052 && sp.y > -0.24) {
            float dSeaX = sp.x + scrollX * 0.68;
            float hBand = smoothstep(-0.052, -0.095, sp.y);
            float hLine = smoothstep(0.0022 + px, px * 0.35, abs(sp.y - horizonY));
            if (!isOverlay) {
                col = mix(col, COL_PRUSSIAN, hLine * 0.48);
                float rip = smoothstep(0.78, 0.96, sin(sp.y * 140.0 + sin(dSeaX * 11.0 + u_audioTime * 0.7) * 1.4));
                col = mix(col, COL_FOAM, rip * hBand * 0.24);
            } else {
                ovCol = max(ovCol, vec3(0.30, 0.56, 0.84) * hLine * 0.42);
            }
        }

        // -----------------------------------------------------------------
        // 5. MIDGROUND COASTAL ISLETS & MOTIFS (0.78x — 6 Hashed Motifs!)
        // -----------------------------------------------------------------
        if (sp.y > -0.29 && sp.y < 0.25) {
            float midWX = sp.x + scrollX * 0.78;
            float mCid = floor(midWX / UK_MID_CHUNK);
            float pineSway = sin(u_time * 1.15 + midWX * 0.8) * 0.0042 * (1.0 + 0.85 * bass);

            for (int co = -1; co <= 1; co++) {
                float cid = mCid + float(co);
                int motif = coastalMotifForChunk(cid);
                float c0 = cid * UK_MID_CHUNK;
                vec2 ch = hash21(cid * 43.1 + 9.7);
                float ch3 = hash11(cid * 79.3 + 2.3);

                if (motif == 0) {
                    // Vermilion Floating Torii Gate standing in calm reflective bay!
                    float tx = c0 + 0.40 + (ch.x - 0.5) * 0.12;
                    float ty = -0.148 + (ch.y - 0.5) * 0.008;
                    float tScale = 1.06 + 0.10 * ch3;
                    evalFloatingTorii(vec2(midWX - tx, sp.y - ty), tScale, u_audioTime, treb, drum, px, col, ovCol, isOverlay);

                    float bx = c0 + 0.86 + sin(u_time * 0.22 + cid) * 0.025;
                    float by = -0.128 + (ch.y - 0.5) * 0.014;
                    float bob = sin(u_time * 1.6 + cid * 2.1) * 0.0030 * (1.0 + 0.8 * bass);
                    float tilt = cos(u_time * 1.2 + cid) * 0.024 * (1.0 + 0.7 * bass);
                    evalWasenBoat(vec2(midWX - bx, sp.y - by), -1.0, 0.58, bob, tilt, u_audioTime, px, col, ovCol, isOverlay);
                } else if (motif == 1) {
                    // Pine-crowned craggy twin sea stacks (Meoto-iwa) + distant sailboat
                    float sx = c0 + 0.48 + (ch.x - 0.5) * 0.14;
                    float sy = -0.168 + (ch.y - 0.5) * 0.010;
                    evalSeaStack(vec2(midWX - sx, sp.y - sy), 0.98 + 0.12 * ch3, cid + 1.0, true, pineSway, px, col, ovCol, isOverlay);

                    float bx = c0 + 0.92 + sin(u_time * 0.19 + cid) * 0.022;
                    float by = -0.118;
                    float bob = sin(u_time * 1.5 + cid) * 0.0028 * (1.0 + 0.7 * bass);
                    float tilt = cos(u_time * 1.1 + cid) * 0.022 * (1.0 + 0.6 * bass);
                    evalWasenBoat(vec2(midWX - bx, sp.y - by), 1.0, 0.52, bob, tilt, u_audioTime, px, col, ovCol, isOverlay);
                } else if (motif == 2) {
                    // Coastal Cliff Lantern Shrine (Hokora + Stone Stairs + Glowing Toro + Pine)
                    float lx = c0 + 0.46 + (ch.x - 0.5) * 0.10;
                    float ly = -0.168 + (ch.y - 0.5) * 0.010;
                    evalLanternShrine(vec2(midWX - lx, sp.y - ly), 1.04 + 0.08 * ch3, cid + 3.0, drum, mid, pineSway, px, col, ovCol, isOverlay);

                    float bx = c0 + 0.94 + sin(u_time * 0.21 + cid) * 0.022;
                    float bob = sin(u_time * 1.5 + cid) * 0.0028 * (1.0 + 0.7 * bass);
                    float tilt = cos(u_time * 1.1 + cid) * 0.020 * (1.0 + 0.6 * bass);
                    evalWasenBoat(vec2(midWX - bx, sp.y - (-0.120)), -1.0, 0.50, bob, tilt, u_audioTime, px, col, ovCol, isOverlay);
                } else if (motif == 3) {
                    // Hero Wooden Edo Sailboat (Wasen) with ribbed square sail + pine islet
                    float bx = c0 + 0.56 + sin(u_time * 0.25 + cid) * 0.030;
                    float by = -0.148 + (ch.y - 0.5) * 0.014;
                    float bob = sin(u_time * 1.65 + cid * 1.7) * 0.0038 * (1.0 + 0.9 * bass);
                    float tilt = cos(u_time * 1.25 + cid * 2.3) * 0.028 * (1.0 + 0.8 * bass);
                    evalWasenBoat(vec2(midWX - bx, sp.y - by), 1.0, 0.86 + 0.10 * ch3, bob, tilt, u_audioTime, px, col, ovCol, isOverlay);

                    float ix = c0 + 0.18;
                    evalSeaStack(vec2(midWX - ix, sp.y - (-0.156)), 0.68, cid + 7.0, false, pineSway, px, col, ovCol, isOverlay);
                } else if (motif == 4) {
                    // Sculpted Coastal Sea Arch + companion sailing boat
                    float ax = c0 + 0.16 + (ch.x - 0.5) * 0.10;
                    float ay = -0.168 + (ch.y - 0.5) * 0.010;
                    evalSeaArch(vec2(midWX - ax, sp.y - ay), 0.96 + 0.10 * ch3, cid + 5.0, pineSway, px, col, ovCol, isOverlay);

                    float bx = c0 + 0.72 + sin(u_time * 0.23 + cid) * 0.024;
                    float bob = sin(u_time * 1.55 + cid) * 0.0030 * (1.0 + 0.75 * bass);
                    float tilt = cos(u_time * 1.15 + cid) * 0.024 * (1.0 + 0.7 * bass);
                    evalWasenBoat(vec2(midWX - bx, sp.y - (-0.132)), -1.0, 0.66, bob, tilt, u_audioTime, px, col, ovCol, isOverlay);
                } else {
                    // Open Fishing Bay with twin staggered sailboats
                    float b1x = c0 + 0.34 + sin(u_time * 0.21 + cid) * 0.025;
                    float bob1 = sin(u_time * 1.5 + cid) * 0.0032 * (1.0 + 0.8 * bass);
                    float tilt1 = cos(u_time * 1.15 + cid) * 0.024 * (1.0 + 0.7 * bass);
                    evalWasenBoat(vec2(midWX - b1x, sp.y - (-0.138)), 1.0, 0.74, bob1, tilt1, u_audioTime, px, col, ovCol, isOverlay);

                    float b2x = c0 + 0.74 + sin(u_time * 0.24 + cid + 2.0) * 0.020;
                    float bob2 = sin(u_time * 1.7 + cid + 1.5) * 0.0026 * (1.0 + 0.7 * bass);
                    evalWasenBoat(vec2(midWX - b2x, sp.y - (-0.116)), -1.0, 0.50, bob2, -tilt1 * 0.8, u_audioTime, px, col, ovCol, isOverlay);
                }
            }
        }

        // -----------------------------------------------------------------
        // 6. LAYERED CURLING WOODBLOCK OCEAN WAVES (0.86x, 0.93x & 1.00x)
        // -----------------------------------------------------------------
        // Layer A: Mid-Bay Clean Sculpted Swells lapping cleanly around submerged islet bases (0.86x)
        addWoodblockWaveLayer(
            col, ovCol, sp, scrollX,
            0.86, -0.218, 0.022, 0.54,
            1.7, 0.0, 3.2,
            bass, treb, spLow, spHigh, u_audioTime, px, isOverlay
        );

        // Layer B: Mid-Foreground Rolling Breakers with sculpted curling crests (0.93x)
        addWoodblockWaveLayer(
            col, ovCol, sp, scrollX,
            0.93, -0.292, 0.036, 0.98,
            4.3, 0.056, 3.8,
            bass, treb, spLow, spHigh, u_audioTime, px, isOverlay
        );

        // Layer C: Hero Foreground Hokusai Great Wave Curling Swells (1.00x)
        addWoodblockWaveLayer(
            col, ovCol, sp, scrollX,
            1.00, -0.378, 0.044, 1.18,
            8.9, 0.098, 4.4,
            bass, treb, spLow, spHigh, u_audioTime, px, isOverlay
        );

        // -----------------------------------------------------------------
        // 7. DRIFTING PINK SAKURA PETALS ACROSS THE FOREGROUND WIND
        // -----------------------------------------------------------------
        addSakuraPetals(col, ovCol, sp, scrollX, u_audioTime, treb, spAir, px, isOverlay);
    }

    // -----------------------------------------------------------------
    // 8. TRADITIONAL WOODBLOCK PRINT BORDER & CARVED VERMILION SEAL
    // -----------------------------------------------------------------
    if (!isOverlay) {
        float mInside = smoothstep(px * 1.2, -px * 1.0, dFrame);
        col = mix(paperCol, col, mInside);
    } else {
        float mInside = smoothstep(px * 1.2, -px * 1.0, dFrame);
        ovCol *= mInside;
    }

    float borderLine = smoothstep(0.0022 + px, px * 0.35, abs(dFrame));
    float outerHair  = smoothstep(0.0010 + px, px * 0.25, abs(dFrame - 0.0085)) * 0.32;
    float frameInk = max(borderLine * 0.90, outerHair);

    if (!isOverlay) {
        col = mix(col, COL_SUMI, frameInk);
    } else {
        ovCol = max(ovCol, vec3(0.42, 0.68, 0.94) * borderLine * 0.55);
    }

    vec2 seal = evalWoodblockSeal(sp, halfW, px);
    if (seal.x > 0.001 || seal.y > 0.001) {
        vec3 sealRed = COL_VERMILION + vec3(0.12, 0.04, 0.02) * drum;
        if (!isOverlay) {
            col = mix(col, mix(COL_FOAM, col, 0.25), seal.x * (1.0 - seal.y) * 0.85);
            col = mix(col, sealRed, seal.y * 0.94);
        } else {
            vec3 ovSeal = vec3(1.0, 0.26, 0.16) * (0.90 + 0.25 * drum);
            ovCol = max(ovCol, ovSeal * seal.y);
        }
    }

    return clamp(isOverlay ? ovCol : col, 0.0, 1.0);
}
