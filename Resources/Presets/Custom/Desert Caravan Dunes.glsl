// Desert Caravan Dunes — Ligne Claire Ink & Sunlit Terracotta Desert
// Infinite multi-plane parallax graphic-novel desert from golden hour into twilight:
// giant twin ringed crescent moons & geometric constellations, stylized desert cloud
// strata, wind-sculpted Monument Valley mesas & needle spires with shimmering heat haze,
// S-curved sunlit-apricot/violet-indigo cel dunes with crisp ink contours, 5 cycling
// ancient desert landmarks (weathered obelisks, broken aqueduct arches, half-buried
// monolithic gateway portals, wind-torn prayer banners, palm oases), and a silhouetted
// camel caravan & robed traveler striding across sweeping foreground crests amid
// golden wind-blown sand plumes & twinkling dust motes.

const float DC_PI = 3.14159265;
const float MID_CHUNK_W = 0.66;

// --- Fast Trig-Free Hashes & Value Noise (OpenGL 4.1 Core safe) ---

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

// --- SDF Primitives ---

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdTaperedSeg(vec2 p, vec2 a, vec2 b, float ra, float rb) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h) - mix(ra, rb, h);
}

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdCurvedLimb(vec2 p, vec2 a, vec2 c, vec2 b, float r0, float r1) {
    vec2 p1 = 0.5625 * a + 0.375 * c + 0.0625 * b;
    vec2 p2 = 0.25   * a + 0.50  * c + 0.25   * b;
    vec2 p3 = 0.0625 * a + 0.375 * c + 0.5625 * b;
    float d = sdTaperedSeg(p, a, p1, r0, mix(r0, r1, 0.25));
    d = min(d, sdTaperedSeg(p, p1, p2, mix(r0, r1, 0.25), mix(r0, r1, 0.50)));
    d = min(d, sdTaperedSeg(p, p2, p3, mix(r0, r1, 0.50), mix(r0, r1, 0.75)));
    d = min(d, sdTaperedSeg(p, p3, b,  mix(r0, r1, 0.75), r1));
    return d;
}

float sdQuadCurveT(vec2 p, vec2 a, vec2 c, vec2 b, out float tOut) {
    vec2 p1 = 0.5625 * a + 0.375 * c + 0.0625 * b;
    vec2 p2 = 0.25   * a + 0.50  * c + 0.25   * b;
    vec2 p3 = 0.0625 * a + 0.375 * c + 0.5625 * b;

    float bestD = 1e5;
    float bestT = 0.0;
    {
        vec2 pa = p - a, ba = p1 - a;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float d = length(pa - ba * h);
        if (d < bestD) { bestD = d; bestT = h * 0.25; }
    }
    {
        vec2 pa = p - p1, ba = p2 - p1;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float d = length(pa - ba * h);
        if (d < bestD) { bestD = d; bestT = 0.25 + h * 0.25; }
    }
    {
        vec2 pa = p - p2, ba = p3 - p2;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float d = length(pa - ba * h);
        if (d < bestD) { bestD = d; bestT = 0.50 + h * 0.25; }
    }
    {
        vec2 pa = p - p3, ba = b - p3;
        float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
        float d = length(pa - ba * h);
        if (d < bestD) { bestD = d; bestT = 0.75 + h * 0.25; }
    }
    tOut = bestT;
    return bestD;
}

float sdQuadCurve(vec2 p, vec2 a, vec2 c, vec2 b) {
    float dummyT;
    return sdQuadCurveT(p, a, c, b, dummyT);
}

float sdTrapezoid(vec2 p, float botHalfW, float topHalfW, float h) {
    vec2 q = vec2(abs(p.x), p.y);
    vec2 e = vec2(topHalfW - botHalfW, h);
    vec2 w = q - vec2(botHalfW, 0.0);
    float proj = clamp(dot(w, e) / max(dot(e, e), 1e-6), 0.0, 1.0);
    float sideD = length(w - e * proj) * ((w.x * e.y - w.y * e.x > 0.0) ? 1.0 : -1.0);
    float capD = max(-q.y, q.y - h);
    return max(sideD, capD);
}

int landmarkArchetype(float cid) {
    float m = mod(cid, 5.0);
    if (m < 0.0) m += 5.0;
    return int(floor(m + 0.1));
}

// =========================================================================
// PLANE 1: CELESTIAL SKY, CONSTELLATIONS, TWIN RINGED MOONS & CLOUD STRATA
// =========================================================================

vec3 desertSkyGradient(vec2 sp, float mid, float spMid) {
    float t = clamp((sp.y + 0.05) / 0.56, 0.0, 1.0);
    float warmBreath = 0.5 + 0.5 * mid + 0.25 * spMid;

    vec3 cHorizon = mix(vec3(0.96, 0.74, 0.46), vec3(1.00, 0.85, 0.57), clamp(warmBreath * 0.65, 0.0, 1.0));
    vec3 cLow     = mix(vec3(0.90, 0.50, 0.39), vec3(0.97, 0.60, 0.43), clamp(warmBreath * 0.55, 0.0, 1.0));
    vec3 cMid     = mix(vec3(0.54, 0.27, 0.44), vec3(0.67, 0.32, 0.46), clamp(warmBreath * 0.48, 0.0, 1.0));
    vec3 cZenith  = vec3(0.14, 0.10, 0.27);

    vec3 sky;
    if (t < 0.26) {
        sky = mix(cHorizon, cLow, smoothstep(0.0, 0.26, t));
    } else if (t < 0.60) {
        sky = mix(cLow, cMid, smoothstep(0.26, 0.60, t));
    } else {
        sky = mix(cMid, cZenith, smoothstep(0.60, 1.0, t));
    }

    // Warm golden-hour sun glow off-screen upper-left horizon
    vec2 sunDir = (sp - vec2(-0.68, 0.03)) * vec2(0.82, 1.85);
    float sunGlow = exp(-dot(sunDir, sunDir) * 1.15) * (0.24 + 0.15 * mid);
    sky += vec3(1.00, 0.72, 0.36) * sunGlow;

    // Subtle graphic-novel gouache sky-tone whisper
    float bandHint = sin(t * 28.0) * 0.005;
    sky += vec3(bandHint, bandHint * 0.7, -bandHint * 0.4);
    return clamp(sky, 0.0, 1.0);
}

