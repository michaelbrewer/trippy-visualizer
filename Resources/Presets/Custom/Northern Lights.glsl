// Northern Lights — Arctic starlit sky, sweeping Aurora Borealis & glacial lake reflection (OpenGL 4.1 GLSL)
// Reacts to: u_spectrum[24] (aurora vertical curtain rays), u_mid & u_treble (curtain shimmer & stars), u_bass (glacial lake ripples), u_drum (lower-border aurora surge)

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 43.17);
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

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 r = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * vnoise2(p);
        p = r * p * 2.04 + vec2(13.1, 7.7);
        a *= 0.5;
    }
    return v;
}

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// Ridged multifractal for razor-sharp serrated Arctic alpine peaks
float ridgedFbm(float x, float seed) {
    float v = 0.0;
    float a = 0.52;
    float freq = 1.0;
    float weight = 1.0;
    for (int i = 0; i < 5; i++) {
        float n = vnoise2(vec2(x * freq + seed, seed * 2.3 + float(i) * 4.1));
        float ridge = 1.0 - abs(n * 2.0 - 1.0);
        ridge *= ridge * weight;
        weight = clamp(ridge * 1.8, 0.25, 1.0);
        v += ridge * a;
        freq *= 2.15;
        a *= 0.48;
    }
    return v;
}

// Smoothly interpolated 24-band spectrum lookup for x in [0, 1]
float sampleSpectrum(float x) {
    float f = clamp(x, 0.0, 1.0) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    float frac = f - float(i0);
    return mix(u_spectrum[i0], u_spectrum[i1], frac * frac * (3.0 - 2.0 * frac));
}

// Organic non-grid Arctic starfield using rotated layers with full cell jitter
vec3 arcticStars(vec2 uv) {
    vec3 stars = vec3(0.0);
    for (int layer = 0; layer < 3; layer++) {
        float scale = (layer == 0) ? 38.0 : ((layer == 1) ? 76.0 : 132.0);
        float angle = (layer == 0) ? 0.37 : ((layer == 1) ? 1.14 : 2.21);
        vec2 p = rot2(angle) * (uv * scale) + float(layer) * 31.7;
        vec2 id = floor(p);
        vec2 f = fract(p) - 0.5;
        float r = hash21(id + float(layer) * 19.3);
        float cut = (layer == 0) ? 0.952 : ((layer == 1) ? 0.942 : 0.932);
        if (r > cut) {
            vec2 off = vec2(fract(r * 31.7), fract(r * 83.1)) - 0.5;
            vec2 d = f - off * 0.78;
            float dist = length(d);
            float radius = (layer == 0) ? 0.112 : ((layer == 1) ? 0.082 : 0.065);
            float core = 1.0 - smoothstep(radius * 0.12, radius, dist);
            float twinkle = 0.62 + 0.38 * sin(u_time * (2.4 + fract(r * 17.0) * 4.0) + r * 95.0);
            vec3 hue = mix(vec3(0.70, 0.87, 1.0), vec3(1.0, 0.92, 0.78), fract(r * 59.3));
            float mag = (layer == 0) ? 0.95 : ((layer == 1) ? 0.62 : 0.38);

            if (layer == 0 && r > 0.991) {
                float crossGlint = exp(-abs(d.x) * 44.0) * exp(-abs(d.y) * 7.5)
                                 + exp(-abs(d.y) * 44.0) * exp(-abs(d.x) * 7.5);
                core += crossGlint * 0.54 * (0.65 + u_treble * 0.95);
            }
            stars += hue * core * twinkle * mag * (0.70 + u_treble * 0.85);
        }
    }
    return stars;
}

