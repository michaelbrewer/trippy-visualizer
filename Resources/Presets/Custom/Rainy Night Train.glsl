// Rainy Night Train — Atmospheric Midnight Commuter Train Window
// Lo-Fi Anime / Neon Noir infinite multi-plane parallax cityscape viewed through
// a rain-beaded commuter train window: rain-misted megacity skyline with spectrum
// sky-glow & pulsing beacons, 5 varied midground urban vignettes (neon ramen/izakaya
// alley, glowing billboard tower, arched steel river truss bridge with wet water
// reflections, lived-in apartment blocks, elevated highway overpass with streaking
// taillights), rushing trackside catenary poles/wires & drum-reactive signal lamps,
// backlit slanted rain streaks, and realistic window-glass rivulets & neon bokeh.

const float RNT_PI     = 3.14159265;
const float MID_CHUNK  = 1.08;
const float POLE_W     = 1.48;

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
    float v = 0.62 * vnoise2(p);
    p = p * 2.07 + vec2(13.7, 7.9);
    v += 0.38 * vnoise2(p);
    return v;
}

// --- SDF Primitives ---

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + vec2(r);
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

// --- Neon Color Palette & Procedural Kanji/Katakana Sign Glyphs ---

vec3 neonAccent(float idx) {
    float m = mod(floor(idx), 4.0);
    if (m < 0.0) m += 4.0;
    if (m < 0.5) return vec3(0.14, 0.90, 1.00); // Electric cyan
    if (m < 1.5) return vec3(1.00, 0.24, 0.60); // Hot neon magenta-rose
    if (m < 2.5) return vec3(1.00, 0.64, 0.18); // Warm sodium amber-gold
    return vec3(1.00, 0.28, 0.20);              // Coral-vermilion neon
}

float neonGlyph(vec2 uv, float seed) {
    if (uv.x < 0.12 || uv.x > 0.88 || uv.y < 0.12 || uv.y > 0.88) return 0.0;
    vec2 g = (uv - 0.12) / 0.76;
    float h1 = hash11(seed * 17.3 + 1.1);
    float h2 = hash11(seed * 31.7 + 4.7);
    float h3 = hash11(seed * 53.1 + 9.3);
    float h4 = hash11(seed * 79.9 + 2.5);

    float stroke = 0.0;
    float w = 0.082;
    if (h1 > 0.22) {
        float yTop = 0.78 + (h2 - 0.5) * 0.10;
        stroke = max(stroke, smoothstep(w, w * 0.28, abs(g.y - yTop)) * step(0.08, g.x) * step(g.x, 0.92));
    }
    if (h2 > 0.30) {
        float yMid = 0.46 + (h3 - 0.5) * 0.14;
        stroke = max(stroke, smoothstep(w, w * 0.28, abs(g.y - yMid)) * step(0.14, g.x) * step(g.x, 0.86));
    }
    float xStem = (h3 > 0.55) ? 0.50 : mix(0.26, 0.74, h1);
    stroke = max(stroke, smoothstep(w, w * 0.28, abs(g.x - xStem)) * step(0.08, g.y) * step(g.y, 0.88));
    if (h4 > 0.38) {
        float xLeg = (h3 > 0.55) ? 0.22 : 0.76;
        stroke = max(stroke, smoothstep(w * 0.88, w * 0.24, abs(g.x - xLeg)) * step(0.16, g.y) * step(g.y, 0.76));
    }
    if (h1 + h4 > 0.86) {
        stroke = max(stroke, smoothstep(w, w * 0.28, abs(g.y - 0.16)) * step(0.14, g.x) * step(g.x, 0.86));
    }
    return stroke;
}

// =========================================================================
// LAYER 0 & 1: NOCTURNAL RAIN SKY, SPECTRUM LIGHT COLUMNS & DISTANT SKYLINE
// =========================================================================

vec3 evalNightSky(vec2 sp, vec2 farWP, float sp0, float sp1, float sp2, float sp3, float mid, float drum, bool isOverlay) {
    vec3 skyCol = vec3(0.0);

    if (!isOverlay) {
        float tY = clamp((sp.y + 0.18) / 0.66, 0.0, 1.0);
        vec3 horizonCol = vec3(0.092, 0.178, 0.248);
        vec3 midSkyCol  = vec3(0.032, 0.072, 0.132);
        vec3 zenithCol  = vec3(0.010, 0.020, 0.048);
        skyCol = mix(horizonCol, midSkyCol, smoothstep(0.0, 0.44, tY));
        skyCol = mix(skyCol, zenithCol, smoothstep(0.36, 1.0, tY));

        // Luminous rainy-city light-pollution haze bathing the lower cloud deck
        float cityMist = exp(-pow(max(sp.y + 0.09, 0.0) / 0.24, 2.0));
        float hazeWave = 0.5 + 0.5 * sin(farWP.x * 1.35 + 0.6);
        vec3 pollTint = mix(vec3(0.13, 0.28, 0.36), vec3(0.28, 0.17, 0.17), hazeWave * 0.52);
        skyCol += pollTint * cityMist * (0.48 + 0.20 * mid);

        // Layered stormy midnight rain clouds softly under-lit by megacity bounce light
        if (sp.y > -0.02) {
            vec2 cloudUV = vec2(farWP.x * 0.92 - u_time * 0.012, sp.y * 4.2);
            float c1 = fbm2(cloudUV);
            float c2 = vnoise2(cloudUV * 2.15 + vec2(4.7, -1.9));
            float cloudBand = smoothstep(-0.02, 0.14, sp.y) * smoothstep(0.50, 0.24, sp.y);
            float underLit = smoothstep(0.38, 0.76, c1) * (1.0 - smoothstep(0.48, 0.80, c2));
            vec3 cloudBounce = mix(vec3(0.07, 0.16, 0.23), vec3(0.16, 0.11, 0.14), hazeWave * 0.4);
            skyCol += cloudBounce * underLit * cloudBand * 0.85;
            skyCol *= (1.0 - 0.26 * smoothstep(0.46, 0.86, c1) * smoothstep(0.12, 0.46, sp.y));
        }
    }

    // Dreamy vertical spectrum-reactive hazy sky-glow columns rising behind the skyline
    if (sp.y > -0.18 && sp.y < 0.47) {
        float colW = 0.32;
        float cid = floor(farWP.x / colW);
        float lx = (farWP.x - (cid + 0.5) * colW) / colW;
        float m4 = mod(cid, 4.0);
        if (m4 < 0.0) m4 += 4.0;
        float spec = sp0;
        vec3 beamTint = vec3(0.16, 0.78, 0.98);
        if (m4 >= 0.5 && m4 < 1.5)      { spec = sp1; beamTint = vec3(0.98, 0.52, 0.22); }
        else if (m4 >= 1.5 && m4 < 2.5) { spec = sp2; beamTint = vec3(0.94, 0.26, 0.62); }
        else if (m4 >= 2.5)             { spec = sp3; beamTint = vec3(0.26, 0.72, 1.00); }

        float hSeed = hash11(cid * 19.3 + 3.1);
        float centerOff = (hSeed - 0.5) * 0.32;
        float beamW = 0.20 + 0.18 * hash11(cid * 37.1);
        float xEnv = exp(-pow((lx - centerOff) / beamW, 2.0));
        float reach = 0.18 + 0.30 * spec;
        float yEnv = smoothstep(-0.18, -0.02, sp.y) * exp(-max(sp.y + 0.03, 0.0) / max(reach, 0.06));
        float mistNoise = 0.76 + 0.24 * vnoise2(vec2(farWP.x * 4.5, sp.y * 7.5 - u_time * 0.14));
        float gain = isOverlay ? 0.15 : 0.28;
        skyCol += beamTint * xEnv * yEnv * mistNoise * (0.38 + 0.85 * spec) * gain;
    }

    return skyCol;
}

// Distant Rain-Misted Megacity Skyline (0.21x back spires + 0.28x front towers)
void renderDistantSkyline(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float sp0, float sp1, float sp2, float sp3,
    float drum, float px,
    bool isOverlay
) {
    if (sp.y < -0.22 || sp.y > 0.39) return;

    // --- Sub-row A: Ultra-Distant Rain-Misted Megatowers & Spires (0.21x) ---
    {
        float cellW = 0.138;
        float wx = sp.x + scrollX * 0.21;
        float cid = floor(wx / cellW);
        float lx = (wx - (cid + 0.5) * cellW) / cellW;

        float h1 = hash11(cid * 29.7 + 1.3);
        float h2 = hash11(cid * 61.1 + 7.9);
        float h3 = hash11(cid * 97.3 + 4.1);
        if (h1 > 0.12) {
            float halfBW = (0.31 + 0.17 * h2) * cellW;
            float topY = 0.06 + 0.22 * pow(h1, 0.78);
            if (h3 > 0.80) topY = min(0.335, topY + 0.075);

            float dx = abs(lx * cellW);
            float inBldg = smoothstep(halfBW + px, halfBW - px, dx) * smoothstep(topY + px, topY - px, sp.y);
            // Stepped crown or twin-notched Tokyo Metropolitan silhouette
            float crownH = 0.032 * h2;
            float twinNotch = (h3 > 0.72) ? step(0.008, dx) : 1.0;
            float inCrown = smoothstep(halfBW * 0.62 + px, halfBW * 0.62 - px, dx)
                          * smoothstep(topY + crownH + px, topY + crownH - px, sp.y)
                          * step(0.50, h3) * twinNotch;
            float sil = max(inBldg, inCrown);

            if (sil > 0.001) {
                float mistFade = smoothstep(-0.18, 0.20, sp.y);
                if (!isOverlay) {
                    vec3 farBody = mix(vec3(0.062, 0.122, 0.182), vec3(0.024, 0.048, 0.086), mistFade);
                    col = mix(col, farBody, sil * 0.84);
                }
                // Faint misty office window bands
                float rowY = floor((sp.y + 0.30) * 96.0);
                float colX = floor((lx + 0.5) * 8.0);
                float floorLit = step(0.66, hash11(rowY * 13.7 + cid * 7.1));
                float winLit = step(0.42, hash12(vec2(colX + cid * 11.0, rowY)));
                float wyF = fract((sp.y + 0.30) * 96.0);
                float wxF = fract((lx + 0.5) * 8.0);
                float winRect = step(0.24, wyF) * step(wyF, 0.72) * step(0.20, wxF) * step(wxF, 0.80);
                float wMask = sil * floorLit * winLit * winRect * smoothstep(-0.14, 0.04, sp.y) * smoothstep(topY - 0.004, topY - 0.016, sp.y);
                vec3 wCol = (hash11(cid * 5.3 + rowY) > 0.42) ? vec3(0.96, 0.72, 0.40) : vec3(0.56, 0.86, 1.00);
                col += wCol * wMask * (isOverlay ? 0.30 : 0.22);
            }

            // Tall spire antenna + softly blooming coral-red aviation beacon (u_drum!)
            if (h3 > 0.64) {
                float spireBase = topY + (h3 > 0.50 ? 0.032 * h2 : 0.0);
                float spireH = 0.032 + 0.034 * h2;
                float spireTop = min(0.365, spireBase + spireH);
                if (sp.y >= spireBase - 0.004 && sp.y <= spireTop + 0.05) {
                    float dAnt = smoothstep(0.0014 + px, 0.0004, dx) * step(spireBase, sp.y) * step(sp.y, spireTop);
                    if (!isOverlay) col = mix(col, vec3(0.045, 0.085, 0.130), dAnt * 0.75);
                    else col += vec3(0.20, 0.48, 0.66) * dAnt * 0.34;

                    float blinkPhase = 0.5 + 0.5 * sin(u_time * 2.2 + cid * 2.7);
                    float beaconPulse = 0.42 + 0.58 * max(blinkPhase * blinkPhase, drum * 0.92);
                    float bd = length(vec2(dx, sp.y - spireTop));
                    float env = smoothstep(0.048, 0.008, bd);
                    float core = exp(-bd * 320.0);
                    float halo = exp(-bd * 68.0) * 0.58 * env;
                    col += vec3(1.0, 0.22, 0.18) * (core + halo) * beaconPulse * 1.12;
                }
            }
        }
    }

    // --- Sub-row B: Main Distant Megacity Skyline (0.28x) ---
    {
        float cellW = 0.118;
        float wx = sp.x + scrollX * 0.28;
        float cid = floor(wx / cellW);

        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            float h1 = hash11(id * 17.7 + 2.1);
            float h2 = hash11(id * 43.3 + 5.9);
            float h3 = hash11(id * 83.9 + 9.7);
            float h4 = hash11(id * 113.1 + 3.3);

            float bx = (id + 0.5 + (h2 - 0.5) * 0.18) * cellW;
            float dx = wx - bx;
            float halfBW = (0.36 + 0.19 * h3) * cellW;
            if (abs(dx) > halfBW + 0.04) continue;

            float topY = -0.01 + 0.23 * pow(h1, 0.86);
            if (h4 > 0.84) topY = min(0.290, topY + 0.065);
            if (sp.y > topY + 0.07) continue;

            float roofY = topY;
            if (h4 > 0.65 && h4 <= 0.84) {
                roofY -= (dx / max(halfBW, 0.01) + 1.0) * 0.013;
            }
            float inMain = smoothstep(halfBW + px, halfBW - px, abs(dx)) * smoothstep(roofY + px, roofY - px, sp.y);
            float hasTier = step(0.46, h2) * step(h4, 0.65);
            float tierW = halfBW * 0.60;
            float tierTop = topY + 0.024 * h3;
            float inTier = hasTier * smoothstep(tierW + px, tierW - px, abs(dx)) * smoothstep(tierTop + px, tierTop - px, sp.y);
            float sil = max(inMain, inTier);

            if (sil > 0.001) {
                float fogBottom = smoothstep(-0.20, 0.08, sp.y);
                if (!isOverlay) {
                    vec3 darkFace = mix(vec3(0.056, 0.112, 0.168), vec3(0.018, 0.036, 0.066), fogBottom);
                    float sideGrad = smoothstep(-halfBW, halfBW, dx);
                    darkFace *= (0.84 + 0.28 * sideGrad);
                    // Subtle sky rim along roof top
                    float roofRim = smoothstep(0.004, 0.0005, abs(sp.y - roofY)) * smoothstep(halfBW, halfBW - 0.005, abs(dx));
                    darkFace += vec3(0.04, 0.09, 0.14) * roofRim;
                    col = mix(col, darkFace, sil * 0.94);
                } else {
                    float edgeTop = smoothstep(0.0028, 0.0005, abs(sp.y - roofY)) * smoothstep(halfBW + px, halfBW - px, abs(dx));
                    col += vec3(0.14, 0.52, 0.74) * edgeTop * 0.36;
                }

                // Crisp architectural window grid (warm tungsten / cool cyan-white / rare coral)
                if (sp.y > -0.17 && sp.y < roofY - 0.006 && abs(dx) < halfBW - 0.004) {
                    float cols = floor(5.0 + 5.0 * h3);
                    float uW = (dx + halfBW) / (2.0 * halfBW) * cols;
                    float vW = (sp.y + 0.24) * 78.0;
                    vec2 wCell = floor(vec2(uW, vW));
                    vec2 wFrac = fract(vec2(uW, vW));

                    float padX = (h4 > 0.52) ? 0.14 : 0.24;
                    float wShape = step(padX, wFrac.x) * step(wFrac.x, 1.0 - padX) * step(0.24, wFrac.y) * step(wFrac.y, 0.74);

                    float floorBand = hash11(wCell.y * 19.1 + id * 11.3);
                    float cellLit = hash12(wCell + vec2(id * 23.0, 5.0));
                    float isLit = step(0.56, cellLit + 0.25 * step(0.68, floorBand));

                    if (wShape * isLit > 0.01) {
                        float tintPick = hash12(wCell * 1.7 + vec2(id * 3.1, 17.0));
                        vec3 wCol = vec3(1.00, 0.72, 0.36);
                        if (tintPick > 0.58) wCol = vec3(0.62, 0.88, 1.00);
                        else if (tintPick > 0.48) wCol = vec3(1.00, 0.88, 0.68);
                        else if (tintPick < 0.06) wCol = vec3(1.00, 0.40, 0.62);

                        float bright = (0.42 + 0.58 * hash12(wCell + 9.0)) * fogBottom;
                        col += wCol * wShape * isLit * bright * (isOverlay ? 0.78 : 0.62);
                    }
                }

                // Subtle glowing neon rooftop crown accent strip on tallest commercial towers
                if (h1 > 0.66 && abs(sp.y - (roofY - 0.0055)) < 0.0032 && abs(dx) < halfBW - 0.004) {
                    float mSpec = mod(id, 4.0);
                    if (mSpec < 0.0) mSpec += 4.0;
                    float spVal = (mSpec < 0.5) ? sp0 : ((mSpec < 1.5) ? sp1 : ((mSpec < 2.5) ? sp2 : sp3));
                    vec3 crownCol = neonAccent(id);
                    float strip = smoothstep(0.0030, 0.0006, abs(sp.y - (roofY - 0.0055)));
                    col += crownCol * strip * (0.60 + 0.50 * spVal);
                }
            }

            // Rooftop coral-red aviation beacon (u_drum!) + smooth rain-mist halo (zero edge clip!)
            if (h1 > 0.48) {
                float bTop = (hasTier > 0.5 ? tierTop : topY) + 0.015;
                vec2 bp = vec2(dx, sp.y - bTop);
                float bd = length(bp);
                if (bd < 0.062) {
                    float ant = smoothstep(0.0012 + px, 0.0003, abs(dx)) * step(bTop - 0.016, sp.y) * step(sp.y, bTop);
                    if (!isOverlay) col = mix(col, vec3(0.04, 0.07, 0.11), ant * 0.8);
                    float pulse = 0.38 + 0.62 * max(0.5 + 0.5 * sin(u_time * 3.0 + id * 1.9), drum);
                    float env = smoothstep(0.060, 0.008, bd);
                    float core = exp(-bd * 300.0);
                    float halo = (exp(-bd * 64.0) * 0.56 + exp(-bd * 28.0) * 0.16) * env;
                    col += vec3(1.00, 0.22, 0.18) * (core + halo) * pulse * 1.12;
                }
            }
        }
    }

    // Soft atmospheric rain-mist layer separating distant skyline from midground
    if (!isOverlay && sp.y < 0.09) {
        float sepMist = exp(-pow((sp.y + 0.11) / 0.11, 2.0));
        col = mix(col, vec3(0.076, 0.160, 0.228), sepMist * 0.48);
    }
}