void renderStarsAndConstellations(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float time,
    float treb,
    float spHigh,
    float spAir,
    float px,
    bool isOverlay
) {
    if (sp.y < 0.09) return;
    float skyFade = smoothstep(0.09, 0.28, sp.y);

    vec2 swp = vec2(sp.x + scrollX * 0.08, sp.y);
    float cell = 0.165;
    vec2 cid = floor(swp / cell);

    float starLum = 0.0;
    float lineLum = 0.0;

    for (int oy = -1; oy <= 1; oy++) {
        for (int ox = -1; ox <= 1; ox++) {
            vec2 id = cid + vec2(float(ox), float(oy));
            float h0 = hash12(id * 17.31 + vec2(3.1, 7.7));
            if (h0 < 0.30) continue;

            vec2 jitter = vec2(hash12(id * 29.1 + 1.3), hash12(id * 41.7 + 9.2));
            vec2 pos = (id + 0.22 + 0.56 * jitter) * cell;
            if (pos.y < 0.14 || pos.y > 0.485) continue;

            vec2 d = swp - pos;
            float dist = length(d);
            float twPhase = time * (2.2 + 2.6 * h0) + h0 * 24.0;
            float twinkle = 0.65 + 0.35 * sin(twPhase) * (0.45 + 0.75 * treb + 0.35 * spAir);
            float isHero = step(0.68, h0);

            if (dist < 0.032) {
                float sz = mix(0.0020, 0.0045, isHero) * (0.85 + 0.38 * treb * isHero);
                float core = smoothstep(sz * 0.60 + px, sz * 0.12, dist);
                float rayH = smoothstep(sz * 0.24 + px, 0.0, abs(d.y)) * smoothstep(sz * 3.1, 0.0, abs(d.x));
                float rayV = smoothstep(sz * 0.24 + px, 0.0, abs(d.x)) * smoothstep(sz * 3.1, 0.0, abs(d.y));
                float diamond = max(core, max(rayH, rayV) * (0.45 + 0.55 * isHero));
                starLum = max(starLum, diamond * twinkle * (0.58 + 0.42 * isHero));
            }

            // Connect multi-star geometric constellations to horizontal and diagonal neighbors
            if (isHero > 0.5 && ox <= 0 && oy <= 0) {
                for (int cdir = 0; cdir < 2; cdir++) {
                    vec2 nid = id + ((cdir == 0) ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
                    float nh = hash12(nid * 17.31 + vec2(3.1, 7.7));
                    if (nh >= 0.48) {
                        vec2 nj = vec2(hash12(nid * 29.1 + 1.3), hash12(nid * 41.7 + 9.2));
                        vec2 npos = (nid + 0.22 + 0.56 * nj) * cell;
                        if (npos.y > 0.16 && npos.y < 0.475) {
                            float dSeg = sdSegment(swp, pos, npos);
                            float endGap = smoothstep(0.008, 0.016, length(swp - pos))
                                         * smoothstep(0.008, 0.016, length(swp - npos));
                            float line = smoothstep(px * 0.80, px * 0.12, dSeg) * endGap;
                            lineLum = max(lineLum, line * (0.22 + 0.22 * spHigh));
                        }
                    }
                }
            }
        }
    }

    // Crisp background pinpoint stars
    float fineCell = 0.056;
    vec2 fid = floor(swp / fineCell);
    float fh = hash12(fid * 53.7 + vec2(11.3, 4.9));
    if (fh > 0.66) {
        vec2 fp = (fid + 0.20 + 0.60 * vec2(hash12(fid * 19.3), hash12(fid * 31.7 + 2.1))) * fineCell;
        float fd = length(swp - fp);
        float fTw = 0.58 + 0.42 * sin(time * 3.1 + fh * 37.0) * (0.4 + 0.6 * treb);
        float pin = smoothstep(px * 1.15, px * 0.2, fd) * fTw * 0.60;
        starLum = max(starLum, pin);
    }

    vec3 starCol = isOverlay ? vec3(1.00, 0.86, 0.56) : vec3(1.00, 0.94, 0.78);
    vec3 lineCol = isOverlay ? vec3(0.95, 0.66, 0.42) : vec3(0.92, 0.80, 0.74);
    float fade = isOverlay ? smoothstep(0.06, 0.22, sp.y) : skyFade;

    col += starCol * starLum * fade * (isOverlay ? 1.05 : 0.92);
    col += lineCol * lineLum * fade * (isOverlay ? 0.78 : 0.56);
}

void renderTwinMoons(
    inout vec3 col,
    vec3 pureSkyCol,
    vec2 sp,
    float scrollX,
    float drum,
    float mid,
    float px,
    bool isOverlay
) {
    if (sp.y < 0.03) return;

    vec2 mwp = vec2(sp.x + scrollX * 0.12, sp.y);
    float cellW = 2.05;
    float cid = floor((mwp.x + 0.65) / cellW);

    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float h1 = hash11(id * 23.7 + 4.1);
        float h2 = hash11(id * 47.3 + 9.2);

        float mx = id * cellW + 0.36 + (h1 - 0.5) * 0.14;
        float my = 0.288 + (h2 - 0.5) * 0.028;
        vec2 q = mwp - vec2(mx, my);
        if (abs(q.x) > 0.44 || abs(q.y) > 0.28) continue;

        float R1 = 0.112 + 0.008 * h1;
        float rDist = length(q);

        // --- Pulsing atmospheric astronomical halo rings (u_drum reactive) ---
        float haloR1 = R1 * (1.28 + 0.075 * drum);
        float haloR2 = R1 * (1.62 + 0.135 * drum);
        float ring1 = smoothstep(px * 1.35, px * 0.25, abs(rDist - haloR1)) * (0.20 + 0.38 * drum);
        float ring2 = smoothstep(px * 1.20, px * 0.25, abs(rDist - haloR2)) * (0.12 + 0.26 * drum);
        float ang = atan(q.y, q.x);
        float dash2 = smoothstep(-0.2, 0.4, sin(ang * 12.0));
        ring2 *= (0.45 + 0.55 * dash2);
        float softAura = exp(-pow((rDist - R1 * 1.05) / (0.065 + 0.030 * drum), 2.0)) * (0.14 + 0.18 * drum + 0.06 * mid);

        vec3 haloCol = isOverlay ? vec3(1.00, 0.72, 0.36) : vec3(0.99, 0.84, 0.62);
        col += haloCol * (ring1 + ring2 + softAura * (isOverlay ? 0.55 : 0.75));

        // --- Tilted Planetary Ring ---
        float tilt = -0.31 + (h2 - 0.5) * 0.10;
        float ct = cos(tilt), st = sin(tilt);
        vec2 rq = mat2(ct, -st, st, ct) * q;
        vec2 erq = vec2(rq.x / (R1 * 1.88), rq.y / (R1 * 0.39));
        float eDist = length(erq);
        float eGrad = max(length(vec2(erq.x / (R1 * 1.88), erq.y / (R1 * 0.39))) / max(eDist, 1e-4), 1.0);
        float ringBand = smoothstep(1.03, 1.00, eDist) * smoothstep(0.76, 0.79, eDist);
        float cassiniGap = 1.0 - smoothstep(0.018, 0.005, abs(eDist - 0.885)) * 0.88;
        float ringEdge = max(
            smoothstep(px * 1.4 * eGrad, px * 0.3 * eGrad, abs(eDist - 1.015)),
            smoothstep(px * 1.4 * eGrad, px * 0.3 * eGrad, abs(eDist - 0.775))
        );
        float ringMask = ringBand * cassiniGap;
        bool ringFront = (rq.y < 0.0);

        vec3 inkCol = vec3(0.24, 0.14, 0.30);
        vec3 ringCol = mix(vec3(0.96, 0.76, 0.54), vec3(0.99, 0.90, 0.74), smoothstep(-R1 * 1.5, R1 * 0.8, -rq.x));

        // 1) Back arc of planetary ring behind moon
        if (!ringFront && (ringMask > 0.001 || ringEdge > 0.001)) {
            if (!isOverlay) {
                col = mix(col, ringCol, ringMask * 0.74);
                col = mix(col, inkCol, ringEdge * 0.60);
            } else {
                col = max(col, vec3(0.98, 0.62, 0.42) * max(ringMask * 0.55, ringEdge * 0.92));
            }
        }

        // 2) Primary Crescent Moon Disc (occludes stars & back ring cleanly on dark side!)
        float moonDisc = smoothstep(R1 + px, R1 - px, rDist);
        float moonOutline = smoothstep(px * 1.55, px * 0.35, abs(rDist - R1));
        vec2 shadowOff = vec2(R1 * 0.52, -R1 * 0.34);
        float shadowDist = length(q - shadowOff);
        float shadowR = R1 * 0.93;
        float litCrescent = moonDisc * smoothstep(shadowR - px, shadowR + px * 1.4, shadowDist);
        float innerTermOutline = moonDisc * smoothstep(px * 1.45, px * 0.30, abs(shadowDist - shadowR));

        if (moonDisc > 0.001 || moonOutline > 0.001) {
            if (!isOverlay) {
                // Solid opaque dark hemisphere tinted by sky atmosphere — stars never bleed through!
                vec3 darkMoon = mix(pureSkyCol, vec3(0.20, 0.12, 0.33), 0.34);
                col = mix(col, darkMoon, moonDisc);

                float edgeShade = smoothstep(shadowR, shadowR + R1 * 0.55, shadowDist);
                vec3 moonFill = mix(vec3(0.95, 0.80, 0.60), vec3(0.99, 0.94, 0.82), edgeShade);
                float cr1 = smoothstep(px * 1.3, px * 0.3, abs(length(q - vec2(-0.048, 0.042)) - 0.017)) * 0.25;
                float cr2 = smoothstep(px * 1.3, px * 0.3, abs(length(q - vec2(-0.072, 0.005)) - 0.010)) * 0.22;
                float maria = smoothstep(0.024, 0.012, length(q - vec2(-0.056, 0.025))) * 0.10;
                moonFill = mix(moonFill, vec3(0.86, 0.68, 0.52), maria + cr1 + cr2);

                col = mix(col, moonFill, litCrescent);
                float inkRim = max(moonOutline * mix(0.32, 0.86, litCrescent), innerTermOutline * 0.72);
                col = mix(col, inkCol, inkRim);
            } else {
                // Occlude stars/back-ring behind the solid moon disc in overlay mode too
                col *= (1.0 - moonDisc * 0.95);
                vec3 ovCres = mix(vec3(1.00, 0.72, 0.34), vec3(1.00, 0.94, 0.72), smoothstep(shadowR, shadowR + R1 * 0.5, shadowDist));
                col = max(col, ovCres * litCrescent * 0.92);
                col = max(col, vec3(1.00, 0.82, 0.44) * max(moonOutline * 0.62, innerTermOutline * 0.95));
            }
        }

        // 3) Front arc of planetary ring crossing over the moon
        if (ringFront && (ringMask > 0.001 || ringEdge > 0.001)) {
            if (!isOverlay) {
                col = mix(col, ringCol, ringMask * 0.90);
                col = mix(col, inkCol, ringEdge * 0.78);
            } else {
                col = max(col, vec3(1.00, 0.78, 0.44) * max(ringMask * 0.78, ringEdge));
            }
        }

        // --- Secondary Companion Crescent Moon ---
        vec2 m2Off = vec2(0.225, 0.088 - 0.024 * h1);
        vec2 q2 = q - m2Off;
        float R2 = 0.041;
        float d2 = length(q2);
        if (d2 < R2 * 2.2) {
            float h2Ring = smoothstep(px * 1.2, px * 0.25, abs(d2 - R2 * (1.42 + 0.14 * drum))) * (0.16 + 0.32 * drum);
            col += haloCol * h2Ring;

            float disc2 = smoothstep(R2 + px, R2 - px, d2);
            float out2 = smoothstep(px * 1.45, px * 0.30, abs(d2 - R2));
            float sh2 = length(q2 - vec2(R2 * 0.48, -R2 * 0.32));
            float lit2 = disc2 * smoothstep(R2 * 0.86 - px, R2 * 0.86 + px * 1.2, sh2);
            float term2 = disc2 * smoothstep(px * 1.35, px * 0.30, abs(sh2 - R2 * 0.86));

            if (!isOverlay) {
                vec3 dark2 = mix(pureSkyCol, vec3(0.22, 0.13, 0.34), 0.30);
                col = mix(col, dark2, disc2);
                vec3 m2Col = mix(vec3(0.95, 0.68, 0.50), vec3(0.99, 0.85, 0.66), smoothstep(R2 * 0.85, R2 * 1.3, sh2));
                col = mix(col, m2Col, lit2);
                col = mix(col, inkCol, max(out2 * mix(0.28, 0.82, lit2), term2 * 0.68));
            } else {
                col *= (1.0 - disc2 * 0.95);
                col = max(col, vec3(1.00, 0.68, 0.48) * lit2 * 0.90);
                col = max(col, vec3(1.00, 0.78, 0.50) * max(out2 * 0.60, term2 * 0.92));
            }
        }
    }
}

void renderDesertClouds(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float mid,
    float px,
    bool isOverlay
) {
    if (sp.y < 0.05 || sp.y > 0.39) return;

    vec2 cwp = vec2(sp.x + scrollX * 0.22, sp.y);

    for (int band = 0; band < 2; band++) {
        float fb = float(band);
        float cellW = (band == 0) ? 0.94 : 1.18;
        float baseBandY = (band == 0) ? 0.148 : 0.248;
        float cid = floor((cwp.x + fb * 0.47) / cellW);

        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            float h1 = hash11(id * 31.3 + fb * 17.1 + 2.7);
            if (h1 < 0.28) continue;
            float h2 = hash11(id * 53.7 + fb * 11.3);
            float h3 = hash11(id * 71.1 + fb * 5.9);

            float cx = (id + 0.25 + 0.50 * h2) * cellW - fb * 0.47;
            float cy = baseBandY + (h3 - 0.5) * 0.050;
            float halfW = (band == 0 ? 0.25 : 0.29) * (0.76 + 0.42 * h1);
            float maxH  = (band == 0 ? 0.032 : 0.025) * (0.75 + 0.45 * h2);

            vec2 q = cwp - vec2(cx, cy);
            if (abs(q.x) > halfW + 0.02 || q.y < -0.012 || q.y > maxH + 0.02) continue;

            float u = q.x / halfW;
            float env = max(0.0, 1.0 - u * u);
            float p1 = exp(-pow((u + 0.36) * 3.2, 2.0)) * (0.58 + 0.22 * h3);
            float p2 = exp(-pow((u - 0.05) * 2.5, 2.0)) * 1.00;
            float p3 = exp(-pow((u - 0.40) * 3.6, 2.0)) * (0.48 + 0.20 * h1);
            float topY = maxH * clamp(max(max(p1, p2), p3) * (0.44 + 0.56 * env) + 0.22 * env, 0.0, 1.05);
            float botY = 0.0022 * u * u;

            float inX = smoothstep(1.01, 0.96, abs(u));
            float inCloud = inX * smoothstep(botY - px, botY + px, q.y) * smoothstep(topY + px, topY - px, q.y);
            float dTop = abs(q.y - topY);
            float dBot = abs(q.y - botY);
            float outline = inX * max(
                smoothstep(px * 1.35, px * 0.30, dTop) * step(botY - px, q.y),
                smoothstep(px * 1.35, px * 0.30, dBot) * step(q.y, topY + px)
            );

            if (inCloud > 0.001 || outline > 0.001) {
                float hFrac = clamp((q.y - botY) / max(topY - botY, 0.004), 0.0, 1.0);
                float celLit = smoothstep(0.32, 0.52, hFrac - 0.14 * u);
                if (!isOverlay) {
                    vec3 cLit  = mix(vec3(0.98, 0.80, 0.58), vec3(1.00, 0.88, 0.68), 0.4 * mid + 0.4 * (1.0 - fb));
                    vec3 cShad = mix(vec3(0.76, 0.42, 0.47), vec3(0.56, 0.30, 0.46), fb * 0.65);
                    vec3 cloudFill = mix(cShad, cLit, celLit);
                    vec3 cloudInk  = mix(vec3(0.48, 0.25, 0.42), vec3(0.36, 0.20, 0.39), fb);
                    float alpha = (band == 0) ? 0.78 : 0.64;
                    col = mix(col, cloudFill, inCloud * alpha);
                    col = mix(col, cloudInk, outline * alpha * 0.62);
                } else {
                    vec3 ovCloud = mix(vec3(0.92, 0.42, 0.50), vec3(1.00, 0.74, 0.40), celLit);
                    col = max(col, ovCloud * outline * (band == 0 ? 0.48 : 0.36));
                }
            }
        }
    }
}