// Single sweeping ethereal Aurora Borealis curtain ribbon with finely striated vertical magnetic-field rays
vec3 auroraCurtain(
    vec2 uv,
    float horizonY,
    float baseOffset,
    float arcSlope,
    float waveFreq,
    float waveAmp,
    float speed,
    float rayReach,
    float phase,
    vec3 colLow,
    vec3 colMid,
    vec3 colHigh,
    vec3 colTip,
    float intensity
) {
    float el = uv.y - horizonY;
    if (el <= 0.0) return vec3(0.0);

    float t = u_time * speed + u_audioTime * speed * 0.55;

    // Perspective magnetic-field ray convergence toward Arctic zenith crown so vertical drapes fan naturally
    float tiltX = uv.x * (1.0 - el * 0.36);

    // Sweeping sinuous S-curved magnetic curtain footprint across the polar sky
    float s1 = sin(tiltX * waveFreq + t + phase) * waveAmp;
    float s2 = cos(tiltX * waveFreq * 1.92 - t * 0.74 + phase * 1.6) * waveAmp * 0.44;
    float s3 = (fbm2(vec2(tiltX * 1.6 + t * 0.24, phase * 1.3)) - 0.5) * waveAmp * 1.05;

    float ribbonY = horizonY + baseOffset + tiltX * arcSlope + s1 + s2 + s3;
    float dy = uv.y - ribbonY;

    // Smoothly interpolated 24-band spectrum drives vertical ray pillar height & intensity
    float specPos = clamp(tiltX * 0.54 + 0.5, 0.0, 1.0);
    float spec = sampleSpectrum(specPos);
    float height = rayReach * (0.68 + spec * 0.65 + u_mid * 0.24);

    if (dy < -0.045 || dy > height * 1.45) return vec3(0.0);

    float h = clamp(dy / max(height, 0.01), 0.0, 1.35);
    float lowerCut = smoothstep(-0.018, 0.014, dy);
    float upwardFade = exp(-max(0.0, h) * 2.45) * (1.0 - smoothstep(0.70, 1.32, h));

    // Fine vertical magnetic-field curtain pleats & luminous striations locked to field-line coord tiltX
    float rayX = tiltX * 14.5 + s1 * 4.2 + t * 0.52;
    float r1 = vnoise2(vec2(rayX, h * 0.55 - t * 0.14 + phase));
    float r2 = vnoise2(vec2(rayX * 2.8 - t * 0.92, h * 1.05 + phase * 2.0));
    float r3 = pow(0.5 + 0.5 * sin(rayX * 4.2 - u_audioTime * 2.6 + r1 * 5.2), 2.0);
    float fineStreaks = pow(clamp(r1 * 0.46 + r2 * 0.34 + r3 * 0.30, 0.0, 1.0), 1.85);

    // Organic curtain density breaks along the ribbon so dark starry sky breathes between glowing folds!
    float densityBreak = smoothstep(0.18, 0.78, vnoise2(vec2(tiltX * 2.4 - t * 0.32, phase * 3.1 + 1.4)));
    float foldSlope = abs(cos(tiltX * waveFreq + t + phase) * waveFreq * waveAmp);
    float foldBright = 0.65 + smoothstep(0.04, 0.26, foldSlope) * 0.85;

    float drapery = (0.18 + fineStreaks * (1.55 + u_treble * 0.85)) * (0.32 + 0.68 * densityBreak) * foldBright;

    // Authentic altitude emission spectrum:
    // Vivid emerald green -> aquamarine cyan -> deep royal violet -> electric magenta upper tips
    vec3 c = mix(colLow, colMid, smoothstep(0.08, 0.36, h));
    c = mix(c, colHigh, smoothstep(0.28, 0.64, h));
    c = mix(c, colTip, smoothstep(0.58, 1.02, h));

    // Pleated luminous lower emission skirt (modulated by fineStreaks so it looks like living light, never a solid wire!)
    float lowerGlow = exp(-abs(dy - 0.008) * 42.0) * lowerCut * (0.28 + fineStreaks * 0.95) * (0.35 + 0.65 * densityBreak);
    // Rare magenta-crimson nitrogen lower fringe flickering along the curtain base on drum hits
    float drumFringe = exp(-abs(dy + 0.004) * 72.0) * (0.22 + u_drum * 0.95 + u_bass * 0.22) * (0.25 + fineStreaks * 0.85) * densityBreak;

    float horizEnv = 1.0 - smoothstep(0.58, 1.02, abs(uv.x));
    float env = lowerCut * upwardFade * drapery * (0.35 + 0.65 * horizEnv) * (0.72 + spec * 0.68 + u_mid * 0.28);

    vec3 outCol = c * env
                + mix(colLow, vec3(0.32, 1.0, 0.68), 0.30) * lowerGlow * (0.45 + 0.55 * horizEnv)
                + vec3(1.0, 0.14, 0.56) * drumFringe * (0.40 + 0.60 * horizEnv);
    return outCol * intensity;
}