// =========================================================================
// LAYER 2: MIDGROUND ELEVATED CITYSCAPE (0.65x) — 5 URBAN VIGNETTES
// =========================================================================

// Vignette 0: Neon-Lit Ramen / Izakaya Alley & Showa Shophouses
void renderRamenAlley(inout vec3 col, vec2 sp, float u, float cid, float mid, float treb, float drum, float px, bool isOverlay) {
    float groundY = -0.165;
    if (sp.y < groundY - 0.015 || sp.y > 0.22) return;

    float x = u * MID_CHUNK;
    float shopIdx = floor(clamp((u - 0.015) / 0.242, 0.0, 3.999));
    float s0 = (0.015 + shopIdx * 0.242) * MID_CHUNK;
    float sW = 0.232 * MID_CHUNK;
    float sCx = s0 + sW * 0.5;
    float sx = x - sCx;

    float sh1 = hash11(cid * 31.7 + shopIdx * 13.1 + 1.0);
    float sh2 = hash11(cid * 53.3 + shopIdx * 29.3 + 5.0);
    float bTop = 0.020 + 0.088 * sh1;
    if (shopIdx == 1.0) bTop = 0.112 + 0.024 * sh2;
    if (shopIdx == 2.0) bTop = 0.076 + 0.022 * sh1;

    float dBldg = sdBox(vec2(sx, sp.y - 0.5 * (groundY + bTop)), vec2(sW * 0.5, 0.5 * (bTop - groundY)));
    float mBldg = smoothstep(px, -px, dBldg);

    if (mBldg > 0.001) {
        if (!isOverlay) {
            // Rain-soaked dark Showa wood/tile/corrugated metal siding (NO harsh wireframe box outline!)
            vec3 wallCol = mix(vec3(0.018, 0.026, 0.044), vec3(0.028, 0.036, 0.056), sh2);
            float siding = 0.5 + 0.5 * sin(sp.y * 280.0);
            float dampNoise = vnoise2(vec2(x * 24.0, sp.y * 18.0));
            wallCol += vec3(0.005, 0.008, 0.013) * siding * dampNoise;
            // Subtle cool sky wet-roof edge highlight along TOP eave only
            float topWet = smoothstep(0.0055, 0.0005, abs(sp.y - bTop));
            wallCol += vec3(0.09, 0.22, 0.34) * topWet;
            // Warm bounce glow climbing up the dark wall from the ground-floor shopfront
            float warmBounce = exp(-max(sp.y - (groundY + 0.08), 0.0) * 14.0);
            wallCol += vec3(0.14, 0.06, 0.02) * warmBounce * (0.65 + 0.35 * smoothstep(sW * 0.45, 0.0, abs(sx)));
            col = mix(col, wallCol, mBldg);

            // Dark overhanging tiled eave lip at roof top
            float eave = smoothstep(0.006, 0.001, abs(sp.y - (bTop - 0.003))) * step(abs(sx), sW * 0.52);
            col = mix(col, vec3(0.010, 0.016, 0.028), eave * 0.85);
        }

        // Ground-floor warm glowing ramen/izakaya storefront with counter silhouette & Noren curtains
        float winH = 0.036;
        float winY = groundY + 0.044;
        float dStore = sdBox(vec2(sx, sp.y - winY), vec2(sW * 0.41, winH));
        float mStore = smoothstep(px, -px, dStore);
        if (mStore > 0.001) {
            float wy = clamp((sp.y - (winY - winH)) / (2.0 * winH), 0.0, 1.0);
            float wx = (sx + sW * 0.41) / (sW * 0.82);
            // Warm interior lighting gradient with glowing ceiling pendant spots!
            float pendant = exp(-pow((fract(wx * 2.5) - 0.5) * 3.8, 2.0)) * smoothstep(0.2, 0.85, wy);
            vec3 warmGlow = mix(vec3(0.92, 0.44, 0.12), vec3(1.00, 0.82, 0.42), wy) + vec3(0.25, 0.18, 0.06) * pendant;
            // Wooden sliding shoji door muntin grid
            float muntV = smoothstep(0.0020, 0.0005, abs(fract(wx * 4.0) - 0.5) * (sW * 0.205));
            float muntH = smoothstep(0.0016, 0.0004, abs(wy - 0.36));
            float counterDark = smoothstep(0.24, 0.16, wy) * 0.42; // dark wooden ramen counter silhouette
            // Classic split dark indigo/crimson Noren doorway curtains hanging from top 34%
            float norenStrip = smoothstep(0.04, 0.10, abs(fract(wx * 5.0) - 0.5));
            float norenMask = smoothstep(0.66, 0.70, wy) * norenStrip;
            // Tiny cream crest dot centered on each noren panel
            float crest = smoothstep(0.09, 0.04, length(vec2(fract(wx * 5.0) - 0.5, (wy - 0.82) * 3.2))) * norenMask;
            vec3 norenCol = (mod(shopIdx, 2.0) < 0.5) ? vec3(0.06, 0.09, 0.18) : vec3(0.22, 0.05, 0.06);
            norenCol = mix(norenCol, vec3(0.95, 0.88, 0.72), crest * 0.65);

            vec3 storeCol = warmGlow * (1.0 - 0.62 * max(muntV, muntH * 0.65)) * (1.0 - counterDark);
            storeCol = mix(storeCol, norenCol, norenMask * 0.92);
            if (!isOverlay) col = mix(col, storeCol, mStore * 0.96);
            else col += storeCol * (1.0 - norenMask * 0.85) * mStore * 0.88;
        }

        // Slanted rain awning stripe above storefront
        float awnY = winY + winH + 0.011;
        float dAwn = sdBox(vec2(sx, sp.y - awnY), vec2(sW * 0.46, 0.0095));
        float mAwn = smoothstep(px, -px, dAwn);
        if (mAwn > 0.001 && !isOverlay) {
            float stripe = step(0.5, fract(sx * 44.0));
            vec3 awnCol = mix(vec3(0.06, 0.03, 0.05), vec3(0.22, 0.06, 0.08), stripe);
            // Warm underside glow from lanterns
            awnCol += vec3(0.14, 0.06, 0.02) * smoothstep(awnY + 0.005, awnY - 0.009, sp.y);
            col = mix(col, awnCol, mAwn);
        }

        // Upper-floor detailed timber-framed windows with warm interior depth & shutters
        if (sp.y > awnY + 0.018 && sp.y < bTop - 0.014) {
            float uWin = (sx + sW * 0.36) / (sW * 0.24);
            float vWin = (sp.y - (awnY + 0.020)) / 0.040;
            vec2 wc = floor(vec2(uWin, vWin));
            vec2 wf = fract(vec2(uWin, vWin));
            if (wc.x >= 0.0 && wc.x < 3.0 && wf.x > 0.22 && wf.x < 0.78 && wf.y > 0.18 && wf.y < 0.80) {
                float wOn = step(0.36, hash12(wc + vec2(cid * 17.0, shopIdx * 9.0)));
                if (wOn > 0.5) {
                    vec3 wcCol = (hash12(wc + 4.3) > 0.30) ? vec3(1.00, 0.68, 0.28) : vec3(0.46, 0.86, 1.00);
                    float blinds = 0.72 + 0.28 * smoothstep(0.18, 0.78, wf.y);
                    float sash = smoothstep(0.06, 0.015, abs(wf.x - 0.50)) * 0.65;
                    float sill = smoothstep(0.24, 0.18, wf.y) * 0.55;
                    vec3 winOut = wcCol * blinds * (1.0 - max(sash, sill));
                    if (!isOverlay) col = mix(col, winOut, 0.88);
                    else col += winOut * 0.78;
                } else if (!isOverlay) {
                    // Unlit dark glass catching faint cool sky sheen
                    col = mix(col, vec3(0.028, 0.046, 0.072), 0.72);
                }
            }
        }
    }

    // Rooftop water tank / exhaust chimney silhouette on alternate shops
    if ((shopIdx == 0.0 || shopIdx == 2.0) && sp.y > bTop - 0.002 && sp.y < bTop + 0.036) {
        float dTank = sdBox(vec2(sx - 0.022, sp.y - (bTop + 0.016)), vec2(0.020, 0.014));
        float dPipe = sdBox(vec2(sx + 0.042, sp.y - (bTop + 0.018)), vec2(0.004, 0.018));
        float mRoof = smoothstep(px, -px, min(dTank, dPipe));
        if (!isOverlay) col = mix(col, vec3(0.014, 0.022, 0.038), mRoof);
    }

    // Glowing hanging Chochin paper lanterns under awnings + subtle warm noodle-steam mist!
    {
        float lY = groundY + 0.071 + 0.0018 * sin(u_time * 2.2 + x * 18.0);
        float lSpacing = 0.058;
        float lId = floor(x / lSpacing);
        float lX = (lId + 0.5) * lSpacing;
        if (lX > 0.05 && lX < MID_CHUNK - 0.05 && hash11(lId * 11.3 + cid * 7.0) > 0.20) {
            vec2 lp = vec2(x - lX, sp.y - lY);
            float ld = length(lp * vec2(1.45, 0.92));
            if (ld < 0.062) {
                float body = smoothstep(0.0122 + px, 0.0098, ld);
                float rib = 0.85 + 0.15 * sin(lp.y * 520.0);
                float cap = smoothstep(0.0028, 0.0009, abs(abs(lp.y) - 0.0112)) * step(abs(lp.x), 0.0052);
                vec3 lanternCol = (hash11(lId * 5.7 + cid) > 0.25) ? vec3(1.00, 0.32, 0.14) : vec3(1.00, 0.70, 0.18);
                vec3 lanternCore = mix(lanternCol, vec3(1.0, 0.94, 0.76), smoothstep(0.010, 0.0, ld) * 0.68) * rib;
                if (!isOverlay) col = mix(col, lanternCore * (1.0 - 0.85 * cap), body);
                else col += lanternCore * body * 1.1;
                float halo = exp(-ld * 42.0) * (0.36 + 0.16 * mid);
                col += lanternCol * halo;
            }
        }
    }

    // 3 Crisp Glowing Neon Signboards (vertical blade signs + horizontal ramen marquee)
    for (int s = 0; s < 3; s++) {
        float fs = float(s);
        vec2 sc = (s == 0) ? vec2(0.262 * MID_CHUNK, 0.048) :
                  (s == 1) ? vec2(0.525 * MID_CHUNK, 0.074) :
                             vec2(0.766 * MID_CHUNK, 0.028);
        vec2 shalf = (s == 1) ? vec2(0.076, 0.020) : vec2(0.0185, 0.055);
        vec2 sq = vec2(x, sp.y) - sc;
        float dSign = sdRoundBox(sq, shalf, 0.0035);
        if (dSign < 0.085) {
            vec3 nCol = neonAccent(cid * 3.0 + fs + 1.0);
            float flicker = 0.93 + 0.07 * sin(u_time * (11.0 + fs * 7.0) + cid * 5.0);
            flicker *= (0.92 + 0.20 * drum * step(1.5, fs));

            // Lush rainy atmospheric neon scatter around sign (smooth zero-fade at boundary!)
            float signEnv = smoothstep(0.085, 0.012, max(dSign, 0.0));
            float bloom = (exp(-max(dSign, 0.0) * 26.0) * 0.34 + exp(-max(dSign, 0.0) * 75.0) * 0.24) * signEnv * (0.92 + 0.22 * treb);
            col += nCol * bloom * flicker;

            float mSign = smoothstep(px, -px, dSign);
            if (mSign > 0.001) {
                vec3 signBg = nCol * 0.16 + vec3(0.02, 0.02, 0.04);
                float border = smoothstep(0.0030, 0.0007, abs(dSign + 0.0020));

                vec2 gUV = (sq + shalf) / (2.0 * shalf);
                float glyph = 0.0;
                if (s == 1) {
                    float gi = floor(gUV.x * 4.0);
                    glyph = neonGlyph(vec2(fract(gUV.x * 4.0), gUV.y), cid * 13.0 + gi * 3.7 + 2.0);
                } else {
                    float gi = floor(gUV.y * 3.0);
                    glyph = neonGlyph(vec2(gUV.x, fract(gUV.y * 3.0)), cid * 19.0 + fs * 7.0 + gi * 4.1);
                }

                vec3 hotCore = mix(nCol, vec3(1.0, 0.97, 0.95), 0.56);
                vec3 face = signBg + hotCore * max(border * 0.95, glyph * 1.18);
                if (!isOverlay) col = mix(col, face * flicker, mSign);
                else col += hotCore * max(border * 0.85, glyph * 1.12) * mSign * flicker;
            }
        }
    }
}