// =========================================================================
// PLANE 2: FAR MESAS, SANDSTONE MONOLITHS & SHIMMERING HEAT HAZE (0.50x)
// =========================================================================

vec2 mesaLobeProfile(float x, float cx, float halfW, float h, int kind, float seed, out float splitX) {
    float dx = x - cx;
    float u = dx / max(halfW, 0.01);
    float au = abs(u);
    splitX = cx + halfW * 0.08;
    if (au >= 1.06) return vec2(-0.20, 0.0);

    float profile = 0.0;
    if (kind == 0) {
        float mainCap = smoothstep(0.62, 0.42, au);
        float talus   = clamp(1.0 - (au - 0.42) / 0.58, 0.0, 1.0);
        float bench   = smoothstep(0.96, 0.72, abs(u - 0.45)) * 0.54;
        float rockRug = (vnoise2(vec2(x * 24.0 + seed * 5.0, seed)) - 0.5) * 0.045 * (1.0 - mainCap * 0.80);
        profile = max(max(mainCap, talus * 0.62), bench) + rockRug;
        splitX = cx + halfW * 0.14;
    } else if (kind == 1) {
        float s1 = smoothstep(0.32, 0.09, abs(u + 0.18)) * 1.12;
        float s2 = smoothstep(0.24, 0.06, abs(u - 0.24)) * 0.84;
        float s3 = smoothstep(0.18, 0.05, abs(u - 0.46)) * 0.52;
        float skirt = clamp(1.0 - au * 1.02, 0.0, 1.0) * 0.44;
        float crag = (vnoise2(vec2(x * 34.0 + seed * 9.0, seed)) - 0.5) * 0.05;
        profile = max(max(s1, max(s2, s3)), skirt) + crag;
        splitX = (u < 0.03) ? (cx - halfW * 0.14) : (cx + halfW * 0.27);
    } else {
        float topSlope = clamp(1.02 - 0.18 * (u + 0.35), 0.0, 1.05);
        float cliff = smoothstep(0.76, 0.52, abs(u + 0.05)) * topSlope;
        float talus = clamp(1.0 - (au - 0.45) / 0.56, 0.0, 1.0) * 0.52;
        float notch = smoothstep(0.16, 0.04, abs(u - 0.22)) * 0.16;
        profile = max(cliff - notch, talus);
        splitX = cx - halfW * 0.04;
    }

    float yTop = -0.055 + max(0.0, profile) * h;
    return vec2(yTop, clamp(profile, 0.0, 1.2));
}

void renderFarMesas(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float time,
    float mid,
    float spMid,
    float px,
    bool isOverlay
) {
    if (sp.y < -0.24 || sp.y > 0.26) return;

    float hazeEnv = exp(-pow((sp.y + 0.005) / 0.055, 2.0));
    float shimmer = sin(sp.y * 130.0 - time * 3.4 + sp.x * 16.0) * 0.0014 * hazeEnv;

    vec2 fwp = vec2(sp.x + scrollX * 0.50 + shimmer, sp.y);
    float cellW = 0.66;
    float cid = floor(fwp.x / cellW);

    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float h1 = hash11(id * 19.7 + 3.1);
        float h2 = hash11(id * 43.3 + 8.7);
        float h3 = hash11(id * 67.9 + 1.4);

        if (h1 < 0.14) continue;

        int kind = int(floor(mod(abs(id * 3.0 + floor(h2 * 3.0)), 3.0)));
        float cx = (id + 0.26 + 0.48 * h2) * cellW;
        float halfW = (kind == 1 ? 0.20 : 0.28) * (0.82 + 0.34 * h3);
        float mh = (kind == 1 ? 0.205 : 0.148) * (0.78 + 0.40 * h1);

        if (abs(fwp.x - cx) > halfW * 1.08) continue;

        float splitX;
        vec2 mRes = mesaLobeProfile(fwp.x, cx, halfW, mh, kind, id * 1.73, splitX);
        float topY = mRes.x;
        if (mRes.y <= 0.001) continue;
        float depth = topY - sp.y;
        if (depth < -px * 2.5) continue;

        float mask = smoothstep(-px * 1.2, px * 1.2, depth);
        float outline = smoothstep(px * 1.7, px * 0.35, abs(depth));

        float ribJog = (vnoise2(vec2(sp.y * 28.0 + id * 4.3, id)) - 0.5) * 0.018;
        float sDist = (fwp.x - (splitX + ribJog));
        float isShadow = smoothstep(-px * 1.5, px * 1.5, sDist);
        float ribLine = smoothstep(px * 1.4, px * 0.25, abs(sDist)) * smoothstep(0.0, 0.018, depth);

        float strata = smoothstep(0.78, 0.94, sin(sp.y * 210.0 + h2 * 6.0))
                     * smoothstep(0.32, 0.72, vnoise2(vec2(fwp.x * 16.0, sp.y * 45.0)));

        if (!isOverlay) {
            vec3 litCol  = vec3(0.84, 0.49, 0.42);
            vec3 shadCol = vec3(0.45, 0.27, 0.47);
            vec3 mesaCol = mix(litCol, shadCol, isShadow);
            mesaCol = mix(mesaCol, vec3(0.36, 0.21, 0.42), strata * 0.26);

            vec3 hazeTint = mix(vec3(0.95, 0.67, 0.46), vec3(0.99, 0.78, 0.54), mid * 0.55);
            float baseHaze = smoothstep(0.075, -0.045, sp.y) * 0.54;
            mesaCol = mix(mesaCol, hazeTint, baseHaze);

            vec3 mesaInk = mix(vec3(0.38, 0.20, 0.38), hazeTint, baseHaze * 0.65);
            col = mix(col, mesaCol, mask);
            col = mix(col, mesaInk, max(outline * 0.78, ribLine * 0.52) * mask);
        } else {
            vec3 ovMesa = mix(vec3(0.98, 0.58, 0.44), vec3(0.92, 0.38, 0.58), isShadow);
            col = max(col, ovMesa * max(outline * 0.80, ribLine * 0.52));
        }
    }

    if (!isOverlay) {
        float hazeBand = exp(-pow((sp.y + 0.015) / 0.048, 2.0));
        float hazeWave = 0.72 + 0.28 * sin(sp.y * 95.0 - time * 2.8 + sp.x * 11.0);
        vec3 glowCol = vec3(1.00, 0.76, 0.48);
        col = mix(col, glowCol, hazeBand * hazeWave * (0.22 + 0.14 * mid + 0.06 * spMid));
    }
}

// =========================================================================
// SEAMLESS S-CURVED BARCHAN DUNE LAYER (ZERO VERTICAL CLIPS EVER!)
// =========================================================================

struct DuneLobe {
    float cx;
    float peakY;
    float height;
    float wL;
    float wR;
    float sAmp;
    float sBias;
    float phase;
};

DuneLobe makeDuneLobe(float id, float cellW, float baseY, float hMin, float hMax, float seed) {
    DuneLobe d;
    vec2 h = hash21(id * 29.37 + seed * 13.1);
    float h3 = hash11(id * 59.13 + seed * 7.7);
    float h4 = hash11(id * 83.71 + seed * 3.3);

    d.cx     = (id + 0.28 + 0.44 * h.x) * cellW;
    d.height = mix(hMin, hMax, h3);
    d.peakY  = baseY + d.height + (h.y - 0.5) * 0.020;
    // Proportioned so smooth parabolic continuation reaches y < -0.52 inside o = -1..1 (ZERO vertical seams!)
    d.wL     = cellW * (0.45 + 0.08 * h4);
    d.wR     = cellW * (0.42 + 0.07 * h.y);
    d.sAmp   = 0.11 + 0.055 * h4;
    d.sBias  = 0.26 + 0.09 * h3;
    d.phase  = h.x * 6.283 + seed;
    return d;
}

float evalDuneLobeY(float x, DuneLobe d) {
    float dx = x - d.cx;
    float wSide = (dx < 0.0) ? d.wL : d.wR;
    float au = abs(dx) / max(wSide, 0.01);
    // Smooth asymmetric Sahara barchan slope descending continuously all the way off screen bottom!
    float p = (dx < 0.0) ? 1.54 : 1.38;
    float drop = 0.62 * pow(au, p) + 0.34 * au * au;
    return d.peakY - d.height * drop;
}

float sampleDuneChainY(float wx, float cellW, float baseY, float hMin, float hMax, float seed) {
    float cid = floor(wx / cellW);
    float bestY = -1.0;
    for (int o = -1; o <= 1; o++) {
        DuneLobe d = makeDuneLobe(cid + float(o), cellW, baseY, hMin, hMax, seed);
        bestY = max(bestY, evalDuneLobeY(wx, d));
    }
    return bestY;
}