// Multi-layered sweeping Aurora Borealis vault with breathing starry night sky
vec3 evalAurora(vec2 uv, float horizonY) {
    float el = uv.y - horizonY;
    if (el <= 0.0) return vec3(0.0);

    vec3 aurora = vec3(0.0);

    // 1. Low sweeping emerald-cyan ribbon dancing right above the jagged alpine range
    aurora += auroraCurtain(
        uv, horizonY,
        0.135, -0.045, 2.35, 0.062, 0.19, 0.26, 0.5,
        vec3(0.06, 0.98, 0.48),
        vec3(0.04, 0.88, 0.84),
        vec3(0.46, 0.18, 0.96),
        vec3(0.90, 0.14, 0.70),
        0.58
    );

    // 2. Hero Sweeping Main Curtain: vivid emerald -> cyan -> violet -> magenta sweeping across the sky
    aurora += auroraCurtain(
        uv, horizonY,
        0.215, 0.092, 2.85, 0.088, 0.28, 0.36, 2.1,
        vec3(0.06, 1.00, 0.42),
        vec3(0.04, 0.92, 0.80),
        vec3(0.54, 0.15, 1.00),
        vec3(0.98, 0.14, 0.66),
        0.92
    );

    // 3. Upper Sweeping Counter-Arc Curtain: cyan-violet-magenta coronal ribbons higher in the starlit sky
    aurora += auroraCurtain(
        uv, horizonY,
        0.345, -0.095, 3.15, 0.072, 0.32, 0.30, 4.7,
        vec3(0.08, 0.94, 0.72),
        vec3(0.24, 0.56, 1.00),
        vec3(0.72, 0.16, 0.98),
        vec3(1.00, 0.18, 0.62),
        0.68
    );

    aurora *= smoothstep(0.0, 0.055, el);
    return aurora;
}

// Far jagged Arctic alpine peaks silhouette height above horizonY
float farMountainHeight(float x) {
    // Glacial fjord opening near center-left, flanked by dramatic jagged Lofoten alpine fangs
    float valley = 0.34 + 0.66 * smoothstep(0.06, 0.76, abs(x - 0.02));
    float jagged = ridgedFbm(x * 2.9 + 1.4, 2.3);
    float fineCrags = ridgedFbm(x * 8.2 - 3.1, 6.7) * 0.040;

    float h = (0.026 + jagged * 0.145 + fineCrags) * valley;
    // Dramatic sharp triangular Arctic spires
    h += max(0.0, 1.0 - abs(x + 0.54) * 3.8) * 0.132;
    h += max(0.0, 1.0 - abs(x + 0.25) * 5.6) * 0.075;
    h += max(0.0, 1.0 - abs(x - 0.36) * 4.0) * 0.125;
    h += max(0.0, 1.0 - abs(x - 0.66) * 3.5) * 0.118;
    return h + fineCrags * 0.62;
}

// Crisp foreground dark Nordic pine-lined fjord shoreline framing left & right of the glacial lake
float foregroundPineHeight(float x) {
    // Two gentle rocky fjord peninsulas jutting in from left & right edges, leaving central bay wide open
    float leftBank = 1.0 - smoothstep(-0.78, -0.22, x);
    float rightBank = smoothstep(0.24, 0.80, x);
    float bank = max(leftBank, rightBank);
    if (bank < 0.005) return -0.05;

    float shoreGround = bank * (0.022 + 0.026 * vnoise2(vec2(x * 5.2 + 3.1, 1.7)));

    // Layered recognizable silhouetted spruce / pine conifer spires along the dark shore
    float trees = 0.0;
    for (int row = 0; row < 2; row++) {
        float freq = (row == 0) ? 38.0 : 58.0;
        float tc = x * freq + float(row) * 14.3;
        float tid = floor(tc);
        float tx = abs(fract(tc) - 0.5) * 2.0; // 0 at spire tip, 1 at base
        float rnd = hash21(vec2(tid, 17.3 + float(row) * 31.7));

        float density = step(0.14, rnd) * smoothstep(0.08, 0.55, bank);
        float hTree = (row == 0) ? (0.026 + rnd * 0.044) : (0.015 + rnd * 0.026);
        float widthScale = 1.25 + fract(rnd * 9.1) * 0.55;
        float spire = max(0.0, 1.0 - tx * widthScale);
        // Classic tiered evergreen boughs sticking out slightly along each conifer cone
        float tiers = 0.76 + 0.24 * sin(spire * 24.0 + rnd * 18.0);
        float conifer = pow(spire, 1.05) * tiers * hTree * density;
        trees = max(trees, conifer);
    }

    return shoreGround + trees;
}