// Vignette 1: Glowing Billboard Tower & Cyber Commercial Complex
void renderBillboardTower(inout vec3 col, vec2 sp, float u, float cid, float sp0, float sp1, float sp2, float sp3, float mid, float treb, float drum, float px, bool isOverlay) {
    float groundY = -0.165;
    if (sp.y < groundY - 0.015 || sp.y > 0.26) return;

    float x = u * MID_CHUNK;
    float cx = 0.50 * MID_CHUNK;
    float dx = x - cx;

    float dPod  = sdBox(vec2(dx, sp.y - (-0.085)), vec2(0.41 * MID_CHUNK, 0.080));
    float dTow  = sdBox(vec2(dx, sp.y - 0.025),    vec2(0.28 * MID_CHUNK, 0.168));
    float dPent = sdBox(vec2(dx - 0.04, sp.y - 0.205), vec2(0.11 * MID_CHUNK, 0.018));
    float dBody = min(min(dPod, dTow), dPent);
    float mBody = smoothstep(px, -px, dBody);

    if (mBody > 0.001) {
        if (!isOverlay) {
            vec3 towerDark = vec3(0.014, 0.024, 0.042);
            // Architectural glass curtain-wall reflection gradient + mullions
            float glassGrad = smoothstep(-0.16, 0.18, sp.y);
            towerDark += vec3(0.010, 0.022, 0.036) * glassGrad;
            float mullV = smoothstep(0.0018, 0.0004, abs(fract(dx * 22.0) - 0.5) / 22.0);
            float mullH = smoothstep(0.0016, 0.0004, abs(fract(sp.y * 28.0) - 0.5) / 28.0);
            towerDark += vec3(0.008, 0.018, 0.030) * max(mullV, mullH);
            // Subtle cool sky reflection along rooftop edge
            float roofWet = smoothstep(0.005, 0.0005, abs(sp.y - 0.193)) * step(abs(dx), 0.28 * MID_CHUNK);
            towerDark += vec3(0.09, 0.24, 0.38) * roofWet;
            col = mix(col, towerDark, mBody);
        }

        // Scattered glowing upper office windows behind glass curtain wall (above & below billboard)
        if (sp.y > -0.09 && sp.y < 0.18 && abs(dx) < 0.25 * MID_CHUNK) {
            vec2 oc = floor(vec2((dx + 0.25 * MID_CHUNK) * 22.0, (sp.y + 0.16) * 28.0));
            vec2 of = fract(vec2((dx + 0.25 * MID_CHUNK) * 22.0, (sp.y + 0.16) * 28.0));
            float lit = step(0.66, hash12(oc + vec2(cid * 11.0, 3.0)));
            float pane = step(0.16, of.x) * step(of.x, 0.84) * step(0.22, of.y) * step(of.y, 0.78);
            if (lit * pane > 0.5) {
                vec3 oCol = (hash12(oc + 9.1) > 0.45) ? vec3(0.45, 0.84, 1.00) : vec3(1.00, 0.74, 0.36);
                col += oCol * (isOverlay ? 0.55 : 0.42);
            }
        }

        // Illuminated vertical glass elevator shaft on right wing
        float dElev = sdBox(vec2(dx - 0.225 * MID_CHUNK, sp.y - (-0.005)), vec2(0.022, 0.150));
        float mElev = smoothstep(px, -px, dElev);
        if (mElev > 0.001) {
            float fl = fract((sp.y + 0.16) * 24.0);
            float floorBar = smoothstep(0.14, 0.22, fl) * smoothstep(0.90, 0.82, fl);
            float liftY = sin(u_time * 0.45 + cid) * 0.10;
            float liftCar = exp(-pow((sp.y - liftY) * 24.0, 2.0));
            vec3 elevCol = vec3(0.18, 0.84, 1.00) * (0.42 * floorBar + 0.95 * liftCar);
            col += elevCol * mElev;
        }

        // Ground-floor Konbini / cyber-arcade glass storefronts with mullions, shelving & fascia bar!
        if (sp.y < -0.100 && sp.y > groundY + 0.004 && abs(dx) < 0.38 * MID_CHUNK) {
            float bayU = (dx + 0.38 * MID_CHUNK) * 5.2;
            float bayF = fract(bayU);
            float wy = clamp((sp.y - (groundY + 0.004)) / 0.061, 0.0, 1.0);
            if (bayF > 0.06 && bayF < 0.94) {
                float isWarmShop = step(0.0, dx);
                // Crisp Japanese convenience-store horizontal tri-stripe fascia header
                float header = smoothstep(0.76, 0.80, wy);
                vec3 headCol = mix(vec3(0.10, 0.82, 0.96), vec3(0.98, 0.50, 0.16), isWarmShop);
                float stripeBar = smoothstep(0.04, 0.01, abs(wy - 0.86));
                headCol = mix(headCol, vec3(0.95, 0.98, 1.00), stripeBar * 0.72);
                // Dark aluminum door/window vertical mullions + lower base kickplate
                float mull = smoothstep(0.028, 0.008, abs(fract(bayF * 3.0) - 0.5));
                float kick = smoothstep(0.18, 0.12, wy);
                float shelves = smoothstep(0.42, 0.34, wy) * (0.45 + 0.55 * step(0.32, fract(bayF * 7.0)));
                // Soft warm/cool interior lighting gradient (bright ceiling fluorescent, moody lower floor)
                vec3 intLight = mix(vec3(0.36, 0.78, 0.92), vec3(0.96, 0.72, 0.38), isWarmShop);
                vec3 glassCol = intLight * (0.58 + 0.42 * smoothstep(0.15, 0.76, wy)) * (1.0 - 0.46 * shelves);
                glassCol = mix(glassCol, vec3(0.018, 0.028, 0.044), max(mull * 0.82, kick * 0.88));
                vec3 shopCol = mix(glassCol, headCol * 0.95, header);
                if (!isOverlay) col = mix(col, shopCol, 0.90);
                else col += shopCol * (1.0 - kick * 0.8) * 0.72;
            }
        }
    }

    // HERO WIDE ANIMATED LED BILLBOARD (audio-reactive spectrum display!)
    vec2 bbCenter = vec2(cx - 0.024, 0.068);
    vec2 bbHalf   = vec2(0.215 * MID_CHUNK, 0.068);
    vec2 bq = vec2(x, sp.y) - bbCenter;
    float dBB = sdRoundBox(bq, bbHalf, 0.0045);

    if (dBB < 0.13) {
        vec3 cCyan = vec3(0.12, 0.92, 1.00);
        vec3 cPink = vec3(1.00, 0.22, 0.62);
        float bbEnv = smoothstep(0.13, 0.02, max(dBB, 0.0));
        float glow = exp(-max(dBB, 0.0) * 20.0) * bbEnv * (0.40 + 0.20 * mid);
        col += mix(cCyan, cPink, smoothstep(-bbHalf.x, bbHalf.x, bq.x)) * glow;

        float mBB = smoothstep(px, -px, dBB);
        if (mBB > 0.001) {
            vec2 buv = (bq + bbHalf) / (2.0 * bbHalf);
            float scan = 0.86 + 0.14 * sin(buv.y * 135.0);
            vec3 scr = mix(vec3(0.04, 0.08, 0.19), vec3(0.17, 0.05, 0.20), buv.x);

            // Audio-reactive 8-bar spectrum visualizer (constant-indexed u_spectrum!)
            float barIdx = floor(buv.x * 8.0);
            float barFx  = fract(buv.x * 8.0);
            float barH = 0.25;
            if (barIdx < 1.5)      barH = 0.24 + 0.62 * sp0;
            else if (barIdx < 3.5) barH = 0.24 + 0.62 * sp1;
            else if (barIdx < 5.5) barH = 0.24 + 0.62 * sp2;
            else                   barH = 0.24 + 0.62 * sp3;
            barH *= (0.86 + 0.14 * sin(barIdx * 1.9 + u_time * 3.0));

            float inBar = step(0.14, barFx) * step(barFx, 0.86) * step(0.11, buv.y) * step(buv.y, 0.11 + barH * 0.72);
            float segBreak = step(0.16, fract(buv.y * 14.0));
            vec3 barTint = mix(cCyan, cPink, buv.x);
            barTint = mix(barTint, vec3(1.0, 0.84, 0.32), smoothstep(0.54, 0.88, buv.y));
            scr += barTint * inBar * segBreak * 1.18;

            // Glowing geometric ring emblem on upper-right of billboard
            vec2 eP = (buv - vec2(0.77, 0.66)) * vec2(bbHalf.x / bbHalf.y, 1.0);
            float ring = smoothstep(0.042, 0.010, abs(length(eP) - 0.21));
            scr += mix(vec3(1.0, 0.82, 0.35), cPink, 0.45) * ring * (0.88 + 0.35 * drum);

            // Top neon ticker kanji/katakana glyphs
            if (buv.y > 0.74 && buv.y < 0.92 && buv.x < 0.56) {
                float ti = floor(buv.x * 9.0);
                float gT = neonGlyph(vec2(fract(buv.x * 9.0), (buv.y - 0.74) / 0.18), cid * 11.0 + ti * 2.7);
                scr += vec3(0.95, 0.98, 1.0) * gT * 0.95;
            }

            float frame = smoothstep(0.0038, 0.0010, abs(dBB + 0.0020));
            scr += mix(cCyan, cPink, buv.x) * frame * 1.25;
            scr *= scan;

            if (!isOverlay) col = mix(col, scr, mBB);
            else col += scr * mBB;
        }
    }

    // Two tall projecting vertical neon blade signs flanking the commercial tower
    for (int side = 0; side < 2; side++) {
        float dir = (side == 0) ? -1.0 : 1.0;
        vec2 sc = vec2(cx + dir * 0.335 * MID_CHUNK, 0.025 + dir * 0.012);
        vec2 sh = vec2(0.020, 0.088);
        vec2 sq = vec2(x, sp.y) - sc;
        float ds = sdRoundBox(sq, sh, 0.0035);
        if (ds < 0.090) {
            vec3 nCol = (side == 0) ? vec3(1.00, 0.24, 0.62) : vec3(0.14, 0.90, 1.00);
            float sEnv = smoothstep(0.090, 0.012, max(ds, 0.0));
            col += nCol * (exp(-max(ds, 0.0) * 26.0) * 0.36 + exp(-max(ds, 0.0) * 70.0) * 0.22) * sEnv * (0.9 + 0.2 * treb);
            float ms = smoothstep(px, -px, ds);
            if (ms > 0.001) {
                vec2 guv = (sq + sh) / (2.0 * sh);
                float gi = floor(guv.y * 4.0);
                float gl = neonGlyph(vec2(guv.x, fract(guv.y * 4.0)), cid * 23.0 + float(side) * 11.0 + gi * 5.3);
                float bd = smoothstep(0.0028, 0.0007, abs(ds + 0.002));
                vec3 hot = mix(nCol, vec3(1.0, 0.96, 0.98), 0.56);
                vec3 face = nCol * 0.16 + hot * max(bd, gl * 1.16);
                if (!isOverlay) col = mix(col, face, ms);
                else col += hot * max(bd * 0.85, gl * 1.12) * ms;
            }
        }
    }

    // Rooftop pulsing aviation beacon
    vec2 bp = vec2(dx - 0.04, sp.y - 0.238);
    float bd = length(bp);
    if (bd < 0.062) {
        float ant = smoothstep(0.0015 + px, 0.0004, abs(bp.x)) * step(0.220, sp.y) * step(sp.y, 0.238);
        if (!isOverlay) col = mix(col, vec3(0.04, 0.07, 0.12), ant);
        float p = 0.45 + 0.55 * drum;
        float bEnv = smoothstep(0.060, 0.008, bd);
        col += vec3(1.0, 0.22, 0.18) * (exp(-bd * 270.0) + exp(-bd * 54.0) * 0.52 * bEnv) * p;
    }
}

