// Alpine Viaduct Train — Mid-Century Gouache Alpine Railway Landscape
// Infinite multi-plane parallax scroll across twilight alpenglow mountains,
// glassy glacial fjord reflections, soaring multi-arch stone viaducts,
// glowing Swiss alpine villages & chapel spires, granite cliffside tunnel
// galleries, waterfall ravines, snowy meadows, and a hero miniature vintage
// steam train trailing billowing gouache steam puffs beneath dark spruce boughs.

const float AV_PI   = 3.14159265;
const float LAKE_Y  = -0.215;
const float TRACK_Y = -0.065;
const float CHUNK_W = 1.32;

// --- Fast Trig-Free Hash & Value Noise (OpenGL 4.1 Core safe) ---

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
    float v = 0.65 * vnoise2(p);
    v += 0.35 * vnoise2(p * 2.07 + vec2(13.7, 7.1));
    return v;
}

float triWave(float x) {
    return abs(fract(x) * 2.0 - 1.0) * 2.0 - 1.0;
}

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

int sceneArchetype(float cid) {
    float m = mod(cid, 5.0);
    if (m < 0.0) m += 5.0;
    return int(floor(m + 0.1));
}

// --- Plane 1: Twilight Alpine Sky, Alpenglow Horizon, Stars, Flowing Silk Aurora & Moon ---

vec3 evalSkyGradient(float y, float skyX, float bass, float mid) {
    vec3 colHorizon = vec3(0.99, 0.78, 0.52) + vec3(0.03, 0.02, 0.01) * bass;
    vec3 colPeach   = vec3(0.92, 0.57, 0.45);
    vec3 colRose    = vec3(0.55, 0.35, 0.49);
    vec3 colCobalt  = vec3(0.14, 0.25, 0.44);
    vec3 colZenith  = vec3(0.045, 0.092, 0.205);

    vec3 col = colHorizon;
    col = mix(col, colPeach,  smoothstep(-0.14, -0.02, y));
    col = mix(col, colRose,   smoothstep(-0.02, 0.11, y));
    col = mix(col, colCobalt, smoothstep(0.10, 0.27, y));
    col = mix(col, colZenith, smoothstep(0.24, 0.49, y));

    float glowWave = 0.5 + 0.5 * sin(skyX * 1.45 - 0.6);
    float horizonGlow = exp(-pow((y + 0.065) / 0.14, 2.0)) * (0.14 + 0.11 * glowWave + 0.06 * mid);
    col += vec3(1.00, 0.69, 0.38) * horizonGlow;
    return col;
}

vec3 evalSkyDecor(vec2 sp, float skyX, float px, float mid, float treb, float spMid, float spAir, bool isOverlay) {
    vec3 acc = vec3(0.0);
    if (sp.y < 0.05) return acc;

    // 1. Sleek Continuous Shimmering Alpine Aurora / Twilight Sky Ribbon (u_mid)
    if (sp.y > 0.11 && sp.y < 0.48) {
        float drift = u_audioTime * 0.10;
        float ribY1 = 0.278 + 0.042 * sin(skyX * 1.90 + drift) + 0.016 * sin(skyX * 4.0 - drift * 0.7);
        float dy1 = sp.y - ribY1;
        // Sleek glowing lower silk edge rising smoothly into soft vertical curtain
        float core1    = exp(-pow(dy1 / 0.012, 2.0));
        float curtain1 = exp(-pow(max(dy1, 0.0) / (0.058 + 0.016 * mid), 1.55)) * smoothstep(-0.014, 0.006, dy1);
        float fineRays = 0.80 + 0.20 * sin(skyX * 52.0 + dy1 * 16.0 + u_audioTime * 0.90);
        float foldMod  = 0.72 + 0.28 * sin(skyX * 2.6 + 0.8 + drift * 0.6);
        float fadeTop  = smoothstep(0.49, 0.35, sp.y) * smoothstep(0.11, 0.20, sp.y);
        float r1 = (curtain1 * 0.85 + core1 * 0.42) * fineRays * foldMod * fadeTop * (0.18 + 0.20 * mid + 0.09 * spMid);

        // Intertwined upper twilight ribbon thread
        float ribY2 = ribY1 + 0.044 + 0.020 * cos(skyX * 2.5 - drift * 1.0);
        float dy2 = sp.y - ribY2;
        float curtain2 = exp(-pow(max(dy2, 0.0) / 0.040, 1.55)) * smoothstep(-0.010, 0.005, dy2);
        float r2 = curtain2 * fineRays * (0.68 + 0.32 * cos(skyX * 2.2 - 0.5)) * fadeTop * (0.11 + 0.13 * mid);

        vec3 aqua = vec3(0.36, 0.86, 0.82);
        vec3 rose = vec3(0.86, 0.58, 0.76);
        vec3 tint1 = mix(aqua, rose, smoothstep(0.0, 0.062, dy1));
        vec3 tint2 = mix(rose, vec3(0.96, 0.78, 0.64), 0.35);

        if (isOverlay) {
            vec3 ovRibbon = mix(vec3(0.44, 0.86, 0.98), vec3(0.82, 0.95, 1.00), smoothstep(0.0, 0.035, dy1));
            acc += ovRibbon * (r1 * 0.92 + r2 * 0.72);
        } else {
            acc += tint1 * r1 + tint2 * r2;
        }
    }

    // 2. Subtle Mid-Century Gouache Twilight Horizon Wisps (Normal mode)
    if (!isOverlay && sp.y > 0.07 && sp.y < 0.29) {
        float c1y = 0.145 + 0.012 * sin(skyX * 2.1 + 0.4);
        float c1n = fbm2(vec2(skyX * 3.4 - u_time * 0.007, sp.y * 22.0));
        float c1 = exp(-pow((sp.y - c1y) / 0.017, 2.0)) * smoothstep(0.44, 0.78, c1n);
        vec3 cloudCol = mix(vec3(0.98, 0.70, 0.54), vec3(0.48, 0.36, 0.58), smoothstep(c1y - 0.010, c1y + 0.014, sp.y));
        acc += (cloudCol - vec3(0.24, 0.24, 0.38)) * c1 * 0.22;
    }

    // 3. Crisp Mid-Century Ivory Crescent Moon
    if (sp.y > 0.28 && sp.y < 0.46) {
        float moonCell = 3.20;
        float midId = floor((skyX + 0.95) / moonCell);
        float mx = (midId + 0.42) * moonCell - 0.95;
        float my = 0.385 + 0.025 * (hash11(midId * 19.3) - 0.5);
        vec2 mq = vec2(skyX - mx, sp.y - my);
        if (length(mq) < 0.085) {
            float dMain = length(mq) - 0.021;
            float dCut  = length(mq - vec2(0.0092, 0.0052)) - 0.0195;
            float crescent = smoothstep(px * 1.4, -px * 0.8, dMain) * smoothstep(-px * 0.8, px * 1.4, dCut);
            float halo = exp(-dot(mq, mq) * 560.0) * (isOverlay ? 0.14 : 0.16);
            vec3 moonCol = isOverlay ? vec3(0.84, 0.96, 1.00) : vec3(1.00, 0.95, 0.82);
            acc += moonCol * (crescent * 0.96 + halo);
        }
    }

    // 4. Crisp Twinkling Alpine Stars (u_treble)
    if (sp.y > 0.12) {
        float skyFade = smoothstep(0.12, 0.28, sp.y);
        float cellScale = 27.0;
        vec2 g = vec2(skyX, sp.y) * cellScale;
        vec2 id = floor(g);
        vec2 f = fract(g) - 0.5;
        float h1 = hash12(id + vec2(17.1, 31.7));
        if (h1 > 0.64) {
            vec2 jitter = (vec2(hash12(id + 3.1), hash12(id + 9.7)) - 0.5) * 0.68;
            vec2 d = f - jitter;
            float r = length(d);
            float tw = 0.56 + 0.44 * sin(u_time * (2.2 + 3.2 * h1) + h1 * 47.0);
            float boost = 0.70 + 0.55 * treb + 0.35 * spAir;
            float core = smoothstep(0.078, 0.014, r);
            float sparkle = 0.0;
            if (h1 > 0.90) {
                float crossX = exp(-abs(d.y) * 58.0) * exp(-abs(d.x) * 10.5);
                float crossY = exp(-abs(d.x) * 58.0) * exp(-abs(d.y) * 10.5);
                sparkle = (crossX + crossY) * 0.54 * (0.65 + 0.55 * tw * boost);
            }
            float starInt = (core * (0.52 + 0.48 * tw) + sparkle) * skyFade * boost;
            vec3 starTint = mix(vec3(0.84, 0.93, 1.00), vec3(1.00, 0.93, 0.78), hash12(id + 51.3));
            if (isOverlay) starTint = vec3(0.78, 0.94, 1.00);
            acc += starTint * starInt * (isOverlay ? 0.80 : 0.72);
        }
    }

    return acc;
}

// --- Plane 2A & 2B: Faceted Mid-Century Gouache Snow-Capped Alpine Peaks ---

struct AlpinePeak {
    float cx;
    float baseY;
    float height;
    float wL;
    float wR;
    float shoulderL;
    float shoulderR;
    float spineLean;
    float seed;
    float snowFrac;
};

AlpinePeak makeAlpinePeak(float id, float cellW, bool isFar) {
    AlpinePeak pk;
    vec2 h = hash21(id * 21.37 + (isFar ? 4.1 : 19.7));
    float h3 = hash11(id * 53.19 + (isFar ? 8.3 : 2.9));
    float h4 = hash11(id * 79.41 + (isFar ? 1.7 : 11.4));

    pk.seed = id * 1.73 + (isFar ? 2.5 : 14.2);
    pk.cx = (id + 0.28 + 0.44 * h.x) * cellW;
    if (isFar) {
        pk.baseY = LAKE_Y - 0.02;
        float hero = (h.y > 0.36) ? 1.0 : 0.74;
        pk.height = 0.35 + 0.23 * pow(h.y, 0.74) * hero;
        pk.wL = 0.35 + 0.14 * h3;
        pk.wR = 0.37 + 0.14 * h4;
        pk.shoulderL = 0.38 + 0.20 * h4;
        pk.shoulderR = 0.40 + 0.18 * h3;
        pk.spineLean = (h3 - 0.48) * 0.24;
        pk.snowFrac = 0.50 + 0.16 * h.y;
    } else {
        pk.baseY = LAKE_Y - 0.025;
        float tall = (h.y > 0.58) ? 1.0 : 0.64;
        pk.height = 0.19 + 0.18 * h.y * tall;
        pk.wL = 0.30 + 0.13 * h3;
        pk.wR = 0.31 + 0.13 * h4;
        pk.shoulderL = 0.42 + 0.20 * h3;
        pk.shoulderR = 0.40 + 0.22 * h4;
        pk.spineLean = (h4 - 0.50) * 0.20;
        pk.snowFrac = 0.28 + 0.22 * h.y;
    }
    return pk;
}

float alpineRidgeY(float wx, AlpinePeak pk) {
    float dx = wx - pk.cx;
    float wSide = (dx < 0.0) ? pk.wL : pk.wR;
    float u = abs(dx) / max(wSide, 0.02);
    if (u >= 1.14) return pk.baseY - 0.15;

    float shPos = (dx < 0.0) ? pk.shoulderL : pk.shoulderR;
    float upperSlope = 1.0 - u * 1.10;
    float lowerSlope = (1.0 - shPos * 0.90) * (1.0 - (u - shPos) / max(1.10 - shPos, 0.15));
    float body = (u < shPos) ? upperSlope : max(lowerSlope, 0.0);

    float subU = (dx < 0.0) ? abs(u - 0.54) : abs(u - 0.56);
    float subPeak = max(0.0, 1.0 - subU * 4.2) * 0.16 * hash11(pk.seed * 7.3 + (dx < 0.0 ? 1.0 : 2.0));

    float crag = triWave(wx * (4.8 / max(wSide, 0.18)) + pk.seed * 3.1) * 0.036
               + triWave(wx * (10.5 / max(wSide, 0.18)) + pk.seed * 9.7) * 0.015;
    crag *= smoothstep(0.03, 0.18, u) * (1.0 - smoothstep(0.86, 1.10, u));

    float h = pk.height * max(0.0, body + subPeak + crag);
    return pk.baseY + h;
}

float stylizedPineCanopyLine(float x, float freq, float seed) {
    float cid = floor(x * freq + seed * 3.7);
    float f = fract(x * freq + seed * 3.7) - 0.5;
    float h = hash11(cid * 17.3 + seed * 11.1);
    float treePeak = max(0.0, 1.0 - abs(f) * (2.2 + 0.8 * h)) * (0.45 + 0.55 * h);
    float cid2 = floor(x * freq * 0.72 + seed * 8.1 + 0.37);
    float f2 = fract(x * freq * 0.72 + seed * 8.1 + 0.37) - 0.5;
    float h2 = hash11(cid2 * 29.1 + seed * 5.3);
    float treePeak2 = max(0.0, 1.0 - abs(f2) * 2.1) * (0.35 + 0.65 * h2);
    return max(treePeak, treePeak2 * 0.92);
}