void renderDuneChain(
    inout vec3 col,
    vec2 wp,
    float cellW,
    float baseY,
    float hMin,
    float hMax,
    float seed,
    vec3 litCrestCol,
    vec3 litBaseCol,
    vec3 shadTopCol,
    vec3 shadBounceCol,
    vec3 inkCol,
    float inkW,
    float rippleStrength,
    float px,
    bool isOverlay,
    vec3 ovGold,
    vec3 ovMag
) {
    float cid = floor(wp.x / cellW);
    DuneLobe lobes[3];
    lobes[0] = makeDuneLobe(cid - 1.0, cellW, baseY, hMin, hMax, seed);
    lobes[1] = makeDuneLobe(cid,       cellW, baseY, hMin, hMax, seed);
    lobes[2] = makeDuneLobe(cid + 1.0, cellW, baseY, hMin, hMax, seed);

    // Stable deterministic depth sort (taller distant crests drawn behind lower nearer crests)
    if (lobes[0].peakY < lobes[1].peakY) { DuneLobe t = lobes[0]; lobes[0] = lobes[1]; lobes[1] = t; }
    if (lobes[1].peakY < lobes[2].peakY) { DuneLobe t = lobes[1]; lobes[1] = lobes[2]; lobes[2] = t; }
    if (lobes[0].peakY < lobes[1].peakY) { DuneLobe t = lobes[0]; lobes[0] = lobes[1]; lobes[1] = t; }

    for (int k = 0; k < 3; k++) {
        DuneLobe d = lobes[k];
        float topY = evalDuneLobeY(wp.x, d);
        float depth = topY - wp.y;
        if (depth < -px * 2.5) continue;

        // Analytic slope normalization for rock-solid uniform ligne-claire ink weight
        float topYNext = evalDuneLobeY(wp.x + px * 2.0, d);
        float slope = (topYNext - topY) / (px * 2.0);
        float perpFactor = inversesqrt(1.0 + slope * slope);
        float perpDepth = depth * perpFactor;

        float mask = smoothstep(-px * 1.1, px * 1.1, perpDepth);
        float outerInk = smoothstep(inkW + px * 0.9, inkW * 0.25, abs(perpDepth));

        // --- Crisp S-Curved Windward/Leeward Shadow Spine descending from summit (d.cx, d.peakY) ---
        float tDrop = clamp((d.peakY - wp.y) / max(d.height, 0.04), 0.0, 4.0);
        float sWave = d.sAmp * sin(tDrop * 3.1 + d.phase * 0.35) * smoothstep(0.0, 0.32, tDrop);
        float spineX = d.cx + d.wR * (d.sBias * pow(tDrop, 0.80) + sWave);
        float dSpine = wp.x - spineX;

        float tDrop2 = tDrop + 0.025;
        float sWave2 = d.sAmp * sin(tDrop2 * 3.1 + d.phase * 0.35) * smoothstep(0.0, 0.32, tDrop2);
        float spineX2 = d.cx + d.wR * (d.sBias * pow(tDrop2, 0.80) + sWave2);
        float dSpineDy = (spineX2 - spineX) / (0.025 * max(d.height, 0.04));
        float spinePerp = dSpine * inversesqrt(1.0 + dSpineDy * dSpineDy);

        float shadowSide = smoothstep(-px * 1.2, px * 1.2, spinePerp);
        float spineInk = smoothstep(inkW * 0.92 + px * 0.8, inkW * 0.20, abs(spinePerp))
                       * smoothstep(-px, px * 2.5, perpDepth);

        // Subtle wind-carved sand ripple hatching on sunlit windward slope (fwidth AA)
        float rip = 0.0;
        if (rippleStrength > 0.01 && shadowSide < 0.85) {
            float ripPhase = (wp.y * 58.0 + sin(wp.x * 8.0 + d.phase) * 0.82 - wp.x * 5.2);
            float fw = clamp(fwidth(ripPhase), 0.04, 0.95);
            float aa = 1.0 - smoothstep(0.38, 0.85, fw);
            float dash = smoothstep(0.36, 0.76, vnoise2(vec2(wp.x * 11.0 + d.phase, wp.y * 28.0)));
            rip = smoothstep(0.68, 0.95, sin(ripPhase * DC_PI)) * aa * dash
                * (1.0 - shadowSide) * smoothstep(0.012, 0.055, depth) * rippleStrength;
        }

        if (!isOverlay) {
            float crestHi = smoothstep(0.045, 0.0, depth);
            float gradT = clamp(depth / max(d.height * 1.35, 0.08), 0.0, 1.0);

            vec3 litCol = mix(litCrestCol, litBaseCol, smoothstep(0.0, 0.88, gradT));
            litCol = mix(litCol, vec3(1.00, 0.87, 0.58), crestHi * 0.34);
            litCol = mix(litCol, mix(litBaseCol, inkCol, 0.42), rip * 0.55);

            vec3 shadCol = mix(shadTopCol, shadBounceCol, smoothstep(0.15, 1.0, gradT));

            vec3 fillCol = mix(litCol, shadCol, shadowSide);
            col = mix(col, fillCol, mask);
            col = mix(col, inkCol, max(outerInk, spineInk * 0.92) * max(mask, outerInk));
        } else {
            vec3 crestGlow = mix(ovGold, ovMag, shadowSide * 0.65);
            vec3 spineGlow = mix(ovGold, ovMag, 0.58);
            float rimBand = smoothstep(0.022, 0.0, depth) * mask * (1.0 - shadowSide) * 0.22;
            col *= (1.0 - mask * 0.76);
            col = max(col, crestGlow * outerInk + spineGlow * spineInk * 0.90 + ovGold * (rimBand + rip * 0.38));
        }
    }
}

// =========================================================================
// PLANE 3B: 5 DETERMINISTIC ANCIENT DESERT LANDMARKS (0.82x)
// =========================================================================

void paintSandstoneShape(
    inout vec3 col,
    float dShape,
    float shadowSide,
    float extraInk,
    float runeGlow,
    vec3 sunStone,
    vec3 shadStone,
    vec3 inkCol,
    float px,
    bool isOverlay
) {
    float mask = smoothstep(px * 1.1, -px * 1.1, dShape);
    float outline = smoothstep(px * 1.55, px * 0.30, abs(dShape));
    float allInk = max(outline, extraInk * mask);

    if (!isOverlay) {
        vec3 base = mix(sunStone, shadStone, shadowSide);
        col = mix(col, base, mask);
        col = mix(col, inkCol, allInk * 0.92);
        if (runeGlow > 0.001) {
            col = mix(col, vec3(1.00, 0.88, 0.44), runeGlow * mask);
        }
    } else {
        col *= (1.0 - mask * 0.78);
        vec3 ovEdge = mix(vec3(1.00, 0.78, 0.38), vec3(0.96, 0.42, 0.52), shadowSide * 0.55);
        col = max(col, ovEdge * allInk * 0.95);
        if (runeGlow > 0.001) {
            col = max(col, vec3(1.00, 0.90, 0.46) * runeGlow * mask * 1.25);
        }
    }
}

// --- Landmark 0: Weathered Sandstone Obelisk + Broken Companion Stele ---
void renderObelisk(inout vec3 col, vec2 q, float seed, float mid, float drum, float px, bool isOverlay) {
    if (abs(q.x) > 0.14 || q.y < -0.06 || q.y > 0.25) return;

    vec3 sunStone  = vec3(0.95, 0.76, 0.50);
    vec3 shadStone = vec3(0.41, 0.22, 0.39);
    vec3 inkCol    = vec3(0.20, 0.11, 0.24);

    // Deep buried plinth extends downward cleanly below sand line
    float dPlinth1 = sdBox(q - vec2(0.0, -0.006), vec2(0.036, 0.022));
    float dPlinth2 = sdBox(q - vec2(0.0,  0.018), vec2(0.028, 0.009));
    float dShaft   = sdTrapezoid(q - vec2(0.0, 0.024), 0.021, 0.0115, 0.165);
    float dCap     = sdTrapezoid(q - vec2(0.0, 0.189), 0.0115, 0.0005, 0.028);

    // Crisp angular chiseled weathering notch on upper-right edge
    vec2 nq = q - vec2(0.017, 0.112);
    nq = mat2(0.82, -0.57, 0.57, 0.82) * nq;
    float dChip = sdBox(nq, vec2(0.0055, 0.0038));

    float dOb = min(min(dPlinth1, dPlinth2), min(dShaft, dCap));
    dOb = max(dOb, -dChip);

    if (dOb < px * 3.0) {
        float arrisX = 0.003;
        float shadowSide = smoothstep(-px, px, q.x - arrisX);
        float arrisLine = smoothstep(px * 1.3, px * 0.25, abs(q.x - arrisX)) * step(0.024, q.y);
        float capSeam   = smoothstep(px * 1.3, px * 0.25, abs(q.y - 0.189));
        float plinthSeam = max(
            smoothstep(px * 1.2, px * 0.25, abs(q.y - 0.024)),
            smoothstep(px * 1.2, px * 0.25, abs(q.y - 0.014))
        );
        float blockSeam = smoothstep(px * 1.1, px * 0.2, abs(mod(q.y - 0.03, 0.038) - 0.019)) * step(0.032, q.y) * step(q.y, 0.182) * 0.55;
        float extraInk = max(max(arrisLine, capSeam), max(plinthSeam, blockSeam));

        // Glowing carved geometric desert runes down the sunlit face
        float runeGlow = 0.0;
        if (q.x < arrisX - 0.0010 && q.x > -0.0155 && q.y > 0.042 && q.y < 0.178) {
            float ry = mod(q.y - 0.042, 0.025) - 0.0125;
            float rx = q.x + 0.0070;
            float rCell = floor((q.y - 0.042) / 0.025);
            float rh = hash11(rCell * 17.3 + seed * 5.0);
            float dGlyph = (rh > 0.5)
                ? abs(abs(rx) + abs(ry) - 0.0048)
                : min(abs(length(vec2(rx, ry)) - 0.0044), max(abs(rx), abs(ry) - 0.0044));
            float glyph = smoothstep(px * 1.85, px * 0.25, dGlyph);
            float pulse = (isOverlay ? 0.98 : 0.72) + 0.36 * mid + 0.40 * drum;
            runeGlow = glyph * clamp(pulse, 0.0, 1.0);
        }

        paintSandstoneShape(col, dOb, shadowSide, extraInk, runeGlow, sunStone, shadStone, inkCol, px, isOverlay);
    }

    // Small leaning fractured companion stele to the right
    vec2 bq = q - vec2(0.068, -0.012);
    float ca = cos(0.24), sa = sin(0.24);
    bq = mat2(ca, -sa, sa, ca) * bq;
    float dBroken = sdTrapezoid(bq, 0.0155, 0.012, 0.066);
    float cutPlane = bq.y - (0.056 + bq.x * 0.65);
    dBroken = max(dBroken, cutPlane);
    if (dBroken < px * 3.0) {
        float sh2 = smoothstep(-px, px, bq.x - 0.002);
        float rib2 = smoothstep(px * 1.2, px * 0.25, abs(bq.x - 0.002));
        paintSandstoneShape(col, dBroken, sh2, rib2 * 0.75, 0.0, sunStone * 0.96, shadStone, inkCol, px, isOverlay);
    }
}

// --- Landmark 1: Broken Stone Aqueduct Arches (Clean Broken Half-Arch + Fallen Block) ---
void renderAqueductArches(inout vec3 col, vec2 q, float seed, float mid, float px, bool isOverlay) {
    if (abs(q.x) > 0.22 || q.y < -0.08 || q.y > 0.21) return;

    vec3 sunStone  = vec3(0.94, 0.74, 0.49);
    vec3 shadStone = vec3(0.42, 0.22, 0.40);
    vec3 vaultCol  = vec3(0.27, 0.14, 0.32);
    vec3 inkCol    = vec3(0.20, 0.11, 0.25);

    float wallH = 0.150;
    // Deep buried piers extending cleanly down below sand slopes
    float dOuter   = sdBox(q - vec2(-0.018, wallH * 0.5 - 0.025), vec2(0.146, wallH * 0.5 + 0.025));
    float dCornice = sdBox(q - vec2(-0.036, wallH + 0.005), vec2(0.132, 0.007));

    // Clean dramatic crumbled break across the 3rd arch: leaves a bold jutting half-arch cantilever!
    float crumbleCut = wallH + 0.020;
    if (q.x > 0.064) {
        crumbleCut = wallH - 0.012 * smoothstep(0.064, 0.067, q.x)
                           - 0.024 * smoothstep(0.084, 0.087, q.x)
                           - 0.240 * smoothstep(0.100, 0.103, q.x);
    }
    float dWall = max(min(dOuter, dCornice), q.y - crumbleCut);

    // Cut 3 semicircular arch openings (centers at -0.092, 0.0, +0.092)
    float dArches = 1e5;
    float dVaults = 1e5;
    for (int i = -1; i <= 1; i++) {
        float ax = float(i) * 0.092;
        vec2 aq = q - vec2(ax, 0.074);
        float dCirc = length(aq) - 0.031;
        float dRect = sdBox(q - vec2(ax, 0.010), vec2(0.031, 0.068));
        dArches = min(dArches, min(dCirc, dRect));

        vec2 vq = q - vec2(ax - 0.009, 0.072);
        float dVCirc = length(vq) - 0.031;
        float dVRect = sdBox(q - vec2(ax - 0.009, 0.008), vec2(0.031, 0.068));
        dVaults = min(dVaults, min(dVCirc, dVRect));
    }

    // 3D shadowed inner arch vault (soffit)
    float dVaultPiece = max(max(dWall, dArches), -dVaults);
    if (dVaultPiece < px * 2.5) {
        paintSandstoneShape(col, dVaultPiece, 1.0, 0.0, 0.0, vaultCol, vaultCol, inkCol, px, isOverlay);
    }

    // Front sunlit stone aqueduct facade
    float dFacade = max(dWall, -dArches);
    if (dFacade < px * 3.0) {
        float underCorn = smoothstep(wallH - 0.008, wallH - 0.001, q.y) * smoothstep(wallH + 0.004, wallH - 0.002, q.y);
        float pierShad = smoothstep(0.008, 0.014, mod(q.x + 0.046, 0.092) - 0.046) * step(q.y, 0.095) * 0.35;
        float shadowSide = clamp(max(underCorn * 0.85, pierShad), 0.0, 1.0);

        float cornLine = smoothstep(px * 1.35, px * 0.25, abs(q.y - (wallH - 0.002)));
        float archRing = smoothstep(px * 1.25, px * 0.25, abs(dArches - 0.0065)) * step(0.068, q.y);
        float blockH = smoothstep(px * 1.05, px * 0.20, abs(mod(q.y, 0.024) - 0.012)) * 0.45;
        float extraInk = max(max(cornLine, archRing * 0.85), blockH);

        paintSandstoneShape(col, dFacade, shadowSide, extraInk, 0.0, sunStone, shadStone, inkCol, px, isOverlay);
    }

    // Fallen sandstone block tilted into the sand beneath the broken right arch
    vec2 fq = q - vec2(0.132, 0.008);
    fq = mat2(0.95, 0.31, -0.31, 0.95) * fq;
    float dFallen = sdBox(fq, vec2(0.022, 0.016));
    if (dFallen < px * 3.0) {
        float shF = smoothstep(-px, px, fq.x - 0.004);
        paintSandstoneShape(col, dFallen, shF, 0.0, 0.0, sunStone * 0.95, shadStone, inkCol, px, isOverlay);
    }
}