// Vignette 2: Arched Steel River Truss Bridge with Masonry Piers & Glowing Sodium Lamps
void renderRiverBridge(inout vec3 col, vec2 sp, float u, float cid, float mid, float treb, float drum, float px, bool isOverlay) {
    float deckY = -0.132;
    if (sp.y < -0.25 || sp.y > 0.165) return;

    float x = u * MID_CHUNK;
    float span0 = 0.055 * MID_CHUNK;
    float span1 = 0.945 * MID_CHUNK;
    float spanW = span1 - span0;
    float s = (x - span0) / spanW;

    // Solid stone masonry bridge abutments & river piers extending solidly down into the water!
    if (sp.y < deckY + 0.015) {
        float dAbutL = sdBox(vec2(x - 0.028 * MID_CHUNK, sp.y - (-0.188)), vec2(0.036, 0.062));
        float dAbutR = sdBox(vec2(x - 0.972 * MID_CHUNK, sp.y - (-0.188)), vec2(0.036, 0.062));
        float dPierL = sdBox(vec2(x - 0.255 * MID_CHUNK, sp.y - (-0.184)), vec2(0.018, 0.052));
        float dPierR = sdBox(vec2(x - 0.745 * MID_CHUNK, sp.y - (-0.184)), vec2(0.018, 0.052));
        float dPiers = min(min(dAbutL, dAbutR), min(dPierL, dPierR));
        float mPiers = smoothstep(px, -px, dPiers);
        if (mPiers > 0.001 && !isOverlay) {
            float waterFade = smoothstep(-0.240, -0.205, sp.y);
            vec3 stone = vec3(0.018, 0.030, 0.048) * (0.88 + 0.12 * sin(sp.y * 190.0));
            // Subtle warm spill from overhead bridge lamps onto top of piers
            stone += vec3(0.06, 0.035, 0.015) * smoothstep(-0.185, -0.140, sp.y);
            col = mix(col, stone, mPiers * waterFade);
        }
        // Tiny red marine navigation warning light mounted on each river pier (smooth zero-fade halo!)
        for (int p = 0; p < 2; p++) {
            float pxP = (p == 0 ? 0.255 : 0.745) * MID_CHUNK;
            float pd = length(vec2(x - pxP, sp.y - (-0.172)));
            if (pd < 0.044) {
                float pBlink = 0.55 + 0.45 * sin(u_time * 2.5 + float(p) * 3.1 + cid);
                float pEnv = smoothstep(0.042, 0.006, pd);
                col += vec3(1.0, 0.22, 0.16) * (exp(-pd * 280.0) + exp(-pd * 68.0) * 0.46 * pEnv) * pBlink;
            }
        }
    }

    // Horizontal Steel Box-Girder Bridge Deck + Railings
    float dDeck = sdBox(vec2(x - 0.5 * MID_CHUNK, sp.y - deckY), vec2(0.505 * MID_CHUNK, 0.0155));
    float dRail = sdBox(vec2(x - 0.5 * MID_CHUNK, sp.y - (deckY + 0.025)), vec2(0.505 * MID_CHUNK, 0.0020));
    float mDeck = smoothstep(px, -px, dDeck);
    float mRail = smoothstep(px, -px, dRail);
    if (mDeck > 0.001 || mRail > 0.001) {
        float topRim = smoothstep(0.0030, 0.0005, abs(sp.y - (deckY + 0.0155)));
        float botRim = smoothstep(0.0028, 0.0005, abs(sp.y - (deckY - 0.0155)));
        vec3 deckCol = vec3(0.016, 0.028, 0.048);
        float rivet = smoothstep(0.0018, 0.0005, abs(fract(x * 16.0) - 0.5) / 16.0);
        deckCol += vec3(0.008, 0.016, 0.028) * rivet;
        // Subtle warm golden light bathing the top flange of the bridge girder from the 5 lamps
        float lampWave = 0.55 + 0.45 * cos((s - 0.07) * 4.0 * 6.28318 / 0.86);
        vec3 rimGlow = mix(vec3(0.22, 0.78, 0.96), vec3(1.00, 0.68, 0.28), lampWave * 0.65);
        if (!isOverlay) {
            col = mix(col, deckCol, max(mDeck, mRail));
            col += rimGlow * (topRim * 0.36 + botRim * 0.16 + mRail * 0.18);
        } else {
            col += rimGlow * (topRim * 0.88 + botRim * 0.55 + mRail * 0.62);
        }
    }

    // Graceful Parabolic Through-Arch Steel Truss (twin chords + Warren diagonal bracing + vertical suspenders!)
    if (s > -0.02 && s < 1.02 && sp.y > deckY - 0.005 && sp.y < 0.150) {
        float sc = clamp(s, 0.0, 1.0);
        float archRise = 0.198;
        float yLo = deckY + 0.012 + archRise * 4.0 * sc * (1.0 - sc);
        float chordGap = 0.028;
        float yHi = yLo + chordGap;

        float dydx = (archRise * 4.0 * (1.0 - 2.0 * sc)) / spanW;
        float invSlope = inversesqrt(1.0 + dydx * dydx);

        float dArchLo = abs(sp.y - yLo) * invSlope;
        float dArchHi = abs(sp.y - yHi) * invSlope;
        float ribW = 0.0052;
        float mRibLo = smoothstep(ribW + px, ribW - px, dArchLo);
        float mRibHi = smoothstep(ribW * 0.90 + px, ribW * 0.90 - px, dArchHi);
        float mRibs = max(mRibLo, mRibHi);

        // Warren-truss zigzag diagonal web struts between lower & upper chords
        float mWeb = 0.0;
        if (sp.y >= yLo - 0.004 && sp.y <= yHi + 0.004 && s > 0.01 && s < 0.99) {
            float trussN = 14.0;
            float tf = fract(s * trussN);
            float tri = 1.0 - abs(tf * 2.0 - 1.0);
            float yDiag = mix(yLo, yHi, tri);
            float dDiag = abs(sp.y - yDiag) * 0.58;
            mWeb = smoothstep(0.0025 + px, 0.0009, dDiag);
            float dPost = min(tf, 1.0 - tf) * (spanW / trussN);
            mWeb = max(mWeb, smoothstep(0.0021 + px, 0.0007, dPost));
        }

        // Slender vertical steel suspender cables dropping from arch to deck
        float mSusp = 0.0;
        if (sp.y >= deckY + 0.010 && sp.y <= yLo + 0.002 && s > 0.05 && s < 0.95) {
            float suspN = 10.0;
            float sf = fract(s * suspN + 0.5) - 0.5;
            float dSusp = abs(sf) * (spanW / suspN);
            mSusp = smoothstep(0.0016 + px, 0.0005, dSusp);
        }

        float mTruss = max(mRibs, max(mWeb, mSusp));
        if (mTruss > 0.001) {
            vec3 steelCol = vec3(0.022, 0.042, 0.068);
            // Warm sodium underside catch-light on lower arch chord + cool cyan sky sheen on upper chord!
            float warmMix = smoothstep(0.08, -0.10, sp.y - deckY) * 0.55 + mRibLo * 0.35;
            vec3 trussGlow = mix(vec3(0.24, 0.84, 1.00), vec3(1.00, 0.72, 0.30), clamp(warmMix, 0.0, 0.85));
            float edgeSpec = smoothstep(0.0055, 0.0005, min(dArchLo, dArchHi));
            if (!isOverlay) {
                col = mix(col, steelCol, mTruss);
                col += trussGlow * (edgeSpec * 0.44 + mWeb * 0.22 + mSusp * 0.16);
            } else {
                col += trussGlow * (mRibs * 0.96 + mWeb * 0.65 + mSusp * 0.46);
            }
        }
    }

    // Occasional distant vehicle headlight/taillight gliding smoothly across the bridge deck!
    if (sp.y > deckY + 0.008 && sp.y < deckY + 0.044) {
        float carX = fract(u_time * 0.16 + cid * 0.37) * spanW + span0;
        vec2 cp = vec2(x - carX, sp.y - (deckY + 0.022));
        if (abs(cp.x) < 0.09 && abs(cp.y) < 0.025) {
            float trail = smoothstep(-0.008, 0.004, -cp.x) * exp(-max(-cp.x, 0.0) * 28.0);
            float head = exp(-length(cp * vec2(1.0, 2.2)) * 180.0);
            col += vec3(1.00, 0.94, 0.74) * head * 1.1;
            col += vec3(1.00, 0.22, 0.18) * trail * exp(-abs(cp.y) * 240.0) * 0.85;
        }
    }

    // 5 Warm Sodium-Amber Bridge Streetlamps with misty rain cones!
    {
        float lampCount = 5.0;
        float lampSpan = spanW * 0.86;
        float lampX0 = span0 + spanW * 0.07;
        float li = clamp(floor((x - lampX0) / (lampSpan / (lampCount - 1.0)) + 0.5), 0.0, lampCount - 1.0);
        float lx = lampX0 + li * (lampSpan / (lampCount - 1.0));
        float lampY = deckY + 0.064;
        vec2 lp = vec2(x - lx, sp.y - lampY);

        float pole = smoothstep(0.0018 + px, 0.0005, abs(lp.x)) * step(deckY + 0.012, sp.y) * step(sp.y, lampY);
        if (pole > 0.001 && !isOverlay) col = mix(col, vec3(0.026, 0.044, 0.072), pole);

        float ld = length(lp);
        if (ld < 0.145) {
            float pulse = 0.90 + 0.16 * mid + 0.10 * drum;
            float lEnv = smoothstep(0.142, 0.024, ld);
            float core = exp(-ld * 230.0);
            float innerHalo = exp(-ld * 44.0) * 0.56 * lEnv;
            // Atmospheric downward rain cone illuminated by sodium bulb
            float coneSpread = 0.018 + max(-lp.y, 0.0) * 0.72;
            float cone = exp(-pow(lp.x / coneSpread, 2.0)) * smoothstep(0.006, -0.012, lp.y) * exp(-max(-lp.y, 0.0) * 20.0) * lEnv * 0.28;
            col += vec3(1.00, 0.94, 0.74) * core * 1.45 * pulse;
            col += vec3(1.00, 0.62, 0.20) * (innerHalo + cone) * pulse;
        }
    }
}