vec4 evalAlpinePeak(vec2 wp, AlpinePeak pk, float px, bool isFar, float mid, float bass, bool isOverlay, bool isRefl) {
    float dx = wp.x - pk.cx;
    float wSide = (dx < 0.0) ? pk.wL : pk.wR;
    if (abs(dx) > wSide * 1.12) return vec4(0.0);
    if (wp.y > pk.baseY + pk.height * 1.18 || wp.y < pk.baseY - 0.02) return vec4(0.0);

    float topY = alpineRidgeY(wp.x, pk);
    float depth = topY - wp.y;
    float aa = isRefl ? px * 3.5 : px * 1.5;
    float mask = smoothstep(-aa, aa, depth);
    if (mask <= 0.001) return vec4(0.0);

    float normD = clamp(depth / max(pk.height, 0.08), 0.0, 1.2);
    float spineKink = triWave(normD * 1.55 + pk.seed * 0.7) * 0.026 * smoothstep(0.0, 0.22, normD);
    float spineX = pk.cx + pk.spineLean * depth + spineKink;
    float relSpine = wp.x - spineX;

    float facetFoldR1 = relSpine - (0.028 + 0.26 * depth) + triWave(normD * 2.1 + pk.seed) * 0.012;
    float facetFoldR2 = relSpine - (0.075 + 0.56 * depth);
    float facetFoldL1 = relSpine + (0.030 + 0.28 * depth) - triWave(normD * 1.9 + pk.seed * 1.7) * 0.012;

    if (isOverlay) {
        float rimW = isFar ? 0.0023 : 0.0026;
        float ridgeLine = 0.0;
        if (depth < 0.028) {
            float slope = (alpineRidgeY(wp.x + 0.002, pk) - topY) / 0.002;
            float perpD = depth / sqrt(1.0 + slope * slope);
            ridgeLine = smoothstep(rimW + px * 1.4, px * 0.35, abs(perpD - rimW * 0.42)) * mask;
        }
        float spineLine = smoothstep(0.0019 + px * 1.2, px * 0.25, abs(relSpine))
                        * smoothstep(0.84, 0.06, normD) * mask * 0.62;
        float subLine   = smoothstep(0.0015 + px * 1.1, px * 0.25, min(abs(facetFoldR1), abs(facetFoldL1)))
                        * smoothstep(0.68, 0.14, normD) * mask * 0.30;
        float glow = max(ridgeLine, max(spineLine, subLine));
        vec3 moonCol = isFar ? vec3(0.66, 0.90, 1.00) : vec3(0.46, 0.82, 0.96);
        if (relSpine > 0.0) {
            moonCol = mix(moonCol, vec3(0.98, 0.84, 0.68), ridgeLine * 0.38);
        }
        return vec4(moonCol * glow * (0.88 + 0.22 * mid), mask);
    }

    float sunFace   = smoothstep(-px * 2.0, px * 2.0, relSpine);
    float subFacetR = smoothstep(-px * 2.0, px * 2.0, facetFoldR1);
    float farFacetR = smoothstep(-px * 2.0, px * 2.0, facetFoldR2);
    float subFacetL = smoothstep(-px * 2.0, px * 2.0, -facetFoldL1);

    float heightT = clamp((wp.y - pk.baseY) / max(pk.height, 0.08), 0.0, 1.0);
    float snowWave = triWave(wp.x * 8.5 + pk.seed * 4.1) * 0.095 + triWave(wp.x * 19.0 + pk.seed) * 0.032;
    float couloir = smoothstep(0.54, 0.86, triWave((wp.x - pk.cx) * 16.0 - depth * 9.5 + pk.seed * 5.0)) * 0.17;
    float snowThresh = (1.0 - pk.snowFrac) + snowWave - couloir - (sunFace * 0.03);
    float isSnow = smoothstep(snowThresh - 0.014, snowThresh + 0.014, heightT);

    vec3 col;
    float warmBoost = 0.06 * mid + 0.04 * bass;
    if (isFar) {
        vec3 snowSunPeak = vec3(1.00, 0.85, 0.68) + vec3(0.03, 0.02, 0.0) * mid;
        vec3 snowSunMid  = vec3(0.92, 0.67, 0.56) + vec3(warmBoost, warmBoost * 0.5, 0.0);
        vec3 snowSunWarm = vec3(0.81, 0.54, 0.53);
        vec3 snowShadHi  = vec3(0.45, 0.59, 0.80);
        vec3 snowShadLo  = vec3(0.28, 0.41, 0.64);

        vec3 rockSunHi   = vec3(0.66, 0.45, 0.51);
        vec3 rockSunLo   = vec3(0.48, 0.34, 0.45);
        vec3 rockShadHi  = vec3(0.21, 0.31, 0.51);
        vec3 rockShadLo  = vec3(0.13, 0.21, 0.38);

        vec3 snowSun  = mix(snowSunPeak, snowSunMid, subFacetR);
        snowSun       = mix(snowSun, snowSunWarm, farFacetR * 0.72);
        vec3 snowShad = mix(snowShadHi, snowShadLo, subFacetL);
        vec3 rockSun  = mix(rockSunHi, rockSunLo, subFacetR * 0.75 + farFacetR * 0.25);
        vec3 rockShad = mix(rockShadHi, rockShadLo, subFacetL);

        vec3 sunCol  = mix(rockSun, snowSun, isSnow);
        vec3 shadCol = mix(rockShad, snowShad, isSnow);
        col = mix(shadCol, sunCol, sunFace);

        float crestRim = smoothstep(0.008, 0.001, depth) * sunFace * smoothstep(0.32, 0.82, heightT);
        col = mix(col, vec3(1.00, 0.91, 0.76), crestRim * 0.48);

        float baseMist = smoothstep(0.02, LAKE_Y + 0.01, wp.y);
        col = mix(col, vec3(0.32, 0.36, 0.52), baseMist * 0.42);
    } else {
        vec3 snowSunHi  = vec3(0.96, 0.74, 0.57) + vec3(warmBoost, warmBoost * 0.4, 0.0);
        vec3 snowSunLo  = vec3(0.79, 0.53, 0.49);
        vec3 snowShadHi = vec3(0.32, 0.45, 0.65);
        vec3 snowShadLo = vec3(0.19, 0.30, 0.48);

        vec3 rockSunHi  = vec3(0.42, 0.33, 0.42);
        vec3 rockSunLo  = vec3(0.28, 0.27, 0.38);
        vec3 rockShadHi = vec3(0.13, 0.22, 0.35);
        vec3 rockShadLo = vec3(0.08, 0.15, 0.26);

        vec3 snowSun  = mix(snowSunHi, snowSunLo, subFacetR * 0.75);
        vec3 snowShad = mix(snowShadHi, snowShadLo, subFacetL * 0.75);
        vec3 rockSun  = mix(rockSunHi, rockSunLo, subFacetR * 0.75);
        vec3 rockShad = mix(rockShadHi, rockShadLo, subFacetL * 0.75);

        vec3 sunCol  = mix(rockSun, snowSun, isSnow);
        vec3 shadCol = mix(rockShad, snowShad, isSnow);
        col = mix(shadCol, sunCol, sunFace);

        float canopy1 = stylizedPineCanopyLine(wp.x, 26.0, pk.seed + 1.0);
        float canopy2 = stylizedPineCanopyLine(wp.x, 22.0, pk.seed + 5.7);
        float treeLine1 = LAKE_Y + 0.120 + 0.024 * sin(wp.x * 5.2 + pk.seed * 2.0) + 0.026 * canopy1;
        float treeLine2 = LAKE_Y + 0.068 + 0.018 * cos(wp.x * 6.4 + pk.seed * 3.0) + 0.024 * canopy2;

        float fMask1 = smoothstep(treeLine1 + px * 2.0, treeLine1 - px * 2.0, wp.y);
        float fMask2 = smoothstep(treeLine2 + px * 2.0, treeLine2 - px * 2.0, wp.y);

        vec3 pineUpper = mix(vec3(0.08, 0.20, 0.24), vec3(0.16, 0.32, 0.31), sunFace * 0.80);
        vec3 pineLower = mix(vec3(0.05, 0.14, 0.18), vec3(0.11, 0.24, 0.24), sunFace * 0.75);
        col = mix(col, pineUpper, fMask1 * 0.94);
        col = mix(col, pineLower, fMask2 * 0.95);

        float shoreMist = smoothstep(LAKE_Y + 0.045, LAKE_Y, wp.y);
        col = mix(col, vec3(0.13, 0.23, 0.33), shoreMist * 0.26);
    }

    return vec4(col, mask);
}

void evalMountainRanges(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float px,
    float mid,
    float bass,
    bool isOverlay,
    bool isRefl
) {
    // Layer 2A: Towering Far Snow-Capped Alpine Massifs (0.42x)
    if (sp.y > LAKE_Y - 0.02 && sp.y < 0.44) {
        vec2 farWP = vec2(sp.x + scrollX * 0.42 + 0.35, sp.y);
        float farCellW = 0.60;
        float fcid = floor(farWP.x / farCellW);
        for (int o = -1; o <= 1; o++) {
            AlpinePeak fpk = makeAlpinePeak(fcid + float(o), farCellW, true);
            vec4 res = evalAlpinePeak(farWP, fpk, px, true, mid, bass, isOverlay, isRefl);
            if (res.a > 0.001) {
                col = mix(col, res.rgb, res.a);
            }
        }
    }

    // Layer 2B: Closer Alpine Peaks & Pine Foothills (0.68x)
    if (sp.y > LAKE_Y - 0.02 && sp.y < 0.28) {
        vec2 midWP = vec2(sp.x + scrollX * 0.68 + 1.15, sp.y);
        float midCellW = 0.56;
        float mcid = floor(midWP.x / midCellW);
        for (int o = -1; o <= 1; o++) {
            AlpinePeak mpk = makeAlpinePeak(mcid + float(o), midCellW, false);
            vec4 res = evalAlpinePeak(midWP, mpk, px, false, mid, bass, isOverlay, isRefl);
            if (res.a > 0.001) {
                col = mix(col, res.rgb, res.a);
            }
        }
    }
}

// --- Stylized Mid-Century Layered Alpine Spruce Tree (Razor-Crisp Tapered Apex) ---
// Returns vec3(mask, rightRim, fineContourRim)
vec3 evalSpruceTree(vec2 q, float h, float w, float seed, float px) {
    if (abs(q.x) > w * 1.15 || q.y < -0.01 || q.y > h * 1.04) return vec3(0.0);

    float yt = clamp(q.y / max(h, 0.01), 0.0, 1.0);
    float trunk = smoothstep(w * 0.12 + px, w * 0.05, abs(q.x)) * step(0.0, yt) * step(yt, 0.14);

    float coneEnv = pow(max(0.0, 1.0 - yt), 0.92);
    float tiers = 5.0 + floor(hash11(seed * 7.3) * 2.0);
    float tierCoord = max(0.0, (yt - 0.08) / 0.92) * tiers;
    float tierFrac = fract(tierCoord);
    float tierIdx  = floor(tierCoord);
    float asym = (hash11(seed * 13.1 + tierIdx * 4.7) - 0.5) * 0.12 * w * coneEnv;

    float tierFlare = mix(1.06, 0.44, pow(tierFrac, 0.85));
    float topSpire = smoothstep(0.82, 0.96, yt);
    float boughW = w * coneEnv * mix(tierFlare, 0.95, topSpire);

    float lx = q.x - asym;
    float dBough = abs(lx) - boughW;
    float inCrown = smoothstep(px * 1.25, -px * 0.85, dBough)
                  * smoothstep(0.06, 0.11, yt)
                  * step(q.y, h);

    float mask = max(trunk, inCrown);
    // Right sunlit catchlight for gouache mode
    float rightRim = inCrown * smoothstep(w * 0.16 + px * 2.0, px * 0.4, abs(lx - boughW)) * step(0.0, lx);
    // Delicate thin silver-cyan contour outline (stronger on right, whisper-thin on left) for overlay mode!
    float thinEdge = inCrown * smoothstep(px * 2.6, px * 0.35, abs(dBough)) * mix(0.42, 1.0, step(0.0, lx));
    return vec3(mask, rightRim, thinEdge);
}

// --- Plane 3 (0.90x): Midground Alpine Villages, Cliffs, Waterfalls, Meadows & Viaducts ---