// --- Landmark 2: Half-Buried Monolithic Gateway Portal (Astrolabe Resonance Sigil!) ---
void renderMonolithicGateway(inout vec3 col, vec2 q, float seed, float mid, float drum, float px, bool isOverlay) {
    if (abs(q.x) > 0.18 || q.y < -0.09 || q.y > 0.25) return;

    vec3 sunStone  = vec3(0.95, 0.75, 0.50);
    vec3 shadStone = vec3(0.40, 0.22, 0.40);
    vec3 deepShad  = vec3(0.25, 0.13, 0.31);
    vec3 inkCol    = vec3(0.19, 0.10, 0.24);

    // Subtle wind-sunken ancient tilt (-3 degrees) with deeply buried foundation legs!
    float ct = cos(0.052), st = sin(0.052);
    vec2 gq = mat2(ct, -st, st, ct) * q;

    float dPylons = sdTrapezoid(gq - vec2(0.0, -0.055), 0.128, 0.095, 0.215);
    float dLintel = sdTrapezoid(gq - vec2(0.0,  0.152), 0.102, 0.114, 0.026);
    float dOuter  = min(dPylons, dLintel);

    float dPortal      = sdTrapezoid(gq - vec2(0.0, -0.060), 0.038, 0.032, 0.185);
    float dPortalDepth = sdTrapezoid(gq - vec2(-0.011, -0.060), 0.038, 0.032, 0.183);

    // Geometric celestial astrolabe sigil hovering inside the gateway portal!
    if (dPortal < 0.0) {
        vec2 rq = gq - vec2(0.0, 0.078);
        float rLen = length(rq);
        float ringR = 0.019 + 0.003 * drum;
        float dOuterR = abs(rLen - ringR);
        float dDiam   = abs(abs(rq.x) + abs(rq.y) - ringR * 0.78);
        float dCrossV = max(abs(rq.x), abs(rq.y) - ringR * 1.38);
        float dCrossH = max(abs(rq.y), abs(rq.x) - ringR * 1.12);
        float dCenter = rLen - 0.0035;

        float dSigil = min(min(dOuterR, dDiam), min(min(dCrossV, dCrossH), dCenter));
        float sigilMask = smoothstep(px * 1.35, px * 0.20, dSigil);
        float sigilGlow = exp(-pow(rLen / (0.024 + 0.010 * drum), 2.0)) * (0.28 + 0.45 * drum + 0.22 * mid);
        vec3 glowC = vec3(1.00, 0.82, 0.38);
        col += glowC * (sigilMask * (0.82 + 0.35 * drum) + sigilGlow * (isOverlay ? 0.65 : 0.44));
    }

    float dJamb = max(max(dOuter, dPortal), -dPortalDepth);
    if (dJamb < px * 2.5) {
        paintSandstoneShape(col, dJamb, 1.0, 0.0, 0.0, deepShad, deepShad, inkCol, px, isOverlay);
    }

    float dGate = max(dOuter, -dPortal);
    if (dGate < px * 3.0) {
        float rightSide = smoothstep(0.055, 0.068, gq.x);
        float underLint = smoothstep(0.140, 0.152, gq.y) * smoothstep(0.156, 0.150, gq.y);
        float shadowSide = clamp(max(rightSide * 0.72, underLint * 0.90), 0.0, 1.0);

        float lintSeam = smoothstep(px * 1.35, px * 0.25, abs(gq.y - 0.152));
        float frameInk = smoothstep(px * 1.20, px * 0.25, abs(dPortal - 0.008)) * step(gq.y, 0.142);
        float dSolar = abs(length(gq - vec2(0.0, 0.165)) - 0.0085);
        float solarRune = smoothstep(px * 1.35, px * 0.25, dSolar) * (0.55 + 0.45 * drum);
        float flute = smoothstep(px * 1.0, px * 0.2, abs(abs(gq.x) - 0.068)) * step(-0.02, gq.y) * step(gq.y, 0.142) * 0.65;
        float extraInk = max(max(lintSeam, frameInk * 0.8), flute);

        paintSandstoneShape(col, dGate, shadowSide, extraInk, solarRune, sunStone, shadStone, inkCol, px, isOverlay);
    }
}

// --- Landmark 3: Wind-Torn Prayer / Oasis Banners & Desert Wayfinder Cairn ---
void renderPrayerBanners(inout vec3 col, vec2 q, float seed, float audioT, float bass, float px, bool isOverlay) {
    if (q.x < -0.10 || q.x > 0.22 || q.y < -0.08 || q.y > 0.23) return;

    vec3 sunStone  = vec3(0.93, 0.73, 0.48);
    vec3 shadStone = vec3(0.41, 0.23, 0.40);
    vec3 inkCol    = vec3(0.19, 0.10, 0.24);

    // Deeply grounded stepped stone nomad cairn shrine with glowing brazier niche
    float dC1 = sdTrapezoid(q - vec2(-0.015, -0.036), 0.046, 0.034, 0.052);
    float dC2 = sdTrapezoid(q - vec2(-0.015,  0.016), 0.028, 0.020, 0.030);
    float dCairn = min(dC1, dC2);
    if (dCairn < px * 3.0) {
        float shC = smoothstep(-px, px, q.x + 0.010);
        float seamC = smoothstep(px * 1.2, px * 0.25, abs(q.y - 0.016));
        float niche = smoothstep(0.008, 0.003, length(q - vec2(-0.015, 0.027))) * (0.75 + 0.25 * bass);
        paintSandstoneShape(col, dCairn, shC, seamC * 0.8, niche, sunStone, shadStone, inkCol, px, isOverlay);
    }

    // Three tall slender tilted poles + fluttering wind-torn pennants
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        vec2 baseP = (i == 0) ? vec2(-0.018, -0.015) : ((i == 1) ? vec2(0.024, -0.024) : vec2(-0.046, -0.026));
        float poleH = (i == 0) ? 0.200 : ((i == 1) ? 0.158 : 0.134);
        float lean  = (i == 0) ? 0.015 : ((i == 1) ? 0.024 : -0.016);
        vec2 topP = baseP + vec2(lean, poleH);

        float dPole = sdTaperedSeg(q, baseP, topP, 0.0026, 0.0014);
        float dFinial = abs(length(q - (topP + vec2(0.0, 0.005))) - 0.0042) - 0.0008;
        float dWood = min(dPole, dFinial);
        float mPole = smoothstep(px * 1.1, -px * 0.8, dWood);
        if (mPole > 0.001) {
            if (!isOverlay) col = mix(col, inkCol, mPole * 0.94);
            else col = max(col, vec3(1.00, 0.78, 0.42) * mPole * 0.90);
        }

        float bLen = (i == 0) ? 0.122 : ((i == 1) ? 0.098 : 0.080);
        float bH   = (i == 0) ? 0.025 : ((i == 1) ? 0.020 : 0.016);
        vec2 bq = q - (topP - vec2(0.0, 0.006));
        if (bq.x >= -0.004 && bq.x <= bLen + 0.012 && abs(bq.y) < bH + 0.026) {
            float u = clamp(bq.x / bLen, 0.0, 1.0);
            float flutterAmp = (0.0065 + 0.0055 * bass) * pow(u, 1.15);
            float wave = sin(u * 7.8 - audioT * (3.6 + 0.5 * fi) + fi * 2.1 + seed) * flutterAmp;
            float droop = -0.011 * u * u;
            float cy = wave + droop;
            float halfBand = bH * 0.5 * mix(1.0, 0.28, pow(u, 0.85));

            float notchCut = smoothstep(0.74, 0.98, u) * smoothstep(halfBand * 0.65, halfBand * 0.12, abs(bq.y - cy));
            float inU = smoothstep(-px, px * 1.2, bq.x) * smoothstep(bLen + px, bLen - px * 1.2, bq.x);
            float dEdge = abs(bq.y - cy) - halfBand;
            float mCloth = inU * smoothstep(px * 1.1, -px * 1.0, dEdge) * (1.0 - notchCut);
            float clothOut = inU * smoothstep(px * 1.5, px * 0.25, abs(dEdge)) * (1.0 - notchCut * 0.8);

            if (mCloth > 0.001 || clothOut > 0.001) {
                vec3 bLit  = (i == 0) ? vec3(0.90, 0.26, 0.24) : ((i == 1) ? vec3(0.98, 0.68, 0.22) : vec3(0.24, 0.66, 0.64));
                vec3 bShad = (i == 0) ? vec3(0.56, 0.14, 0.25) : ((i == 1) ? vec3(0.72, 0.36, 0.20) : vec3(0.16, 0.36, 0.46));
                float fold = smoothstep(-0.2, 0.45, cos(u * 7.8 - audioT * (3.6 + 0.5 * fi) + fi * 2.1 + seed));
                if (!isOverlay) {
                    col = mix(col, mix(bShad, bLit, fold), mCloth);
                    col = mix(col, inkCol, clothOut * 0.88);
                } else {
                    vec3 ovB = (i == 0) ? vec3(1.00, 0.36, 0.42) : ((i == 1) ? vec3(1.00, 0.80, 0.32) : vec3(0.45, 0.90, 0.82));
                    col = max(col, ovB * max(mCloth * 0.48, clothOut * 0.98));
                }
            }
        }
    }
}