// Vignette 3: Mid-Rise Residential Apartment Blocks (Danchi Balconies, Warm Windows, AC Units & Vending Machine)
void renderApartmentBlocks(inout vec3 col, vec2 sp, float u, float cid, float mid, float treb, float drum, float px, bool isOverlay) {
    float groundY = -0.165;
    if (sp.y < groundY - 0.015 || sp.y > 0.24) return;

    float x = u * MID_CHUNK;

    for (int b = 0; b < 2; b++) {
        float x0 = (b == 0) ? 0.04 * MID_CHUNK : 0.55 * MID_CHUNK;
        float x1 = (b == 0) ? 0.47 * MID_CHUNK : 0.96 * MID_CHUNK;
        float bW = x1 - x0;
        float bCx = 0.5 * (x0 + x1);
        float dx = x - bCx;
        float bh = (b == 0) ? 0.158 : 0.124;
        if (abs(dx) > bW * 0.5 + 0.03 || sp.y > bh + 0.055) continue;

        float dBox = sdBox(vec2(dx, sp.y - 0.5 * (groundY + bh)), vec2(bW * 0.5, 0.5 * (bh - groundY)));
        float mBox = smoothstep(px, -px, dBox);

        if (mBox > 0.001) {
            if (!isOverlay) {
                // Rain-darkened Japanese concrete apartment facade (NO harsh neon wireframe border!)
                vec3 conc = (b == 0) ? vec3(0.020, 0.031, 0.050) : vec3(0.017, 0.027, 0.044);
                float panel = 0.5 + 0.5 * sin(dx * 110.0);
                conc += vec3(0.003, 0.005, 0.008) * panel;
                // Cool sky wet edge along roof parapet only
                float roofRim = smoothstep(0.005, 0.0005, abs(sp.y - bh));
                conc += vec3(0.08, 0.20, 0.32) * roofRim;
                col = mix(col, conc, mBox);
            }

            // Recessed vertical stairwell fluorescent column on outer wing of Block 0
            if (b == 0 && dx < -bW * 0.35 && sp.y > groundY + 0.015 && sp.y < bh - 0.012) {
                float sf = fract((sp.y - groundY) * 20.0);
                float slit = smoothstep(0.18, 0.26, sf) * smoothstep(0.84, 0.76, sf) * smoothstep(0.018, 0.004, abs(dx - (-bW * 0.42)));
                col += vec3(0.54, 0.90, 1.00) * slit * (isOverlay ? 0.68 : 0.58);
            }

            // Authentic Danchi apartment floors: sliding balcony windows, concrete slabs, railings & AC units!
            float floors = (b == 0) ? 6.0 : 5.0;
            float floorH = (bh - groundY - 0.020) / floors;
            float fy = (sp.y - (groundY + 0.014)) / floorH;
            float fIdx = floor(fy);
            float fFrac = fract(fy);

            if (fIdx >= 0.0 && fIdx < floors) {
                float startX = (b == 0) ? -bW * 0.32 : -bW * 0.44;
                float spanU  = (b == 0) ? bW * 0.76  : bW * 0.88;
                float units  = (b == 0) ? 3.0 : 4.0;
                float ux = (dx - startX) / spanU * units;
                float uIdx = floor(ux);
                float uFrac = fract(ux);

                // Recessed sliding balcony glass doors (crisper, human-scale proportions!)
                if (uIdx >= 0.0 && uIdx < units && uFrac > 0.16 && uFrac < 0.76 && fFrac > 0.22 && fFrac < 0.80) {
                    float wh = hash12(vec2(uIdx + float(b) * 7.0, fIdx + cid * 13.0));
                    float isLit = step(0.42, wh);
                    if (isLit > 0.5) {
                        float tintH = hash12(vec2(uIdx * 3.1 + cid, fIdx * 5.7 + float(b)));
                        vec3 wCol = vec3(1.00, 0.70, 0.32); // cozy warm tungsten
                        if (tintH > 0.78) wCol = vec3(0.58, 0.88, 1.00); // cool TV/fluorescent glow
                        else if (tintH > 0.58) wCol = vec3(1.00, 0.86, 0.62); // pale warm cream
                        // Sliding door center stile + soft draped curtain shadow on sides
                        float div = smoothstep(0.038, 0.010, abs(uFrac - 0.46));
                        float curtain = smoothstep(0.26, 0.16, uFrac) * 0.45 + smoothstep(0.66, 0.76, uFrac) * 0.35;
                        float roomGrad = 0.70 + 0.30 * smoothstep(0.22, 0.78, fFrac);
                        vec3 winOut = wCol * roomGrad * (1.0 - max(div * 0.65, curtain));
                        if (!isOverlay) col = mix(col, winOut, 0.88);
                        else col += winOut * 0.80;
                    } else if (!isOverlay) {
                        col = mix(col, vec3(0.012, 0.020, 0.034), 0.75);
                    }
                }

                // Exterior concrete balcony slab, railing balustrades & boxy AC condenser units!
                if (!isOverlay && uIdx >= 0.0 && uIdx < units) {
                    float slab = smoothstep(0.18, 0.11, fFrac);
                    float slabTopEdge = smoothstep(0.032, 0.008, abs(fFrac - 0.17));
                    float railTop = smoothstep(0.048, 0.012, abs(fFrac - 0.42));
                    float bars = step(fFrac, 0.42) * step(0.16, fFrac) * smoothstep(0.18, 0.05, abs(fract(ux * 6.0) - 0.5));
                    float balcMask = max(slab, max(railTop * 0.92, bars * 0.62));
                    vec3 balcCol = mix(vec3(0.012, 0.020, 0.036), vec3(0.036, 0.060, 0.094), slab * 0.55);
                    balcCol += vec3(0.045, 0.090, 0.135) * slabTopEdge;
                    col = mix(col, balcCol, balcMask * 0.94);

                    // Boxy exterior AC condenser unit perched on balcony ledge beside sliding door
                    float hasAC = step(0.32, hash12(vec2(uIdx + 19.0, fIdx + cid * 7.0 + float(b) * 3.0)));
                    if (hasAC > 0.5 && uFrac > 0.74 && uFrac < 0.95 && fFrac > 0.16 && fFrac < 0.52) {
                        vec3 acCol = vec3(0.064, 0.094, 0.132);
                        float acTop = smoothstep(0.46, 0.52, fFrac);
                        acCol += vec3(0.045, 0.075, 0.110) * acTop;
                        float fan = smoothstep(0.082, 0.028, length(vec2(uFrac - 0.83, fFrac - 0.34)));
                        col = mix(col, acCol * (1.0 - 0.62 * fan), 0.95);
                    }
                }
            }
        }

        // Rooftop elevator penthouse, water tank & pulsing red aviation beacon
        if (b == 0 && sp.y > bh - 0.002) {
            float dPent = sdBox(vec2(dx + 0.04, sp.y - (bh + 0.016)), vec2(0.044, 0.017));
            float dTank = sdBox(vec2(dx - 0.06, sp.y - (bh + 0.018)), vec2(0.018, 0.014));
            float mTop  = smoothstep(px, -px, min(dPent, dTank));
            if (!isOverlay) col = mix(col, vec3(0.016, 0.026, 0.044), mTop);

            vec2 bp = vec2(dx + 0.04, sp.y - (bh + 0.046));
            float bd = length(bp);
            if (bd < 0.058) {
                float p = 0.42 + 0.58 * drum;
                float bEnv = smoothstep(0.056, 0.008, bd);
                col += vec3(1.0, 0.22, 0.18) * (exp(-bd * 270.0) + exp(-bd * 54.0) * 0.48 * bEnv) * p;
            }
        }
    }

    // Iconic Street-Level Glowing Japanese Vending Machine in the alley mouth (u = 0.51)
    {
        vec2 vmC = vec2(0.510 * MID_CHUNK, groundY + 0.028);
        vec2 vmH = vec2(0.022, 0.027);
        vec2 vq = vec2(x, sp.y) - vmC;
        float dVM = sdBox(vq, vmH);
        if (dVM < 0.135) {
            vec3 vmCyan = vec3(0.46, 0.94, 1.00);
            float vmEnv = smoothstep(0.132, 0.016, max(dVM, 0.0));
            col += vmCyan * (exp(-max(dVM, 0.0) * 24.0) * 0.42 + exp(-max(dVM, 0.0) * 65.0) * 0.25) * vmEnv * (0.9 + 0.2 * treb);
            float mVM = smoothstep(px, -px, dVM);
            if (mVM > 0.001) {
                vec2 vuv = (vq + vmH) / (2.0 * vmH);
                vec3 vFace = vec3(0.14, 0.22, 0.34);
                if (vuv.y > 0.44 && vuv.y < 0.92 && vuv.x > 0.10 && vuv.x < 0.90) {
                    float row = floor((vuv.y - 0.44) * 6.5);
                    vec3 drinkRow = (row < 1.0) ? vec3(1.0, 0.52, 0.24) : ((row < 2.0) ? vec3(0.42, 0.96, 1.0) : vec3(1.0, 0.96, 0.86));
                    float cans = 0.78 + 0.22 * sin(vuv.x * 46.0);
                    vFace = mix(vec3(0.86, 0.98, 1.0), drinkRow, 0.46) * cans * 1.18;
                } else if (vuv.y > 0.12 && vuv.y < 0.28 && vuv.x > 0.18 && vuv.x < 0.82) {
                    vFace = vec3(0.04, 0.06, 0.10);
                }
                if (!isOverlay) col = mix(col, vFace, mVM);
                else col += vFace * mVM * 0.95;
            }
        }
    }
}

// Vignette 4: Elevated Highway Overpass with Expressway Gantry & Streaking White/Red Car Taillights
void renderHighwayOverpass(inout vec3 col, vec2 sp, float u, float cid, float mid, float treb, float drum, float px, bool isOverlay) {
    float deckY = -0.058;
    float deckH = 0.032;
    if (sp.y < -0.44 || sp.y > 0.15) return;

    float x = u * MID_CHUNK;

    // Massive concrete viaduct T-piers + sturdy end abutments so highway never cantilevers into thin air!
    if (sp.y < deckY - deckH + 0.008) {
        // End abutment columns anchoring the viaduct seamlessly at chunk boundaries
        float dEndL = sdBox(vec2(x - 0.016 * MID_CHUNK, sp.y - (-0.26)), vec2(0.022, 0.185));
        float dEndR = sdBox(vec2(x - 0.984 * MID_CHUNK, sp.y - (-0.26)), vec2(0.022, 0.185));
        float dEnds = min(dEndL, dEndR);
        float mEnds = smoothstep(px, -px, dEnds);
        if (mEnds > 0.001 && !isOverlay) {
            col = mix(col, vec3(0.014, 0.022, 0.036), mEnds);
        }

        for (int p = 0; p < 3; p++) {
            float px0 = (0.20 + float(p) * 0.30) * MID_CHUNK;
            float dxP = x - px0;
            if (abs(dxP) > 0.075) continue;
            float dShaft = sdBox(vec2(dxP, sp.y - (-0.26)), vec2(0.028, 0.18));
            float dCap   = sdBox(vec2(dxP, sp.y - (deckY - deckH - 0.012)), vec2(0.058, 0.016));
            float dPier  = min(dShaft, dCap);
            float mPier  = smoothstep(px, -px, dPier);
            if (mPier > 0.001) {
                if (!isOverlay) {
                    vec3 pierCol = vec3(0.015, 0.024, 0.040) * (0.82 + 0.32 * smoothstep(-0.028, 0.028, dxP));
                    pierCol += vec3(0.05, 0.03, 0.012) * smoothstep(-0.18, -0.095, sp.y);
                    col = mix(col, pierCol, mPier);
                } else {
                    float rim = smoothstep(0.0026, 0.0005, abs(dPier));
                    col += vec3(0.24, 0.56, 0.78) * rim * 0.42;
                }
            }
        }
        // Warm sodium underpass ceiling lamps tucked beneath the viaduct soffit (smooth zero-fade!)
        for (int l = 0; l < 2; l++) {
            float lx = (0.35 + float(l) * 0.30) * MID_CHUNK;
            vec2 lp = vec2(x - lx, sp.y - (deckY - deckH - 0.005));
            float ld = length(lp);
            if (ld < 0.135) {
                float uEnv = smoothstep(0.132, 0.020, ld);
                float core = exp(-ld * 210.0);
                float coneSpread = 0.020 + max(-lp.y, 0.0) * 0.85;
                float cone = exp(-pow(lp.x / coneSpread, 2.0)) * smoothstep(0.006, -0.014, lp.y) * exp(-max(-lp.y, 0.0) * 18.0) * uEnv * 0.34;
                col += vec3(1.00, 0.88, 0.60) * core * 1.15;
                col += vec3(1.00, 0.58, 0.18) * cone;
            }
        }
    }

    // Sweeping concrete elevated expressway deck + sound-barrier parapet wall
    float dDeck = sdBox(vec2(x - 0.5 * MID_CHUNK, sp.y - deckY), vec2(0.505 * MID_CHUNK, deckH));
    float mDeck = smoothstep(px, -px, dDeck);
    if (mDeck > 0.001) {
        float topRim = smoothstep(0.0032, 0.0005, abs(sp.y - (deckY + deckH)));
        float botRim = smoothstep(0.0026, 0.0005, abs(sp.y - (deckY - deckH))) * 0.60;
        if (!isOverlay) {
            vec3 deckCol = vec3(0.017, 0.027, 0.044);
            float seam = smoothstep(0.0020, 0.0005, abs(fract(x * 7.5) - 0.5) / 7.5);
            deckCol -= vec3(0.006, 0.009, 0.014) * seam;
            deckCol *= mix(0.74, 1.0, smoothstep(deckY - deckH, deckY, sp.y));
            deckCol += vec3(0.16, 0.10, 0.10) * topRim * 0.9;
            col = mix(col, deckCol, mDeck);
        } else {
            col += vec3(0.28, 0.70, 0.94) * max(topRim, botRim) * 0.65;
        }
    }

    // Japanese Shuto Expressway Emerald-Green Overhead Sign Gantry with twin steel portal columns!
    {
        float gx = 0.62 * MID_CHUNK;
        float gTop = deckY + deckH + 0.068;
        if (abs(x - gx) < 0.13 && sp.y > deckY + deckH - 0.002 && sp.y < gTop + 0.055) {
            float postL = smoothstep(0.0032 + px, 0.0009, abs(x - (gx - 0.072))) * step(deckY + deckH, sp.y) * step(sp.y, gTop + 0.014);
            float postR = smoothstep(0.0032 + px, 0.0009, abs(x - (gx + 0.072))) * step(deckY + deckH, sp.y) * step(sp.y, gTop + 0.014);
            float beam  = smoothstep(0.0028 + px, 0.0008, abs(sp.y - (gTop + 0.006))) * step(gx - 0.074, x) * step(x, gx + 0.074);
            float gantry = max(max(postL, postR), beam);
            if (gantry > 0.001) {
                if (!isOverlay) col = mix(col, vec3(0.022, 0.038, 0.062), gantry);
                else col += vec3(0.16, 0.52, 0.66) * gantry * 0.40;
            }

            vec2 bq = vec2(x - gx, sp.y - (gTop + 0.006));
            float dBoard = sdRoundBox(bq, vec2(0.056, 0.018), 0.0025);
            if (dBoard < 0.065) {
                vec3 signGreen = vec3(0.06, 0.66, 0.38);
                float gEnv = smoothstep(0.064, 0.010, max(dBoard, 0.0));
                col += signGreen * exp(-max(dBoard, 0.0) * 34.0) * gEnv * 0.28;
                float mB = smoothstep(px, -px, dBoard);
                if (mB > 0.001) {
                    vec2 buv = (bq + vec2(0.056, 0.018)) / vec2(0.112, 0.036);
                    float border = smoothstep(0.0024, 0.0006, abs(dBoard + 0.0016));
                    float gi = floor(buv.x * 4.0);
                    float gl = neonGlyph(vec2(fract(buv.x * 4.0), buv.y), cid * 17.0 + gi * 3.1 + 9.0);
                    vec3 bFace = signGreen * 0.55 + vec3(0.88, 1.00, 0.94) * max(border * 0.85, gl * 0.95);
                    if (!isOverlay) col = mix(col, bFace, mB);
                    else col += bFace * mB * 0.85;
                }
            }
        }
    }

    // Arching cobra-head highway streetlights along the upper deck (smooth zero-fade halos!)
    {
        for (int l = 0; l < 3; l++) {
            float lx = (l == 0 ? 0.14 : (l == 1 ? 0.42 : 0.84)) * MID_CHUNK;
            float topY = deckY + deckH + 0.074;
            vec2 lp = vec2(x - lx, sp.y - topY);
            if (abs(lp.x) > 0.145) continue;

            float mast = smoothstep(0.0020 + px, 0.0005, abs(x - (lx - 0.016))) * step(deckY + deckH, sp.y) * step(sp.y, topY - 0.004);
            float arm  = smoothstep(0.0020 + px, 0.0005, abs(sp.y - topY)) * step(lx - 0.018, x) * step(x, lx + 0.006);
            if ((mast > 0.001 || arm > 0.001) && !isOverlay) {
                col = mix(col, vec3(0.026, 0.042, 0.068), max(mast, arm));
            }

            float ld = length(lp);
            if (ld < 0.145) {
                float hEnv = smoothstep(0.142, 0.022, ld);
                float core = exp(-ld * 210.0);
                float halo = exp(-ld * 38.0) * 0.50 * hEnv;
                float coneSpread = 0.018 + max(-lp.y, 0.0) * 0.78;
                float cone = exp(-pow(lp.x / coneSpread, 2.0)) * smoothstep(0.006, -0.014, lp.y) * exp(-max(-lp.y, 0.0) * 18.0) * hEnv * 0.28;
                col += vec3(1.00, 0.94, 0.74) * core * 1.35;
                col += vec3(1.00, 0.62, 0.20) * (halo + cone) * (0.90 + 0.18 * mid);
            }
        }
    }

    // STREAKING CAR TAILLIGHTS (Crimson-Red) & HEADLIGHTS (Warm-White) + subtle car cabin silhouettes!
    if (sp.y > deckY + 0.002 && sp.y < deckY + deckH + 0.046) {
        float laneRedY   = deckY + deckH + 0.008;
        float laneWhiteY = deckY + deckH + 0.018;

        // Lane 1: Crimson-red taillight streaks zipping right-to-left
        {
            float flow = x + u_time * 0.62 + u_audioTime * 0.34 + cid * 1.7;
            float carCell = 0.38;
            float cId = floor(flow / carCell);
            float cf = fract(flow / carCell);
            float hCar = hash11(cId * 23.1 + 3.7);
            if (hCar > 0.18) {
                float headU = 0.20;
                float trailLen = 0.38 + 0.28 * hCar;
                float distBehind = cf - headU;
                float dy = sp.y - laneRedY;
                // Sleek low dark car body just ahead of the taillight
                if (!isOverlay && distBehind < 0.01 && distBehind > -0.10 && dy > -0.004 && dy < 0.013) {
                    float carMask = smoothstep(0.013, 0.006, dy) * smoothstep(-0.10, -0.07, distBehind);
                    col = mix(col, vec3(0.014, 0.020, 0.032), carMask * 0.88);
                }
                float ady = abs(dy);
                if (distBehind > -0.05 && distBehind < trailLen && ady < 0.048) {
                    float streak = smoothstep(-0.012, 0.004, distBehind) * exp(-max(distBehind, 0.0) / (trailLen * 0.44));
                    float coreY = exp(-ady * 420.0);
                    float haloY = exp(-ady * 68.0) * 0.58;
                    float boost = 0.96 + 0.38 * drum + 0.20 * treb;
                    float headDot = exp(-length(vec2(distBehind * carCell, ady)) * 210.0);
                    col += vec3(1.00, 0.86, 0.78) * headDot * 1.25 * boost;
                    col += vec3(1.00, 0.13, 0.14) * streak * (coreY * 1.40 + haloY) * boost;
                }
            }
        }

        // Lane 2: Warm-white / pale-amber headlight streaks zipping left-to-right
        {
            float flow = x - u_time * 0.74 - u_audioTime * 0.38 + cid * 2.3;
            float carCell = 0.48;
            float cId = floor(flow / carCell);
            float cf = fract(flow / carCell);
            float hCar = hash11(cId * 41.9 + 8.1);
            if (hCar > 0.22) {
                float headU = 0.80;
                float trailLen = 0.34 + 0.26 * hCar;
                float distBehind = headU - cf;
                float ady = abs(sp.y - laneWhiteY);
                if (distBehind > -0.05 && distBehind < trailLen && ady < 0.048) {
                    float streak = smoothstep(-0.012, 0.004, distBehind) * exp(-max(distBehind, 0.0) / (trailLen * 0.40));
                    float coreY = exp(-ady * 440.0);
                    float haloY = exp(-ady * 72.0) * 0.52;
                    float headDot = exp(-length(vec2(distBehind * carCell, ady)) * 200.0);
                    float boost = 0.92 + 0.25 * treb;
                    col += vec3(1.00, 0.98, 0.90) * (headDot * 1.30 + streak * coreY * 1.15) * boost;
                    col += vec3(1.00, 0.84, 0.50) * streak * haloY * boost;
                }
            }
        }
    }
}