vec4 evalChalet(vec2 q, float sc, float seed, float px, float mid, float drum, bool isOverlay) {
    q /= sc;
    if (abs(q.x) > 0.052 || q.y < -0.008 || q.y > 0.072) return vec4(0.0);
    float e = px / sc;

    float wallW = 0.031;
    float wallH = 0.029;
    float roofOver = 0.043;
    float roofApex = 0.054;

    float dWall = sdBox(q - vec2(0.0, wallH * 0.5), vec2(wallW, wallH * 0.5));
    float mWall = smoothstep(e * 1.2, -e * 0.8, dWall);

    float rx = abs(q.x);
    float roofSlopeY = roofApex - rx * ((roofApex - wallH + 0.004) / roofOver);
    float mRoof = smoothstep(roofOver + e, roofOver - e, rx)
                * smoothstep(wallH - 0.005 - e, wallH - 0.003 + e, q.y)
                * smoothstep(roofSlopeY + e, roofSlopeY - e, q.y);
    float mSnowCap = smoothstep(roofOver + 0.002 + e, roofOver - e, rx)
                   * smoothstep(roofSlopeY - 0.0068 - e, roofSlopeY - 0.0048 + e, q.y)
                   * smoothstep(roofSlopeY + 0.0036 + e, roofSlopeY + 0.001 + e, q.y);

    float dChim = sdBox(q - vec2(-0.015, 0.046), vec2(0.0038, 0.008));
    float mChim = smoothstep(e, -e, dChim) * step(roofSlopeY - 0.004, q.y);

    float w1 = sdBox(q - vec2(-0.012, 0.017), vec2(0.0048, 0.0044));
    float w2 = sdBox(q - vec2( 0.012, 0.017), vec2(0.0048, 0.0044));
    float w3 = sdBox(q - vec2( 0.000, 0.007), vec2(0.0044, 0.0048));
    float w4 = sdBox(q - vec2( 0.000, 0.036), vec2(0.0036, 0.0034));
    float dWin = min(min(w1, w2), min(w3, w4));
    float mWin = smoothstep(e * 1.1, -e * 0.7, dWin) * max(mWall, mRoof);

    float totalM = max(max(mWall, max(mRoof, mSnowCap)), mChim);
    if (totalM <= 0.001) return vec4(0.0);

    float winGlow = 0.92 + 0.22 * mid + 0.14 * drum + 0.08 * sin(u_time * 2.1 + seed * 11.0);
    vec3 goldWin = vec3(1.00, 0.84, 0.44) * winGlow;

    if (isOverlay) {
        float roofOutline = smoothstep(0.0024 + e, e * 0.4, abs(q.y - roofSlopeY)) * step(rx, roofOver + 0.002);
        vec3 ov = goldWin * mWin * 1.15 + vec3(0.66, 0.90, 1.00) * roofOutline * 0.68;
        return vec4(ov, totalM);
    }

    vec3 wallCol = mix(vec3(0.14, 0.16, 0.23), vec3(0.32, 0.25, 0.26), smoothstep(-0.006, 0.012, q.x));
    float balc = smoothstep(0.0022, 0.0006, abs(q.y - 0.0125)) * mWall;
    wallCol = mix(wallCol, vec3(0.09, 0.11, 0.17), balc * 0.78);
    vec3 roofCol = vec3(0.15, 0.21, 0.30);
    vec3 snowCol = mix(vec3(0.68, 0.78, 0.92), vec3(0.99, 0.86, 0.74), smoothstep(-0.004, 0.008, q.x));

    vec3 col = wallCol;
    col = mix(col, vec3(0.14, 0.17, 0.25), mChim);
    col = mix(col, roofCol, mRoof);
    col = mix(col, snowCol, mSnowCap);
    col = mix(col, goldWin, mWin);
    return vec4(col, totalM);
}

vec4 evalChapel(vec2 q, float sc, float px, float mid, float drum, bool isOverlay) {
    q /= sc;
    if (abs(q.x) > 0.046 || q.y < -0.008 || q.y > 0.132) return vec4(0.0);
    float e = px / sc;

    float dNave = sdBox(q - vec2(-0.011, 0.017), vec2(0.023, 0.017));
    float dTow  = sdBox(q - vec2( 0.012, 0.038), vec2(0.0105, 0.038));
    float mNave = smoothstep(e * 1.2, -e * 0.8, dNave);
    float mTow  = smoothstep(e * 1.2, -e * 0.8, dTow);

    float nrx = abs(q.x + 0.011);
    float nRoofY = 0.047 - nrx * 0.54;
    float mNRoof = smoothstep(0.027 + e, 0.025 - e, nrx)
                 * smoothstep(0.031 - e, 0.033 + e, q.y)
                 * smoothstep(nRoofY + e, nRoofY - e, q.y);

    float srx = abs(q.x - 0.012);
    float spireT = clamp((q.y - 0.074) / 0.048, 0.0, 1.0);
    float spireW = mix(0.0138, 0.0005, pow(spireT, 0.85));
    float mSpire = smoothstep(spireW + e, spireW - e, srx)
                 * smoothstep(0.073 - e, 0.075 + e, q.y)
                 * smoothstep(0.123 + e, 0.121 - e, q.y);

    float cV = sdSegment(q, vec2(0.012, 0.121), vec2(0.012, 0.129)) - 0.0008;
    float cH = sdSegment(q, vec2(0.009, 0.126), vec2(0.015, 0.126)) - 0.0007;
    float mCross = smoothstep(e, -e, min(cV, cH));

    float dWinB  = sdBox(q - vec2(0.012, 0.060), vec2(0.0034, 0.0066));
    float dWinN1 = sdBox(q - vec2(-0.019, 0.017), vec2(0.0034, 0.0056));
    float dWinN2 = sdBox(q - vec2(-0.006, 0.017), vec2(0.0034, 0.0056));
    float mWin = smoothstep(e, -e, min(dWinB, min(dWinN1, dWinN2)));

    float totalM = max(max(mNave, mTow), max(mNRoof, max(mSpire, mCross)));
    if (totalM <= 0.001) return vec4(0.0);

    vec3 goldWin = vec3(1.00, 0.86, 0.48) * (0.94 + 0.22 * mid + 0.15 * drum);
    if (isOverlay) {
        float spireEdge = smoothstep(0.0022 + e, e * 0.4, abs(srx - spireW)) * step(0.074, q.y) * step(q.y, 0.123);
        vec3 ov = goldWin * max(mWin, mCross) * 1.15 + vec3(0.68, 0.92, 1.00) * spireEdge * 0.76;
        return vec4(ov, totalM);
    }

    vec3 stuccoNave = mix(vec3(0.46, 0.55, 0.72), vec3(0.88, 0.78, 0.73), smoothstep(-0.014, 0.002, q.x));
    vec3 stuccoTow  = mix(vec3(0.50, 0.59, 0.76), vec3(0.96, 0.85, 0.75), smoothstep(0.009, 0.015, q.x));
    vec3 spireCol   = mix(vec3(0.10, 0.21, 0.29), vec3(0.24, 0.44, 0.47), smoothstep(0.011, 0.016, q.x));

    vec3 col = stuccoNave;
    col = mix(col, vec3(0.88, 0.82, 0.84), mNRoof);
    col = mix(col, stuccoTow, mTow);
    col = mix(col, spireCol, mSpire);
    col = mix(col, goldWin, max(mWin, mCross));
    return vec4(col, totalM);
}

// Glacial Waterfall cascading naturally from a misty alpine canyon cleft into the fjord!
vec4 evalGlacialWaterfall(vec2 wp, float wx0, float yTop, float yBot, float width, float audioT, float treb, float spHi, bool isOverlay) {
    if (abs(wp.x - wx0) > width * 4.5 || wp.y > yTop + 0.026 || wp.y < yBot - 0.032) return vec4(0.0);

    float t = clamp((yTop - wp.y) / max(yTop - yBot, 0.05), 0.0, 1.0);
    float wCur = width * mix(0.46, 1.44, pow(t, 0.88));
    float sway = sin(t * 4.6 + wx0 * 3.0) * width * 0.12;
    float dx = abs(wp.x - wx0 - sway);

    float crestCurve = yTop - 0.015 * pow(dx / max(width * 0.65, 0.005), 1.8);
    float yEnv = smoothstep(crestCurve + 0.010, crestCurve - 0.012, wp.y) * smoothstep(yBot - 0.006, yBot + 0.016, wp.y);
    float ribbon = smoothstep(wCur * 1.18, wCur * 0.34, dx) * yEnv;

    float flow = vnoise2(vec2((wp.x - wx0) * 90.0, wp.y * 19.0 + audioT * 2.2));
    float streaks = smoothstep(0.18, 0.86, sin(((wp.x - wx0 - sway) / max(wCur, 0.005)) * 11.0 + flow * 2.6))
                  * (0.45 + 0.55 * flow);

    vec2 topMistD = vec2((wp.x - wx0) / (width * 1.9), (wp.y - (yTop - 0.006)) / 0.018);
    float topFoam = smoothstep(1.0, 0.25, length(topMistD)) * 0.54;
    vec2 mistD = vec2((wp.x - wx0 - sway) / (width * 4.2), (wp.y - yBot) / 0.048);
    float mistPuff = smoothstep(1.14, 0.14, length(mistD) + (fbm2(vec2(wp.x * 16.0 - audioT * 0.25, wp.y * 22.0)) - 0.5) * 0.45);

    float alpha = clamp(ribbon * (0.82 + 0.18 * flow) + mistPuff * 0.86 + topFoam * 0.46, 0.0, 1.0);
    if (alpha <= 0.001) return vec4(0.0);

    float sparkle = 0.85 + 0.30 * treb + 0.22 * spHi;
    float rStreaks = streaks * ribbon;
    if (isOverlay) {
        vec3 ov = mix(vec3(0.54, 0.88, 1.00), vec3(0.92, 0.98, 1.00), rStreaks) * sparkle;
        return vec4(ov * (ribbon * (0.58 + 0.42 * streaks) + mistPuff * 0.55), alpha);
    }

    vec3 waterBase = vec3(0.46, 0.75, 0.89);
    vec3 foamCol   = vec3(0.97, 0.94, 0.90) * min(sparkle, 1.15);
    vec3 col = mix(waterBase, foamCol, clamp(rStreaks * 0.80 + mistPuff * 0.66 + topFoam * 0.44, 0.0, 1.0));
    return vec4(col, alpha);
}

// Smoothly continuous 3-crag faceted granite cliff profile (Scene 2)
vec3 evalCliff2Profile(float lx, float y, float baseY, float seed) {
    float p1 = 0.22 + 0.03 * hash11(seed * 3.1);
    float p2 = 0.53 + 0.04 * hash11(seed * 7.3);
    float p3 = 0.81 + 0.03 * hash11(seed * 11.7);

    float h1 = 0.150 + 0.028 * hash11(seed * 5.1);
    float h2 = 0.172 + 0.026 * hash11(seed * 9.3);
    float h3 = 0.145 + 0.028 * hash11(seed * 13.7);

    float c1 = h1 * max(0.0, 1.0 - abs(lx - p1) / 0.23);
    float c2 = h2 * max(0.0, 1.0 - abs(lx - p2) / 0.25);
    float c3 = h3 * max(0.0, 1.0 - abs(lx - p3) / 0.22);

    float topH = c1;
    float domP = p1;
    if (c2 > topH) { topH = c2; domP = p2; }
    if (c3 > topH) { topH = c3; domP = p3; }

    topH += 0.011 * triWave(lx * 7.5 + seed * 2.1) * smoothstep(0.02, 0.10, topH);
    float topY = baseY + topH;

    float depth = max(0.0, topY - y);
    float spineLx = domP + (0.040 * depth) + 0.010 * triWave(depth * 14.0 + seed);
    float sunFace = smoothstep(-0.008, 0.008, lx - spineLx);
    float subFacet = smoothstep(-0.010, 0.010, (lx - spineLx) - (0.045 + 0.10 * depth));
    return vec3(topY, sunFace, subFacet);
}

// Clean Twin-Wall Gorge Canyon Profile for Waterfall Ravine (Scene 3 — ZERO vertical seams inside bridge arch!)
// Returns vec4(topY, wallMask, sunFace, subFacet)
vec4 evalWaterfallGorge(float lx, float y, float seed, float px) {
    // Left cliff shoulder (lx in [0.00, 0.48]) and Right cliff shoulder (lx in [0.52, 1.00])
    // meeting seamlessly in a low misty waterfall saddle at lx = 0.50!
    float pL = 0.21;
    float pR = 0.79;
    float hL = 0.178 * max(0.0, 1.0 - abs(lx - pL) / 0.26);
    float hR = 0.184 * max(0.0, 1.0 - abs(lx - pR) / 0.26);
    // Low mossy rocky waterfall lip behind the center saddle (smoothly spanning lx in [0.34, 0.66])
    float saddleH = 0.078 * exp(-pow((lx - 0.50) / 0.16, 2.0));

    float topH = max(max(hL, hR), saddleH);
    topH += 0.010 * triWave(lx * 8.0 + seed) * smoothstep(0.02, 0.12, topH);
    float topY = TRACK_Y + topH;

    // Smooth atmospheric gorge side walls framing the waterfall (NO hard vertical color jump!)
    float depth = max(0.0, topY - y);
    float isRight = smoothstep(0.42, 0.58, lx);
    float spineLx = mix(pL, pR, isRight) + 0.035 * depth;
    float sunFace = smoothstep(-0.010, 0.010, lx - spineLx);
    float subFacet = smoothstep(-0.012, 0.012, (lx - spineLx) - (0.042 + 0.10 * depth));
    float wallMask = smoothstep(px * 1.5, -px * 1.5, y - topY)
                   * smoothstep(0.00, 0.04, lx) * smoothstep(1.00, 0.96, lx)
                   * step(LAKE_Y - 0.01, y);
    return vec4(topY, wallMask, sunFace, subFacet);
}