// --- Landmark 4: Sleek Graphic-Novel Palm Oasis Silhouette & Domed Desert Well ---
void renderSinglePalm(
    inout vec3 col,
    vec2 q,
    float height,
    float lean,
    float sway,
    float seed,
    float px,
    bool isOverlay
) {
    if (abs(q.x - lean * 0.55) > height * 0.85 || q.y < -0.05 || q.y > height * 1.45) return;

    vec3 trunkLit  = vec3(0.58, 0.32, 0.35);
    vec3 trunkDark = vec3(0.19, 0.11, 0.24);
    vec3 frondDark = vec3(0.15, 0.13, 0.23);
    vec3 frondRim  = vec3(0.98, 0.72, 0.38);

    vec2 p0 = vec2(0.0, -0.045);
    vec2 pc = vec2(lean * 0.28 + sway * 0.4, height * 0.55);
    vec2 p1 = vec2(lean + sway, height);

    float dTrunk = sdCurvedLimb(q, p0, pc, p1, 0.0092, 0.0038);
    float mTrunk = smoothstep(px * 1.1, -px * 1.0, dTrunk);

    // 7 sleek sickle-shaped graphic-novel palm fronds (clean sweeping silhouettes, zero noisy beading!)
    vec2 fq = q - p1;
    float dFronds = 1e5;
    float frondRimMask = 0.0;
    if (length(fq) < height * 0.62) {
        for (int f = 0; f < 7; f++) {
            float ff = float(f);
            float ang = -0.32 + ff * (3.78 / 6.0) + (hash11(seed * 13.0 + ff * 7.1) - 0.5) * 0.12;
            float fLen = height * (0.36 + 0.14 * hash11(seed * 5.7 + ff * 11.3));
            vec2 dir = vec2(cos(ang), sin(ang));
            vec2 midF = dir * fLen * 0.52 + vec2(sway * 0.35, 0.022);
            vec2 tipF = dir * fLen + vec2(sway * 0.85, -0.028 - 0.016 * abs(dir.x));

            float tF;
            float dSpine = sdQuadCurveT(fq, vec2(0.0), midF, tipF, tF);
            // Smooth crescent frond blade tapering cleanly to a sharp tip
            float bladeW = (0.0016 + 0.0090 * sin(pow(tF, 0.78) * DC_PI)) * (1.0 - 0.18 * tF);
            // Evaluate slight downward offset so leaflets hang beneath the crisp upper arch!
            float dLeaf = dSpine - bladeW;
            // Subtle clean graphic notches along outer half (wide clean notches, never dotted!)
            float notch = smoothstep(0.32, 0.92, tF) * max(0.0, sin(tF * 18.0 + ff)) * 0.0018;
            dLeaf += notch * step(0.0, -(fq.y - mix(0.0, tipF.y, tF)));
            dFronds = min(dFronds, dLeaf);
        }

        // Crisp continuous sunlit top rim along upper silhouette of the palm canopy
        float mF = smoothstep(px * 1.1, -px * 1.0, dFronds);
        float dFShift = 1e5;
        if (mF > 0.01 && fq.y > -0.012) {
            // Simple analytic upper-edge highlight using distance to frond boundary
            frondRimMask = mF * smoothstep(-px * 3.0, -px * 0.2, dFronds) * smoothstep(-0.012, 0.028, fq.y);
        }
    }

    float mFronds = smoothstep(px * 1.1, -px * 1.0, dFronds);
    float allMask = max(mTrunk, mFronds);
    if (allMask > 0.001) {
        if (!isOverlay) {
            vec3 palmCol = mix(frondDark, trunkDark, mTrunk);
            float tRim = mTrunk * smoothstep(0.003, -0.004, q.x - mix(p0.x, p1.x, clamp(q.y / max(height, 0.01), 0.0, 1.0)));
            palmCol = mix(palmCol, trunkLit, tRim * 0.48);
            palmCol = mix(palmCol, frondRim, frondRimMask * 0.72);
            col = mix(col, palmCol, allMask);
        } else {
            col *= (1.0 - allMask * 0.72);
            float trunkOut = smoothstep(px * 1.5, px * 0.3, abs(dTrunk));
            float frondOut = smoothstep(px * 1.5, px * 0.3, abs(dFronds));
            vec3 ovPalm = mix(vec3(0.96, 0.48, 0.46), vec3(1.00, 0.84, 0.42), frondRimMask);
            col = max(col, ovPalm * max(allMask * 0.32, max(trunkOut, frondOut) * 0.94));
        }
    }
}

void renderPalmOasis(inout vec3 col, vec2 q, float seed, float audioT, float bass, float mid, float px, bool isOverlay) {
    if (abs(q.x) > 0.22 || q.y < -0.07 || q.y > 0.30) return;

    float sway = sin(audioT * 1.45 + seed * 3.1) * (0.006 + 0.005 * bass);

    // 1) Low domed mudbrick desert well-house nestled beside the palms (visible arch doorway!)
    vec2 wq = q - vec2(-0.072, 0.006);
    float dWell = min(sdBox(wq - vec2(0.0, 0.012), vec2(0.028, 0.036)), length(wq - vec2(0.0, 0.044)) - 0.023);
    float dDoor = min(sdBox(wq - vec2(0.003, 0.016), vec2(0.0085, 0.014)), length(wq - vec2(0.003, 0.030)) - 0.0085);
    if (dWell < px * 3.0) {
        float shW = smoothstep(-px, px, wq.x - 0.005);
        float domeSeam = smoothstep(px * 1.2, px * 0.25, abs(wq.y - 0.043));
        paintSandstoneShape(col, dWell, shW, domeSeam * 0.75, 0.0, vec3(0.95, 0.78, 0.56), vec3(0.44, 0.25, 0.42), vec3(0.20, 0.11, 0.24), px, isOverlay);
        float mDoor = smoothstep(px, -px, dDoor);
        if (!isOverlay) col = mix(col, vec3(0.18, 0.10, 0.24), mDoor * 0.94);
        else col = max(col, vec3(1.00, 0.78, 0.42) * smoothstep(px * 1.4, px * 0.25, abs(dDoor)));
    }

    // 2) Trio of sleek curving date palms swaying in the desert wind
    renderSinglePalm(col, q - vec2(-0.016, -0.005), 0.195, -0.044, sway,       seed + 1.1, px, isOverlay);
    renderSinglePalm(col, q - vec2( 0.028, -0.002), 0.160,  0.048, sway * 0.9, seed + 2.7, px, isOverlay);
    renderSinglePalm(col, q - vec2( 0.072, -0.008), 0.118,  0.036, sway * 0.7, seed + 4.3, px, isOverlay);
}

// =========================================================================
// PLANE 4B: SILHOUETTED CAMEL CARAVAN & ROBED TRAVELER (1.00x)
// =========================================================================

// Signed distance to striding dromedary camel silhouette (facing +x, feet at y=0)
float sdCamelBody(vec2 p, float phase, float audioT, float bass) {
    float sA = sin(phase);
    float sB = sin(phase + DC_PI);
    float liftA = max(0.0, cos(phase));
    float liftB = max(0.0, cos(phase + DC_PI));
    float bob = abs(sA) * 0.0022;
    p.y -= bob;

    // Sculpted torso, deep chest, and organic rounded dromedary hump + curved nomad saddlebag
    float dTorso  = sdTaperedSeg(p, vec2(-0.026, 0.045), vec2(0.021, 0.047), 0.0130, 0.0150);
    float dHump   = length((p - vec2(-0.003, 0.060)) * vec2(0.86, 1.02)) - 0.0170;
    // Sleek rounded bedroll / saddle blanket hugging the hump (NOT a boxy block!)
    float dSaddle = sdTaperedSeg(p, vec2(-0.014, 0.064), vec2(0.008, 0.066), 0.0085, 0.0078);
    // Tiny fluttering saddle tassel trailing behind pack
    float tasW = sin(audioT * 4.5 + phase) * (0.002 + 0.002 * bass);
    float dTassel = sdSegment(p, vec2(-0.018, 0.061), vec2(-0.028, 0.056 + tasW)) - 0.0014;

    // Graceful S-curved camel neck, elongated head & tiny ears
    float headNod = sin(phase * 2.0) * 0.0018;
    vec2 neckA = vec2(0.020, 0.045);
    vec2 neckC = vec2(0.038, 0.039);
    vec2 neckB = vec2(0.047, 0.069 + headNod);
    float dNeck = sdCurvedLimb(p, neckA, neckC, neckB, 0.0090, 0.0048);
    float dHead = sdTaperedSeg(p, neckB + vec2(-0.001, 0.001), neckB + vec2(0.0155, -0.0028), 0.0054, 0.0030);
    float dEar  = sdSegment(p, neckB + vec2(-0.002, 0.004), neckB + vec2(-0.005, 0.010)) - 0.0015;

    // Curved tail with tuft
    float dTail = sdCurvedLimb(p, vec2(-0.031, 0.048), vec2(-0.039, 0.042), vec2(-0.042, 0.031), 0.0021, 0.0015);

    // 4 articulated slender camel legs with smooth knee joints & padded feet
    vec2 fHip = vec2(0.018, 0.037);
    vec2 fKneeA = vec2(0.020 + sA * 0.008, 0.018 + liftA * 0.003);
    vec2 fFootA = vec2(0.018 + sA * 0.014, 0.000 + liftA * 0.005);
    float dFL1 = min(sdTaperedSeg(p, fHip, fKneeA, 0.0048, 0.0030), sdTaperedSeg(p, fKneeA, fFootA, 0.0030, 0.0024));

    vec2 fKneeB = vec2(0.016 + sB * 0.008, 0.018 + liftB * 0.003);
    vec2 fFootB = vec2(0.014 + sB * 0.014, 0.000 + liftB * 0.005);
    float dFL2 = min(sdTaperedSeg(p, fHip + vec2(-0.004, 0.0), fKneeB, 0.0045, 0.0028), sdTaperedSeg(p, fKneeB, fFootB, 0.0028, 0.0023));

    vec2 bHip = vec2(-0.021, 0.041);
    vec2 bKneeA = vec2(-0.027 + sA * 0.008, 0.019 + liftA * 0.003);
    vec2 bFootA = vec2(-0.021 + sA * 0.014, 0.000 + liftA * 0.005);
    float dBL1 = min(sdTaperedSeg(p, bHip, bKneeA, 0.0052, 0.0030), sdTaperedSeg(p, bKneeA, bFootA, 0.0030, 0.0024));

    vec2 bKneeB = vec2(-0.024 + sB * 0.008, 0.019 + liftB * 0.003);
    vec2 bFootB = vec2(-0.018 + sB * 0.014, 0.000 + liftB * 0.005);
    float dBL2 = min(sdTaperedSeg(p, bHip + vec2(0.003, 0.0), bKneeB, 0.0048, 0.0028), sdTaperedSeg(p, bKneeB, bFootB, 0.0028, 0.0023));

    float d = min(min(dTorso, dHump), min(dSaddle, dTassel));
    d = min(d, min(dNeck, min(dHead, min(dEar, dTail))));
    d = min(d, min(min(dFL1, dFL2), min(dBL1, dBL2)));
    return d;
}