// =========================================================================
// WET SHIMMERING RIVER WATER (Arch 2) & RAIN-SLICKED URBAN STREETS (Others)
// =========================================================================

void renderWetLowerPlane(
    inout vec3 col,
    vec2 sp,
    float midX,
    float u,
    float cid,
    int arch,
    float bass, float mid, float treb, float drum,
    bool isOverlay
) {
    float horizonY = -0.165;
    if (sp.y >= horizonY) return;

    float depth = clamp((horizonY - sp.y) / 0.31, 0.0, 1.0);
    bool isRiver = (arch == 2);

    // Smooth edge feathering near chunk seams so urban blocks transition cleanly without hard vertical cuts!
    float chunkEdgeSoft = smoothstep(0.0, 0.06, u) * smoothstep(1.0, 0.94, u);

    if (isRiver) {
        // --- GLASSY RAIN-RIPPLED CANAL / RIVER WATER ---
        // Perspective-foreshortened multi-scale organic water ripples (tight near horizon, wider closer!)
        float perspY = pow(max(depth, 0.002), 0.62);
        float nWave1 = vnoise2(vec2(midX * 7.5 + u_time * 0.25, perspY * 36.0 - u_time * 0.65)) - 0.5;
        float nWave2 = vnoise2(vec2(midX * 22.0 - u_time * 0.4, perspY * 92.0 + u_time * 1.1)) - 0.5;
        float rippleShift = (nWave1 * 0.024 + nWave2 * 0.011) * (0.45 + 0.95 * depth) * (1.0 + 0.38 * bass);
        float shimmer = smoothstep(-0.38, 0.42, nWave1 * 0.65 + nWave2 * 0.75);
        float fineSpark = smoothstep(0.32, 0.48, nWave2) * (0.55 + 0.65 * treb);
        float xRef = u * MID_CHUNK + rippleShift;

        if (!isOverlay) {
            vec3 riverBase = mix(vec3(0.020, 0.052, 0.088), vec3(0.007, 0.018, 0.036), depth);
            // Subtle misty teal sky reflection across the open river center
            float skyBounce = smoothstep(0.04, 0.24, u) * smoothstep(0.96, 0.76, u) * (1.0 - 0.65 * depth);
            riverBase += vec3(0.018, 0.048, 0.072) * skyBounce * (0.55 + 0.45 * shimmer);
            col = mix(col, riverBase, smoothstep(horizonY, horizonY - 0.010, sp.y));
        }

        vec3 refl = vec3(0.0);
        float fadeY = smoothstep(0.0, 0.04, depth) * (1.0 - 0.35 * depth);

        // 1. Distant skyline reflections shimmering softly in the river
        {
            float skyCell = floor((midX * 0.42 + rippleShift * 0.4) * 10.0);
            float sf = fract((midX * 0.42 + rippleShift * 0.4) * 10.0) - 0.5;
            float sh = hash11(skyCell * 27.3 + 5.1);
            if (sh > 0.34) {
                float rib = exp(-sf * sf * 32.0) * (0.4 + 0.6 * shimmer) * fadeY;
                vec3 rTint = (sh > 0.64) ? vec3(0.18, 0.76, 0.98) : vec3(0.96, 0.62, 0.26);
                refl += rTint * rib * 0.30;
            }
        }

        // 2. 5 Shimmering Golden Sodium Bridge Lamp Reflections!
        float span0 = 0.055 * MID_CHUNK;
        float span1 = 0.945 * MID_CHUNK;
        float spanW = span1 - span0;
        float lampSpan = spanW * 0.86;
        float lampX0 = span0 + spanW * 0.07;

        float li = clamp(floor((xRef - lampX0) / (lampSpan / 4.0) + 0.5), 0.0, 4.0);
        float lx = lampX0 + li * (lampSpan / 4.0);
        float dxL = abs(xRef - lx);
        float ribW = 0.010 + 0.030 * depth;
        float lampRibbon = exp(-pow(dxL / ribW, 2.0)) * (0.35 + 0.65 * shimmer) * (1.0 - 0.22 * depth);
        refl += vec3(1.00, 0.62, 0.18) * lampRibbon * 0.86;
        refl += vec3(1.00, 0.94, 0.74) * exp(-pow(dxL / (ribW * 0.42), 2.0)) * (0.35 + 0.85 * fineSpark) * fadeY;

        // 3. Mirrored Parabolic Bridge Arch reflection shimmering in the dark water!
        float s = (xRef - span0) / spanW;
        if (s > 0.02 && s < 0.98) {
            float mirY = horizonY - 0.014 - 0.175 * 4.0 * s * (1.0 - s);
            float dMir = abs(sp.y - mirY);
            float archRefl = exp(-dMir * 92.0) * (0.38 + 0.62 * shimmer);
            refl += mix(vec3(0.18, 0.82, 1.00), vec3(1.00, 0.68, 0.26), 0.42) * archRefl * 0.48;
        }

        // 4. Organic randomized raindrop splashes rippling on the river surface!
        {
            vec2 rGrid = vec2(6.5, 11.0);
            vec2 rP = vec2(midX, sp.y) * rGrid;
            vec2 rCid = floor(rP);
            vec2 rF = fract(rP) - 0.5;
            vec2 rh = hash22(rCid * 17.3 + vec2(3.1, 7.9));
            if (rh.x > 0.52) {
                float phase = fract(u_time * (0.45 + 0.35 * rh.y) + rh.x * 7.0);
                vec2 centerOff = (rh - 0.5) * 0.52;
                float dRing = length(vec2((rF.x - centerOff.x), (rF.y - centerOff.y) * 2.4));
                float radius = phase * 0.46;
                float ring = smoothstep(0.032, 0.008, abs(dRing - radius)) * (1.0 - phase) * smoothstep(0.0, 0.12, phase);
                refl += vec3(0.38, 0.82, 1.00) * ring * (0.20 + 0.18 * treb) * smoothstep(0.06, 0.32, depth);
            }
        }

        col += refl * smoothstep(horizonY, horizonY - 0.012, sp.y) * (isOverlay ? 0.94 : 0.88);
    } else {
        // --- RAIN-SLICKED URBAN ASPHALT BOULEVARD & WET SIDEWALK PUDDLES ---
        // Realistic fine gritty wet-asphalt reflection (NOT wavy canal stripes!)
        float puddleNoise = fbm2(vec2(midX * 6.5, sp.y * 14.0));
        float wetGloss = smoothstep(0.28, 0.72, puddleNoise);
        float asphaltGrain = vnoise2(vec2(midX * 68.0, sp.y * 145.0));
        float vertJitter = (asphaltGrain - 0.5) * (0.006 + 0.012 * depth);
        float xRef = u * MID_CHUNK + vertJitter;
        // Subtle rain-splattered sheen modulation
        float sheen = (0.35 + 0.65 * wetGloss) * (0.68 + 0.32 * asphaltGrain);

        if (!isOverlay) {
            // Wet sidewalk curb edge right at horizonY, descending into rain-slicked dark asphalt boulevard
            float isSidewalk = smoothstep(-0.188, -0.175, sp.y);
            vec3 asphaltCol = mix(vec3(0.016, 0.025, 0.042), vec3(0.008, 0.012, 0.022), depth);
            asphaltCol += vec3(0.012, 0.018, 0.028) * isSidewalk;
            // Subtle wet curb highlight line at sp.y = -0.186
            float curbLine = smoothstep(0.0030, 0.0005, abs(sp.y - (-0.186)));
            asphaltCol += vec3(0.07, 0.14, 0.22) * curbLine * (0.5 + 0.5 * wetGloss);
            // Faint wet dashed center road markings along sp.y = -0.275
            float laneDash = smoothstep(0.0038, 0.0010, abs(sp.y - (-0.275))) * step(0.45, fract(midX * 3.8));
            asphaltCol += vec3(0.11, 0.13, 0.16) * laneDash * (0.45 + 0.55 * wetGloss);
            col = mix(col, asphaltCol, smoothstep(horizonY, horizonY - 0.008, sp.y));
        }

        vec3 refl = vec3(0.0);
        float fadeY = smoothstep(0.0, 0.035, depth) * (1.0 - 0.42 * depth) * chunkEdgeSoft;

        // Subtle ambient urban neon glow reflected in wet asphalt puddles across all chunks
        float ambGlow = exp(-depth * 3.0) * sheen;
        if (!isOverlay) refl += vec3(0.04, 0.10, 0.16) * ambGlow * 0.42;

        if (arch == 0) {
            // RAMEN ALLEY: crisp vertical wet-asphalt reflections of the 3 neon signs + warm shopfront amber puddles!
            for (int s = 0; s < 3; s++) {
                float sx = (s == 0 ? 0.262 : (s == 1 ? 0.525 : 0.766)) * MID_CHUNK;
                float dx = abs(xRef - sx);
                float w = 0.026 + 0.048 * depth;
                vec3 nc = neonAccent(cid * 3.0 + float(s) + 1.0);
                refl += nc * exp(-pow(dx / w, 2.0)) * sheen * fadeY * 0.72;
            }
            float shopSpan = smoothstep(0.04, 0.18, u) * smoothstep(0.96, 0.82, u);
            refl += vec3(1.00, 0.54, 0.16) * shopSpan * sheen * exp(-depth * 2.6) * 0.58;
        } else if (arch == 1) {
            // BILLBOARD TOWER: sweeping cyan & hot-magenta neon sheen across rain-slicked avenue!
            float dL = abs(xRef - 0.30 * MID_CHUNK);
            float dC = abs(xRef - 0.48 * MID_CHUNK);
            float dR = abs(xRef - 0.70 * MID_CHUNK);
            float w = 0.068 + 0.060 * depth;
            refl += vec3(0.14, 0.90, 1.00) * exp(-pow(dL / w, 2.0)) * sheen * fadeY * 0.68;
            refl += vec3(0.60, 0.45, 0.95) * exp(-pow(dC / (w * 1.1), 2.0)) * sheen * fadeY * 0.48;
            refl += vec3(1.00, 0.24, 0.64) * exp(-pow(dR / w, 2.0)) * sheen * fadeY * 0.68;
        } else if (arch == 3) {
            // APARTMENTS: bright turquoise vending-machine puddle + soft warm window amber spill!
            float dVM = abs(xRef - 0.510 * MID_CHUNK);
            float wVM = 0.024 + 0.036 * depth;
            refl += vec3(0.42, 0.94, 1.00) * exp(-pow(dVM / wVM, 2.0)) * sheen * fadeY * 0.95;
            float dB0 = abs(xRef - 0.26 * MID_CHUNK);
            float dB1 = abs(xRef - 0.76 * MID_CHUNK);
            refl += vec3(1.00, 0.64, 0.26) * (exp(-pow(dB0 / 0.12, 2.0)) + exp(-pow(dB1 / 0.12, 2.0))) * sheen * fadeY * 0.36;
        } else {
            // HIGHWAY OVERPASS: warm sodium underpass pools + ruby taillight reflections on wet boulevard!
            float dL0 = abs(xRef - 0.335 * MID_CHUNK);
            float dL1 = abs(xRef - 0.665 * MID_CHUNK);
            float wL = 0.044 + 0.052 * depth;
            refl += vec3(1.00, 0.58, 0.18) * (exp(-pow(dL0 / wL, 2.0)) + exp(-pow(dL1 / wL, 2.0))) * sheen * fadeY * 0.76;
            // Ruby reflection streaking along the wet avenue from traffic above
            float rubyBand = smoothstep(0.08, 0.25, u) * smoothstep(0.92, 0.75, u);
            refl += vec3(1.00, 0.16, 0.18) * rubyBand * sheen * fadeY * (0.20 + 0.16 * drum);
        }

        // Crisp specular asphalt wet sparkles (u_treble!)
        float wetGlint = smoothstep(0.84, 0.98, asphaltGrain) * wetGloss * (0.35 + 0.65 * treb);
        refl += refl * wetGlint * 1.4;

        col += refl * smoothstep(horizonY, horizonY - 0.012, sp.y) * (isOverlay ? 0.88 : 0.86);
    }
}