// Evaluates 0.90x Midground Back Scenes (Villages, Cliffs, Tunnel Gallery, Waterfalls, Meadows)
void evalMidgroundBackScene(
    inout vec3 col,
    vec2 midWP,
    float px,
    float mid,
    float treb,
    float drum,
    float spHi,
    bool isOverlay
) {
    if (midWP.y < LAKE_Y - 0.01 || midWP.y > 0.26) return;

    float cid = floor(midWP.x / CHUNK_W);
    for (int co = -1; co <= 1; co++) {
        float c = cid + float(co);
        float x0 = c * CHUNK_W;
        float lx = (midWP.x - x0) / CHUNK_W;
        if (lx < -0.18 || lx > 1.18) continue;

        int arch = sceneArchetype(c);
        float h1 = hash11(c * 29.3 + 4.7);
        float h2 = hash11(c * 61.7 + 1.3);

        if (arch == 1) {
            // --- SCENE 1: Tiered Alpine Village & Chapel Spire Bench (tapers smoothly to 0 at edges!) ---
            float hillEnv = smoothstep(0.00, 0.20, lx) * smoothstep(1.00, 0.80, lx);
            if (hillEnv > 0.001) {
                float benchY = TRACK_Y - 0.003 + (0.088 + 0.015 * sin(lx * AV_PI * 2.6 + h1 * 3.0)) * hillEnv;
                float mHill = smoothstep(px * 1.5, -px * 1.5, midWP.y - benchY) * step(TRACK_Y - 0.016, midWP.y);
                if (mHill > 0.001) {
                    if (!isOverlay) {
                        float slopeSun = smoothstep(-0.10, 0.16, cos(lx * AV_PI * 2.6 + h1 * 3.0));
                        vec3 snowLit  = vec3(0.95, 0.82, 0.72);
                        vec3 snowShad = vec3(0.45, 0.59, 0.78);
                        vec3 snowBench = mix(snowShad, snowLit, 0.35 + 0.60 * slopeSun);
                        float midFold = smoothstep(TRACK_Y + 0.048, TRACK_Y + 0.016, midWP.y);
                        vec3 benchCol = mix(snowBench, vec3(0.24, 0.36, 0.52), midFold * 0.46);
                        col = mix(col, benchCol, mHill);
                    } else {
                        float rim = smoothstep(0.0024 + px, px * 0.3, abs(midWP.y - benchY));
                        col = mix(col, vec3(0.56, 0.86, 0.96) * rim * 0.72, mHill);
                    }
                }
            }

            if (lx > 0.06 && lx < 0.94 && midWP.y > TRACK_Y && midWP.y < TRACK_Y + 0.22) {
                for (int t = 0; t < 7; t++) {
                    float ft = float(t);
                    float tlx = 0.12 + ft * 0.128 + (hash11(c * 13.0 + ft * 5.3) - 0.5) * 0.03;
                    float tx = x0 + tlx * CHUNK_W;
                    if (abs(midWP.x - tx) > 0.044) continue;
                    float tEnv = smoothstep(0.00, 0.20, tlx) * smoothstep(1.00, 0.80, tlx);
                    float ty = TRACK_Y - 0.006 + 0.080 * tEnv;
                    float th = 0.056 + 0.036 * hash11(c * 23.0 + ft * 9.1);
                    vec3 spRes = evalSpruceTree(midWP - vec2(tx, ty), th, th * 0.36, c * 7.0 + ft, px);
                    if (spRes.x > 0.001) {
                        if (!isOverlay) {
                            vec3 trCol = mix(vec3(0.07, 0.18, 0.22), vec3(0.18, 0.36, 0.34), spRes.y * 0.78);
                            col = mix(col, trCol, spRes.x);
                        } else {
                            col = mix(col, vec3(0.48, 0.84, 0.96) * spRes.z * 0.75, spRes.x);
                        }
                    }
                }
            }

            float chapX = x0 + (0.47 + (h1 - 0.5) * 0.05) * CHUNK_W;
            float chapY = TRACK_Y + 0.072;
            if (abs(midWP.x - chapX) < 0.068 && midWP.y > chapY - 0.01 && midWP.y < chapY + 0.17) {
                vec4 chRes = evalChapel(midWP - vec2(chapX, chapY), 1.08, px, mid, drum, isOverlay);
                if (chRes.a > 0.001) col = mix(col, chRes.rgb, chRes.a);
            }

            float cx0 = x0 + 0.25 * CHUNK_W;
            float cx1 = x0 + 0.67 * CHUNK_W;
            float cx2 = x0 + 0.81 * CHUNK_W;
            if (abs(midWP.x - cx0) < 0.068) {
                vec4 r = evalChalet(midWP - vec2(cx0, TRACK_Y + 0.062), 1.05, c + 1.1, px, mid, drum, isOverlay);
                if (r.a > 0.001) col = mix(col, r.rgb, r.a);
            }
            if (abs(midWP.x - cx1) < 0.068) {
                vec4 r = evalChalet(midWP - vec2(cx1, TRACK_Y + 0.066), 1.00, c + 2.3, px, mid, drum, isOverlay);
                if (r.a > 0.001) col = mix(col, r.rgb, r.a);
            }
            if (abs(midWP.x - cx2) < 0.062) {
                vec4 r = evalChalet(midWP - vec2(cx2, TRACK_Y + 0.050), 0.88, c + 3.7, px, mid, drum, isOverlay);
                if (r.a > 0.001) col = mix(col, r.rgb, r.a);
            }
        } else if (arch == 2) {
            // --- SCENE 2: Pine-Covered Faceted Granite Cliff & Full-Arch Stone Tunnel Gallery ---
            vec3 cliffP = evalCliff2Profile(lx, midWP.y, TRACK_Y, c * 3.7 + 1.2);
            float cliffTop = cliffP.x;
            float mCliff = smoothstep(px * 1.5, -px * 1.5, midWP.y - cliffTop)
                         * smoothstep(0.00, 0.03, lx) * smoothstep(1.00, 0.97, lx)
                         * step(TRACK_Y - 0.016, midWP.y);
            if (mCliff > 0.001) {
                float snowCrown = smoothstep(cliffTop - 0.022, cliffTop - 0.005, midWP.y);
                float ledgeBand = smoothstep(0.010, 0.001, abs(midWP.y - (TRACK_Y + 0.105))) * cliffP.y;
                if (!isOverlay) {
                    vec3 granShad1 = vec3(0.11, 0.18, 0.29);
                    vec3 granShad2 = vec3(0.17, 0.26, 0.38);
                    vec3 granLit1  = vec3(0.46, 0.38, 0.46);
                    vec3 granLit2  = vec3(0.32, 0.30, 0.41);
                    vec3 rockCol = mix(mix(granShad1, granShad2, cliffP.z), mix(granLit1, granLit2, cliffP.z), cliffP.y);
                    vec3 snowTop = mix(vec3(0.56, 0.70, 0.86), vec3(0.96, 0.79, 0.67), cliffP.y);
                    vec3 cliffCol = mix(rockCol, snowTop, clamp(snowCrown * 0.92 + ledgeBand * 0.55, 0.0, 1.0));
                    col = mix(col, cliffCol, mCliff);
                } else {
                    float rim = smoothstep(0.0026 + px, px * 0.3, abs(midWP.y - cliffTop));
                    col = mix(col, vec3(0.58, 0.88, 1.00) * rim * 0.82, mCliff);
                }

                // Full 180-degree Semicircular Stone Avalanche Gallery Arches + Keystone Cornice!
                if (lx > 0.09 && lx < 0.91 && midWP.y >= TRACK_Y - 0.004 && midWP.y <= TRACK_Y + 0.092) {
                    float galTop = TRACK_Y + 0.080;
                    float mGalWall = smoothstep(px, -px, midWP.y - galTop);
                    float cornice = smoothstep(0.0052, 0.001, abs(midWP.y - galTop));

                    float baySpan = (0.78 * CHUNK_W) / 6.0; // 6 crisp semicircular arches!
                    float gx = midWP.x - (x0 + 0.11 * CHUNK_W);
                    float bayU = fract(gx / baySpan) - 0.5;
                    float bayX = bayU * baySpan;
                    float archR = baySpan * 0.35; // ~0.060 -> springY + archR = TRACK_Y + 0.068 < galTop!
                    float archSpringY = TRACK_Y + 0.012;
                    float dBay = (midWP.y > archSpringY)
                               ? (length(vec2(bayX, midWP.y - archSpringY)) - archR)
                               : max(abs(bayX) - archR, -(midWP.y - TRACK_Y));
                    float inOpening = smoothstep(px * 1.2, -px * 1.2, dBay) * step(0.11, lx) * step(lx, 0.89);
                    float archRing  = smoothstep(0.0085, 0.0018, abs(dBay - 0.0045)) * step(0.0, dBay)
                                    * step(0.10, lx) * step(lx, 0.90);
                    float archOutline = smoothstep(0.0036 + px, px * 0.4, abs(dBay - 0.0014)) * step(0.0, dBay)
                                      * step(0.10, lx) * step(lx, 0.90);

                    float lanternD = length(vec2(bayX, midWP.y - (TRACK_Y + 0.044)));
                    float lanternGlow = exp(-lanternD * 64.0) * inOpening * (0.48 + 0.22 * mid);

                    if (!isOverlay) {
                        vec3 stoneWall = mix(vec3(0.24, 0.31, 0.42), vec3(0.44, 0.46, 0.54), cornice * 0.72);
                        vec3 ringCol   = vec3(0.62, 0.60, 0.64);
                        vec3 darkBay   = vec3(0.04, 0.07, 0.14);
                        vec3 gCol = mix(stoneWall, ringCol, archRing * 0.76);
                        gCol = mix(gCol, vec3(0.90, 0.76, 0.66), cornice * 0.48);
                        gCol = mix(gCol, darkBay, inOpening);
                        gCol += vec3(1.00, 0.78, 0.42) * lanternGlow;
                        col = mix(col, gCol, mGalWall * mCliff);
                    } else {
                        float outline = max(archOutline * 0.92, cornice * 0.72);
                        vec3 ovG = vec3(0.62, 0.88, 1.00) * outline + vec3(1.00, 0.82, 0.44) * lanternGlow * 1.1;
                        col = mix(col, ovG, mGalWall * mCliff);
                    }
                }
            }

            if (lx > 0.10 && lx < 0.88 && midWP.y > TRACK_Y + 0.07 && midWP.y < TRACK_Y + 0.28) {
                for (int t = 0; t < 5; t++) {
                    float ft = float(t);
                    float tlx = 0.17 + ft * 0.165 + (hash11(c * 17.0 + ft * 3.1) - 0.5) * 0.04;
                    float tx = x0 + tlx * CHUNK_W;
                    if (abs(midWP.x - tx) > 0.042) continue;
                    vec3 tp = evalCliff2Profile(tlx, TRACK_Y + 0.10, TRACK_Y, c * 3.7 + 1.2);
                    float ty = tp.x - 0.008;
                    float th = 0.052 + 0.032 * hash11(c * 31.0 + ft * 7.7);
                    vec3 spRes = evalSpruceTree(midWP - vec2(tx, ty), th, th * 0.34, c * 11.0 + ft, px);
                    if (spRes.x > 0.001) {
                        if (!isOverlay) {
                            vec3 trCol = mix(vec3(0.06, 0.16, 0.21), vec3(0.16, 0.33, 0.33), spRes.y * 0.78);
                            col = mix(col, trCol, spRes.x);
                        } else {
                            col = mix(col, vec3(0.48, 0.84, 0.96) * spRes.z * 0.72, spRes.x);
                        }
                    }
                }
            }
        } else if (arch == 3) {
            // --- SCENE 3: Glacial Waterfall Ravine (Smooth Twin Gorge Cliffs + Misty Canyon + Plunging Cascade) ---
            vec4 gorge = evalWaterfallGorge(lx, midWP.y, c * 5.1 + 2.4, px);
            float cliffTop = gorge.x;
            float mWall = gorge.y;
            if (mWall > 0.001) {
                float chasmShadow = exp(-pow((lx - 0.50) / 0.18, 2.0));
                float snowRim = smoothstep(cliffTop - 0.020, cliffTop - 0.004, midWP.y);
                float gorgeMist = smoothstep(TRACK_Y - 0.03, LAKE_Y + 0.01, midWP.y) * chasmShadow;
                if (!isOverlay) {
                    vec3 rockDark = vec3(0.08, 0.16, 0.25);
                    vec3 rockMid  = vec3(0.17, 0.27, 0.38);
                    vec3 rockLit  = vec3(0.40, 0.36, 0.45);
                    vec3 cliffCol = mix(mix(rockDark, rockMid, gorge.w), rockLit, gorge.z * 0.76);
                    // Deep atmospheric misty teal-indigo canyon behind the waterfall (zero vertical seams!)
                    cliffCol = mix(cliffCol, vec3(0.07, 0.16, 0.26), chasmShadow * 0.88);
                    cliffCol = mix(cliffCol, vec3(0.28, 0.48, 0.60), gorgeMist * 0.45);
                    vec3 snowCap = mix(vec3(0.58, 0.72, 0.88), vec3(0.95, 0.80, 0.70), gorge.z);
                    cliffCol = mix(cliffCol, snowCap, snowRim * 0.84 * (1.0 - chasmShadow * 0.65));
                    col = mix(col, cliffCol, mWall);
                } else {
                    float rim = smoothstep(0.0026 + px, px * 0.3, abs(midWP.y - cliffTop));
                    col = mix(col, vec3(0.58, 0.88, 1.00) * rim * 0.78, mWall);
                }
            }

            // Plunging Glacial Waterfall pouring cleanly out of the misty ravine saddle!
            float wfX = x0 + 0.50 * CHUNK_W;
            vec4 wf = evalGlacialWaterfall(midWP, wfX, TRACK_Y + 0.072, LAKE_Y + 0.002, 0.038, u_audioTime, treb, spHi, isOverlay);
            if (wf.a > 0.001) {
                if (!isOverlay) {
                    col = mix(col, wf.rgb, wf.a);
                } else {
                    col = max(col, wf.rgb);
                }
            }

            for (int t = 0; t < 4; t++) {
                float ft = float(t);
                float tlx = (t < 2) ? (0.13 + ft * 0.11) : (0.76 + (ft - 2.0) * 0.11);
                float tx = x0 + tlx * CHUNK_W;
                if (abs(midWP.x - tx) > 0.045) continue;
                vec4 tp = evalWaterfallGorge(tlx, TRACK_Y + 0.10, c * 5.1 + 2.4, px);
                float ty = tp.x - 0.010;
                float th = 0.058 + 0.028 * hash11(c * 41.0 + ft * 6.3);
                vec3 spRes = evalSpruceTree(midWP - vec2(tx, ty), th, th * 0.35, c * 17.0 + ft, px);
                if (spRes.x > 0.001) {
                    if (!isOverlay) {
                        vec3 trCol = mix(vec3(0.06, 0.16, 0.21), vec3(0.16, 0.32, 0.32), spRes.y * 0.78);
                        col = mix(col, trCol, spRes.x);
                    } else {
                        col = mix(col, vec3(0.48, 0.82, 0.94) * spRes.z * 0.72, spRes.x);
                    }
                }
            }
        } else if (arch == 4) {
            // --- SCENE 4: Sweeping Snowy Alpine Meadow (tapers smoothly to 0 at edges!) ---
            float mEnv = smoothstep(0.00, 0.22, lx) * smoothstep(1.00, 0.78, lx);
            if (mEnv > 0.001) {
                float meadowY = TRACK_Y - 0.003 + (0.068 + 0.011 * sin(lx * AV_PI * 2.0 + h1)) * mEnv;
                float mMead = smoothstep(px * 1.5, -px * 1.5, midWP.y - meadowY) * step(TRACK_Y - 0.016, midWP.y);
                if (mMead > 0.001) {
                    if (!isOverlay) {
                        float driftSun = smoothstep(-0.2, 0.4, cos(lx * AV_PI * 2.0 + h1));
                        vec3 snowLit  = vec3(0.96, 0.84, 0.74);
                        vec3 snowShad = vec3(0.46, 0.60, 0.80);
                        vec3 mCol = mix(snowShad, snowLit, 0.38 + 0.52 * driftSun);
                        col = mix(col, mCol, mMead);
                    } else {
                        float rim = smoothstep(0.0024 + px, px * 0.3, abs(midWP.y - meadowY));
                        col = mix(col, vec3(0.60, 0.88, 1.00) * rim * 0.68, mMead);
                    }
                }
            }
            float barnX = x0 + (0.62 + (h2 - 0.5) * 0.08) * CHUNK_W;
            if (abs(midWP.x - barnX) < 0.068) {
                vec4 r = evalChalet(midWP - vec2(barnX, TRACK_Y + 0.056), 0.98, c + 5.1, px, mid, drum, isOverlay);
                if (r.a > 0.001) col = mix(col, r.rgb, r.a);
            }
            for (int t = 0; t < 3; t++) {
                float ft = float(t);
                float tlx = 0.20 + ft * 0.085;
                float tx = x0 + tlx * CHUNK_W;
                if (abs(midWP.x - tx) > 0.042) continue;
                float th = 0.056 + 0.028 * hash11(c * 19.0 + ft * 7.1);
                vec3 spRes = evalSpruceTree(midWP - vec2(tx, TRACK_Y + 0.042), th, th * 0.35, c * 9.0 + ft, px);
                if (spRes.x > 0.001) {
                    if (!isOverlay) {
                        vec3 trCol = mix(vec3(0.07, 0.19, 0.23), vec3(0.20, 0.38, 0.37), spRes.y * 0.75);
                        col = mix(col, trCol, spRes.x);
                    } else {
                        col = mix(col, vec3(0.48, 0.82, 0.94) * spRes.z * 0.72, spRes.x);
                    }
                }
            }
        }
    }
}