// Signed distance to striding robed desert guide with walking staff & billowing scarf
float sdTravelerBody(vec2 p, float phase, float audioT, float bass, out vec2 lanternPos) {
    float sA = sin(phase);
    float bob = abs(sA) * 0.0018;
    p.y -= bob;

    float dHead = length(p - vec2(0.002, 0.063)) - 0.0070;
    float dRobe = sdTrapezoid(p - vec2(0.0, 0.012), 0.0120, 0.0070, 0.045);
    float wave = sin(audioT * 4.2 + p.x * 45.0) * (0.0026 + 0.0022 * bass);
    float dCloak = sdCurvedLimb(p, vec2(-0.003, 0.056), vec2(-0.018, 0.047 + wave), vec2(-0.034, 0.035 + wave * 1.4), 0.0058, 0.0016);

    float dLeg1 = sdTaperedSeg(p, vec2( 0.001, 0.016), vec2( 0.004 + sA * 0.009, 0.0), 0.0028, 0.0019);
    float dLeg2 = sdTaperedSeg(p, vec2(-0.001, 0.016), vec2(-0.002 - sA * 0.009, 0.0), 0.0028, 0.0019);

    vec2 handPos = vec2(0.015, 0.042);
    float dArm = sdTaperedSeg(p, vec2(0.004, 0.050), handPos, 0.0029, 0.0020);
    vec2 staffBot = vec2(0.016 - sA * 0.003, 0.000);
    vec2 staffTop = vec2(0.025 + sA * 0.002, 0.079);
    float dStaff = sdSegment(p, staffBot, staffTop) - 0.0012;
    lanternPos = staffTop + vec2(0.0055, -0.011 + bob);
    float dHook = sdSegment(p, staffTop, lanternPos + vec2(0.0, 0.004 - bob)) - 0.0007;

    float d = min(min(dHead, dRobe), min(dCloak, min(dLeg1, dLeg2)));
    d = min(d, min(dArm, min(dStaff, dHook)));
    return d;
}