// Render upper sky hemisphere (reused cleanly for real sky & mirrored glacial lake reflection)
vec3 renderUpperHemisphere(vec2 uv, float horizonY, bool isReflection) {
    vec3 col = vec3(0.0);
    float el = max(0.0, uv.y - horizonY);

    // 1. Crisp deep Arctic starlit night sky (standalone mode only)
    if (u_blendMode == 0) {
        vec3 zenith = vec3(0.004, 0.009, 0.028);
        vec3 midSky = vec3(0.010, 0.028, 0.065);
        vec3 horizGlow = vec3(0.020, 0.085, 0.115) * (0.75 + u_mid * 0.32);
        col = mix(midSky, zenith, smoothstep(0.06, 0.62, el));
        col += horizGlow * exp(-el * 6.5);

        // Faint polar Milky Way band arching subtly across upper dark zenith
        float mw = fbm2(vec2(uv.x * 2.6 + uv.y * 1.2, uv.y * 3.4));
        float mwBand = exp(-pow((uv.x * 0.50 - uv.y + 0.18) * 2.8, 2.0));
        col += vec3(0.036, 0.060, 0.118) * mw * mwBand * 0.50;

        col += arcticStars(uv) * smoothstep(0.015, 0.14, el) * (isReflection ? 0.55 : 1.0);
    } else if (!isReflection) {
        // Subtle crisp star sparkles in Layer 2 overlay mode
        col += arcticStars(uv) * smoothstep(0.05, 0.22, el) * 0.38;
    }

    // 2. Sweeping Multi-Layered Aurora Borealis Curtains
    vec3 aurora = evalAurora(uv, horizonY);
    col += aurora;

    // 3. Two-layer Arctic Landscape: misty aurora-lit alpine peaks + crisp foreground pine shoreline
    if (u_blendMode == 0) {
        vec3 auroraBounce = mix(
            vec3(0.08, 0.90, 0.62),
            vec3(0.58, 0.22, 0.96),
            0.5 + 0.5 * sin(uv.x * 2.6 + u_time * 0.32)
        );

        // Layer A: Far jagged snow-dusted Arctic alpine mountain range
        float mH = farMountainHeight(uv.x);
        float dMtn = el - mH;
        if (dMtn < 0.005) {
            float mMask = 1.0 - smoothstep(-0.0022, 0.0022, dMtn);
            float ridgeRim = exp(-max(0.0, -dMtn) * 130.0);
            float valleyMist = exp(-el * 11.5);

            // Crisp aurora-illuminated snow ridges & rocky couloirs
            float snowA = vnoise2(vec2(uv.x * 24.0 + el * 16.0, el * 30.0));
            float snowB = vnoise2(vec2(uv.x * 11.0 - el * 10.0, el * 18.0));
            float snow = smoothstep(0.52, 0.78, snowA * 0.55 + snowB * 0.45) * smoothstep(0.02, 0.11, el);

            vec3 farRock = vec3(0.012, 0.022, 0.048)
                         + auroraBounce * (0.045 + ridgeRim * 0.28 + snow * 0.18) * (0.78 + u_mid * 0.42)
                         + vec3(0.025, 0.085, 0.12) * valleyMist * 0.55;
            col = mix(col, farRock, mMask);
        }

        // Layer B: Crisp near-black foreground Nordic pine forest & fjord banks silhouetted IN FRONT!
        float pH = foregroundPineHeight(uv.x);
        float dPine = el - pH;
        if (dPine < 0.004) {
            float pMask = 1.0 - smoothstep(-0.0018, 0.0018, dPine);
            float pineRim = exp(-max(0.0, -dPine) * 190.0);
            vec3 pineCol = vec3(0.003, 0.006, 0.012) + auroraBounce * pineRim * 0.09;
            col = mix(col, pineCol, pMask);
        }
    }

    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;
    float horizonY = -0.135;

    vec3 col = vec3(0.0);

    if (uv.y >= horizonY) {
        // Upper Arctic night sky, sweeping Aurora Borealis curtains, alpine peaks & pines
        col = renderUpperHemisphere(uv, horizonY, false);
    } else {
        // Lower Glacial Lake: silky mirror-like reflections rippling horizontally with u_bass
        float depth = max(0.003, horizonY - uv.y);
        float lakeZ = 0.25 / (depth + 0.013);

        float t = u_time * 0.85 + u_audioTime * 0.58;
        float bassAmp = 0.48 + u_bass * 1.15 + u_drum * 0.45;

        // Multi-scale glassy horizontal fjord ripples (fine micro-ripples + rhythmic bass swells)
        vec2 wp1 = vec2(uv.x * lakeZ * 0.72, lakeZ * 3.2 - t * 1.55);
        vec2 wp2 = vec2(uv.x * lakeZ * 2.25 + 4.1, lakeZ * 9.5 + t * 1.25);
        float r1 = vnoise2(wp1) - 0.5;
        float r2 = vnoise2(wp2) - 0.5;
        float microWave = sin(lakeZ * 16.0 - t * 2.4 + r1 * 4.5) * 0.35;
        float bassSwell = sin(lakeZ * 4.4 - u_audioTime * 4.2 + sin(uv.x * 3.8) * 1.2) * 0.45 * (0.35 + u_bass * 0.92);

        float depthRamp = smoothstep(0.0, 0.055, depth);
        float rippleX = (r1 * 0.018 + r2 * 0.010 + bassSwell * 0.011) * bassAmp * depthRamp;
        float rippleY = (r1 * 0.016 + r2 * 0.018 + microWave * 0.012 + bassSwell * 0.022) * bassAmp * smoothstep(0.0, 0.035, depth);

        // Mirrored reflection coordinate above horizon with fine watery ripple distortion
        vec2 reflUV = vec2(uv.x + rippleX, horizonY + depth * 1.03 + rippleY);
        vec3 refl = renderUpperHemisphere(reflUV, horizonY, true);

        // Realistic Fresnel water reflectivity (crisp mirror near shore, deeper glacial indigo closer)
        float fresnel = mix(0.84, 0.54, smoothstep(0.0, 0.36, depth));
        vec3 waterBase = (u_blendMode == 0) ? vec3(0.004, 0.012, 0.026) : vec3(0.0);
        col = mix(waterBase, refl, fresnel);

        // Crisp shimmering liquid aurora glints sparkling across fine horizontal wave crests
        float crest = pow(clamp(0.46 + r2 * 1.45 + microWave * 0.65 + bassSwell * 0.55, 0.0, 1.0), 4.8);
        float specMask = smoothstep(0.004, 0.030, depth) * (1.0 - smoothstep(0.06, 0.42, depth));
        float reflLuma = max(refl.r, max(refl.g, refl.b));
        col += refl * crest * specMask * (0.85 + u_bass * 0.95 + u_treble * 0.48) * smoothstep(0.06, 0.36, reflLuma);

        // Subtle glacial shoreline ice-mist edge separating dark fjord banks from mirror lake
        if (u_blendMode == 0) {
            float shoreLine = exp(-depth * 145.0);
            col += vec3(0.08, 0.32, 0.40) * shoreLine * (0.50 + u_mid * 0.38);
        }
    }

    // Subtle Arctic framing vignette (standalone only)
    if (u_blendMode == 0) {
        float vig = 1.0 - dot(uv * vec2(0.44, 0.56), uv * vec2(0.44, 0.56));
        col *= clamp(vig * 1.05, 0.48, 1.0);
    }

    // Color-preserving filmic tone mapping keeping emerald, cyan, violet & magenta luminous and pure
    float luma = max(col.r, max(col.g, col.b));
    col = col * (1.0 / (1.0 + luma * 0.44));
    return pow(max(col, 0.0), vec3(0.95));
}