// Evaluates 0.90x Stone Viaduct Bridges with TRUE FULL 180-DEGREE SEMICIRCULAR ARCHES & Radiating Voussoirs!
vec4 evalViaductStructure(vec2 midWP, float px, float mid, float bass, bool isOverlay, bool isRefl) {
    if (midWP.y > TRACK_Y + 0.010 || midWP.y < LAKE_Y - 0.015) return vec4(0.0);

    float cid = floor(midWP.x / CHUNK_W);
    float x0 = cid * CHUNK_W;
    float lx = (midWP.x - x0) / CHUNK_W;
    int arch = sceneArchetype(cid);
    float aa = isRefl ? px * 3.0 : px * 1.4;

    float deckTop = TRACK_Y + 0.002;
    float deckBot = TRACK_Y - 0.016; // -0.081
    float mDeck = smoothstep(deckTop + aa, deckTop - aa, midWP.y)
                * smoothstep(deckBot - aa, deckBot + aa, midWP.y);

    float paraMask = smoothstep(TRACK_Y + 0.007 + aa, TRACK_Y + 0.005 - aa, midWP.y)
                   * smoothstep(TRACK_Y - 0.002, TRACK_Y + 0.001, midWP.y);

    float mBody = mDeck;
    float archRing = 0.0;
    float archOutlineFull = 0.0;
    float voussoirJoint = 0.0;
    float innerShadow = 0.0;
    float sunEdge = 0.0;
    float pierCap = 0.0;
    bool isMeadowSnow = false;

    // Unified stone abutment piers at chunk transitions
    float seamPierDist = min(lx, 1.0 - lx) * CHUNK_W;
    float isSeamPier = smoothstep(0.025, 0.019, seamPierDist) * step(midWP.y, deckBot + 0.002);

    if (midWP.y < deckBot + 0.004) {
        if (arch == 0) {
            // --- GRAND 6-ARCH LANDWASSER STONE VIADUCT (TRUE FULL 180-DEGREE SEMICIRCULAR ARCHES!) ---
            float numArches = 6.0;
            float span = CHUNK_W / numArches; // 0.220
            float ax = (fract((midWP.x - x0) / span) - 0.5) * span;

            // Crown sits cleanly at deckBot - 0.011 (-0.092), archR = 0.075 -> springY = -0.167!
            float dropT = clamp((deckBot - midWP.y) / max(deckBot - LAKE_Y, 0.05), 0.0, 1.0);
            float springY = TRACK_Y - 0.102; // -0.167
            float archR   = 0.075 - max(0.0, (springY - midWP.y) * 0.12);

            float dArch = (midWP.y > springY) ? (length(vec2(ax, midWP.y - springY)) - archR) : (abs(ax) - archR);
            float mMasonry = smoothstep(-aa, aa, dArch);
            mBody = max(mBody, mMasonry);

            // Recessed 3D inner arch soffit thickness!
            vec2 offAx = vec2(ax + 0.010, midWP.y - springY + 0.003);
            float dInner = (midWP.y > springY - 0.003) ? (length(offAx) - archR) : (abs(ax + 0.010) - archR);
            float mSoffit = smoothstep(-aa, aa, dInner) * (1.0 - mMasonry);
            mBody = max(mBody, mSoffit);
            innerShadow = mSoffit;

            // Full 180-degree radiating stone voussoir ring + crisp full arch & pier outline!
            archRing = smoothstep(0.010, 0.0018, abs(dArch - 0.0052)) * mMasonry * smoothstep(springY - 0.010, springY + 0.006, midWP.y);
            archOutlineFull = smoothstep(0.0038 + px, px * 0.35, abs(dArch - 0.0015)) * mMasonry;
            if (archRing > 0.02 && !isRefl) {
                float vAng = atan(midWP.y - springY, ax);
                voussoirJoint = smoothstep(0.08, 0.0, abs(fract(vAng * 5.2) - 0.5)) * archRing;
            }
            pierCap = smoothstep(0.0052, 0.0010, abs(midWP.y - springY)) * mMasonry;
            sunEdge = smoothstep(0.014, 0.001, abs(dArch)) * step(0.0, -ax) * mMasonry
                    + smoothstep(-span * 0.44, -span * 0.50, ax) * mMasonry * 0.50;
        } else if (arch == 1) {
            // --- ALPINE VILLAGE TERRACED STONE VIADUCT (5 TRUE FULL 180-DEGREE SEMICIRCULAR ARCHES!) ---
            float span = CHUNK_W / 5.0; // 0.264
            float ax = (fract((midWP.x - x0) / span) - 0.5) * span;
            float archR = 0.072; // crown = springY + archR = -0.092 (0.011 cleanly below deckBot!)
            float springY = TRACK_Y - 0.099; // -0.164

            float dArch = (midWP.y > springY) ? (length(vec2(ax, midWP.y - springY)) - archR) : (abs(ax) - archR);
            float mMasonry = smoothstep(-aa, aa, dArch);
            mBody = 1.0;
            // Subtle recessed vaulted stone wall behind the village arches (with faint stone gradient!)
            innerShadow = (1.0 - mMasonry) * (0.78 + 0.14 * smoothstep(LAKE_Y, springY + archR, midWP.y));
            archRing = smoothstep(0.010, 0.0018, abs(dArch - 0.0052)) * mMasonry * smoothstep(springY - 0.010, springY + 0.006, midWP.y);
            archOutlineFull = smoothstep(0.0038 + px, px * 0.35, abs(dArch - 0.0015)) * mMasonry;
            if (archRing > 0.02 && !isRefl) {
                float vAng = atan(midWP.y - springY, ax);
                voussoirJoint = smoothstep(0.08, 0.0, abs(fract(vAng * 5.0) - 0.5)) * archRing;
            }
            pierCap = smoothstep(0.0050, 0.0010, abs(midWP.y - springY)) * mMasonry;
            sunEdge = smoothstep(0.013, 0.001, abs(dArch)) * step(0.0, -ax) * mMasonry;
        } else if (arch == 2) {
            // --- GRANITE CLIFFSIDE STONE RETAINING WALL WITH BLIND ARCHED BUTTRESS BAYS ---
            mBody = 1.0;
            float span = CHUNK_W / 5.0;
            float ax = (fract((midWP.x - x0) / span) - 0.5) * span;
            float archR = 0.068;
            float springY = TRACK_Y - 0.098;
            float dArch = (midWP.y > springY) ? (length(vec2(ax, midWP.y - springY)) - archR) : (abs(ax) - archR);
            float mPier = smoothstep(-aa, aa, dArch);
            innerShadow = (1.0 - mPier) * 0.42;
            archRing = smoothstep(0.009, 0.0018, abs(dArch - 0.0048)) * mPier * smoothstep(springY - 0.008, springY + 0.008, midWP.y);
            archOutlineFull = smoothstep(0.0036 + px, px * 0.35, abs(dArch - 0.0014)) * mPier * 0.85;
            sunEdge = smoothstep(0.012, 0.001, abs(dArch)) * step(0.0, -ax) * mPier * 0.72;
        } else if (arch == 3) {
            // --- SOARING SINGLE-SPAN WATERFALL GORGE ARCH BRIDGE + TWIN FULL-ARCH SPANDRELS ---
            float gx = (lx - 0.50) * CHUNK_W;
            float mainW = 0.32 * CHUNK_W;
            float archCurve = TRACK_Y - 0.025 - 0.145 * pow(clamp(abs(gx) / mainW, 0.0, 1.2), 2.15);
            float inMainVoid = smoothstep(archCurve + aa, archCurve - aa, midWP.y) * step(abs(gx), mainW);

            float sideDist = abs(abs(gx) - 0.415 * CHUNK_W);
            float sideR = 0.044;
            float sideSpring = TRACK_Y - 0.072; // crown = -0.093 cleanly below deckBot!
            float dSide = (midWP.y > sideSpring)
                        ? (length(vec2(sideDist, midWP.y - sideSpring)) - sideR)
                        : (sideDist - sideR);
            float inSideVoid = smoothstep(aa, -aa, dSide);

            float voidMask = max(inMainVoid, inSideVoid);
            float mMasonry = 1.0 - voidMask;
            mBody = max(mBody, mMasonry);

            archRing = smoothstep(0.011, 0.002, abs(midWP.y - (archCurve + 0.006))) * step(abs(gx), mainW * 1.04) * mMasonry;
            float sideOutline = smoothstep(0.0038 + px, px * 0.35, abs(dSide - 0.0014)) * mMasonry;
            archOutlineFull = max(smoothstep(0.0042 + px, px * 0.35, abs(midWP.y - archCurve)) * step(abs(gx), mainW * 1.03), sideOutline);

            float innerCurve = TRACK_Y - 0.030 - 0.145 * pow(clamp(abs(gx + 0.014) / mainW, 0.0, 1.2), 2.15);
            float mSoffit = smoothstep(innerCurve - aa, innerCurve + aa, midWP.y) * inMainVoid;
            mBody = max(mBody, mSoffit);
            innerShadow = mSoffit;
            sunEdge = smoothstep(0.018, 0.002, abs(midWP.y - archCurve)) * step(0.0, -gx) * mMasonry;
        } else {
            // --- SNOWY ALPINE MEADOW CAUSEWAY WITH 2 STONE CULVERT ARCHES ---
            float culvX = abs(abs(lx - 0.50) - 0.25) * CHUNK_W;
            float culvR = 0.056;
            float culvSpring = LAKE_Y + 0.030;
            float dCulv = (midWP.y > culvSpring)
                        ? (length(vec2(culvX, midWP.y - culvSpring)) - culvR)
                        : (culvX - culvR);
            float mMasonry = smoothstep(-aa, aa, dCulv);
            mBody = max(mBody, mMasonry);
            archRing = smoothstep(0.010, 0.002, abs(dCulv - 0.005)) * mMasonry * smoothstep(culvSpring - 0.01, culvSpring + 0.01, midWP.y);
            archOutlineFull = smoothstep(0.0038 + px, px * 0.35, abs(dCulv - 0.0015)) * mMasonry;
            isMeadowSnow = (midWP.y < deckBot - 0.004) && (archRing < 0.25) && (isSeamPier < 0.25);
        }
    }

    if (isSeamPier > 0.01) {
        mBody = max(mBody, isSeamPier);
        innerShadow *= (1.0 - isSeamPier);
        sunEdge = max(sunEdge, smoothstep(0.006, 0.001, abs(seamPierDist - 0.020)) * isSeamPier * 0.45);
    }

    if (mBody <= 0.001 && paraMask <= 0.001) return vec4(0.0);

    float courseY = floor((TRACK_Y - midWP.y) * 95.0);
    float blockX  = floor(midWP.x * 48.0 + mod(courseY, 2.0) * 0.5);
    float blockTone = hash12(vec2(blockX, courseY)) - 0.5;
    float mortarH = smoothstep(0.07, 0.0, fract((TRACK_Y - midWP.y) * 95.0));

    if (isOverlay) {
        float deckLine = smoothstep(0.0030 + px, px * 0.3, abs(midWP.y - TRACK_Y));
        float botLine  = smoothstep(0.0022 + px, px * 0.3, abs(midWP.y - deckBot)) * mDeck;
        float rimGlow  = max(max(deckLine, botLine * 0.68), max(archOutlineFull * 0.96, archRing * 0.46));
        vec3 ovCol = mix(vec3(0.56, 0.88, 1.00), vec3(0.98, 0.84, 0.60), deckLine * 0.55 + archRing * 0.42);
        return vec4(ovCol * rimGlow * (0.90 + 0.20 * mid), max(mBody, paraMask * 0.5));
    }

    vec3 stoneMid  = vec3(0.25, 0.32, 0.43);
    vec3 stoneLit  = vec3(0.47, 0.48, 0.57);
    vec3 stoneDark = vec3(0.11, 0.16, 0.25);
    vec3 goldRim   = vec3(0.88, 0.68, 0.53);

    vec3 col = mix(stoneMid, stoneLit, 0.34);
    col += blockTone * 0.036;
    col -= mortarH * 0.036;
    col -= voussoirJoint * 0.080;

    col = mix(col, mix(stoneLit, goldRim, 0.42), archRing * 0.80);
    col = mix(col, stoneLit * 1.12, pierCap * 0.55);
    col = mix(col, goldRim, sunEdge * 0.48);
    col = mix(col, stoneDark, innerShadow * 0.88);

    if (isMeadowSnow) {
        float snowGrad = smoothstep(LAKE_Y, deckBot, midWP.y);
        vec3 snowBank = mix(vec3(0.36, 0.50, 0.70), vec3(0.84, 0.75, 0.72), snowGrad * 0.75);
        col = mix(col, snowBank, 0.86);
    }

    if (mDeck > 0.001) {
        float corniceLip = smoothstep(0.0038, 0.0008, abs(midWP.y - (deckBot + 0.002)));
        float railTop = smoothstep(0.0022, 0.0004, abs(midWP.y - (TRACK_Y + 0.001)));
        vec3 deckCol = mix(vec3(0.28, 0.34, 0.44), vec3(0.58, 0.55, 0.59), corniceLip * 0.68);
        deckCol = mix(deckCol, vec3(0.96, 0.80, 0.60), railTop * 0.78);
        col = mix(col, deckCol, mDeck);
    }

    if (paraMask > 0.001 && (arch == 0 || arch == 3)) {
        float post = smoothstep(0.18, 0.10, abs(fract(midWP.x * 26.0) - 0.5));
        float topRail = smoothstep(0.0016, 0.0004, abs(midWP.y - (TRACK_Y + 0.0055)));
        float pAlpha = max(post * 0.55, topRail * 0.75) * paraMask;
        col = mix(col, vec3(0.30, 0.36, 0.46), pAlpha);
        mBody = max(mBody, pAlpha);
    }

    if (!isRefl && mBody > 0.2 && midWP.y < LAKE_Y + 0.014) {
        float lap = smoothstep(LAKE_Y + 0.012, LAKE_Y + 0.001, midWP.y) * (0.55 + 0.45 * sin(midWP.x * 85.0 + u_time * 2.0));
        col = mix(col, vec3(0.76, 0.88, 0.94), lap * 0.35);
    }

    return vec4(col, mBody);
}