vec2 rotPoint(vec2 p, float ang) {
    float c = cos(ang), s = sin(ang);
    return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void renderCaravan(
    inout vec3 col,
    vec2 sp,
    float scrollX,
    float time,
    float audioT,
    float bass,
    float drum,
    float px,
    bool isOverlay
) {
    float carScreenX = 0.04 + sin(time * 0.11) * 0.10;
    if (abs(sp.x - carScreenX) > 0.44 || sp.y < -0.46 || sp.y > 0.02) return;

    float fgCellW = 0.90;
    float fgBaseY = -0.365;
    float fgHMin  = 0.128;
    float fgHMax  = 0.192;
    float fgSeed  = 23.0;

    vec3 silCol   = vec3(0.11, 0.06, 0.16);
    vec3 rimGold  = vec3(1.00, 0.78, 0.36);

    float figSX[4];
    figSX[0] = carScreenX + 0.180; // Lead robed traveler
    figSX[1] = carScreenX + 0.064; // Camel 1
    figSX[2] = carScreenX - 0.088; // Camel 2
    figSX[3] = carScreenX - 0.236; // Camel 3

    float figScale[4];
    figScale[0] = 1.00;
    figScale[1] = 1.04;
    figScale[2] = 0.96;
    figScale[3] = 0.90;

    vec2 groundPt[4];
    float figTilt[4];
    for (int i = 0; i < 4; i++) {
        float wx = figSX[i] + scrollX;
        float gy  = sampleDuneChainY(wx, fgCellW, fgBaseY, fgHMin, fgHMax, fgSeed);
        float gyR = sampleDuneChainY(wx + 0.018, fgCellW, fgBaseY, fgHMin, fgHMax, fgSeed);
        float gyL = sampleDuneChainY(wx - 0.018, fgCellW, fgBaseY, fgHMin, fgHMax, fgSeed);
        groundPt[i] = vec2(figSX[i], gy - 0.002);
        figTilt[i]  = clamp(atan(gyR - gyL, 0.036) * 0.72, -0.30, 0.30);
    }

    // 1) Properly rotated sagging tether reins from traveler hand -> Camel 1 muzzle, Camel 1 pack -> Camel 2 muzzle, etc.
    for (int r = 0; r < 3; r++) {
        vec2 localA = (r == 0) ? vec2(-0.008, 0.044) : vec2(-0.018, 0.064);
        vec2 localB = vec2(0.058, 0.066);
        vec2 a = groundPt[r]     + rotPoint(localA * figScale[r],     figTilt[r]);
        vec2 b = groundPt[r + 1] + rotPoint(localB * figScale[r + 1], figTilt[r + 1]);
        if (sp.x >= min(a.x, b.x) - 0.01 && sp.x <= max(a.x, b.x) + 0.01 &&
            sp.y >= min(a.y, b.y) - 0.025 && sp.y <= max(a.y, b.y) + 0.015) {
            vec2 midR = 0.5 * (a + b) - vec2(0.0, 0.010);
            float dRein = sdQuadCurve(sp, a, midR, b) - 0.00075;
            float mRein = smoothstep(px * 1.1, -px * 0.4, dRein);
            if (mRein > 0.001) {
                if (!isOverlay) col = mix(col, silCol, mRein * 0.85);
                else col = max(col, rimGold * mRein * 0.82);
            }
        }
    }

    // 2) Lead Robed Desert Traveler with Glowing Staff Lantern
    {
        vec2 q = sp - groundPt[0];
        if (abs(q.x) < 0.065 && q.y > -0.015 && q.y < 0.120) {
            vec2 rq = rotPoint(q, -figTilt[0]) / figScale[0];
            float walkP = audioT * 2.85 + time * 1.1;
            vec2 lPos;
            float dTrav = sdTravelerBody(rq, walkP, audioT, bass, lPos);
            float mTrav = smoothstep(px * 1.15, -px * 1.0, dTrav * figScale[0]);
            if (mTrav > 0.001) {
                vec2 dummyL;
                float dRimCheck = sdTravelerBody(rq + vec2(-0.0022, 0.0020), walkP, audioT, bass, dummyL);
                float rim = mTrav * smoothstep(-px * 0.5, px * 2.4, dRimCheck * figScale[0]);
                if (!isOverlay) {
                    col = mix(col, mix(silCol, rimGold, rim * 0.88), mTrav);
                } else {
                    float outline = smoothstep(px * 1.85, px * 0.20, abs(dTrav * figScale[0]));
                    col = max(col, mix(vec3(0.98, 0.50, 0.36), vec3(1.00, 0.92, 0.52), max(rim, outline)) * max(mTrav * 0.62, outline * 1.05));
                }
            }

            float lDist = length(rq - lPos) * figScale[0];
            float lCore = smoothstep(0.0044, 0.0012, lDist);
            float lHalo = exp(-pow(lDist / (0.018 + 0.008 * drum), 2.0)) * (0.48 + 0.42 * drum);
            col += vec3(1.00, 0.82, 0.36) * (lCore + lHalo * (isOverlay ? 0.95 : 0.65));
        }
    }

    // 3) Three Laden Dromedary Camels ambling along the dune crest
    for (int c = 1; c < 4; c++) {
        vec2 q = sp - groundPt[c];
        float sc = figScale[c];
        if (abs(q.x) > 0.090 * sc || q.y < -0.015 || q.y > 0.115 * sc) continue;

        vec2 rq = rotPoint(q, -figTilt[c]) / sc;
        float walkP = audioT * 2.45 + time * 0.95 + float(c) * 1.85;

        float dCam = sdCamelBody(rq, walkP, audioT, bass);
        float mCam = smoothstep(px * 1.15, -px * 1.0, dCam * sc);
        if (mCam > 0.001) {
            float dRimCheck = sdCamelBody(rq + vec2(-0.0024, 0.0022), walkP, audioT, bass);
            float rim = mCam * smoothstep(-px * 0.4, px * 2.6, dRimCheck * sc);
            if (!isOverlay) {
                col = mix(col, mix(silCol, rimGold, rim * 0.90), mCam);
            } else {
                float outline = smoothstep(px * 1.85, px * 0.20, abs(dCam * sc));
                vec3 ovCam = mix(vec3(0.98, 0.48, 0.38), vec3(1.00, 0.92, 0.52), max(rim, outline));
                col = max(col, ovCam * max(mCam * 0.60, outline * 1.05));
            }
        }
    }
}

// =========================================================================
// CREST-HUGGING WIND-BLOWN GOLDEN SAND PLUMES & TWINKLING DUST SPARKLES
// =========================================================================

void renderWindSandAndSparkles(
    inout vec3 col,
    vec2 sp,
    float fgTopY,
    float midTopY,
    float scrollX,
    float time,
    float audioT,
    float bass,
    float treb,
    float spLow,
    float spHigh,
    float px,
    bool isOverlay
) {
    if (sp.y < -0.46 || sp.y > 0.22) return;

    // 1) Organic crest-hugging golden sand plumes lifting gracefully off midground & foreground dune ridges!
    if (sp.y > -0.45 && sp.y < 0.08) {
        float windFlow = audioT * 0.54 + time * 0.24;
        float plumeLum = 0.0;

        // 3 sweeping calligraphic wind strands hugging foreground ridge, foreground upper plume, and midground ridge
        for (int s = 0; s < 3; s++) {
            float fs = float(s);
            float baseRidge = (s < 2) ? fgTopY : midTopY;
            float liftBase  = (s == 0) ? 0.006 : ((s == 1) ? 0.024 : 0.008);
            float liftWave  = liftBase + (0.011 + 0.005 * fs) * sin(sp.x * (3.1 + 0.9 * fs) - windFlow * (1.05 + 0.28 * fs) + fs * 2.4);
            liftWave       += 0.006 * cos(sp.x * 6.8 - windFlow * 1.8 + fs * 4.1);
            float yTarget   = baseRidge + liftWave;
            float dy        = sp.y - yTarget;

            float gx = (sp.x - windFlow * (0.46 + 0.14 * fs) + fs * 1.73) * (1.42 + 0.30 * fs);
            float gf = fract(gx);
            float gid = floor(gx);
            float gh = hash11(gid * 29.3 + fs * 17.1);
            if (gh > 0.22) {
                float taper = sin(gf * DC_PI);
                float thick = (0.0014 + 0.0024 * taper * taper) * (0.85 + 0.55 * bass + 0.28 * spLow);
                float filament = smoothstep(thick + px * 1.3, thick * 0.15, abs(dy)) * smoothstep(0.0, 0.24, taper);
                float upperMist = exp(-pow(max(0.0, dy) / (0.020 + 0.014 * bass), 2.0))
                                * exp(-pow(max(0.0, -dy) / 0.007, 2.0)) * taper * 0.28;
                float weight = (s == 0) ? 1.00 : ((s == 1) ? 0.72 : 0.80);
                plumeLum = max(plumeLum, (filament * 0.82 + upperMist) * (0.62 + 0.52 * bass) * weight);
            }
        }

        vec3 sandGold = isOverlay ? vec3(1.00, 0.82, 0.36) : vec3(1.00, 0.88, 0.54);
        col += sandGold * plumeLum * (isOverlay ? 0.98 : 0.48);
    }

    // 2) Drifting golden dust sparkles / wind motes (u_treble reactive)
    vec2 dustWP = vec2(sp.x - audioT * 0.16 - time * 0.06 + scrollX * 0.25, sp.y - sin(sp.x * 3.0 + time * 0.8) * 0.015);
    float dCell = 0.095;
    vec2 did = floor(dustWP / dCell);
    float dh = hash12(did * 37.3 + vec2(5.1, 13.7));
    if (dh > 0.58) {
        vec2 dp = (did + 0.18 + 0.64 * vec2(hash12(did * 19.1), hash12(did * 43.7 + 3.2))) * dCell;
        float dd = length(dustWP - dp);
        float glint = 0.42 + 0.58 * sin(audioT * 5.2 + dh * 31.0);
        float mote = smoothstep(0.0021 + px, 0.0003, dd) * glint * (0.38 + 0.78 * treb + 0.35 * spHigh);
        float heightFade = smoothstep(0.20, -0.05, sp.y);
        col += vec3(1.00, 0.88, 0.56) * mote * heightFade * (isOverlay ? 1.10 : 0.68);
    }
}

// =========================================================================
// MAIN SCENE RENDERER
// =========================================================================

vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    vec2 sp = (fragCoord - 0.5 * res) / res.y;
    bool isOverlay = (u_blendMode != 0);

    // Musical reactivity (strictly constant-indexed u_spectrum)
    float bass = clamp(u_bass, 0.0, 1.2);
    float mid  = clamp(u_mid, 0.0, 1.2);
    float treb = clamp(u_treble, 0.0, 1.2);
    float drum = clamp(u_drum, 0.0, 1.2);
    float spLow  = u_spectrum[2];
    float spMid  = u_spectrum[8];
    float spHigh = u_spectrum[14];
    float spAir  = u_spectrum[20];

    // Smooth continuous left-to-right parallax scroll
    float scrollX = 0.48 + u_time * 0.06 + u_audioTime * 0.04;

    // Fast foreground & midground dune crest heights (shared for occlusion, landmarks & wind plumes)
    float fgCellW = 0.90;
    float fgBaseY = -0.365;
    float fgHMin  = 0.128;
    float fgHMax  = 0.192;
    float fgSeed  = 23.0;
    vec2 fgWP = vec2(sp.x + scrollX, sp.y);
    float fgTopY = sampleDuneChainY(fgWP.x, fgCellW, fgBaseY, fgHMin, fgHMax, fgSeed);
    bool occludedByFg = (!isOverlay && sp.y < fgTopY - px * 3.0);

    vec2 midWP = vec2(sp.x + scrollX * 0.82, sp.y);
    float midCellW = 0.78;
    float midBaseY = -0.220;
    float midHMin  = 0.120;
    float midHMax  = 0.178;
    float midSeed  = 11.0;
    float midTopY = sampleDuneChainY(midWP.x, midCellW, midBaseY, midHMin, midHMax, midSeed);

    vec3 col = vec3(0.0);

    if (!occludedByFg) {
        // -----------------------------------------------------------------
        // 1. CELESTIAL SKY, STARS, TWIN RINGED MOONS & CLOUD STRATA
        // -----------------------------------------------------------------
        vec3 pureSky = isOverlay ? vec3(0.0) : desertSkyGradient(sp, mid, spMid);
        col = pureSky;

        renderStarsAndConstellations(col, sp, scrollX, u_time, treb, spHigh, spAir, px, isOverlay);
        renderTwinMoons(col, pureSky, sp, scrollX, drum, mid, px, isOverlay);
        renderDesertClouds(col, sp, scrollX, mid, px, isOverlay);

        // -----------------------------------------------------------------
        // 2. FAR MESAS, SANDSTONE MONOLITHS & HEAT-HAZE GLOW (0.50x)
        // -----------------------------------------------------------------
        renderFarMesas(col, sp, scrollX, u_time, mid, spMid, px, isOverlay);

        // -----------------------------------------------------------------
        // 3A. MID-FAR ROLLING DUNES (0.68x)
        // -----------------------------------------------------------------
        if (sp.y < 0.09) {
            vec2 mfWP = vec2(sp.x + scrollX * 0.68, sp.y);
            renderDuneChain(
                col, mfWP,
                0.80, -0.110, 0.102, 0.155, 5.0,
                vec3(0.94, 0.65, 0.41),   // sunlit warm apricot
                vec3(0.86, 0.50, 0.36),   // sunlit base terracotta
                vec3(0.41, 0.24, 0.45),   // shadowed violet-plum
                vec3(0.55, 0.30, 0.43),   // warm shadow bounce
                vec3(0.32, 0.17, 0.34),   // atmospheric plum ink
                px * 1.30, 0.32, px, isOverlay,
                vec3(0.98, 0.68, 0.36), vec3(0.92, 0.36, 0.50)
            );
        }

        // -----------------------------------------------------------------
        // 3B. MIDGROUND ANCIENT LANDMARKS (0.82x, 5 cycling desert archetypes)
        // -----------------------------------------------------------------
        if (sp.y > -0.28 && sp.y < 0.23) {
            float midCid = floor(midWP.x / MID_CHUNK_W);
            for (int co = -1; co <= 1; co++) {
                float cid = midCid + float(co);
                int arch = landmarkArchetype(cid);
                float lh = hash11(cid * 37.3 + 5.1);
                float lx = (cid + 0.34 + 0.32 * lh) * MID_CHUNK_W;
                if (abs(midWP.x - lx) > 0.24) continue;

                // Seat landmark firmly into the sand so wide ruins never hover over dune slopes!
                float lyC = sampleDuneChainY(lx,        midCellW, midBaseY, midHMin, midHMax, midSeed);
                float lyL = sampleDuneChainY(lx - 0.08, midCellW, midBaseY, midHMin, midHMax, midSeed);
                float lyR = sampleDuneChainY(lx + 0.08, midCellW, midBaseY, midHMin, midHMax, midSeed);
                float ly  = mix(lyC, min(lyL, lyR), 0.35) - 0.008;
                vec2 q = midWP - vec2(lx, ly);

                if (arch == 0) {
                    renderObelisk(col, q, cid, mid, drum, px, isOverlay);
                } else if (arch == 1) {
                    renderAqueductArches(col, q, cid, mid, px, isOverlay);
                } else if (arch == 2) {
                    renderMonolithicGateway(col, q, cid, mid, drum, px, isOverlay);
                } else if (arch == 3) {
                    renderPrayerBanners(col, q, cid, u_audioTime, bass, px, isOverlay);
                } else {
                    renderPalmOasis(col, q, cid, u_audioTime, bass, mid, px, isOverlay);
                }
            }
        }

        // -----------------------------------------------------------------
        // 3C. MIDGROUND HERO S-CURVED DUNES (0.82x) — overlapping ruin bases!
        // -----------------------------------------------------------------
        if (sp.y < -0.02) {
            renderDuneChain(
                col, midWP,
                midCellW, midBaseY, midHMin, midHMax, midSeed,
                vec3(0.97, 0.69, 0.38),   // luminous golden-apricot sunlit crest
                vec3(0.89, 0.49, 0.30),   // rich terracotta-ochre slope
                vec3(0.28, 0.16, 0.36),   // deep violet-indigo shadow slip-face
                vec3(0.45, 0.22, 0.37),   // warm desert bounce light in trough
                vec3(0.18, 0.10, 0.24),   // crisp ligne-claire sepia-indigo ink
                px * 1.55, 0.68, px, isOverlay,
                vec3(1.00, 0.78, 0.36), vec3(0.96, 0.38, 0.50)
            );

            // Shimmering desert oasis spring pool nestled cleanly in the sand hollow beside Palm Oasis!
            if (sp.y > -0.28 && sp.y < -0.07) {
                float midCid = floor(midWP.x / MID_CHUNK_W);
                for (int co = -1; co <= 1; co++) {
                    float cid = midCid + float(co);
                    if (landmarkArchetype(cid) != 4) continue;
                    float lh = hash11(cid * 37.3 + 5.1);
                    float lx = (cid + 0.34 + 0.32 * lh) * MID_CHUNK_W;
                    if (abs(midWP.x - lx) > 0.16) continue;
                    float ly = sampleDuneChainY(lx, midCellW, midBaseY, midHMin, midHMax, midSeed) - 0.038;
                    vec2 wpRel = midWP - vec2(lx + 0.018, ly);
                    // Organic curved desert spring kidney-shape
                    float warpY = 0.0032 * sin(wpRel.x * 36.0 + 0.8);
                    vec2 pq = vec2(wpRel.x / 0.096, (wpRel.y - warpY) / 0.015);
                    float dPool = length(pq) - 1.0;
                    if (dPool < 0.18 && midWP.y < midTopY - 0.008) {
                        float mPool = smoothstep(0.05, -0.04, dPool);
                        float pOut = smoothstep(0.08, 0.01, abs(dPool));
                        float rip = 0.5 + 0.5 * sin(midWP.x * 165.0 - u_audioTime * 2.4 + midWP.y * 90.0);
                        // Tiny shoreline bank edge ring + dark reed shadow along upper water lip
                        float reedBank = smoothstep(0.14, 0.02, abs(dPool - 0.04)) * step(0.0, wpRel.y - warpY) * 0.72;
                        if (!isOverlay) {
                            vec3 waterCol = mix(vec3(0.14, 0.54, 0.62), vec3(0.99, 0.84, 0.48), rip * (0.45 + 0.25 * mid));
                            col = mix(col, vec3(0.18, 0.20, 0.26), reedBank * 0.65);
                            col = mix(col, waterCol, mPool * 0.92);
                            col = mix(col, vec3(0.20, 0.11, 0.25), pOut * 0.75);
                        } else {
                            col = max(col, mix(vec3(0.34, 0.88, 0.84), vec3(1.00, 0.84, 0.42), rip) * max(mPool * 0.52, pOut * 0.92));
                        }
                    }
                }
            }
        }
    }

    // -----------------------------------------------------------------
    // 4A. FOREGROUND SWEEPING DUNE RIDGE (1.00x)
    // -----------------------------------------------------------------
    if (sp.y < -0.12) {
        renderDuneChain(
            col, fgWP,
            fgCellW, fgBaseY, fgHMin, fgHMax, fgSeed,
            vec3(0.88, 0.48, 0.26),   // warm burnt-terracotta sunlit crest
            vec3(0.68, 0.30, 0.24),   // deep sienna slope
            vec3(0.16, 0.09, 0.23),   // deep twilight indigo-aubergine foreground shadow
            vec3(0.25, 0.12, 0.26),   // warm dark plum trough bounce
            vec3(0.11, 0.06, 0.16),   // bold foreground ink contour
            px * 1.85, 0.52, px, isOverlay,
            vec3(1.00, 0.82, 0.38), vec3(0.98, 0.36, 0.48)
        );
    }

    // -----------------------------------------------------------------
    // 4B. SILHOUETTED CAMEL CARAVAN & ROBED TRAVELER (1.00x)
    // -----------------------------------------------------------------
    renderCaravan(col, sp, scrollX, u_time, u_audioTime, bass, drum, px, isOverlay);

    // -----------------------------------------------------------------
    // 4C. CREST-HUGGING WIND-BLOWN GOLDEN SAND PLUMES & DUST SPARKLES
    // -----------------------------------------------------------------
    renderWindSandAndSparkles(col, sp, fgTopY, midTopY, scrollX, u_time, u_audioTime, bass, treb, spLow, spHigh, px, isOverlay);

    // -----------------------------------------------------------------
    // 5. SUBTLE ARCHIVAL PAPER GRAIN & GRAPHIC-NOVEL WARMTH (Normal mode)
    // -----------------------------------------------------------------
    if (!isOverlay) {
        float grain1 = vnoise2(fragCoord * 0.45) - 0.5;
        float grain2 = vnoise2(fragCoord * 0.14 + vec2(17.3, 9.1)) - 0.5;
        float paper = grain1 * 0.022 + grain2 * 0.014;
        col += vec3(paper * 1.05, paper * 0.96, paper * 0.82);

        float vig = smoothstep(0.55, 1.18, length(sp * vec2(0.76, 1.12)));
        col = mix(col, col * vec3(0.84, 0.78, 0.88), vig * 0.26);
    }

    return clamp(col, 0.0, 1.0);
}