// =========================================================================
// LAYER 3: TRACKSIDE FOREGROUND (1.35x) — POLES, CATENARY WIRES & SIGNALS
// =========================================================================

void renderTracksideForeground(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float drum, float treb, float px,
    bool isOverlay
) {
    float fgX = sp.x + scrollX * 1.35 + 0.72;
    float pId = floor(fgX / POLE_W);
    float pt  = fract(fgX / POLE_W);
    float dxPole = (pt > 0.5 ? pt - 1.0 : pt) * POLE_W;
    float nearPoleId = (pt > 0.5) ? pId + 1.0 : pId;

    // 1. Open Elevated Viaduct Trackside Steel Safety Guardrail (lower edge, open so reflections shine through!)
    if (sp.y > -0.455 && sp.y < -0.372) {
        float railTop = smoothstep(0.0036 + px, 0.0012, abs(sp.y - (-0.388)));
        float railMid = smoothstep(0.0026 + px, 0.0009, abs(sp.y - (-0.420)));
        float postX = abs(fract(fgX * 5.0) - 0.5) / 5.0;
        float post = smoothstep(0.0038 + px, 0.0012, postX) * step(-0.460, sp.y) * step(sp.y, -0.384);
        float mRail = max(max(railTop, railMid), post);
        if (mRail > 0.001) {
            float topGlint = smoothstep(0.0020, 0.0004, abs(sp.y - (-0.385)));
            if (!isOverlay) {
                col = mix(col, vec3(0.009, 0.014, 0.024), mRail * 0.94);
                col += vec3(0.24, 0.58, 0.78) * topGlint * 0.24;
            } else {
                col += vec3(0.16, 0.54, 0.76) * mRail * 0.38;
            }
        }
    }

    // 2. Sagging Overhead Catenary Power Lines (3 crisp cables + vertical dropper hangers)
    if (sp.y > 0.22 && sp.y < 0.435) {
        float sag = 4.0 * pt * (1.0 - pt);
        float yFeed = 0.408 - 0.036 * sag;
        float yMsg  = 0.348 - 0.048 * sag;
        float yCnt  = 0.256 - 0.011 * sag;

        float dFeed = abs(sp.y - yFeed);
        float dMsg  = abs(sp.y - yMsg);
        float dCnt  = abs(sp.y - yCnt);

        float mWire = max(smoothstep(0.0014 + px, 0.0004, dFeed),
                      max(smoothstep(0.0016 + px, 0.0004, dMsg),
                          smoothstep(0.0017 + px, 0.0004, dCnt)));

        if (sp.y > yCnt && sp.y < yMsg && pt > 0.07 && pt < 0.93) {
            float df = abs(fract(pt * 8.0) - 0.5) * (POLE_W / 8.0);
            mWire = max(mWire, smoothstep(0.0009 + px, 0.0003, df) * 0.78);
        }

        if (mWire > 0.001) {
            float wetSheen = 0.55 + 0.45 * sin(fgX * 12.0 + u_time * 3.0);
            vec3 wireGlow = mix(vec3(0.24, 0.74, 0.96), vec3(0.95, 0.74, 0.46), wetSheen * 0.35);
            if (!isOverlay) {
                col = mix(col, vec3(0.010, 0.018, 0.030), mWire * 0.92);
                col += wireGlow * mWire * (0.22 + 0.20 * treb);
            } else {
                col += wireGlow * mWire * (0.68 + 0.28 * treb);
            }
        }
    }

    // 3. Rushing Catenary Steel Poles & Cantilever Brackets + Trackside Signal Lamps
    if (abs(dxPole) < 0.17) {
        float mastHalfW = mix(0.0150, 0.0108, clamp((sp.y + 0.46) / 0.94, 0.0, 1.0));
        float mMast = smoothstep(mastHalfW + px, mastHalfW - px, abs(dxPole));

        float mArm = 0.0;
        if (sp.y > 0.23 && sp.y < 0.43) {
            float dTopArm = sdSegment(vec2(dxPole, sp.y), vec2(-0.045, 0.348), vec2(0.115, 0.348)) - 0.0052;
            float dLowArm = sdSegment(vec2(dxPole, sp.y), vec2(0.0, 0.256), vec2(0.105, 0.256)) - 0.0036;
            float dStrut  = sdSegment(vec2(dxPole, sp.y), vec2(0.0, 0.275), vec2(0.095, 0.348)) - 0.0034;
            float dTopCap = sdSegment(vec2(dxPole, sp.y), vec2(-0.035, 0.408), vec2(0.035, 0.408)) - 0.0038;
            mArm = smoothstep(px, -px, min(min(dTopArm, dLowArm), min(dStrut, dTopCap)));
        }

        float mPole = max(mMast, mArm);
        if (mPole > 0.001) {
            float edgeRim = smoothstep(0.0030, 0.0005, abs(abs(dxPole) - mastHalfW)) * step(abs(dxPole), mastHalfW + 0.004);
            float web = smoothstep(0.004, 0.009, abs(dxPole));
            vec3 poleCol = mix(vec3(0.007, 0.012, 0.020), vec3(0.016, 0.026, 0.042), web);
            vec3 rimTint = (dxPole > 0.0) ? vec3(0.22, 0.72, 0.94) : vec3(0.92, 0.58, 0.26);
            if (!isOverlay) {
                col = mix(col, poleCol, mPole * 0.97);
                col += rimTint * edgeRim * 0.28;
            } else {
                // Sleek cool-cyan rim highlight in overlay mode (clean, unobtrusive!)
                float poleFade = smoothstep(-0.48, -0.25, sp.y) * smoothstep(0.49, 0.36, sp.y);
                col += vec3(0.20, 0.66, 0.90) * max(edgeRim * 0.42 * poleFade, mArm * 0.54);
            }
        }

        // Glowing Trackside Railway Signal Box & Flashing Green/Amber Lenses (u_drum!)
        float sigY = 0.025;
        vec2 sigC = vec2(-0.032, sigY);
        vec2 sq = vec2(dxPole, sp.y) - sigC;
        if (abs(sq.x) < 0.13 && abs(sq.y) < 0.14) {
            float dBrk = sdBox(vec2(dxPole + 0.016, sp.y - sigY), vec2(0.018, 0.0042));
            float dBox = sdRoundBox(sq, vec2(0.014, 0.033), 0.007);
            float mHousing = smoothstep(px, -px, min(dBrk, dBox));
            if (mHousing > 0.001) {
                float rimS = smoothstep(0.0024, 0.0005, abs(dBox));
                if (!isOverlay) {
                    col = mix(col, vec3(0.009, 0.014, 0.024), mHousing);
                    col += vec3(0.20, 0.54, 0.72) * rimS * 0.22;
                } else {
                    col += vec3(0.22, 0.64, 0.80) * rimS * 0.45;
                }
            }

            bool greenPrimary = (mod(nearPoleId, 2.0) < 0.5);
            float drumFlash = 0.58 + 0.72 * drum;
            float greenGain = greenPrimary ? drumFlash : (0.16 + 0.40 * drum);
            float amberGain = greenPrimary ? (0.14 + 0.34 * drum) : drumFlash;

            // Upper Emerald-Green Lens (smooth zero-fade boundary!)
            vec2 gP = sq - vec2(0.0, 0.014);
            float gd = length(gP);
            float gEnv = smoothstep(0.115, 0.015, gd);
            float gLens = smoothstep(0.0076 + px, 0.0054, gd);
            float gHalo = (exp(-gd * 38.0) * 0.46 + exp(-gd * 135.0) * 0.88) * gEnv;
            vec3 emerald = vec3(0.14, 1.00, 0.54);
            col += mix(emerald, vec3(0.86, 1.00, 0.92), gLens * 0.75) * (gLens * 0.96 + gHalo) * greenGain;

            // Lower Warm-Amber Lens (smooth zero-fade boundary!)
            vec2 aP = sq - vec2(0.0, -0.014);
            float ad = length(aP);
            float aEnv = smoothstep(0.115, 0.015, ad);
            float aLens = smoothstep(0.0076 + px, 0.0054, ad);
            float aHalo = (exp(-ad * 38.0) * 0.44 + exp(-ad * 135.0) * 0.84) * aEnv;
            vec3 amber = vec3(1.00, 0.68, 0.14);
            col += mix(amber, vec3(1.00, 0.95, 0.76), aLens * 0.75) * (aLens * 0.96 + aHalo) * amberGain;
        }
    }
}

// =========================================================================
// LAYER 4: BACKLIT SLANTED FALLING RAIN + REALISTIC WINDOW GLASS RAINDROPS
// =========================================================================

// Delicate silky falling rain streaks that catch brightness from city lamps & neon behind them!
void renderFallingRain(inout vec3 col, vec2 sp, float treb, float mid, bool isOverlay) {
    float localLum = dot(col, vec3(0.30, 0.52, 0.18));
    // Rain shines noticeably brighter where backlit by lamps, billboards & skyline windows!
    float backlight = isOverlay ? (0.72 + 1.05 * localLum) : (0.36 + 1.55 * localLum);
    float rainBoost = (0.76 + 0.68 * treb) * backlight;

    // Plane A: Fine distant misty drizzle
    {
        vec2 uv = vec2(sp.x - sp.y * 0.21, sp.y);
        uv.x += u_time * 0.34;
        uv.y += u_time * 2.25;
        vec2 grid = vec2(66.0, 5.0);
        vec2 cid = floor(uv * grid);
        vec2 f = fract(uv * grid);
        float h = hash12(cid + vec2(3.1, 7.7));
        if (h > 0.50) {
            float xOff = 0.20 + 0.60 * hash12(cid + 19.3);
            float dx = abs(f.x - xOff);
            float streak = smoothstep(0.048, 0.006, dx) * smoothstep(0.06, 0.56, f.y) * smoothstep(0.96, 0.58, f.y);
            vec3 rCol = mix(vec3(0.58, 0.82, 1.00), max(col * 1.4, vec3(0.52, 0.78, 0.98)), 0.44);
            col += rCol * streak * (0.13 + 0.11 * h) * rainBoost;
        }
    }

    // Plane B: Closer crisp shimmering rain streaks catching city neon light
    {
        vec2 uv = vec2(sp.x - sp.y * 0.27, sp.y);
        uv.x += u_time * 0.66;
        uv.y += u_time * 3.55;
        vec2 grid = vec2(36.0, 3.0);
        vec2 cid = floor(uv * grid);
        vec2 f = fract(uv * grid);
        float h = hash12(cid + vec2(17.9, 2.3));
        if (h > 0.68) {
            float xOff = 0.18 + 0.64 * hash12(cid + 41.1);
            float dx = abs(f.x - xOff);
            float lenT = 0.38 + 0.54 * hash12(cid + 73.7);
            float streak = smoothstep(0.034, 0.004, dx) * smoothstep(0.05, 0.55 * lenT, f.y) * smoothstep(lenT, lenT * 0.62, f.y);
            vec3 rCol = mix(vec3(0.74, 0.92, 1.00), max(col * 1.5, vec3(0.62, 0.86, 1.00)), 0.42);
            col += rCol * streak * (0.24 + 0.18 * h) * rainBoost;
        }
    }
}