// --- Plane 4 (1.00x): Hero Miniature Vintage Steam Train + Golden Headlight + Seamless Steam ---

vec3 evalHeadlightBeam(vec2 sp, float locoFrontX, float bass, float drum, bool isOverlay) {
    vec2 lampPos = vec2(locoFrontX - 0.008, TRACK_Y + 0.036);
    vec2 d = sp - lampPos;
    if (d.x < -0.015 || d.x > 0.54 || d.y < -0.085 || d.y > 0.14) return vec3(0.0);

    float reach = 0.44 + 0.06 * bass + 0.05 * drum;
    float along = clamp(d.x / reach, 0.0, 1.0);
    float axisY = -0.028 * along;
    float halfSpread = 0.006 + 0.064 * pow(along, 0.86);
    float radial = abs(d.y - axisY) / max(halfSpread, 0.003);

    float cone = smoothstep(1.06, 0.14, radial) * smoothstep(0.0, 0.035, along) * pow(1.0 - along, 1.55);
    float innerCore = smoothstep(0.42, 0.0, radial) * pow(1.0 - along, 2.25) * 0.48;
    float lampStar = exp(-dot(d * vec2(54.0, 54.0), d * vec2(54.0, 54.0))) * 0.92;

    float railGlint = smoothstep(0.0042, 0.0008, abs(sp.y - (TRACK_Y + 0.001)))
                    * smoothstep(0.0, 0.03, d.x) * pow(1.0 - along, 1.40) * 0.92;

    float boost = 0.92 + 0.22 * bass + 0.18 * drum;
    // Rich warm golden-apricot vintage brass headlamp cone!
    vec3 warmOuter = vec3(1.00, 0.72, 0.28);
    vec3 creamCore = vec3(1.00, 0.90, 0.56);
    vec3 beamCol = mix(warmOuter, creamCore, clamp(innerCore + lampStar * 0.65, 0.0, 1.0));
    float intensity = (cone * 0.50 + innerCore * 0.78 + lampStar + railGlint) * boost;
    return beamCol * intensity * (isOverlay ? 1.05 : 0.76);
}

vec4 evalHeroTrain(vec2 sp, float locoFrontX, float scrollX, float px, float bass, float mid, float drum, float beatPulse, bool isOverlay) {
    float trainTailX = locoFrontX - 0.895;
    if (sp.x < trainTailX - 0.02 || sp.x > locoFrontX + 0.015 || sp.y < TRACK_Y - 0.012 || sp.y > TRACK_Y + 0.086) {
        return vec4(0.0);
    }

    float chugBounce = sin(scrollX * 38.0) * 0.00065 + drum * 0.0009;
    float y = sp.y - TRACK_Y - chugBounce;

    // --- A. VINTAGE STEAM LOCOMOTIVE ---
    if (sp.x >= locoFrontX - 0.152 && sp.x <= locoFrontX + 0.008) {
        float lx = sp.x - (locoFrontX - 0.148);

        float cowT = clamp((lx - 0.124) / 0.024, 0.0, 1.0);
        float cowTop = mix(0.021, 0.003, cowT);
        float mCow = smoothstep(0.123 - px, 0.125 + px, lx) * smoothstep(0.149 + px, 0.147 - px, lx)
                   * smoothstep(0.001 - px, 0.003 + px, y) * smoothstep(cowTop + px, cowTop - px, y);

        float mFrame = smoothstep(px, -px, sdBox(vec2(lx - 0.066, y - 0.017), vec2(0.064, 0.0055)));
        float mBoil  = smoothstep(px, -px, sdBox(vec2(lx - 0.084, y - 0.034), vec2(0.042, 0.0145)));
        float mCap   = smoothstep(px, -px, length(vec2((lx - 0.125) * 2.2, y - 0.034)) - 0.014);

        float sx = abs(lx - 0.114);
        float st = clamp((y - 0.045) / 0.026, 0.0, 1.0);
        float sw = mix(0.0054, 0.0088, pow(st, 1.5)) + 0.0024 * smoothstep(0.80, 1.0, st);
        float mStack = smoothstep(sw + px, sw - px, sx) * smoothstep(0.044 - px, 0.046 + px, y) * smoothstep(0.072 + px, 0.070 - px, y);

        float mDome1 = smoothstep(px, -px, length(vec2(lx - 0.088, (y - 0.047) * 1.15)) - 0.0082) * step(0.044, y);
        float mDome2 = smoothstep(px, -px, length(vec2(lx - 0.064, (y - 0.047) * 1.25)) - 0.0070) * step(0.044, y);

        float mCab     = smoothstep(px, -px, sdBox(vec2(lx - 0.024, y - 0.038), vec2(0.022, 0.020)));
        float mCabRoof = smoothstep(px, -px, sdBox(vec2(lx - 0.023, y - 0.0595), vec2(0.026, 0.0032)));

        float mLampBody = smoothstep(px, -px, sdBox(vec2(lx - 0.129, y - 0.036), vec2(0.0055, 0.0050)));
        float mLampLens = smoothstep(px, -px, length(vec2(lx - 0.134, y - 0.036)) - 0.0040);

        float dW1 = length(vec2(lx - 0.026, y - 0.0095)) - 0.0095;
        float dW2 = length(vec2(lx - 0.052, y - 0.0095)) - 0.0095;
        float dW3 = length(vec2(lx - 0.078, y - 0.0095)) - 0.0095;
        float dW4 = length(vec2(lx - 0.112, y - 0.0068)) - 0.0068;
        float dWheels = min(min(dW1, dW2), min(dW3, dW4));
        float mWheels = smoothstep(px, -px, dWheels);
        float wheelRim = smoothstep(0.0022, 0.0005, abs(dWheels + 0.0014)) * mWheels;

        float crankAng = -scrollX * 26.0;
        vec2 rodOff = vec2(cos(crankAng), sin(crankAng)) * 0.0042;
        float dRod = sdSegment(vec2(lx, y), vec2(0.026, 0.0095) + rodOff, vec2(0.078, 0.0095) + rodOff) - 0.0017;
        float mRod = smoothstep(px, -px, dRod);

        float mCabWin  = smoothstep(px, -px, sdBox(vec2(lx - 0.024, y - 0.043), vec2(0.0115, 0.0074)));
        float mFirebox = smoothstep(px, -px, sdBox(vec2(lx - 0.032, y - 0.018), vec2(0.0095, 0.0036)));

        float locoM = max(max(max(mCow, mFrame), max(mBoil, mCap)),
                          max(max(mStack, max(mDome1, mDome2)), max(max(mCab, mCabRoof), max(mLampBody, mWheels))));

        if (locoM > 0.001 || mLampLens > 0.001) {
            float winGlow = 0.96 + 0.20 * mid + 0.18 * drum + 0.12 * beatPulse;
            vec3 goldWin = vec3(1.00, 0.85, 0.44) * winGlow;
            vec3 fireCol = vec3(1.00, 0.44, 0.14) * (0.95 + 0.38 * drum);

            if (isOverlay) {
                float topRim = smoothstep(0.0032, 0.0006, abs(y - 0.0485)) * mBoil
                             + smoothstep(0.0030, 0.0006, abs(y - 0.0625)) * mCabRoof
                             + smoothstep(0.0026, 0.0005, abs(y - 0.0710)) * mStack;
                vec3 ov = vec3(0.68, 0.92, 1.00) * clamp(topRim + mRod * 0.72 + wheelRim * 0.50, 0.0, 1.0) * 0.88;
                ov = mix(ov, goldWin * 1.15, max(mCabWin, mLampLens));
                ov = max(ov, fireCol * mFirebox);
                return vec4(ov, max(locoM, mLampLens));
            }

            float cylSheen = exp(-pow((y - 0.042) / 0.007, 2.0)) * mBoil;
            vec3 ironCol  = vec3(0.065, 0.105, 0.155);
            vec3 steelRim = vec3(0.24, 0.35, 0.46);
            vec3 alpenRim = vec3(0.94, 0.70, 0.52);
            vec3 brassCol = vec3(0.82, 0.62, 0.34);

            vec3 col = ironCol;
            col = mix(col, steelRim, max(cylSheen * 0.55, wheelRim * 0.55));
            float topCatch = smoothstep(0.045, 0.049, y) * mBoil
                           + smoothstep(0.059, 0.063, y) * mCabRoof
                           + smoothstep(0.052, 0.055, y) * max(mDome1, mDome2)
                           + smoothstep(0.068, 0.072, y) * mStack;
            col = mix(col, alpenRim, clamp(topCatch, 0.0, 1.0) * 0.62);
            float band = smoothstep(0.0014, 0.0004, min(abs(lx - 0.072), abs(lx - 0.098))) * mBoil;
            col = mix(col, brassCol, max(band * 0.75, mRod * 0.72));
            col = mix(col, fireCol, mFirebox * 0.92);
            col = mix(col, goldWin, mCabWin);
            col = mix(col, vec3(1.00, 0.94, 0.72) * 1.15, mLampLens);
            return vec4(col, max(locoM, mLampLens));
        }
    }

    // --- B. COAL TENDER ---
    if (sp.x >= locoFrontX - 0.232 && sp.x <= locoFrontX - 0.148) {
        float tx = sp.x - (locoFrontX - 0.228);
        float mBody = smoothstep(px, -px, sdBox(vec2(tx - 0.037, y - 0.029), vec2(0.035, 0.015)));
        float coalH = 0.044 + 0.0085 * sin(clamp(tx / 0.072, 0.0, 1.0) * AV_PI) + 0.0022 * triWave(tx * 120.0);
        float mCoal = smoothstep(px, -px, y - coalH) * step(0.006, tx) * step(tx, 0.066) * step(0.040, y);
        float mCoup = smoothstep(px, -px, sdBox(vec2(tx - 0.076, y - 0.016), vec2(0.006, 0.0022)));
        float dTW = min(length(vec2(tx - 0.017, y - 0.0065)) - 0.0065,
                        length(vec2(tx - 0.056, y - 0.0065)) - 0.0065);
        float mTW = smoothstep(px, -px, dTW);

        float tm = max(max(mBody, mCoal), max(mCoup, mTW));
        if (tm > 0.001) {
            if (isOverlay) {
                float rim = smoothstep(0.0028, 0.0005, abs(y - 0.044)) * mBody;
                return vec4(vec3(0.64, 0.88, 1.00) * rim * 0.72, tm);
            }
            vec3 col = vec3(0.08, 0.12, 0.18);
            float stripe = smoothstep(0.0018, 0.0004, abs(y - 0.030)) * mBody;
            col = mix(col, vec3(0.80, 0.62, 0.36), stripe * 0.62);
            col = mix(col, vec3(0.04, 0.06, 0.10), mCoal);
            return vec4(col, tm);
        }
    }

    // --- C. 4 VINTAGE ALPINE PASSENGER CARRIAGES + GLOWING RUBY TAIL LANTERN ---
    float firstCarRight = locoFrontX - 0.236;
    float carLen = 0.152;
    float carPitch = 0.163;
    if (sp.x <= firstCarRight + 0.012 && sp.x >= firstCarRight - 4.0 * carPitch - 0.015) {
        float distFromFront = firstCarRight - sp.x;
        float carIdx = floor(distFromFront / carPitch);

        vec2 tailPos = vec2(firstCarRight - 3.0 * carPitch - carLen - 0.004, 0.028);
        float dTail = length(vec2(sp.x - tailPos.x, y - tailPos.y));
        float tailLamp = smoothstep(0.0045 + px, 0.0015, dTail);
        float tailHalo = exp(-dTail * 95.0) * 0.65;

        if (carIdx >= 0.0 && carIdx < 4.0) {
            float localX = carLen - (distFromFront - carIdx * carPitch);
            if (localX > carLen) {
                float mCoup = smoothstep(px, -px, sdBox(vec2(localX - carLen - 0.0055, y - 0.016), vec2(0.0065, 0.0024)));
                if (mCoup > 0.001) {
                    return vec4(isOverlay ? vec3(0.0) : vec3(0.07, 0.10, 0.15), mCoup);
                }
                return vec4(0.0);
            }

            float cx = localX - carLen * 0.5;
            float mCoach = smoothstep(px, -px, sdBox(vec2(cx, y - 0.0295), vec2(carLen * 0.485, 0.0175)));
            float roofArch = 0.0505 - 0.0038 * pow(abs(cx) / (carLen * 0.50), 2.4);
            float mRoof = smoothstep(carLen * 0.505 + px, carLen * 0.500 - px, abs(cx))
                        * smoothstep(0.0455 - px, 0.0470 + px, y)
                        * smoothstep(roofArch + px, roofArch - px, y);
            float mClerestory = smoothstep(px, -px, sdBox(vec2(cx, y - 0.0525), vec2(carLen * 0.36, 0.0030)));

            float mUnder = smoothstep(px, -px, sdBox(vec2(cx, y - 0.0105), vec2(carLen * 0.42, 0.0032)));
            float wx1 = abs(abs(cx) - 0.044);
            float wx2 = abs(abs(cx) - 0.059);
            float dCW = min(length(vec2(wx1, y - 0.0058)) - 0.0058,
                            length(vec2(wx2, y - 0.0058)) - 0.0058);
            float mCW = smoothstep(px, -px, dCW);

            float carM = max(max(mCoach, max(mRoof, mClerestory)), max(mUnder, mCW));
            if (carM <= 0.001) {
                if (tailHalo > 0.01) return vec4(vec3(1.0, 0.25, 0.16) * (tailLamp + tailHalo), max(tailLamp, tailHalo));
                return vec4(0.0);
            }

            float winZone = step(abs(cx), carLen * 0.42);
            float winPitch = (carLen * 0.84) / 5.0;
            float wIdx = floor((cx + carLen * 0.42) / winPitch);
            float wU = fract((cx + carLen * 0.42) / winPitch) - 0.5;
            float wx = wU * winPitch;
            float wy = y - 0.0325;
            float dWin = sdBox(vec2(wx, wy), vec2(winPitch * 0.31, 0.0072)) - 0.0018;
            float mWin = smoothstep(px * 1.1, -px * 0.9, dWin) * winZone * mCoach;
            float winRimGlow = smoothstep(0.0045, 0.0, max(dWin, 0.0)) * winZone * mCoach * 0.22;

            float wh = hash12(vec2(wIdx + 3.1, carIdx * 7.3 + 1.9));
            float beatGlow = 0.86 + 0.16 * wh + 0.24 * mid + 0.20 * drum + 0.16 * beatPulse;
            float paneRadial = length(vec2(wx / (winPitch * 0.38), wy / 0.010));
            vec3 winCore = vec3(1.00, 0.94, 0.70);
            vec3 winEdge = vec3(0.98, 0.62, 0.22);
            vec3 winCol  = mix(winCore, winEdge, clamp(paneRadial * 0.78, 0.0, 1.0)) * beatGlow;

            float bar = smoothstep(0.0009, 0.0002, abs(wy - 0.0038)) * mWin * 0.24;
            winCol *= (1.0 - bar);

            if (isOverlay) {
                float roofLine = smoothstep(0.0024, 0.0005, abs(y - roofArch)) * mRoof
                               + smoothstep(0.0020, 0.0004, abs(y - 0.0552)) * mClerestory;
                float botLine = smoothstep(0.0018, 0.0004, abs(y - 0.013)) * mCoach * 0.45;
                vec3 ov = vec3(0.66, 0.90, 1.00) * clamp(roofLine + botLine, 0.0, 1.0) * 0.80;
                ov = mix(ov, winCol * 1.15, mWin);
                ov += vec3(1.0, 0.26, 0.18) * (tailLamp + tailHalo * 0.7);
                return vec4(ov, max(carM, tailLamp));
            }

            vec3 bodyLo = vec3(0.24, 0.09, 0.14);
            vec3 bodyHi = vec3(0.40, 0.14, 0.20);
            vec3 coachCol = mix(bodyLo, bodyHi, smoothstep(0.015, 0.044, y));
            coachCol += vec3(0.95, 0.56, 0.22) * winRimGlow;

            float stripe = smoothstep(0.0018, 0.0005, abs(y - 0.0215)) * mCoach;
            coachCol = mix(coachCol, vec3(0.90, 0.78, 0.58), stripe * 0.82);

            vec3 roofCol = vec3(0.11, 0.16, 0.24);
            float roofCatch = smoothstep(roofArch - 0.0032, roofArch, y) * mRoof
                            + smoothstep(0.0535, 0.0556, y) * mClerestory;
            roofCol = mix(roofCol, vec3(0.94, 0.72, 0.55), clamp(roofCatch, 0.0, 1.0) * 0.65);

            vec3 col = vec3(0.06, 0.09, 0.14);
            col = mix(col, coachCol, mCoach);
            col = mix(col, roofCol, max(mRoof, mClerestory));
            col = mix(col, winCol, mWin);
            col += vec3(1.0, 0.26, 0.16) * (tailLamp + tailHalo * 0.6);
            return vec4(col, max(carM, tailLamp));
        } else if (tailHalo > 0.01) {
            return vec4(vec3(1.0, 0.25, 0.16) * (tailLamp + tailHalo), max(tailLamp, tailHalo));
        }
    }

    return vec4(0.0);
}

// Lush Seamless Billowing Gouache Steam Plume anchored right inside the smokestack mouth!
vec4 evalSteamPlume(vec2 sp, float locoFrontX, float px, float bass, float mid, float drum, bool isOverlay) {
    vec2 stackTop = vec2(locoFrontX - 0.034, TRACK_Y + 0.071);
    if (sp.x > stackTop.x + 0.055 || sp.x < stackTop.x - 0.82 || sp.y < stackTop.y - 0.015 || sp.y > stackTop.y + 0.30) {
        return vec4(0.0);
    }

    float bestCov = 0.0;
    vec3 bestCol = vec3(0.0);
    float swell = 1.0 + 0.28 * drum + 0.18 * bass;

    // Steady pulsing steam collar emerging directly out of the flared smokestack lip (ZERO gap!)
    {
        vec2 dq = sp - (stackTop + vec2(-0.004, 0.007));
        float jr = (0.011 + 0.003 * sin(u_audioTime * 9.0)) * swell;
        float jd = length(vec2(dq.x * 0.9, dq.y * 0.85)) / jr;
        float jm = smoothstep(1.06, 0.45, jd);
        if (jm > 0.002) {
            vec3 jCol = isOverlay ? vec3(1.00, 0.88, 0.64) : vec3(1.00, 0.93, 0.80);
            bestCol = jCol;
            bestCov = jm * (isOverlay ? 0.78 : 0.90);
        }
    }

    // 14 overlapping billowy gouache puffs trailing gracefully up and back over the carriages!
    for (int i = 0; i < 14; i++) {
        float fi = float(i);
        float age = fract(u_audioTime * 0.34 + fi / 14.0);
        float pxOff = -0.004 - 0.72 * pow(age, 0.96);
        float pyOff =  0.006 + 0.160 * pow(age, 0.72) + 0.010 * sin(age * 7.5 + fi * 1.9 + u_time * 0.85);
        vec2 c = stackTop + vec2(pxOff, pyOff);

        float rad = mix(0.013, 0.056, pow(age, 0.60)) * (0.92 + 0.16 * hash11(fi * 17.3 + 2.1)) * swell;
        vec2 d = sp - c;
        if (abs(d.x) > rad * 1.68 || abs(d.y) > rad * 1.48) continue;

        float d1 = length(vec2(d.x * 0.86, d.y * 1.05)) / rad;
        float d2 = length(d - vec2(-rad * 0.44, -rad * 0.08)) / (rad * 0.78);
        float d3 = length(d - vec2( rad * 0.38,  rad * 0.14)) / (rad * 0.74);
        float dist = min(d1, min(d2, d3));

        float fadeLife = smoothstep(0.0, 0.03, age) * pow(1.0 - age, 0.76);
        float puffM = smoothstep(1.04, 0.56, dist) * fadeLife;
        if (puffM <= 0.002) continue;

        float lightGrad = clamp(0.55 + (d.y / max(rad, 0.01)) * 0.56 + (d.x / max(rad, 0.01)) * 0.22, 0.0, 1.0);
        float warmStack = exp(-age * 4.4);

        vec3 pCol;
        if (isOverlay) {
            // Soft luminous glowing billowy steam (filled soft cream-gold / silver-cyan cloud, no hollow rings!)
            vec3 ovLit = mix(vec3(0.72, 0.90, 1.00), vec3(1.00, 0.86, 0.58), warmStack * 0.76 + lightGrad * 0.30);
            pCol = ovLit * (0.58 + 0.42 * lightGrad) * (0.78 + 0.32 * drum + 0.20 * bass);
        } else {
            vec3 creamTop = vec3(1.00, 0.95, 0.88) + vec3(0.02, 0.01, 0.0) * drum;
            vec3 peachMid = vec3(0.95, 0.79, 0.69);
            vec3 lavBelly = vec3(0.50, 0.55, 0.72);
            pCol = mix(lavBelly, mix(peachMid, creamTop, smoothstep(0.30, 0.80, lightGrad)), smoothstep(0.06, 0.56, lightGrad));
            pCol = mix(pCol, vec3(1.00, 0.88, 0.66), warmStack * 0.44);
        }

        float alpha = puffM * (isOverlay ? 0.60 : 0.85);
        bestCol = mix(bestCol, pCol, clamp(alpha / max(bestCov + alpha, 1e-4), 0.0, 1.0));
        bestCov = clamp(bestCov + alpha * (1.0 - bestCov * 0.68), 0.0, isOverlay ? 0.82 : 0.94);
    }

    return vec4(bestCol, bestCov);
}

// --- Plane 5 (1.22x): Foreground Deep-Shadowed Spruce Silhouettes & Organic Rocky Shoulders ---