// Realistic Beaded Raindrops & Vertical Sliding Rivulets ON the Train Window Glass!
void renderGlassRaindrops(inout vec3 col, vec2 sp, float halfW, float treb, float mid, float px, bool isOverlay) {
    float cityZone = smoothstep(0.38, -0.08, sp.y);

    // 1. Hero Sliding Glass Drops + Glistening Wet Vertical Rivulet Trails
    {
        vec2 grid = vec2(6.5, 2.3);
        vec2 gp = sp * grid;
        vec2 cid = floor(gp);
        vec2 f = fract(gp) - 0.5;

        float h1 = hash12(cid * 17.3 + vec2(4.1, 9.2));
        float h2 = hash12(cid * 31.7 + vec2(1.7, 5.3));
        float h3 = hash12(cid * 59.1 + vec2(8.3, 2.1));
        if (h1 > 0.30) {
            float speed = 0.11 + 0.14 * h2;
            float stickSlip = fract(u_time * speed * 0.16 + h3 * 7.31);
            float slideProg = stickSlip + 0.06 * sin(stickSlip * 12.566);
            float dropY = mix(0.38, -0.38, clamp(slideProg, 0.0, 1.0));
            float baseX = (h2 - 0.5) * 0.62;
            float wobble = 0.038 * sin(f.y * 9.0 + h1 * 14.0);
            float dropX  = baseX + 0.038 * sin(dropY * 9.0 + h1 * 14.0);

            vec2 q = (f - vec2(dropX, dropY)) / grid;
            float lifeEnv = smoothstep(0.0, 0.09, stickSlip) * smoothstep(1.0, 0.88, stickSlip);
            float r = (0.0068 + 0.0060 * h1 * h1) * lifeEnv;
            vec2 qTear = vec2(q.x * 1.15, q.y * (q.y > 0.0 ? 0.74 : 1.06));
            float dDrop = length(qTear);

            // Delicate glistening wet rivulet trail + tiny stranded micro-beads above the sliding drop
            float trailDx = abs((f.x - (baseX + wobble)) / grid.x);
            float aboveDrop = smoothstep(dropY + 0.01, dropY + 0.05, f.y) * smoothstep(0.45, 0.10, f.y);
            if (aboveDrop > 0.001 && trailDx < 0.0052) {
                float trail = smoothstep(0.0022, 0.0003, trailDx) * aboveDrop * (0.22 + 0.16 * treb);
                float beadPhase = fract(f.y * 7.5 + h1 * 5.0) - 0.5;
                float microD = length(vec2(trailDx, beadPhase / (grid.y * 7.5)));
                float microOn = step(0.50, hash11(floor(f.y * 7.5 + h1 * 5.0) + cid.x * 13.0));
                float microBead = smoothstep(0.0028, 0.0008, microD) * aboveDrop * microOn;
                vec3 trailCol = mix(vec3(0.48, 0.78, 0.98), max(col * 1.8, vec3(0.42, 0.72, 0.94)), 0.50);
                col += trailCol * (trail * 0.55 + microBead * 0.85);
            }

            // Crisp micro contact shadow right underneath the 3D water drop
            if (!isOverlay && dDrop >= r * 0.84 && dDrop < r * 1.50 && r > 0.001) {
                float sh = smoothstep(r * 1.50, r * 0.92, dDrop) * smoothstep(0.002, -0.004, q.y);
                col *= (1.0 - 0.48 * sh);
            }

            // Jewel-like 3D convex water drop with wide-angle fisheye city bokeh caustic & crisp specular!
            if (dDrop < r + px * 2.0 && r > 0.001) {
                float mDrop = smoothstep(r + px, r - px * 1.5, dDrop);
                vec2 n = qTear / max(r, 1e-4);
                float rim = smoothstep(0.58, 0.96, length(n));

                // Convex bead refracts warm amber / cool cyan / rose city lights into its bottom meniscus!
                vec3 fisheyeCity = mix(vec3(0.30, 0.76, 1.00), neonAccent(cid.x * 2.0 + cid.y + 2.0), 0.42 + 0.36 * cityZone);
                vec3 bokehTint = mix(fisheyeCity * (0.68 + 0.42 * cityZone), max(col * 2.4, fisheyeCity * 0.82), 0.50);

                float lowerCaustic = smoothstep(0.18, -0.84, n.y) * smoothstep(1.02, 0.26, length(n));
                float upperDark    = smoothstep(-0.08, 0.78, n.y) * 0.52;
                float specGlint    = exp(-length(n - vec2(-0.34, 0.42)) * 7.2);

                if (!isOverlay) {
                    vec3 beadCol = col * (0.64 - upperDark)
                                 + bokehTint * (lowerCaustic * 1.15 + rim * 0.38)
                                 + vec3(0.95, 0.99, 1.0) * specGlint * 1.18;
                    col = mix(col, beadCol, mDrop * 0.95);
                } else {
                    col += (bokehTint * (lowerCaustic * 1.25 + rim * 0.62) + vec3(0.96, 0.99, 1.0) * specGlint * 1.12) * mDrop;
                }
            }
        }
    }

    // 2. Fine Condensation Droplets & Luminous Glass Bokeh Beads hugging outer window borders & mullions!
    {
        float mulProx = smoothstep(0.075, 0.008, abs(abs(sp.x) - halfW * 0.68));
        float edgeBias = smoothstep(0.24, 0.46, abs(sp.y))
                       + smoothstep(halfW * 0.62, halfW * 0.96, abs(sp.x))
                       + mulProx * 0.48;
        float densityThresh = mix(0.82, 0.34, clamp(edgeBias, 0.0, 1.0));

        vec2 grid = vec2(28.0, 16.0);
        vec2 gp = sp * grid;
        vec2 cid = floor(gp);
        vec2 f = fract(gp) - 0.5;
        vec2 h = hash22(cid * 19.7 + vec2(7.1, 3.9));

        if (h.x > densityThresh) {
            vec2 off = (h - 0.5) * 0.52;
            vec2 q = (f - off) / grid;
            float r = 0.0022 + 0.0040 * hash12(cid * 43.1 + 11.0) * (0.68 + 0.52 * clamp(edgeBias, 0.0, 1.0));
            float d = length(q);
            if (d < r * 1.35 + px) {
                float m = smoothstep(r + px, r * 0.22, d);
                vec2 n = q / max(r, 1e-4);
                float caustic = smoothstep(0.22, -0.78, n.y);
                float glint = exp(-length(n - vec2(-0.30, 0.38)) * 6.8);
                vec3 natTint = mix(vec3(0.32, 0.72, 0.96), neonAccent(cid.x + cid.y * 3.0), 0.38 + 0.35 * cityZone);
                vec3 bTint = mix(natTint * (0.56 + 0.52 * cityZone), max(col * 2.0, natTint * 0.72), 0.48);
                float energy = 0.72 + 0.45 * treb + 0.20 * mid;
                vec3 beadGlow = bTint * (0.28 + 0.74 * caustic) * energy + vec3(0.95, 0.99, 1.0) * glint * 0.85;
                if (!isOverlay) {
                    col = mix(col, col * 0.58 + beadGlow, m * 0.80);
                } else {
                    col += beadGlow * m * 0.96;
                }
            }
        }
    }

    // Subtle cool interior glass reflection sheen + delicate cold-glass condensation near bottom sill
    if (!isOverlay) {
        float glassStreak = exp(-pow((sp.x * 0.52 - sp.y - 0.16) * 5.6, 2.0));
        col += vec3(0.14, 0.24, 0.34) * glassStreak * 0.042;
        float sillMist = smoothstep(-0.36, -0.46, sp.y) * 0.12;
        col = mix(col, vec3(0.05, 0.10, 0.16), sillMist);
    }
}

// =========================================================================
// LAYER 5: SLEEK COMMUTER TRAIN WINDOW FRAME SILHOUETTE (~8% of canvas)
// =========================================================================

float evalWindowFrame(vec2 sp, float halfW, float px, out float gasketMask, out float sillHighlight, out float mullionHighlight) {
    gasketMask = 0.0;
    sillHighlight = 0.0;
    mullionHighlight = 0.0;

    // Wide panoramic commuter train window (~92% open glass view!)
    vec2 winCenter = vec2(0.0, 0.005);
    vec2 winHalf   = vec2(halfW - 0.015, 0.461);
    float dOpen = sdRoundBox(sp - winCenter, winHalf, 0.026);

    float mOuterFrame = smoothstep(-px, px, dOpen);
    gasketMask = smoothstep(0.0068, 0.0010, abs(dOpen - 0.0032)) * mOuterFrame;

    // Subtle brushed-aluminum bottom sill ledge highlights catching outside neon
    sillHighlight = smoothstep(0.0052, 0.0008, abs(sp.y - (-0.457))) * step(abs(sp.x), halfW - 0.022);
    sillHighlight += smoothstep(0.0040, 0.0008, abs(sp.y - (-0.474))) * 0.48 * step(abs(sp.x), halfW - 0.016);

    // Two sleek commuter-train vertical mullions at ±halfW * 0.68
    float mulX = halfW * 0.68;
    float dMul = abs(abs(sp.x) - mulX) - 0.0058;
    float mMul = smoothstep(px, -px, dMul);
    mullionHighlight = smoothstep(0.0022, 0.0004, abs(dMul)) * (1.0 - mOuterFrame);
    gasketMask = max(gasketMask, smoothstep(0.0024, 0.0004, abs(dMul - 0.0012)) * mMul);

    return max(mOuterFrame, mMul);
}

// =========================================================================
// MAIN SCENE RENDERER
// =========================================================================

vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    float aspect = res.x / res.y;
    float halfW = 0.5 * aspect;
    vec2 spRaw = (fragCoord - 0.5 * res) / res.y;

    bool isOverlay = (u_blendMode != 0);

    // Strictly constant-indexed u_spectrum bands (ZERO dynamic indexing!)
    float bass = clamp(u_bass, 0.0, 1.2);
    float mid  = clamp(u_mid, 0.0, 1.2);
    float treb = clamp(u_treble, 0.0, 1.2);
    float drum = clamp(u_drum, 0.0, 1.2);
    float sp0  = u_spectrum[2];
    float sp1  = u_spectrum[8];
    float sp2  = u_spectrum[14];
    float sp3  = u_spectrum[20];

    // Train window frame early-out in normal mode
    float frameMask = 0.0;
    float gasketMask = 0.0;
    float sillHi = 0.0;
    float mulHi = 0.0;
    if (!isOverlay) {
        frameMask = evalWindowFrame(spRaw, halfW, px, gasketMask, sillHi, mulHi);
        if (frameMask > 0.998) {
            vec3 frameCol = vec3(0.016, 0.020, 0.030);
            frameCol += vec3(0.009, 0.013, 0.020) * smoothstep(-0.50, -0.456, spRaw.y);
            frameCol = mix(frameCol, vec3(0.006, 0.008, 0.013), gasketMask * 0.88);
            vec3 neonSheen = mix(vec3(0.16, 0.72, 0.94), vec3(0.98, 0.58, 0.22), 0.5 + 0.5 * sin(spRaw.x * 2.4 + u_time * 0.4));
            frameCol += neonSheen * (sillHi * 0.26 + mulHi * 0.20) * (0.75 + 0.35 * mid + 0.20 * drum);
            return clamp(frameCol, 0.0, 1.0);
        }
    }

    // Smooth infinite left-to-right elevated train motion with rhythmic rail cadence
    float scrollBase = 0.95 + u_time * 0.14 + u_audioTime * 0.09;
    float railCadence = sin(scrollBase * 12.0);
    float scrollX = scrollBase + 0.0020 * railCadence;
    float railSwayY = (0.0014 * sin(u_time * 5.2) + 0.0010 * sin(u_time * 10.4)) * (1.0 + 0.55 * drum);
    vec2 sp = vec2(spRaw.x, spRaw.y + (isOverlay ? 0.0 : railSwayY));

    vec2 farWP = vec2(sp.x + scrollX * 0.28, sp.y);

    // ---------------------------------------------------------------------
    // 0. NOCTURNAL RAIN SKY & SPECTRUM-REACTIVE SKY GLOW
    // ---------------------------------------------------------------------
    vec3 col = evalNightSky(sp, farWP, sp0, sp1, sp2, sp3, mid, drum, isOverlay);

    // ---------------------------------------------------------------------
    // 1. DISTANT RAIN-MISTED MEGACITY SKYLINE (0.28x)
    // ---------------------------------------------------------------------
    renderDistantSkyline(col, sp, scrollX, sp0, sp1, sp2, sp3, drum, px, isOverlay);

    // ---------------------------------------------------------------------
    // 2. MIDGROUND ELEVATED CITYSCAPE (0.65x) — 5 DETERMINISTIC VIGNETTES
    // ---------------------------------------------------------------------
    float midX = sp.x + scrollX * 0.65;
    float cid  = floor(midX / MID_CHUNK);
    float u    = fract(midX / MID_CHUNK);
    float m5   = mod(cid, 5.0);
    if (m5 < 0.0) m5 += 5.0;
    int arch = int(floor(m5 + 0.1));

    renderWetLowerPlane(col, sp, midX, u, cid, arch, bass, mid, treb, drum, isOverlay);

    if (arch == 0) {
        renderRamenAlley(col, sp, u, cid, mid, treb, drum, px, isOverlay);
    } else if (arch == 1) {
        renderBillboardTower(col, sp, u, cid, sp0, sp1, sp2, sp3, mid, treb, drum, px, isOverlay);
    } else if (arch == 2) {
        renderRiverBridge(col, sp, u, cid, mid, treb, drum, px, isOverlay);
    } else if (arch == 3) {
        renderApartmentBlocks(col, sp, u, cid, mid, treb, drum, px, isOverlay);
    } else {
        renderHighwayOverpass(col, sp, u, cid, mid, treb, drum, px, isOverlay);
    }

    // ---------------------------------------------------------------------
    // 3. TRACKSIDE FOREGROUND (1.35x) — POLES, WIRES & FLASHING SIGNALS
    // ---------------------------------------------------------------------
    renderTracksideForeground(col, sp, scrollX, drum, treb, px, isOverlay);

    // ---------------------------------------------------------------------
    // 4. BACKLIT FALLING RAIN STREAKS & WINDOW GLASS RAINDROPS / BOKEH
    // ---------------------------------------------------------------------
    renderFallingRain(col, sp, treb, mid, isOverlay);
    renderGlassRaindrops(col, spRaw, halfW, treb, mid, px, isOverlay);

    // Gentle filmic highlight roll-off for lush saturated neon cores
    col = col / (1.0 + col * 0.17);

    // ---------------------------------------------------------------------
    // 5. COMPOSITE ANTI-ALIASED TRAIN WINDOW FRAME EDGE (normal mode only)
    // ---------------------------------------------------------------------
    if (!isOverlay) {
        float vig = smoothstep(0.32, 0.52, abs(spRaw.y)) * 0.17 + smoothstep(halfW * 0.72, halfW, abs(spRaw.x)) * 0.13;
        col *= (1.0 - vig);

        if (frameMask > 0.001) {
            vec3 frameCol = vec3(0.016, 0.020, 0.030);
            frameCol = mix(frameCol, vec3(0.006, 0.008, 0.013), gasketMask * 0.88);
            vec3 neonSheen = mix(vec3(0.16, 0.72, 0.94), vec3(0.98, 0.58, 0.22), 0.5 + 0.5 * sin(spRaw.x * 2.4 + u_time * 0.4));
            frameCol += neonSheen * (sillHi * 0.26 + mulHi * 0.20) * (0.75 + 0.35 * mid + 0.20 * drum);
            col = mix(col, frameCol, frameMask);
        }
    }

    return clamp(col, 0.0, 1.0);
}