vec4 evalForegroundSpruces(vec2 sp, float scrollX, float px, float bass, bool isOverlay) {
    if (sp.y > 0.04) return vec4(0.0);

    vec2 fgWP = vec2(sp.x + scrollX * 1.22 + 0.18, sp.y);
    float mask = 0.0;
    float rim  = 0.0;
    float contour = 0.0;

    if (sp.y < -0.37) {
        float rockWave = 0.5 + 0.5 * sin(fgWP.x * 1.75 + 0.9) * cos(fgWP.x * 0.85 - 0.3);
        float shoulder = smoothstep(0.42, 0.90, rockWave);
        float organic = (vnoise2(vec2(fgWP.x * 3.8, 2.7)) - 0.5) * 0.036 * shoulder;
        float rockTop = -0.502 + 0.088 * shoulder + organic;
        float mRock = smoothstep(px * 1.5, -px * 1.5, sp.y - rockTop);
        mask = max(mask, mRock);
        float rLine = smoothstep(0.0026 + px, px * 0.3, abs(sp.y - rockTop)) * mRock;
        rim = max(rim, rLine * 0.58);
        contour = max(contour, rLine * 0.55);
    }

    float cellW = 0.46;
    float cid = floor(fgWP.x / cellW);
    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float h1 = hash11(id * 37.1 + 6.4);
        if (h1 < 0.46) continue;

        float h2 = hash11(id * 71.3 + 2.1);
        float h3 = hash11(id * 19.7 + 9.8);
        float sway = sin(u_time * 1.2 + id * 2.3) * 0.0028 * (1.0 + 0.7 * bass);

        float tx = (id + 0.25 + 0.50 * h2) * cellW;
        float th = 0.160 + 0.150 * pow(h3, 1.35);
        float tw = th * (0.30 + 0.07 * h1);
        float baseY = -0.506;
        vec2 q = vec2(fgWP.x - tx - sway * clamp((sp.y - baseY) / th, 0.0, 1.0), sp.y - baseY);
        vec3 tRes = evalSpruceTree(q, th, tw, id * 5.3 + 1.0, px);
        mask = max(mask, tRes.x);
        rim  = max(rim, tRes.y);
        contour = max(contour, tRes.z);

        if (h1 > 0.60) {
            float tx2 = tx + (h2 > 0.5 ? 0.084 : -0.080);
            float th2 = th * (0.58 + 0.20 * h2);
            vec2 q2 = vec2(fgWP.x - tx2 - sway * 0.6 * clamp((sp.y - baseY) / th2, 0.0, 1.0), sp.y - baseY);
            vec3 tRes2 = evalSpruceTree(q2, th2, th2 * 0.34, id * 9.7 + 4.1, px);
            mask = max(mask, tRes2.x);
            rim  = max(rim, tRes2.y * 0.85);
            contour = max(contour, tRes2.z * 0.85);
        }
    }

    if (mask <= 0.001) return vec4(0.0);

    if (isOverlay) {
        vec3 ov = vec3(0.46, 0.84, 0.96) * contour * 0.78;
        return vec4(ov, mask);
    }

    vec3 deepPine = vec3(0.024, 0.068, 0.102);
    vec3 rimCol   = vec3(0.12, 0.28, 0.33);
    vec3 col = mix(deepPine, rimCol, rim * 0.75);
    return vec4(col, mask);
}

// =========================================================================
// MAIN SCENE RENDERER
// =========================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    vec2 sp = (fragCoord - 0.5 * res) / res.y;

    bool isOverlay = (u_blendMode != 0);

    float bass = clamp(u_bass, 0.0, 1.2);
    float mid  = clamp(u_mid, 0.0, 1.2);
    float treb = clamp(u_treble, 0.0, 1.2);
    float drum = clamp(u_drum, 0.0, 1.2);
    float spLow = u_spectrum[2];
    float spMid = u_spectrum[8];
    float spHi  = u_spectrum[14];
    float spAir = u_spectrum[20];
    float beatPulse = exp(-fract(u_beatCount) * 4.5);

    float scrollX = u_time * 0.085 + u_audioTime * 0.055;
    float skyX = sp.x + scrollX * 0.15;
    vec2 midWP = vec2(sp.x + scrollX * 0.90 + 0.42, sp.y);

    float locoFrontX = 0.25 + 0.040 * sin(u_time * 0.20);

    // -----------------------------------------------------------------
    // 1. SKY OR GLASSY GLACIAL FJORD LAKE BASE + SERENE REFLECTIONS
    // -----------------------------------------------------------------
    vec3 col = vec3(0.0);

    if (sp.y >= LAKE_Y) {
        if (!isOverlay) {
            col = evalSkyGradient(sp.y, skyX, bass, mid);
        }
        col += evalSkyDecor(sp, skyX, px, mid, treb, spMid, spAir, isOverlay);

        evalMountainRanges(col, sp, scrollX, px, mid, bass, isOverlay, false);
        evalMidgroundBackScene(col, midWP, px, mid, treb, drum, spHi, isOverlay);

        vec4 viad = evalViaductStructure(midWP, px, mid, bass, isOverlay, false);
        if (viad.a > 0.001) {
            col = mix(col, viad.rgb, viad.a);
        }
    } else {
        float waterDepth = clamp((LAKE_Y - sp.y) / (LAKE_Y + 0.50), 0.0, 1.0);
        // Fine glassy alpine lake micro-ripples (serene reflection, zero thick zigzags!)
        float waveNoise = vnoise2(vec2(midWP.x * 5.2, sp.y * 56.0 + u_time * 0.35));
        float ripPhase  = sp.y * 320.0 + u_time * 1.45 + waveNoise * 4.6;
        float ripDisp   = sin(ripPhase) * (0.0007 + 0.0022 * waterDepth) * (1.0 + 0.42 * bass + 0.22 * spLow);

        vec2 reflSP    = vec2(sp.x + ripDisp, 2.0 * LAKE_Y - sp.y);
        vec2 reflMidWP = vec2(midWP.x + ripDisp * 1.1, reflSP.y);

        if (!isOverlay) {
            vec3 reflCol = evalSkyGradient(reflSP.y, reflSP.x + scrollX * 0.15, bass, mid);
            evalMountainRanges(reflCol, reflSP, scrollX, px, mid, bass, false, true);

            vec4 viadRefl = evalViaductStructure(reflMidWP, px, mid, bass, false, true);
            if (viadRefl.a > 0.001) {
                float pierFade = smoothstep(0.60, 0.06, waterDepth);
                reflCol = mix(reflCol, viadRefl.rgb * 0.78, viadRefl.a * (0.50 + 0.44 * pierFade));
            }

            vec3 fjordTint = mix(vec3(0.07, 0.20, 0.32), vec3(0.035, 0.10, 0.19), waterDepth);
            float reflWeight = mix(0.65, 0.32, pow(waterDepth, 0.85));
            col = mix(fjordTint, reflCol * vec3(0.84, 0.90, 0.96), reflWeight);

            // Delicate horizontal mid-century gouache water highlight dashes
            float rowBand = smoothstep(0.66, 0.96, sin(ripPhase * 0.82));
            float dashLen = smoothstep(0.38, 0.76, vnoise2(vec2(midWP.x * 2.2 - u_time * 0.06, floor(sp.y * 96.0) * 1.37)));
            vec3 ripLight = mix(vec3(0.86, 0.68, 0.58), vec3(0.42, 0.72, 0.84), smoothstep(0.08, 0.70, waterDepth));
            col = mix(col, ripLight, rowBand * dashLen * (0.13 + 0.07 * mid));

            float shoreLine = smoothstep(0.0036, 0.0006, LAKE_Y - sp.y);
            col = mix(col, vec3(0.66, 0.82, 0.90), shoreLine * 0.36);
        } else {
            vec3 ovRefl = vec3(0.0);
            evalMountainRanges(ovRefl, reflSP, scrollX, px, mid, bass, true, true);
            float shimmerSlice = 0.40 + 0.60 * smoothstep(0.1, 0.9, sin(ripPhase));
            col = ovRefl * shimmerSlice * mix(0.36, 0.12, waterDepth);
        }

        // Warm golden broken horizontal shimmer reflecting the Hero Train's windows & headlight!
        float firstCarRight = locoFrontX - 0.236;
        float trainSpanL = firstCarRight - 4.0 * 0.163;
        if (sp.x > trainSpanL - 0.05 && sp.x < locoFrontX + 0.32) {
            float shimmerWave = smoothstep(-0.15, 0.85, sin(sp.y * 280.0 + u_time * 2.5 + waveNoise * 4.5));
            float shimmerEnv  = smoothstep(0.0, 0.04, waterDepth) * exp(-waterDepth * 3.0);

            float dCar = firstCarRight - (sp.x + ripDisp * 2.0);
            float cFrac = fract(dCar / 0.163);
            float carMask = step(0.0, dCar) * step(dCar, 4.0 * 0.163)
                          * smoothstep(0.04, 0.14, cFrac) * smoothstep(0.96, 0.86, cFrac);
            float carGlow = carMask * shimmerWave * shimmerEnv * (0.26 + 0.14 * mid + 0.12 * drum);

            float headZone = smoothstep(locoFrontX - 0.04, locoFrontX + 0.05, sp.x)
                           * smoothstep(locoFrontX + 0.32, locoFrontX + 0.06, sp.x);
            float headGlow = headZone * shimmerWave * shimmerEnv * (0.28 + 0.15 * bass);
            col += vec3(1.00, 0.78, 0.40) * (carGlow + headGlow) * (isOverlay ? 0.90 : 0.68);
        }

        float cidW = floor(midWP.x / CHUNK_W);
        int archW = sceneArchetype(cidW);
        if (archW == 1) {
            float lxW = (midWP.x - cidW * CHUNK_W) / CHUNK_W;
            float vilEnv = smoothstep(0.16, 0.32, lxW) * smoothstep(0.88, 0.72, lxW);
            float vilRip = smoothstep(0.0, 0.85, sin(sp.y * 240.0 + u_time * 2.2 + waveNoise * 3.0)) * exp(-waterDepth * 3.8);
            col += vec3(1.00, 0.78, 0.42) * vilEnv * vilRip * 0.15;
        } else if (archW == 3) {
            float lxW = (midWP.x - cidW * CHUNK_W) / CHUNK_W;
            float wfPool = exp(-pow((lxW - 0.50) / 0.088, 2.0)) * exp(-waterDepth * 3.6);
            float wfRip = 0.5 + 0.5 * sin(sp.y * 280.0 - u_audioTime * 5.2 + waveNoise * 3.0);
            col += vec3(0.76, 0.94, 1.00) * wfPool * wfRip * (0.42 + 0.18 * treb);
        }
    }

    // -----------------------------------------------------------------
    // 4. HERO STEAM TRAIN, WARM WINDOW SPILL, HEADLIGHT BEAM & STEAM PLUME
    // -----------------------------------------------------------------
    if (sp.y > TRACK_Y - 0.036 && sp.y < TRACK_Y + 0.015 && sp.x > locoFrontX - 0.89 && sp.x < locoFrontX - 0.10) {
        float spillY = exp(-pow((sp.y - (TRACK_Y - 0.004)) / 0.018, 2.0));
        float spillX = smoothstep(locoFrontX - 0.89, locoFrontX - 0.84, sp.x)
                     * smoothstep(locoFrontX - 0.11, locoFrontX - 0.22, sp.x);
        col += vec3(1.00, 0.72, 0.32) * spillY * spillX * (0.16 + 0.08 * mid + 0.06 * drum);
    }

    col += evalHeadlightBeam(sp, locoFrontX, bass, drum, isOverlay);

    vec4 steam = evalSteamPlume(sp, locoFrontX, px, bass, mid, drum, isOverlay);
    if (steam.a > 0.001) {
        if (!isOverlay) {
            col = mix(col, steam.rgb, steam.a);
        } else {
            col = max(col, steam.rgb * steam.a);
        }
    }

    vec4 train = evalHeroTrain(sp, locoFrontX, scrollX, px, bass, mid, drum, beatPulse, isOverlay);
    if (train.a > 0.001) {
        col = mix(col, train.rgb, train.a);
    }

    // -----------------------------------------------------------------
    // 5. FOREGROUND DARK SPRUCE SILHOUETTES & ROCKY SHOULDERS (1.22x)
    // -----------------------------------------------------------------
    vec4 fg = evalForegroundSpruces(sp, scrollX, px, bass, isOverlay);
    if (fg.a > 0.001) {
        col = mix(col, fg.rgb, fg.a);
    }

    // -----------------------------------------------------------------
    // 6. SUBTLE MID-CENTURY GOUACHE PAPER TOOTH & VIGNETTE (Normal mode)
    // -----------------------------------------------------------------
    if (!isOverlay) {
        float tooth1 = vnoise2(fragCoord * 0.42) - 0.5;
        float tooth2 = vnoise2(vec2(fragCoord.x * 0.12, fragCoord.y * 0.26)) - 0.5;
        float gouache = tooth1 * 0.020 + tooth2 * 0.013;
        col += vec3(gouache * 1.02, gouache * 0.98, gouache * 0.92);

        float vig = 1.0 - 0.15 * dot(sp * vec2(0.55, 0.85), sp * vec2(0.55, 0.85));
        col *= vig;
    }

    return clamp(col, 0.0, 1.0);
}
