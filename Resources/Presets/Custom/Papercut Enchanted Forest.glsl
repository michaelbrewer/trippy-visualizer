// Papercut Enchanted Forest — Backlit Layered Shadow-Box Lightbox Diorama
// Five tactile cut-cardstock depth planes with fibrous cotton paper grain, warm
// backlit beveled cut-edge rim highlights, directional cast drop shadows, harvest
// moon with concentric layered paper halos, pierced diamond stars, fairytale spires,
// lush conifer ridges, five scrolling storybook vignettes (lantern cottage, arched
// stone footbridge over glowing stream, gnarled oak with perched owls, leaping stag,
// giant fairy mushrooms), botanical ferns & wildflowers, glowing lanterns & fireflies.

const float PF_PI = 3.14159265;
const float PF_MID_CHUNK = 0.80;

// --- Fast Trig-Free Hashes & Value Noise (GLSL 410 Core safe) ---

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

// --- Exact Euclidean Signed Distance Primitives ---

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdTaperSeg(vec2 p, vec2 a, vec2 b, float r0, float r1) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h) - mix(r0, r1, h);
}

// Smooth 3-segment tapered quadratic Bezier curve
float sdBezierTaper(vec2 p, vec2 a, vec2 c, vec2 b, float r0, float r1) {
    vec2 p1 = (4.0 * a + 4.0 * c + b) * (1.0 / 9.0);
    vec2 p2 = (a + 4.0 * c + 4.0 * b) * (1.0 / 9.0);
    float d = sdTaperSeg(p, a, p1, r0, mix(r0, r1, 0.333));
    d = min(d, sdTaperSeg(p, p1, p2, mix(r0, r1, 0.333), mix(r0, r1, 0.667)));
    d = min(d, sdTaperSeg(p, p2, b, mix(r0, r1, 0.667), r1));
    return d;
}

float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdEllipse(vec2 p, vec2 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-5);
}

// Exact Euclidean Vesica (pointed botanical leaf) aligned along unit `dir`
float sdLeaf(vec2 p, vec2 center, vec2 dir, float halfLen, float halfW) {
    vec2 q = p - center;
    vec2 loc = abs(vec2(dot(q, vec2(-dir.y, dir.x)), dot(q, dir))); // x = width axis, y = length axis
    float W = max(halfW, 1e-4);
    float L = max(halfLen, W + 1e-4);
    float r = (L * L + W * W) / (2.0 * W);
    float dOff = r - W;
    return ((loc.y - L) * dOff > loc.x * L)
        ? length(loc - vec2(0.0, L))
        : length(loc - vec2(-dOff, 0.0)) - r;
}

float sdTriIso(vec2 p, float halfW, float h) {
    vec2 q = vec2(abs(p.x), p.y);
    vec2 e = vec2(-halfW, h);
    vec2 w = q - vec2(halfW, 0.0);
    vec2 a = w - e * clamp(dot(w, e) / max(dot(e, e), 1e-6), 0.0, 1.0);
    vec2 b = q - vec2(clamp(q.x, 0.0, halfW), 0.0);
    float s = max(w.x * e.y - w.y * e.x, -q.y);
    float d2 = min(dot(a, a), dot(b, b));
    return sqrt(d2) * (s > 0.0 ? 1.0 : -1.0);
}

// Exact-SDF 4-pointed concave papercut diamond star (negative INSIDE, positive OUTSIDE)
float sdStar4(vec2 p, float r, float pinch) {
    vec2 q = abs(p);
    if (q.y > q.x) q = q.yx;
    vec2 a = vec2(r, 0.0);
    vec2 b = vec2(r * pinch, r * pinch);
    vec2 e = b - a;
    vec2 w = q - a;
    vec2 proj = w - e * clamp(dot(w, e) / max(dot(e, e), 1e-6), 0.0, 1.0);
    float s = w.x * e.y - w.y * e.x;
    return length(proj) * (s > 0.0 ? 1.0 : -1.0);
}

// --- Tactile 300gsm Cardstock Grain & Unified Shadow-Box Plane Compositor ---

float paperFiberGrain(vec2 wp) {
    float fineH = vnoise2(vec2(wp.x * 64.0, wp.y * 172.0)) - 0.5;
    float fineV = vnoise2(vec2(wp.x * 142.0 + 7.1, wp.y * 52.0 + 3.4)) - 0.5;
    float mottle = vnoise2(wp * 8.5 + vec2(2.3, 5.7)) - 0.5;
    return fineH * 0.45 + fineV * 0.36 + mottle * 0.62;
}

// Composites one full backlit cut-cardstock shadow-box plane onto `col`:
// - Directional soft drop shadow cast onto the illuminated plane behind (zero extra SDF passes!)
// - Rich matte velvety fibrous cotton cardstock with warm radial backlight translucency
// - Delicate razor-thin golden-apricot beveled cut-edge rim highlight facing the light
// - In overlay mode (isOverlay), renders radiant antique-gold papercut filigree on pure black
void compositeCardstockPlane(
    inout vec3 col,
    inout vec3 overlayCol,
    float dRaw,
    vec2 wp,
    vec2 sp,
    vec2 moonPos,
    vec3 cardLit,
    vec3 cardDark,
    vec3 rimCol,
    float shadowShift,
    float shadowBlur,
    float shadowStrength,
    float rimIntensity,
    float backlightGlow,
    float px,
    bool isOverlay
) {
    float d = clamp(dRaw, -0.14, 0.065);

    // Uniform-control-flow hardware quad gradient gives exact outward cut-edge normal
    vec2 grad = vec2(dFdx(d), dFdy(d));
    float gLen = length(grad);
    vec2 norm = (gLen > px * 0.16) ? (grad / gLen) : vec2(0.0, 1.0);
    float dirValid = smoothstep(px * 0.16, px * 0.68, gLen);

    vec2 toMoon = moonPos - sp;
    float moonDist = length(toMoon);
    vec2 lightDir = normalize(mix(vec2(0.0, 1.0), toMoon / max(moonDist, 0.08), 0.55));
    vec2 shadowDir = -lightDir;

    float mask = smoothstep(px * 1.15, -px * 0.85, d);

    if (!isOverlay) {
        // 1. Directional soft shadow-box drop shadow cast onto the illuminated plane behind
        if (d > -px && d < shadowBlur + shadowShift + 0.016) {
            float dSh = d - dot(norm, shadowDir) * shadowShift * dirValid;
            float sh = smoothstep(shadowBlur, -shadowBlur * 0.22, dSh);
            vec3 shadowTint = vec3(0.14, 0.065, 0.19);
            col = mix(col, col * shadowTint, sh * shadowStrength * (1.0 - mask));
        }

        // 2. Cutout cardstock plane body
        if (mask > 0.001) {
            float moonProx = exp(-moonDist * 1.38);
            float horizProx = exp(-abs(sp.y + 0.04) * 3.2) * 0.42;
            float radialWarm = clamp(moonProx * 0.85 + horizProx * 0.35, 0.0, 1.0);

            vec3 paperBase = mix(cardDark, cardLit, radialWarm);

            // Tactile 300gsm cotton cardstock fiber tooth
            float grain = paperFiberGrain(wp);
            paperBase *= (1.0 + grain * 0.145);

            // Warm subsurface translucency bleeding just inside sunlit silhouette edges
            float faceLight = clamp(0.5 + 0.5 * dot(norm, lightDir), 0.0, 1.0);
            float sunSide = pow(faceLight, 1.65);
            float edgeSubsurface = exp(min(d, 0.0) * 54.0) * backlightGlow;
            paperBase += rimCol * edgeSubsurface * (0.12 + 0.54 * sunSide) * (0.50 + 0.50 * moonProx);

            // Delicate razor-thin beveled cut-edge catchlight (bright on moon-facing edges, whisper-soft on shadowed edges)
            float rimWidth = px * 1.45 + 0.00058;
            float bevelRim = smoothstep(-rimWidth * 1.40, -px * 0.20, d) * smoothstep(px * 0.95, -px * 0.25, d);
            float dirRim = mix(0.12, 1.22, sunSide * dirValid + 0.32 * (1.0 - dirValid));
            paperBase += rimCol * bevelRim * rimIntensity * dirRim * (0.65 + 0.45 * moonProx);

            col = mix(col, paperBase, mask);
        }
    } else {
        // Layer 2 Overlay Mode: pure black background, radiant antique-gold papercut filigree!
        if (mask > 0.001) {
            overlayCol *= (1.0 - 0.88 * mask);
        }
        if (d > -0.014 && d < 0.009) {
            float faceLight = clamp(0.42 + 0.58 * dot(norm, lightDir), 0.0, 1.0);
            float coreEdge = exp(-abs(d + px * 0.35) / (px * 1.42 + 0.00080));
            float outerAura = exp(-abs(d) / 0.0050) * 0.30;
            float edgeLum = (coreEdge * 1.06 + outerAura) * rimIntensity * (0.55 + 0.58 * faceLight);
            overlayCol = max(overlayCol, rimCol * edgeLum);
        }
    }
}

// --- Plane 0: Backlit Sky Sheet, Harvest Moon, Concentric Halos, Stars & Clouds ---

vec3 evalSkySheet(
    vec2 sp,
    float scrollX,
    vec2 moonPos,
    float bass,
    float mid,
    float treb,
    float drum,
    float spLow,
    float spMid,
    float spHigh,
    float spAir,
    float px,
    bool isOverlay
) {
    vec2 skyWP = vec2(sp.x + scrollX * 0.10, sp.y);
    float distM = length(sp - moonPos);
    vec3 col = vec3(0.0);

    if (!isOverlay) {
        // Rich backlit lightbox twilight-to-amber sky gradient (dramatic warm-cool contrast)
        float yGrad = clamp((sp.y + 0.38) / 0.88, 0.0, 1.0);
        vec3 horizonGold  = vec3(1.00, 0.76, 0.38);
        vec3 warmApricot  = vec3(0.92, 0.49, 0.31);
        vec3 twilightRose = vec3(0.52, 0.22, 0.39);
        vec3 deepPlumTop  = vec3(0.16, 0.085, 0.25);

        col = mix(horizonGold, warmApricot, smoothstep(0.14, 0.52, yGrad));
        col = mix(col, twilightRose, smoothstep(0.46, 0.78, yGrad));
        col = mix(col, deepPlumTop, smoothstep(0.72, 1.02, yGrad));

        // Warm radiant LED-lightbox glow radiating from the full harvest moon
        float moonHalo = exp(-distM * 2.10) * (0.76 + 0.16 * drum + 0.08 * mid);
        float moonWide = exp(-distM * 0.92) * (0.34 + 0.08 * bass);
        col = mix(col, vec3(1.00, 0.86, 0.52), clamp(moonHalo * 0.70, 0.0, 0.86));
        col += vec3(0.28, 0.14, 0.035) * moonWide;

        // Soft warm backlight rays radiating subtly from moon
        vec2 md = sp - moonPos;
        float ang = atan(md.y, md.x);
        float rays = 0.5 + 0.5 * sin(ang * 9.0 + u_time * 0.16);
        float rays2 = 0.5 + 0.5 * cos(ang * 15.0 - u_time * 0.11);
        float rayEnv = exp(-distM * 2.5) * smoothstep(0.08, 0.16, distM);
        col += vec3(0.18, 0.105, 0.032) * rayEnv * (rays * 0.6 + rays2 * 0.4) * (0.45 + 0.55 * mid);

        // Translucent vellum cardstock fiber tooth
        float vellum = paperFiberGrain(skyWP * 0.85);
        col *= (1.0 + vellum * 0.062);

        // Rich warm shadow-box corner vignette
        float vig = smoothstep(0.62, 1.28, length(sp * vec2(0.84, 1.12)));
        col *= (1.0 - 0.32 * vig);
    }

    // Glowing Full Harvest Moon & 3 Concentric Layered Paper-Halo Rings (pulsing on u_drum!)
    float rMoon = 0.082 + 0.004 * drum + 0.002 * spLow;
    if (distM < 0.35) {
        float ang = atan(sp.y - moonPos.y, sp.x - moonPos.x);
        float r1 = rMoon + 0.044 + 0.008 * drum + 0.004 * spLow + 0.0011 * sin(ang * 24.0);
        float r2 = rMoon + 0.096 + 0.014 * drum + 0.007 * spMid + 0.0015 * sin(ang * 32.0 + 1.1);
        float r3 = rMoon + 0.156 + 0.020 * drum + 0.008 * spHigh + 0.0018 * sin(ang * 40.0 - 0.7);

        if (!isOverlay) {
            float inR3 = smoothstep(px * 1.8, -px * 1.4, distM - r3);
            float inR2 = smoothstep(px * 1.6, -px * 1.3, distM - r2);
            float inR1 = smoothstep(px * 1.5, -px * 1.2, distM - r1);

            // Delicate crisp papercut ring edges & soft recessed step shadows
            float rim3 = exp(-abs(distM - r3) / (px * 1.7 + 0.0009)) * (0.24 + 0.24 * drum);
            float rim2 = exp(-abs(distM - r2) / (px * 1.6 + 0.0008)) * (0.32 + 0.28 * drum);
            float rim1 = exp(-abs(distM - r1) / (px * 1.5 + 0.0008)) * (0.40 + 0.30 * drum);

            float sh3 = smoothstep(0.011, -0.002, distM - r3) * (1.0 - inR3) * 0.12;
            float sh2 = smoothstep(0.010, -0.002, distM - r2) * (1.0 - inR2) * 0.14;
            float sh1 = smoothstep(0.009, -0.002, distM - r1) * (1.0 - inR1) * 0.16;

            col = mix(col, mix(col, vec3(0.99, 0.74, 0.40), 0.25), inR3);
            col *= (1.0 - sh3);
            col += vec3(1.00, 0.84, 0.50) * rim3 * 0.32;

            col = mix(col, mix(col, vec3(1.00, 0.83, 0.50), 0.35), inR2);
            col *= (1.0 - sh2);
            col += vec3(1.00, 0.88, 0.58) * rim2 * 0.40;

            col = mix(col, mix(col, vec3(1.00, 0.90, 0.62), 0.46), inR1);
            col *= (1.0 - sh1);
            col += vec3(1.00, 0.94, 0.70) * rim1 * 0.46;

            // Incandescent candlelit buttercream-gold Full Harvest Moon disc (warmest, brightest focal point!)
            float moonMask = smoothstep(px * 1.4, -px * 1.2, distM - rMoon);
            if (moonMask > 0.001) {
                float crater = vnoise2((sp - moonPos) * 24.0 + vec2(3.2, 1.8));
                float crater2 = vnoise2((sp - moonPos) * 52.0 + vec2(9.1, 4.4));
                float maria = smoothstep(0.38, 0.84, crater * 0.66 + crater2 * 0.34);
                // Warm buttercream-gold core (kept warm-amber so simultaneous contrast never looks cool-grey!)
                vec3 moonCore = vec3(1.00, 0.96, 0.76);
                vec3 moonMaria = vec3(0.98, 0.82, 0.50);
                vec3 moonCol = mix(moonCore, moonMaria, maria * 0.34);
                // Incandescent golden-white center glow + delicate recessed paper-aperture bevel at moon rim
                float centerLift = exp(-distM * 9.5) * 0.09;
                float rimBevel = exp(-abs(distM - rMoon) / (px * 2.4 + 0.0012)) * 0.16;
                moonCol += vec3(0.08, 0.07, 0.04) * (centerLift + rimBevel);
                col = mix(col, moonCol, moonMask);
            }
        } else {
            // Overlay Mode: glowing pierced harvest moon rim & concentric golden papercut halos!
            float ringM = exp(-abs(distM - rMoon) / (px * 2.0 + 0.0011));
            float ring1 = exp(-abs(distM - r1) / (px * 1.8 + 0.0010)) * (0.72 + 0.35 * drum);
            float ring2 = exp(-abs(distM - r2) / (px * 1.8 + 0.0010)) * (0.50 + 0.30 * drum);
            float ring3 = exp(-abs(distM - r3) / (px * 2.0 + 0.0011)) * (0.34 + 0.26 * drum);
            float innerGlow = smoothstep(rMoon, 0.0, distM) * exp(-(rMoon - distM) * 18.0) * 0.34;
            vec3 gold = vec3(1.00, 0.84, 0.42);
            col += vec3(1.00, 0.96, 0.76) * ringM * 1.15;
            col += vec3(1.00, 0.84, 0.44) * innerGlow;
            col += gold * (ring1 * 0.92 + ring2 * 0.68 + ring3 * 0.48);
        }
    }

    // Pierced Cutout 4-Point Diamond Stars & Pinholes in Upper Sky (twinkling on u_treble!)
    if (sp.y > 0.03 && distM > rMoon + 0.016) {
        float starFadeY = smoothstep(0.03, 0.20, sp.y);
        float moonClear = smoothstep(rMoon + 0.016, rMoon + 0.056, distM);

        // Layer A: Crisp 4-pointed pierced papercut diamond stars (O(1) single-cell grid)
        float freqA = 5.4;
        vec2 gA = skyWP * freqA;
        vec2 idA = floor(gA);
        vec2 fA = fract(gA);
        vec2 hA = hash22(idA + vec2(17.3, 9.1));
        float hA3 = hash12(idA * 2.13 + vec2(5.7, 3.3));
        if (hA3 > 0.42) {
            vec2 centerA = vec2(0.22, 0.22) + hA * 0.56;
            vec2 qA = (fA - centerA) / freqA;
            float rDistA = length(qA);
            float maxR = 0.034;
            if (rDistA < maxR) {
                float tw = 0.52 + 0.48 * sin(u_time * (2.2 + 2.8 * hA.x) + hA3 * 25.0);
                float trebBoost = 0.92 + (0.45 * treb + 0.30 * spHigh) * tw;
                float rStar = (0.0085 + 0.0090 * hA.y) * (0.84 + 0.26 * tw + 0.14 * treb);
                float dStar = sdStar4(qA, rStar, 0.21);
                float sMask = smoothstep(px * 1.25, -px * 0.55, dStar);
                float winFade = smoothstep(maxR, 0.0, rDistA);
                float sGlow = exp(-rDistA / (rStar * 0.95)) * winFade * 0.52 * trebBoost;
                vec3 starCol = vec3(1.00, 0.96, 0.78) * trebBoost;
                float env = starFadeY * moonClear;
                if (!isOverlay) {
                    col = mix(col, starCol, sMask * env * 0.98);
                    col += vec3(1.00, 0.82, 0.44) * sGlow * env * 0.55;
                } else {
                    col += starCol * (sMask * 1.10 + sGlow * 0.85) * env;
                }
            }
        }

        // Layer B: Delicate circular pinhole stars punched cleanly through the sky sheet
        float freqB = 10.2;
        vec2 gB = (skyWP + vec2(0.41, 0.27)) * freqB;
        vec2 idB = floor(gB);
        vec2 fB = fract(gB);
        vec2 hB = hash22(idB + vec2(41.7, 13.9));
        float hB3 = hash12(idB * 3.71 + vec2(11.1, 7.2));
        if (hB3 > 0.34) {
            vec2 centerB = vec2(0.20, 0.20) + hB * 0.60;
            vec2 qB = (fB - centerB) / freqB;
            float rDistB = length(qB);
            if (rDistB < 0.018) {
                float twB = 0.42 + 0.58 * sin(u_time * (3.0 + 3.4 * hB.y) + hB3 * 31.0);
                float rPin = (0.0020 + 0.0024 * hB.x) * (0.85 + 0.26 * twB);
                float pMask = smoothstep(px * 1.15, -px * 0.5, rDistB - rPin);
                float pGlow = exp(-rDistB / 0.0065) * smoothstep(0.018, 0.0, rDistB) * 0.34 * (0.7 + 0.6 * spAir * twB);
                float env = starFadeY * moonClear;
                vec3 pinCol = vec3(1.00, 0.94, 0.74) * (0.88 + 0.42 * treb * twB);
                if (!isOverlay) {
                    col = mix(col, pinCol, pMask * env * 0.94);
                    col += vec3(1.00, 0.80, 0.42) * pGlow * env * 0.45;
                } else {
                    col += pinCol * (pMask * 1.00 + pGlow * 0.72) * env;
                }
            }
        }
    }

    // Translucent Gossamer Papercut Cloud Ribbons drifting across upper-mid sky (0.20x parallax)
    if (sp.y > 0.04 && sp.y < 0.38) {
        vec2 cWP = vec2(sp.x + scrollX * 0.20, sp.y);
        float cCellW = 0.96;
        float cid = floor(cWP.x / cCellW);
        float dCloud = 0.06;
        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            vec2 ch = hash21(id * 29.7 + 3.1);
            if (ch.x < 0.28) continue;
            float cx = (id + 0.25 + 0.50 * ch.y) * cCellW;
            float cy = 0.16 + 0.13 * hash11(id * 17.3 + 5.1);
            vec2 q = cWP - vec2(cx, cy);
            if (abs(q.x) > 0.32 || abs(q.y) > 0.09) continue;

            float puffs = length(q - vec2(0.0, 0.012)) - 0.042;
            puffs = min(puffs, length(q - vec2(-0.056, 0.002)) - 0.032);
            puffs = min(puffs, length(q - vec2( 0.060, 0.004)) - 0.034);
            puffs = min(puffs, length(q - vec2(-0.106, -0.008)) - 0.022);
            puffs = min(puffs, length(q - vec2( 0.112, -0.008)) - 0.023);
            puffs = min(puffs, sdEllipse(q - vec2(0.0, -0.011), vec2(0.148, 0.019)));
            float dc = max(puffs, -(q.y + 0.016));
            dCloud = min(dCloud, dc);
        }

        if (!isOverlay) {
            float cMask = smoothstep(px * 1.4, -px * 0.8, dCloud);
            float cSh = smoothstep(0.014, -0.002, dCloud - 0.004) * (1.0 - cMask);
            col *= (1.0 - cSh * 0.09);
            if (cMask > 0.001) {
                float moonProx = exp(-distM * 1.45);
                vec3 cloudPaper = mix(vec3(0.68, 0.35, 0.42), vec3(0.99, 0.78, 0.50), moonProx * 0.80 + 0.10);
                cloudPaper *= (1.0 + paperFiberGrain(cWP) * 0.055);
                float rim = smoothstep(-0.0032, 0.0, dCloud) * (0.45 + 0.55 * moonProx);
                cloudPaper += vec3(1.00, 0.90, 0.66) * rim * 0.24;
                col = mix(col, cloudPaper, cMask * 0.54);
            }
        } else {
            float cRim = exp(-abs(dCloud) / (px * 1.8 + 0.0010)) * 0.26;
            col += vec3(1.00, 0.80, 0.42) * cRim;
        }
    }

    return col;
}

// --- Plane 1: Far Distant Scalloped Hills & Fairytale Turret Spires (0.38x) ---

float farHillHeight(float wx) {
    float h = -0.015
        + 0.068 * sin(wx * 1.42 + 0.4)
        + 0.042 * cos(wx * 2.68 - 0.8)
        + 0.016 * sin(wx * 5.05 + 1.7);
    h += 0.006 * cos(wx * 8.4 + 0.6);
    return h;
}

// Fairytale castle turret spire cluster perched gracefully on a far hill crest
float sdFairySpire(vec2 q, float seed, out float winGlow) {
    winGlow = 0.0;
    float s = 0.88 + 0.22 * hash11(seed * 13.7);
    vec2 p = q / s;

    float d = sdBox(p - vec2(0.0, 0.058), vec2(0.015, 0.066));
    d = min(d, sdBox(p - vec2(0.0, 0.120), vec2(0.020, 0.007)));
    d = min(d, sdTriIso(p - vec2(0.0, 0.125), 0.024, 0.074));
    d = min(d, sdSegment(p, vec2(0.0, 0.195), vec2(0.0, 0.215)) - 0.0016);
    d = min(d, sdTriIso(vec2(p.y - 0.207, p.x - 0.001), 0.0052, 0.017));

    float lx = -0.036;
    d = min(d, sdBox(p - vec2(lx, 0.038), vec2(0.011, 0.046)));
    d = min(d, sdBox(p - vec2(lx, 0.082), vec2(0.015, 0.0055)));
    d = min(d, sdTriIso(p - vec2(lx, 0.086), 0.018, 0.048));
    d = min(d, sdBox(p - vec2(-0.018, 0.032), vec2(0.020, 0.032)));

    float rx = 0.038;
    float rH = 0.046 + 0.012 * hash11(seed * 29.1);
    d = min(d, sdBox(p - vec2(rx, rH), vec2(0.011, rH + 0.008)));
    d = min(d, sdBox(p - vec2(rx, rH * 2.0 + 0.006), vec2(0.015, 0.0055)));
    d = min(d, sdTriIso(p - vec2(rx, rH * 2.0 + 0.010), 0.018, 0.052));
    d = min(d, sdBox(p - vec2(0.020, 0.030), vec2(0.020, 0.030)));

    float w1 = sdSegment(p, vec2(0.0, 0.092), vec2(0.0, 0.103)) - 0.0038;
    float w2 = sdSegment(p, vec2(0.0, 0.058), vec2(0.0, 0.066)) - 0.0032;
    float w3 = sdSegment(p, vec2(lx, 0.062), vec2(lx, 0.069)) - 0.0028;
    float w4 = sdSegment(p, vec2(rx, rH * 1.52), vec2(rx, rH * 1.52 + 0.007)) - 0.0028;
    float dWin = min(min(w1, w2), min(w3, w4));

    if (dWin < 0.014) {
        winGlow = smoothstep(0.004, -0.001, dWin) * 0.95 + exp(-max(0.0, dWin) * 130.0) * 0.40;
    }

    d = max(d, -dWin);
    return d * s;
}

float evalPlane1Far(vec2 p1WP, out float farWinGlow) {
    farWinGlow = 0.0;
    float h = farHillHeight(p1WP.x);
    float d = p1WP.y - h;

    float spireChunk = 1.18;
    float cid = floor(p1WP.x / spireChunk);
    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        float sh = hash11(id * 37.3 + 4.9);
        float sx = (id + 0.28 + 0.44 * sh) * spireChunk;
        float sy = farHillHeight(sx) - 0.012;
        vec2 q = p1WP - vec2(sx, sy);
        if (abs(q.x) < 0.11 && q.y > -0.03 && q.y < 0.27) {
            float wg = 0.0;
            float dSp = sdFairySpire(q, id + 2.0, wg);
            d = min(d, dSp);
            farWinGlow = max(farWinGlow, wg);
        }
    }

    // Soft clustered miniature distant woodland tree-copses nestled on hill shoulders
    if (d > -0.03 && d < 0.068) {
        float cFreq = 4.2;
        float cId = floor(p1WP.x * cFreq);
        for (int o = -1; o <= 1; o++) {
            float id = cId + float(o);
            vec2 th = hash21(id * 27.3 + 4.1);
            if (th.x < 0.35) continue;
            float tx = (id + 0.25 + 0.50 * th.y) / cFreq;
            float ty = farHillHeight(tx) - 0.006;
            vec2 q = p1WP - vec2(tx, ty);
            if (abs(q.x) > 0.075 || q.y < -0.015 || q.y > 0.055) continue;
            float r0 = 0.018 + 0.012 * th.x;
            float dt = length(q - vec2(0.0, r0 * 0.62)) - r0;
            dt = smin(dt, length(q - vec2(-r0 * 0.95, r0 * 0.38)) - r0 * 0.72, 0.006);
            dt = smin(dt, length(q - vec2( r0 * 0.98, r0 * 0.42)) - r0 * 0.76, 0.006);
            d = smin(d, dt, 0.008);
        }
    }

    return d;
}

// --- Plane 2: Lush Misty Conifer Ridges (0.62x) ---

float midRidgeHeight(float wx) {
    return -0.115
        + 0.052 * sin(wx * 1.85 + 1.6)
        + 0.028 * cos(wx * 3.40 + 0.5)
        + 0.012 * sin(wx * 6.30 - 1.2);
}

float sdPapercutConifer(vec2 q, float h, float w) {
    float d = sdTriIso(q - vec2(0.0, h * 0.66), w * 0.42, h * 0.36);
    d = min(d, sdTriIso(q - vec2(0.0, h * 0.44), w * 0.66, h * 0.36));
    d = min(d, sdTriIso(q - vec2(0.0, h * 0.22), w * 0.86, h * 0.35));
    d = min(d, sdTriIso(q - vec2(0.0, h * 0.00), w * 1.02, h * 0.34));
    d = min(d, sdBox(q - vec2(0.0, 0.0), vec2(w * 0.13, h * 0.12)));
    return d;
}

float evalPlane2Conifers(vec2 p2WP) {
    float h = midRidgeHeight(p2WP.x);
    float d = p2WP.y - h;

    if (p2WP.y > h - 0.045 && p2WP.y < h + 0.20) {
        float cFreq = 16.5;
        float cid = floor(p2WP.x * cFreq);
        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            vec2 ch = hash21(id * 23.17 + 7.4);
            float groveEnv = 0.5 + 0.5 * sin(id * 0.34 + 0.8);
            if (ch.x < 0.22 - 0.14 * groveEnv) continue;
            float tx = (id + 0.18 + 0.64 * ch.y) / cFreq;
            float ty = midRidgeHeight(tx) - 0.010;
            vec2 q = p2WP - vec2(tx, ty);
            float treeH = (0.042 + 0.092 * pow(ch.x, 1.15)) * (0.72 + 0.42 * groveEnv);
            float treeW = treeH * (0.24 + 0.11 * hash11(id * 51.9 + 1.3));
            if (abs(q.x) < treeW + 0.025 && q.y > -0.02 && q.y < treeH + 0.025) {
                d = min(d, sdPapercutConifer(q, treeH, treeW));
            }
        }
    }

    return d;
}

// --- Plane 3: Midground Woodland Floor & 5 Storybook Cutout Vignettes (0.84x) ---

int midChunkArchetype(float cid) {
    float m = mod(cid, 5.0);
    if (m < 0.0) m += 5.0;
    return int(floor(m + 0.1));
}

float midGroundY(float wx, out float streamMask) {
    float base = -0.222
        + 0.022 * sin(wx * 1.95 + 0.3)
        + 0.012 * cos(wx * 3.85 - 0.9);

    streamMask = 0.0;
    float cid = floor(wx / PF_MID_CHUNK);
    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        if (midChunkArchetype(id) == 1) {
            float bx = (id + 0.50) * PF_MID_CHUNK;
            float dx = (wx - bx) / 0.195;
            if (abs(dx) < 1.50) {
                float dip = exp(-dx * dx * 2.05);
                base -= 0.098 * dip;
                streamMask = max(streamMask, smoothstep(0.12, 0.70, dip));
            }
        }
    }
    return base;
}

// Vignette 0: Cozy Glowing Lantern Cottage & Hollow-Tree Doorway
float sdVignetteCottage(vec2 q, float sway, float drum, out float warmGlow) {
    warmGlow = 0.0;

    float wallTap = 0.086 - q.y * 0.08;
    float dBody = max(abs(q.x) - max(wallTap, 0.052), abs(q.y - 0.056) - 0.062);

    vec2 rq = q - vec2(0.0, 0.104);
    float roofY = clamp(rq.y / 0.130, 0.0, 1.0);
    float peakBend = 0.022 * roofY * roofY;
    float roofHalfW = mix(0.126, 0.003, pow(roofY, 0.74));
    float dRoof = max(abs(rq.x - peakBend) - roofHalfW, max(-rq.y, rq.y - 0.132));
    dRoof = smin(dRoof, sdSegment(q, vec2(-0.124, 0.104), vec2(0.122, 0.104)) - 0.009, 0.007);

    float dChim = sdBox(q - vec2(-0.056, 0.174), vec2(0.013, 0.036));
    dChim = min(dChim, sdBox(q - vec2(-0.056, 0.210), vec2(0.018, 0.0055)));
    float dSmoke = length(q - vec2(-0.050 + sway * 0.8, 0.236)) - 0.010;
    dSmoke = smin(dSmoke, length(q - vec2(-0.034 + sway * 1.3, 0.258)) - 0.013, 0.006);
    dSmoke = min(dSmoke, length(q - vec2(-0.016 + sway * 1.7, 0.282)) - 0.009);

    // Hollow-tree gnarled arch limb embracing the right side of the cottage
    float dTree = sdBezierTaper(q, vec2(0.092, -0.015), vec2(0.140, 0.085), vec2(0.072, 0.218), 0.030, 0.009);
    dTree = smin(dTree, sdBezierTaper(q, vec2(0.120, 0.118), vec2(0.176, 0.155), vec2(0.215, 0.188), 0.015, 0.005), 0.010);
    float dCan = sdEllipse(q - vec2(0.128, 0.228), vec2(0.052, 0.036));
    dCan = smin(dCan, sdEllipse(q - vec2(0.182, 0.212), vec2(0.042, 0.030)), 0.012);
    dCan = smin(dCan, sdEllipse(q - vec2(0.078, 0.234), vec2(0.038, 0.028)), 0.012);
    dCan = smin(dCan, sdEllipse(q - vec2(0.216, 0.184), vec2(0.030, 0.022)), 0.010);
    dCan = smin(dCan, sdEllipse(q - vec2(0.146, 0.256), vec2(0.036, 0.024)), 0.010);
    // Crisp Euclidean leaf filigree cutout inside tree crown
    float cHole = sdLeaf(q, vec2(0.132, 0.226), normalize(vec2(0.55, 0.84)), 0.015, 0.0058);
    dCan = max(dCan, -cHole);

    // Ornate wrought-iron lantern signpost beside left doorway
    float dPost = sdBezierTaper(q, vec2(-0.146, -0.012), vec2(-0.150, 0.056), vec2(-0.144, 0.108), 0.0055, 0.0038);
    dPost = min(dPost, sdBezierTaper(q, vec2(-0.144, 0.104), vec2(-0.128, 0.114), vec2(-0.112, 0.100), 0.0038, 0.0026));
    vec2 lantPos = vec2(-0.112 + sway * 0.55, 0.080);
    dPost = min(dPost, sdSegment(q, vec2(-0.112, 0.100), lantPos + vec2(0.0, 0.011)) - 0.0014);

    float d = min(smin(dBody, dRoof, 0.007), dChim);
    d = smin(d, dTree, 0.014);
    d = min(d, dCan);
    d = min(d, dPost);
    d = min(d, dSmoke);

    // Pierced Glowing Arched Doorway + Attic Round Window + Side Pane Window
    float dDoor = sdSegment(q, vec2(0.004, 0.004), vec2(0.004, 0.044)) - 0.022;
    dDoor = max(dDoor, -(q.y + 0.002));
    float dDoorFrame = min(abs(q.x - 0.004) - 0.0022, abs(q.y - 0.036) - 0.0020);
    float dDoorHole = max(dDoor, -dDoorFrame);

    float dSideWin = sdBox(q - vec2(-0.047, 0.054), vec2(0.014, 0.015)) - 0.002;
    float dSideMunt = min(abs(q.x + 0.047) - 0.0020, abs(q.y - 0.054) - 0.0020);
    float dSideHole = max(dSideWin, -dSideMunt);

    float dAttic = length(q - vec2(0.004, 0.146)) - 0.013;
    float dAtticCross = min(abs(q.x - 0.004) - 0.0018, abs(q.y - 0.146) - 0.0018);
    float dAtticHole = max(dAttic, -dAtticCross);

    float dHoles = min(dDoorHole, min(dSideHole, dAtticHole));

    float dLantCap = sdTriIso(q - (lantPos + vec2(0.0, 0.010)), 0.012, 0.008);
    float dLantBase = sdBox(q - (lantPos - vec2(0.0, 0.011)), vec2(0.007, 0.0022));
    d = min(d, min(dLantCap, dLantBase));

    float pulse = 0.88 + 0.18 * drum;
    float doorG  = smoothstep(0.005, -0.002, dDoor) * 1.15 + exp(-max(0.0, dDoor) * 38.0) * 0.38;
    float sideG  = smoothstep(0.004, -0.002, dSideWin) * 1.05 + exp(-max(0.0, dSideWin) * 44.0) * 0.32;
    float atticG = smoothstep(0.004, -0.002, dAttic) * 1.05 + exp(-max(0.0, dAttic) * 46.0) * 0.30;
    float dLantBody = sdEllipse(q - lantPos, vec2(0.0085, 0.011));
    float lantG  = smoothstep(0.003, -0.002, dLantBody) * 1.35 + exp(-length(q - lantPos) * 30.0) * 0.65;
    warmGlow = clamp((doorG + sideG + atticG + lantG) * pulse, 0.0, 1.5);

    d = max(d, -dHoles);
    return d;
}

// Vignette 1: Arched Stone Footbridge over Glowing Enchanted Stream + Graceful Weeping Willow
float sdVignetteBridge(vec2 q, float sway, float drum, out float warmGlow) {
    warmGlow = 0.0;

    float spanX = clamp(q.x / 0.22, -1.0, 1.0);
    float deckTopY = 0.056 + 0.068 * cos(spanX * PF_PI * 0.5);
    float archUnderY = -0.022 + 0.110 * max(0.0, 1.0 - (q.x / 0.162) * (q.x / 0.162));

    float dDeck = max(q.y - deckTopY, archUnderY - q.y);
    dDeck = max(dDeck, abs(q.x) - 0.225);
    // Smooth gently sloping stone abutments blending seamlessly into the mossy riverbanks!
    float dAbutL = sdEllipse(q - vec2(-0.202, 0.012), vec2(0.062, 0.064));
    float dAbutR = sdEllipse(q - vec2( 0.202, 0.012), vec2(0.062, 0.064));
    float dArch = smin(dDeck, min(dAbutL, dAbutR), 0.018);

    // Clean smooth semicircular tunnel arch opening over the glowing stream!
    float dTunnel = sdEllipse(q - vec2(0.0, -0.028), vec2(0.142, 0.112));
    dArch = max(dArch, -dTunnel);

    // Curved upper parapet handrail & evenly spaced cutout balusters
    float railY = deckTopY + 0.035;
    float dRail = max(abs(q.y - railY) - 0.0052, abs(q.x) - 0.188);
    float dMidRail = max(abs(q.y - (deckTopY + 0.017)) - 0.0030, abs(q.x) - 0.184);

    float balStep = 0.052;
    float bx = clamp(round(q.x / balStep) * balStep, -0.156, 0.156);
    float bTop = 0.056 + 0.068 * cos(clamp(bx / 0.22, -1.0, 1.0) * PF_PI * 0.5) + 0.035;
    float dBal = sdSegment(q, vec2(bx, bTop - 0.044), vec2(bx, bTop)) - 0.0038;

    // Twin carved stone bridge-end lantern bollards
    float postY = 0.056 + 0.068 * cos((0.182 / 0.22) * PF_PI * 0.5);
    vec2 lpL = vec2(-0.182, postY + 0.075);
    vec2 lpR = vec2( 0.182, postY + 0.075);
    float dPostL = sdSegment(q, vec2(-0.182, postY - 0.010), lpL - vec2(0.0, 0.010)) - 0.0062;
    float dPostR = sdSegment(q, vec2( 0.182, postY - 0.010), lpR - vec2(0.0, 0.010)) - 0.0062;
    float dCapL = sdTriIso(q - (lpL + vec2(0.0, 0.007)), 0.013, 0.011);
    float dCapR = sdTriIso(q - (lpR + vec2(0.0, 0.007)), 0.013, 0.011);

    // Graceful sweeping weeping willow arching from right bank over the glowing stream!
    float dWillow = sdBezierTaper(q, vec2(0.258, -0.018), vec2(0.278, 0.112), vec2(0.222, 0.228), 0.022, 0.007);
    dWillow = smin(dWillow, sdBezierTaper(q, vec2(0.262, 0.160), vec2(0.214, 0.224), vec2(0.146, 0.214), 0.011, 0.0035), 0.009);
    dWillow = smin(dWillow, sdBezierTaper(q, vec2(0.246, 0.184), vec2(0.286, 0.226), vec2(0.324, 0.204), 0.009, 0.0030), 0.008);

    float dWCan = sdEllipse(q - vec2(0.226, 0.236), vec2(0.056, 0.028));
    dWCan = smin(dWCan, sdEllipse(q - vec2(0.170, 0.220), vec2(0.044, 0.023)), 0.010);
    dWCan = smin(dWCan, sdEllipse(q - vec2(0.286, 0.220), vec2(0.044, 0.022)), 0.010);
    dWCan = smin(dWCan, sdEllipse(q - vec2(0.236, 0.256), vec2(0.038, 0.020)), 0.008);
    dWillow = smin(dWillow, dWCan, 0.008);

    // 5 lush curved weeping willow vine-fronds with graceful drooping botanical leaves
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float fx = 0.140 + fi * 0.045;
        float fy = 0.218 + 0.016 * sin(fi * 1.10);
        float fLen = 0.082 + 0.032 * sin(fi * 1.55 + 0.3);
        vec2 midP = vec2(fx - 0.016 + sway * 0.7, fy - fLen * 0.48);
        vec2 endP = vec2(fx - 0.026 + sway * 1.4, fy - fLen);
        dWillow = min(dWillow, sdBezierTaper(q, vec2(fx, fy), midP, endP, 0.0042, 0.0014));
        dWillow = min(dWillow, sdLeaf(q, midP + vec2(-0.006, -0.006), normalize(vec2(-0.30, -0.95)), 0.014, 0.0042));
        dWillow = min(dWillow, sdLeaf(q, mix(midP, endP, 0.72), normalize(vec2(-0.22, -0.97)), 0.012, 0.0036));
    }

    float d = min(dArch, min(dRail, min(dMidRail, dBal)));
    d = min(d, min(min(dPostL, dPostR), min(dCapL, dCapR)));
    d = min(d, dWillow);

    float gL = exp(-length(q - lpL) * 32.0) * 1.05 + smoothstep(0.010, 0.003, length(q - lpL)) * 1.05;
    float gR = exp(-length(q - lpR) * 32.0) * 1.05 + smoothstep(0.010, 0.003, length(q - lpR)) * 1.05;
    warmGlow = clamp((gL + gR) * (0.88 + 0.24 * drum), 0.0, 1.5);

    return d;
}

// Vignette 2: Ancient Gnarled Storybook Oak with Lacy Filigree Canopy, Perched Owls & Hanging Lantern
float sdVignetteOakOwls(vec2 q, float sway, float drum, float treb, out float warmGlow) {
    warmGlow = 0.0;

    float dTrunk = sdBezierTaper(q, vec2(-0.022, -0.025), vec2(-0.036, 0.082), vec2(-0.006, 0.192), 0.044, 0.024);
    dTrunk = smin(dTrunk, sdBezierTaper(q, vec2(-0.026, 0.022), vec2(-0.072, 0.002), vec2(-0.114, -0.022), 0.022, 0.007), 0.014);
    dTrunk = smin(dTrunk, sdBezierTaper(q, vec2( 0.004, 0.020), vec2( 0.054, 0.002), vec2( 0.098, -0.022), 0.020, 0.007), 0.014);

    float dBoughL  = sdBezierTaper(q, vec2(-0.022, 0.158), vec2(-0.104, 0.204), vec2(-0.204, 0.196), 0.020, 0.0055);
    float dBoughUL = sdBezierTaper(q, vec2(-0.014, 0.182), vec2(-0.076, 0.252), vec2(-0.142, 0.280), 0.017, 0.0055);
    float dBoughUR = sdBezierTaper(q, vec2( 0.002, 0.180), vec2( 0.066, 0.248), vec2( 0.132, 0.272), 0.017, 0.0055);
    float dPerch   = sdBezierTaper(q, vec2( 0.004, 0.138), vec2( 0.092, 0.156), vec2( 0.218, 0.148), 0.015, 0.0045);

    float d = smin(dTrunk, dBoughL, 0.013);
    d = smin(d, dBoughUL, 0.012);
    d = smin(d, dBoughUR, 0.012);
    d = smin(d, dPerch, 0.012);

    // Rich sculptural scalloped oak foliage crown (smooth organic clusters, ZERO zig-zag artifacts!)
    float dCan = sdEllipse(q - vec2(-0.010, 0.292), vec2(0.088, 0.056));
    dCan = smin(dCan, sdEllipse(q - vec2(-0.118, 0.276), vec2(0.074, 0.048)), 0.016);
    dCan = smin(dCan, sdEllipse(q - vec2( 0.104, 0.274), vec2(0.074, 0.046)), 0.016);
    dCan = smin(dCan, sdEllipse(q - vec2(-0.188, 0.232), vec2(0.056, 0.036)), 0.014);
    dCan = smin(dCan, sdEllipse(q - vec2( 0.176, 0.238), vec2(0.052, 0.034)), 0.014);
    dCan = smin(dCan, sdEllipse(q - vec2(-0.072, 0.338), vec2(0.054, 0.036)), 0.014);
    dCan = smin(dCan, sdEllipse(q - vec2( 0.056, 0.334), vec2(0.054, 0.036)), 0.014);
    dCan = smin(dCan, length(q - vec2(-0.008, 0.362)) - 0.038, 0.014);
    dCan = smin(dCan, length(q - vec2(-0.146, 0.312)) - 0.032, 0.012);
    dCan = smin(dCan, length(q - vec2( 0.132, 0.308)) - 0.030, 0.012);

    // Exact Euclidean botanical leaf & 4-point star filigree cutouts punched cleanly through the canopy!
    float lf1 = sdLeaf(q, vec2(-0.088, 0.282), normalize(vec2(-0.74, 0.67)), 0.021, 0.0078);
    float lf2 = sdLeaf(q, vec2( 0.058, 0.294), normalize(vec2( 0.72, 0.69)), 0.021, 0.0078);
    float lf3 = sdLeaf(q, vec2(-0.158, 0.238), normalize(vec2(-0.86, 0.51)), 0.017, 0.0064);
    float lf4 = sdLeaf(q, vec2( 0.138, 0.256), normalize(vec2( 0.84, 0.54)), 0.017, 0.0064);
    float lf5 = sdLeaf(q, vec2(-0.012, 0.332), normalize(vec2( 0.06, 0.99)), 0.019, 0.0070);
    float st1 = sdStar4(q - vec2(-0.024, 0.278), 0.012, 0.25);
    float st2 = sdStar4(q - vec2( 0.090, 0.264), 0.010, 0.25);
    float dFiligree = min(min(min(lf1, lf2), min(lf3, lf4)), min(lf5, min(st1, st2)));
    dCan = max(dCan, -dFiligree);

    d = min(d, dCan);

    // --- Two Horned Owls Perched Side-by-Side on the Clear Right Branch ---
    vec2 o1 = q - vec2(0.118, 0.156);
    float dOwl1 = sdEllipse(o1 - vec2(0.0, 0.022), vec2(0.017, 0.024));
    dOwl1 = smin(dOwl1, length(o1 - vec2(0.0, 0.045)) - 0.0135, 0.004);
    dOwl1 = min(dOwl1, sdTriIso(o1 - vec2(-0.0085, 0.053), 0.0052, 0.012));
    dOwl1 = min(dOwl1, sdTriIso(o1 - vec2( 0.0085, 0.053), 0.0052, 0.012));
    dOwl1 = min(dOwl1, sdTaperSeg(o1, vec2(-0.004, 0.004), vec2(-0.014, -0.021), 0.0075, 0.0028));

    vec2 o2 = (q - vec2(0.165, 0.153)) / 0.80;
    float dOwl2 = sdEllipse(o2 - vec2(0.0, 0.022), vec2(0.017, 0.024));
    dOwl2 = smin(dOwl2, length(o2 - vec2(0.0, 0.045)) - 0.0135, 0.004);
    dOwl2 = min(dOwl2, sdTriIso(o2 - vec2(-0.0085, 0.053), 0.0052, 0.012));
    dOwl2 = min(dOwl2, sdTriIso(o2 - vec2( 0.0085, 0.053), 0.0052, 0.012));
    dOwl2 = min(dOwl2, sdTaperSeg(o2, vec2(0.003, 0.004), vec2(0.012, -0.019), 0.0075, 0.0028));
    dOwl2 *= 0.80;

    float e1L = length(o1 - vec2(-0.0050, 0.046)) - 0.0023;
    float e1R = length(o1 - vec2( 0.0050, 0.046)) - 0.0023;
    float e2L = length((q - vec2(0.165, 0.153)) - vec2(-0.0040, 0.0365)) - 0.0019;
    float e2R = length((q - vec2(0.165, 0.153)) - vec2( 0.0040, 0.0365)) - 0.0019;
    float dEyes = min(min(e1L, e1R), min(e2L, e2R));

    float dOwls = max(min(dOwl1, dOwl2), -dEyes);
    d = min(d, dOwls);

    // Ornate Hanging Paper Lantern suspended by slender cord from left bough
    vec2 cordTop = vec2(-0.180, 0.194);
    vec2 lantP = vec2(-0.180 + sway * 0.9, 0.130);
    d = min(d, sdSegment(q, cordTop, lantP + vec2(0.0, 0.014)) - 0.0014);
    d = min(d, sdTriIso(q - (lantP + vec2(0.0, 0.012)), 0.013, 0.009));
    d = min(d, sdBox(q - (lantP - vec2(0.0, 0.014)), vec2(0.0075, 0.0022)));
    d = min(d, sdSegment(q, lantP - vec2(0.0, 0.015), lantP - vec2(-sway * 0.3, 0.028)) - 0.0015);

    float dLantBody = sdEllipse(q - lantP, vec2(0.010, 0.013));
    float lantGlow = smoothstep(0.003, -0.002, dLantBody) * 1.25
                   + exp(-length(q - lantP) * 26.0) * 0.72 * (0.85 + 0.28 * drum);
    float eyeGlow = smoothstep(0.0026, -0.0008, dEyes) * 1.25 * (0.85 + 0.25 * treb);
    warmGlow = clamp(lantGlow + eyeGlow, 0.0, 1.5);

    return d;
}

// Vignette 3: Silhouetted Leaping Stag in an Enchanted Woodland Glade
float sdVignetteLeapingStag(vec2 q, float sway, float drum, out float warmGlow) {
    warmGlow = 0.0;

    float dLog = sdBezierTaper(q, vec2(-0.108, -0.016), vec2(-0.008, 0.024), vec2(0.108, -0.018), 0.019, 0.014);
    dLog = min(dLog, sdBezierTaper(q, vec2(-0.064, 0.008), vec2(-0.092, 0.036), vec2(-0.118 + sway * 0.4, 0.046), 0.006, 0.0018));

    // --- Graceful Leaping Forest Stag (mid-bound, antlers razor-sharp against golden sky!) ---
    vec2 s = (q - vec2(0.022, 0.118)) / 1.06;

    float dTorso = sdTaperSeg(s, vec2(-0.076, -0.004), vec2(0.048, 0.025), 0.022, 0.028);
    dTorso = smin(dTorso, length(s - vec2(-0.078, 0.004)) - 0.023, 0.011);
    dTorso = smin(dTorso, sdTaperSeg(s, vec2(-0.094, 0.015), vec2(-0.112, 0.026), 0.0065, 0.0022), 0.004);

    float dNeck = sdBezierTaper(s, vec2(0.044, 0.023), vec2(0.072, 0.058), vec2(0.082, 0.099), 0.022, 0.0108);
    float dHead = sdTaperSeg(s, vec2(0.079, 0.103), vec2(0.123, 0.093), 0.012, 0.0052);
    float dEar = sdTaperSeg(s, vec2(0.074, 0.109), vec2(0.056, 0.129), 0.0062, 0.0018);

    // Majestic branching antlers silhouetted crisply against the glowing golden sky
    float dAnt = sdBezierTaper(s, vec2(0.084, 0.111), vec2(0.090, 0.158), vec2(0.122, 0.196), 0.0036, 0.0014);
    dAnt = min(dAnt, sdBezierTaper(s, vec2(0.086, 0.127), vec2(0.104, 0.138), vec2(0.122, 0.150), 0.0026, 0.0011));
    dAnt = min(dAnt, sdBezierTaper(s, vec2(0.094, 0.155), vec2(0.112, 0.169), vec2(0.132, 0.175), 0.0024, 0.0011));
    dAnt = min(dAnt, sdBezierTaper(s, vec2(0.102, 0.172), vec2(0.094, 0.194), vec2(0.098, 0.210), 0.0022, 0.0010));
    dAnt = min(dAnt, sdBezierTaper(s, vec2(0.079, 0.111), vec2(0.068, 0.155), vec2(0.080, 0.194), 0.0030, 0.0013));
    dAnt = min(dAnt, sdBezierTaper(s, vec2(0.072, 0.149), vec2(0.056, 0.169), vec2(0.052, 0.186), 0.0022, 0.0010));

    float dFL1 = sdTaperSeg(s, vec2(0.048, 0.014), vec2(0.086, -0.024), 0.0105, 0.0052);
    dFL1 = smin(dFL1, sdTaperSeg(s, vec2(0.086, -0.024), vec2(0.058, -0.060), 0.0052, 0.0028), 0.003);
    float dFL2 = sdTaperSeg(s, vec2(0.036, 0.010), vec2(0.066, -0.032), 0.0095, 0.0048);
    dFL2 = smin(dFL2, sdTaperSeg(s, vec2(0.066, -0.032), vec2(0.042, -0.066), 0.0048, 0.0026), 0.003);

    float dHL1 = sdTaperSeg(s, vec2(-0.076, -0.002), vec2(-0.122, -0.034), 0.014, 0.0062);
    dHL1 = smin(dHL1, sdTaperSeg(s, vec2(-0.122, -0.034), vec2(-0.166, -0.084), 0.0062, 0.0030), 0.004);
    float dHL2 = sdTaperSeg(s, vec2(-0.068, -0.008), vec2(-0.104, -0.044), 0.0125, 0.0055);
    dHL2 = smin(dHL2, sdTaperSeg(s, vec2(-0.104, -0.044), vec2(-0.142, -0.090), 0.0055, 0.0028), 0.004);

    float dStag = smin(dTorso, dNeck, 0.010);
    dStag = smin(dStag, dHead, 0.005);
    dStag = min(dStag, dEar);
    dStag = min(dStag, dAnt);
    dStag = smin(dStag, min(dFL1, dFL2), 0.005);
    dStag = smin(dStag, min(dHL1, dHL2), 0.007);
    dStag *= 1.06;

    // Slender storybook woodland birch framing left side of glade
    float dBirch = sdBezierTaper(q, vec2(-0.268, -0.024), vec2(-0.278, 0.112), vec2(-0.244, 0.244), 0.016, 0.0055);
    dBirch = smin(dBirch, sdBezierTaper(q, vec2(-0.264, 0.155), vec2(-0.214, 0.194), vec2(-0.172, 0.210), 0.0085, 0.0028), 0.007);
    dBirch = smin(dBirch, sdBezierTaper(q, vec2(-0.268, 0.184), vec2(-0.305, 0.212), vec2(-0.332, 0.218), 0.0075, 0.0025), 0.007);
    float dBCan = sdEllipse(q - vec2(-0.240, 0.252), vec2(0.056, 0.032));
    dBCan = smin(dBCan, sdEllipse(q - vec2(-0.190, 0.226), vec2(0.042, 0.025)), 0.010);
    dBCan = smin(dBCan, sdEllipse(q - vec2(-0.296, 0.228), vec2(0.044, 0.026)), 0.010);
    dBCan = max(dBCan, -sdLeaf(q, vec2(-0.244, 0.248), normalize(vec2(0.7, 0.7)), 0.014, 0.0054));
    dBirch = min(dBirch, dBCan);

    // Enchanted star-mote floating cleanly ABOVE & AHEAD of the stag's antlers (never cluttering the tines!)
    vec2 motePos = vec2(0.168, 0.322);
    float dMote = sdStar4(q - motePos, 0.010 + 0.004 * drum, 0.22);
    warmGlow = (smoothstep(0.003, -0.001, dMote) * 0.95 + exp(-length(q - motePos) * 24.0) * 0.42) * (0.65 + 0.45 * drum);

    return min(min(dLog, dStag), dBirch);
}

// Single fairytale toadstool mushroom with pierced glowing spots & delicate arched gill glow
float sdFairyMushroom(vec2 p, float stemH, float capW, float capH, float lean, float pulse, inout float spotGlow) {
    vec2 top = vec2(lean, stemH);
    float dStem = sdBezierTaper(p, vec2(0.0, -0.014), vec2(lean * 0.35, stemH * 0.50), top, capW * 0.24, capW * 0.13);

    vec2 cq = p - top;
    float ang = -lean * 1.45;
    float ca = cos(ang), sa = sin(ang);
    cq = vec2(ca * cq.x - sa * cq.y, sa * cq.x + ca * cq.y);

    float dCap = sdEllipse(cq - vec2(0.0, capH * 0.16), vec2(capW, capH));
    float underCut = -(cq.y + 0.007 - 0.20 * capH * (1.0 - (cq.x / max(capW, 0.01)) * (cq.x / max(capW, 0.01))));
    dCap = max(dCap, underCut);

    // Pierced glowing spots punched cleanly through the mushroom dome!
    float s1 = length(cq - vec2(-capW * 0.42, capH * 0.34)) - capW * 0.125;
    float s2 = length(cq - vec2( capW * 0.06, capH * 0.60)) - capW * 0.145;
    float s3 = length(cq - vec2( capW * 0.45, capH * 0.30)) - capW * 0.115;
    float s4 = length(cq - vec2(-capW * 0.16, capH * 0.25)) - capW * 0.088;
    float dSpots = min(min(s1, s2), min(s3, s4));

    if (dSpots < 0.016) {
        spotGlow = max(spotGlow, (smoothstep(0.0035, -0.0018, dSpots) * 1.20 + exp(-max(0.0, dSpots) * 75.0) * 0.38) * pulse);
    }

    float gillDist = length((cq - vec2(0.0, -capH * 0.08)) * vec2(1.0 / max(capW * 0.85, 0.01), 1.0 / max(capH * 0.55, 0.01)));
    spotGlow = max(spotGlow, exp(-gillDist * 2.5) * 0.36 * pulse);

    dCap = max(dCap, -dSpots);
    return smin(dStem, dCap, 0.006);
}

// Vignette 4: Giant Fairy Mushroom Clearing with Glowing Arched Fairy Doorway & Fiddleheads
float sdVignetteMushrooms(vec2 q, float sway, float drum, float spHigh, out float warmGlow) {
    warmGlow = 0.0;
    float pulse = 0.86 + 0.24 * drum + 0.14 * spHigh;

    float d1 = sdFairyMushroom(q - vec2(-0.010, 0.0), 0.210, 0.106, 0.068,  0.014 + sway * 0.4, pulse, warmGlow);
    float d2 = sdFairyMushroom(q - vec2(-0.155, 0.0), 0.124, 0.066, 0.043, -0.020 + sway * 0.3, pulse, warmGlow);
    float d3 = sdFairyMushroom(q - vec2( 0.132, 0.0), 0.150, 0.074, 0.048,  0.024 + sway * 0.3, pulse, warmGlow);
    float d4 = sdFairyMushroom(q - vec2( 0.228, 0.0), 0.084, 0.044, 0.029,  0.015 + sway * 0.2, pulse, warmGlow);

    float d = min(min(d1, d2), min(d3, d4));

    // Tiny arched glowing fairy doorway with delicate crossbar muntin inside hero mushroom stem!
    float dFairyDoor = sdSegment(q, vec2(-0.009, 0.004), vec2(-0.009, 0.028)) - 0.013;
    dFairyDoor = max(dFairyDoor, -(q.y + 0.002));
    float dDoorBar = min(abs(q.x + 0.009) - 0.0018, abs(q.y - 0.022) - 0.0016);
    float dDoorHole = max(dFairyDoor, -dDoorBar);
    if (dFairyDoor < 0.020) {
        warmGlow = max(warmGlow, (smoothstep(0.0035, -0.0018, dFairyDoor) * 1.28 + exp(-max(0.0, dFairyDoor) * 48.0) * 0.48) * pulse);
    }
    d = max(d, -dDoorHole);

    // Graceful curling fiddlehead fern fronds flanking the toadstools
    float dFernL = sdBezierTaper(q, vec2(-0.228, -0.010), vec2(-0.260, 0.048), vec2(-0.236 + sway, 0.094), 0.0065, 0.0020);
    dFernL = min(dFernL, length(q - vec2(-0.230 + sway, 0.094)) - 0.0075);
    float dFernR = sdBezierTaper(q, vec2( 0.058, -0.008), vec2( 0.074, 0.042), vec2( 0.054 + sway, 0.076), 0.0055, 0.0018);
    dFernR = min(dFernR, length(q - vec2(0.049 + sway, 0.075)) - 0.0062);
    d = min(d, min(dFernL, dFernR));

    return d;
}

float evalPlane3Midground(
    vec2 p3WP,
    float bass,
    float drum,
    float treb,
    float spHigh,
    out float midGlow,
    out float streamGlow
) {
    midGlow = 0.0;
    streamGlow = 0.0;

    float sMask = 0.0;
    float gY = midGroundY(p3WP.x, sMask);
    float d = p3WP.y - gY;

    // Shimmering molten-gold enchanted stream directly beneath Archetype 1's arched bridge!
    if (sMask > 0.01 && p3WP.y > gY - 0.015 && p3WP.y < -0.210) {
        float waterSurf = -0.240 + 0.0035 * sin(p3WP.x * 28.0 + u_audioTime * 2.2);
        float inStream = smoothstep(waterSurf + 0.007, waterSurf - 0.009, p3WP.y) * sMask;
        float ripple = 0.62 + 0.38 * sin(p3WP.y * 230.0 + p3WP.x * 18.0 - u_audioTime * 3.0);
        float shimmer = 0.84 + 0.16 * cos(p3WP.x * 46.0 + u_time * 1.9);
        streamGlow = inStream * ripple * shimmer * (0.94 + 0.24 * treb);
    }

    float cid = floor(p3WP.x / PF_MID_CHUNK);
    for (int o = -1; o <= 1; o++) {
        float id = cid + float(o);
        int arch = midChunkArchetype(id);
        float vx = (id + 0.50) * PF_MID_CHUNK;

        if (abs(p3WP.x - vx) > 0.38) continue;

        float dummySM;
        float vy = (arch == 1) ? (-0.238) : (midGroundY(vx, dummySM) - 0.006);
        vec2 q = p3WP - vec2(vx, vy);

        if (q.y < -0.10 || q.y > 0.44) continue;

        float sway = sin(u_time * 1.45 + id * 2.3) * 0.0075 * (1.0 + 0.9 * bass);
        float vg = 0.0;
        float dv = 0.08;

        if (arch == 0) {
            if (abs(q.x) < 0.29 && q.y < 0.33) {
                dv = sdVignetteCottage(q, sway, drum, vg);
            }
        } else if (arch == 1) {
            if (abs(q.x) < 0.37 && q.y < 0.33) {
                dv = sdVignetteBridge(q, sway, drum, vg);
            }
        } else if (arch == 2) {
            if (abs(q.x) < 0.30 && q.y < 0.42) {
                dv = sdVignetteOakOwls(q, sway, drum, treb, vg);
            }
        } else if (arch == 3) {
            if (abs(q.x) < 0.37 && q.y < 0.38) {
                dv = sdVignetteLeapingStag(q, sway, drum, vg);
            }
        } else {
            if (abs(q.x) < 0.31 && q.y < 0.34) {
                dv = sdVignetteMushrooms(q, sway, drum, spHigh, vg);
            }
        }

        d = min(d, dv);
        midGlow = max(midGlow, vg);
    }

    return d;
}

// --- Plane 4: Lush Botanical Ferns, Wildflowers & Lacy Proscenium Branches (1.00x) ---

float fgBankHeight(float wx) {
    return -0.376
        + 0.028 * sin(wx * 2.1 + 0.7)
        + 0.014 * cos(wx * 4.5 - 1.1);
}

// Exact-Euclidean botanical arching papercut fern frond (5 paired vesica pinnae + terminal leaflet!)
// Zero domain-repetition seams or shadow cutoff artifacts anywhere!
float sdBotanicalFern(vec2 q, float h, float lean, float sway) {
    float bend = lean + sway;
    vec2 p0 = vec2(0.0, -0.008);
    vec2 pc = vec2(bend * 0.35, h * 0.52);
    vec2 p2 = vec2(bend, h);
    float d = sdBezierTaper(q, p0, pc, p2, 0.0038, 0.0012);

    // 5 graceful pairs of symmetrical Euclidean vesica pinnae curving along the frond spine
    for (int i = 0; i < 5; i++) {
        float t = 0.20 + float(i) * 0.16;
        vec2 spP = mix(mix(p0, pc, t), mix(pc, p2, t), t);
        // Local frond tangent & right-hand normal
        vec2 tang = normalize(2.0 * (1.0 - t) * (pc - p0) + 2.0 * t * (p2 - pc));
        vec2 rgt = vec2(tang.y, -tang.x);
        // Mirror local X across the curved spine so 1 sdLeaf call draws both left & right leaflets!
        vec2 dq = q - spP;
        vec2 symP = vec2(abs(dot(dq, rgt)), dot(dq, tang));
        float env = sin(t * PF_PI * 0.94) * (1.0 - 0.18 * t);
        float pLen = h * 0.195 * env;
        float pWid = h * 0.056 * (0.75 + 0.25 * env);
        vec2 lDir = normalize(vec2(0.76, 0.65));
        d = min(d, sdLeaf(symP, lDir * (pLen * 0.92), lDir, pLen, pWid));
    }

    // Graceful pointed terminal leaflet crowning the fern tip
    vec2 tipDir = normalize(p2 - pc);
    d = min(d, sdLeaf(q, p2 + tipDir * (h * 0.06), tipDir, h * 0.095, h * 0.032));
    return d;
}

// Storybook wildflower stalk with plump 5-petal blossom & Euclidean vesica leaves
float sdWildflower(vec2 q, float h, float lean, float sway) {
    vec2 tip = vec2(lean + sway, h);
    float d = sdBezierTaper(q, vec2(0.0, -0.010), vec2(lean * 0.35 + sway * 0.35, h * 0.52), tip, 0.0032, 0.0016);
    vec2 fq = q - tip;
    float r = length(fq);
    if (r < 0.028) {
        float ang = atan(fq.y, fq.x);
        float flowerR = 0.0115 + 0.0055 * cos(ang * 5.0);
        d = min(d, r - flowerR);
    }
    vec2 midP = vec2(lean * 0.30 + sway * 0.30, h * 0.42);
    d = min(d, sdLeaf(q, midP + vec2(0.011, 0.006), normalize(vec2(0.82, 0.56)), 0.013, 0.0044));
    d = min(d, sdLeaf(q, midP + vec2(-0.011, -0.002), normalize(vec2(-0.84, 0.52)), 0.013, 0.0044));
    return d;
}

float sdGrassBlade(vec2 q, float h, float lean, float sway) {
    return sdBezierTaper(q, vec2(0.0, -0.008), vec2(lean * 0.4 + sway * 0.4, h * 0.55), vec2(lean + sway, h), 0.0042, 0.0009);
}

float evalPlane4Foreground(vec2 p4WP, vec2 sp, float bass, float drum, out float fgLantGlow) {
    fgLantGlow = 0.0;
    float d = 0.08;

    // 1. Lower Foreground Meadow Bank, Lush Botanical Ferns, Wildflowers & Grasses
    if (sp.y < -0.17) {
        float bankY = fgBankHeight(p4WP.x);
        d = min(d, p4WP.y - bankY);

        float fCell = 0.25;
        float cid = floor(p4WP.x / fCell);
        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            vec2 h = hash21(id * 31.7 + 5.3);
            float fx = (id + 0.24 + 0.52 * h.x) * fCell;
            float fy = fgBankHeight(fx) - 0.008;
            vec2 q = p4WP - vec2(fx, fy);
            if (abs(q.x) > 0.18 || q.y < -0.04 || q.y > 0.24) continue;

            float sway = sin(u_time * 1.75 + id * 1.9) * 0.012 * (1.0 + 1.15 * bass);
            if (h.y > 0.44) {
                float fh = 0.088 + 0.056 * h.x;
                float lean = (h.y > 0.72 ? 1.0 : -1.0) * (0.034 + 0.028 * h.x);
                d = min(d, sdBotanicalFern(q, fh, lean, sway));
                d = min(d, sdBotanicalFern(q - vec2(0.016, -0.004), fh * 0.68, -lean * 0.90, sway * 0.8));
            } else if (h.y > 0.18) {
                float wh = 0.095 + 0.050 * h.x;
                d = min(d, sdWildflower(q, wh, (h.x - 0.5) * 0.042, sway));
                d = min(d, sdWildflower(q - vec2(0.028, -0.004), wh * 0.76, 0.026, sway * 0.9));
                d = min(d, sdGrassBlade(q - vec2(-0.016, -0.004), wh * 0.62, -0.024, sway * 0.7));
            } else {
                float gh = 0.072 + 0.038 * h.x;
                d = min(d, sdGrassBlade(q, gh, -0.036, sway));
                d = min(d, sdGrassBlade(q - vec2(0.008, 0.0), gh * 0.88, 0.014, sway * 0.9));
                d = min(d, sdGrassBlade(q - vec2(0.016, 0.0), gh * 0.74, 0.042, sway * 0.8));
            }
        }
    }

    // 2. Lacy Botanical Proscenium Branches arching organically from above the viewport (NO hard straight top bar!)
    if (sp.y > 0.19) {
        float bChunk = 1.38;
        float cid = floor(p4WP.x / bChunk);
        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            float h1 = hash11(id * 43.1 + 2.7);
            float bx = (id + 0.22 + 0.56 * h1) * bChunk;
            vec2 q = p4WP - vec2(bx, 0.515);
            if (abs(q.x) > 0.44 || q.y < -0.32) continue;

            float sway = sin(u_time * 1.25 + id * 2.6) * 0.009 * (1.0 + 0.95 * bass);
            float dir = (h1 > 0.5) ? 1.0 : -1.0;

            // Graceful curved storybook bough emerging cleanly from above the upper frame!
            float dBough = sdBezierTaper(
                q,
                vec2(0.0, 0.010),
                vec2(dir * 0.132, -0.058),
                vec2(dir * 0.292 + sway, -0.134),
                0.018, 0.0032
            );
            dBough = smin(dBough, sdBezierTaper(
                q,
                vec2(dir * 0.086, -0.038),
                vec2(dir * 0.180, -0.034),
                vec2(dir * 0.262 + sway * 0.7, -0.076),
                0.0095, 0.0022
            ), 0.006);
            dBough = smin(dBough, sdBezierTaper(
                q,
                vec2(0.0, 0.006),
                vec2(-dir * 0.068, -0.036),
                vec2(-dir * 0.145 - sway * 0.4, -0.086),
                0.012, 0.0025
            ), 0.006);

            // Plump exact-Euclidean pointed vesica leaves fanned organically along the main bough!
            for (int k = 0; k < 5; k++) {
                float fk = float(k);
                float t = 0.22 + fk * 0.165;
                vec2 bp = mix(mix(vec2(0.0, 0.010), vec2(dir * 0.132, -0.058), t),
                              mix(vec2(dir * 0.132, -0.058), vec2(dir * 0.292 + sway, -0.134), t), t);
                vec2 lDir1 = normalize(vec2(dir * 0.68, -0.73));
                vec2 lDir2 = normalize(vec2(dir * 0.84, 0.54));
                float lSz = (0.024 - 0.0022 * fk);
                dBough = min(dBough, sdLeaf(q, bp + lDir1 * lSz * 0.82, lDir1, lSz, lSz * 0.38));
                dBough = min(dBough, sdLeaf(q, bp + lDir2 * lSz * 0.72, lDir2, lSz * 0.86, lSz * 0.35));
            }
            // Pair of graceful leaves on the counter-sprig
            vec2 cLeafP = vec2(-dir * 0.095, -0.056);
            dBough = min(dBough, sdLeaf(q, cLeafP + vec2(-dir * 0.014, -0.012), normalize(vec2(-dir * 0.72, -0.69)), 0.020, 0.0075));
            dBough = min(dBough, sdLeaf(q, cLeafP + vec2(-dir * 0.024, 0.006), normalize(vec2(-dir * 0.88, 0.48)), 0.018, 0.0068));

            // Delicate hanging ivy tendril with crisp Euclidean teardrop leaves
            float vx = dir * 0.162;
            float vLen = 0.102 + 0.024 * hash11(id * 19.3);
            dBough = min(dBough, sdBezierTaper(
                q,
                vec2(vx, -0.068),
                vec2(vx + sway * 0.6, -0.068 - vLen * 0.5),
                vec2(vx + sway * 1.3, -0.068 - vLen),
                0.0020, 0.0010
            ));
            for (int k = 1; k <= 3; k++) {
                float fk = float(k) / 3.4;
                vec2 lp = vec2(vx + sway * fk * 1.2, -0.068 - vLen * fk);
                float side = (k == 2) ? -1.0 : 1.0;
                dBough = min(dBough, sdLeaf(q, lp + vec2(side * 0.010, -0.006), normalize(vec2(side * 0.76, -0.65)), 0.012, 0.0048));
            }

            // Ornate glowing paper lantern suspended gently from selected branch tips!
            if (hash11(id * 67.3 + 1.1) > 0.36) {
                vec2 tipP = vec2(dir * 0.258 + sway, -0.120);
                vec2 lantP = tipP + vec2(sway * 0.5, -0.052);
                dBough = min(dBough, sdSegment(q, tipP, lantP + vec2(0.0, 0.015)) - 0.0013);
                dBough = min(dBough, sdTriIso(q - (lantP + vec2(0.0, 0.013)), 0.013, 0.009));
                dBough = min(dBough, sdBox(q - (lantP - vec2(0.0, 0.014)), vec2(0.008, 0.0022)));
                float dLB = sdEllipse(q - lantP, vec2(0.0105, 0.0135));
                float lg = smoothstep(0.003, -0.002, dLB) * 1.30
                         + exp(-length(q - lantP) * 24.0) * 0.72 * (0.85 + 0.30 * drum);
                fgLantGlow = max(fgLantGlow, lg);
            }

            d = min(d, dBough);
        }
    }

    return d;
}

// --- Plane 5: Closest Dramatic Proscenium Framing Silhouettes (1.18x) ---

float evalPlane5Closest(vec2 p5WP, vec2 sp, float bass) {
    float d = 0.08;
    if (sp.y < -0.25) {
        float floorY = -0.454 + 0.024 * sin(p5WP.x * 1.55 + 2.1) + 0.009 * cos(p5WP.x * 3.4);
        d = min(d, p5WP.y - floorY);

        float cW = 0.62;
        float cid = floor(p5WP.x / cW);
        for (int o = -1; o <= 1; o++) {
            float id = cid + float(o);
            vec2 h = hash21(id * 53.7 + 9.1);
            if (h.x < 0.40) continue;
            float fx = (id + 0.25 + 0.50 * h.y) * cW;
            float fy = -0.462;
            vec2 q = p5WP - vec2(fx, fy);
            if (abs(q.x) > 0.20 || q.y > 0.26) continue;

            float sway = sin(u_time * 1.95 + id * 2.5) * 0.018 * (1.0 + 1.2 * bass);
            float fh = 0.135 + 0.048 * h.x;
            float lean = (h.y - 0.5) * 0.18;
            d = min(d, sdBotanicalFern(q, fh, lean, sway));
        }
    }
    return d;
}

// --- Drifting Warm Glowing Paper Lanterns & Dancing Golden Fireflies (O(1) Grid!) ---

vec3 evalFloatingLanternLayer(vec2 p, float freq, float riseSpeed, float scale, float seed, float drum, float bass, float px) {
    vec2 wp = vec2(p.x, p.y - u_time * riseSpeed - u_audioTime * riseSpeed * 0.45);
    vec2 g = wp * freq;
    vec2 id = floor(g);
    vec2 f = fract(g);

    vec2 h = hash22(id + vec2(seed * 13.7, seed * 7.3));
    float h3 = hash12(id * 2.91 + vec2(seed * 5.1, 11.3));
    if (h3 < 0.76) return vec3(0.0);

    float driftX = 0.068 * sin(u_time * (0.72 + 0.50 * h.x) + h3 * 24.0) * (1.0 + 0.45 * bass);
    float driftY = 0.042 * cos(u_time * (0.62 + 0.42 * h.y) + h.x * 19.0);
    vec2 center = vec2(0.28 + 0.44 * h.x + driftX, 0.28 + 0.44 * h.y + driftY);
    vec2 q = (f - center) / freq;

    float rDist = length(q);
    float maxHalo = 0.088 * scale;
    if (rDist > maxHalo) return vec3(0.0);

    float winFade = smoothstep(maxHalo, maxHalo * 0.15, rDist);

    vec2 lq = q / scale;
    float wTap = mix(0.0085, 0.0132, clamp((lq.y + 0.016) / 0.032, 0.0, 1.0));
    float bulge = 1.0 + 0.14 * (1.0 - (lq.y / 0.017) * (lq.y / 0.017));
    float dBody = max(abs(lq.x) - wTap * bulge, abs(lq.y) - 0.0165) - 0.0032;
    float bodyMask = smoothstep(px * 1.25, -px * 0.6, dBody * scale);

    float pulse = 0.84 + 0.28 * drum + 0.12 * sin(u_time * 3.1 + h3 * 18.0);
    float candleCore = exp(-length((lq - vec2(0.0, -0.006)) * vec2(1.0, 0.85)) * 105.0);
    float domeShade = smoothstep(0.018, -0.012, lq.y);
    float ribShade = 0.88 + 0.12 * cos(lq.x * 420.0);
    float collarBand = smoothstep(0.0125, 0.0160, abs(lq.y));

    vec3 lanternPaper = mix(vec3(0.95, 0.42, 0.14), vec3(1.00, 0.78, 0.34), domeShade * 0.65 + 0.15);
    lanternPaper = mix(lanternPaper, vec3(1.00, 0.97, 0.80), clamp(candleCore * 0.95, 0.0, 1.0));
    lanternPaper *= ribShade * (1.0 - 0.48 * collarBand);

    float aura = exp(-rDist / (0.024 * scale)) * winFade * 0.52 * pulse;
    float outerBloom = exp(-rDist / (0.048 * scale)) * winFade * 0.18 * pulse;

    vec3 light = lanternPaper * bodyMask * (1.12 + 0.22 * drum);
    light += vec3(1.00, 0.62, 0.22) * aura + vec3(0.92, 0.40, 0.14) * outerBloom;
    return light;
}

vec3 evalFireflyLayer(vec2 p, float freq, float riseSpeed, float seed, float treb, float drum, float spSpec, float px) {
    vec2 wp = vec2(p.x, p.y - u_time * riseSpeed - u_audioTime * riseSpeed * 0.35);
    vec2 g = wp * freq;
    vec2 id = floor(g);
    vec2 f = fract(g);

    vec2 h = hash22(id + vec2(seed * 23.1, seed * 17.9));
    float h3 = hash12(id * 3.17 + vec2(seed * 9.7, 4.3));
    if (h3 < 0.52) return vec3(0.0);

    float ph = h3 * 31.4;
    float mx = 0.14 * sin(u_time * (1.35 + 1.2 * h.x) + ph);
    float my = 0.14 * cos(u_time * (1.15 + 1.1 * h.y) + ph * 1.3);
    vec2 center = vec2(0.24 + 0.52 * h.x + mx, 0.24 + 0.52 * h.y + my);
    vec2 q = (f - center) / freq;

    float d = length(q);
    float maxR = 0.036;
    if (d > maxR) return vec3(0.0);

    float winFade = smoothstep(maxR, 0.004, d);
    float twinkle = 0.36 + 0.64 * pow(0.5 + 0.5 * sin(u_time * (3.2 + 4.0 * h.x) + ph), 1.6);
    float energy = twinkle * (0.76 + 0.52 * treb + 0.34 * drum + 0.34 * spSpec);

    float rCore = 0.0018 + 0.0012 * h.y;
    float core = smoothstep(rCore + px, rCore * 0.25, d);
    float halo = exp(-d / (0.0080 + 0.0038 * treb)) * winFade * 0.64;

    vec3 coreCol = vec3(1.00, 0.99, 0.85);
    vec3 haloCol = mix(vec3(1.00, 0.72, 0.22), vec3(1.00, 0.88, 0.46), h.x);
    return (coreCol * core * 1.28 + haloCol * halo) * energy;
}

// =========================================================================
// MAIN SCENE RENDERER
// =========================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    vec2 sp = (fragCoord - 0.5 * res) / res.y;

    bool isOverlay = (u_blendMode != 0);

    // Musical reactivity (strictly constant-indexed u_spectrum!)
    float bass = clamp(u_bass, 0.0, 1.2);
    float mid  = clamp(u_mid, 0.0, 1.2);
    float treb = clamp(u_treble, 0.0, 1.2);
    float drum = clamp(u_drum, 0.0, 1.2);
    float spLow  = u_spectrum[2];
    float spMid  = u_spectrum[8];
    float spHigh = u_spectrum[14];
    float spAir  = u_spectrum[20];

    // Smooth dreamlike left-to-right multi-plane parallax scroll
    float scrollX = u_time * 0.06 + u_audioTime * 0.04;

    // Harvest moon glides serenely across upper sky at 0.10x parallax, wrapping seamlessly
    float moonX = mod(0.28 - scrollX * 0.10 + 1.35, 2.70) - 1.35;
    vec2 moonPos = vec2(moonX, 0.268);

    // -----------------------------------------------------------------
    // PLANE 0: BACKLIT SKY SHEET, HARVEST MOON, HALOS & PIERCED STARS
    // -----------------------------------------------------------------
    vec3 col = evalSkySheet(sp, scrollX, moonPos, bass, mid, treb, drum, spLow, spMid, spHigh, spAir, px, isOverlay);
    vec3 overlayCol = isOverlay ? col : vec3(0.0);

    // -----------------------------------------------------------------
    // PLANE 1: FAR SCALLOPED HILLS & FAIRYTALE TURRET SPIRES (0.38x)
    // -----------------------------------------------------------------
    vec2 p1WP = vec2(sp.x + scrollX * 0.38 + 0.18, sp.y);
    float farWinGlow = 0.0;
    float d1 = (sp.y < 0.32) ? evalPlane1Far(p1WP, farWinGlow) : 0.065;

    compositeCardstockPlane(
        col, overlayCol, d1, p1WP, sp, moonPos,
        vec3(0.75, 0.36, 0.39),   // Warm backlit rose-amber cardstock near moon
        vec3(0.42, 0.19, 0.35),   // Dusty twilight plum away from moon
        vec3(1.00, 0.80, 0.46),   // Delicate peach-gold rim bevel
        0.0070, 0.016, 0.42,
        0.42 + 0.12 * mid, 0.34,
        px, isOverlay
    );
    if (farWinGlow > 0.001) {
        vec3 winCol = vec3(1.00, 0.88, 0.48) * farWinGlow * (0.85 + 0.25 * drum);
        if (!isOverlay) col = max(col, winCol);
        else overlayCol = max(overlayCol, winCol * 1.15);
    }

    // Backlit glowing warm-apricot mist trapped between Plane 1 & Plane 2
    if (!isOverlay && sp.y > -0.24 && sp.y < 0.18) {
        float mistBand = exp(-pow((sp.y + 0.060) / 0.095, 2.0));
        float mTex = vnoise2(vec2(p1WP.x * 2.4 - u_audioTime * 0.025, sp.y * 8.5));
        float mistAlpha = mistBand * (0.35 + 0.65 * mTex) * (0.26 + 0.14 * mid + 0.08 * spMid);
        col = mix(col, vec3(1.00, 0.74, 0.40), mistAlpha);
    }

    // -----------------------------------------------------------------
    // PLANE 2: LUSH MISTY CONIFER RIDGES (0.62x)
    // -----------------------------------------------------------------
    vec2 p2WP = vec2(sp.x + scrollX * 0.62 + 0.24, sp.y);
    float d2 = (sp.y < 0.22) ? evalPlane2Conifers(p2WP) : 0.065;

    compositeCardstockPlane(
        col, overlayCol, d2, p2WP, sp, moonPos,
        vec3(0.43, 0.19, 0.38),   // Rich sunlit mulberry-plum cardstock
        vec3(0.21, 0.10, 0.28),   // Deep twilight violet cardstock
        vec3(1.00, 0.74, 0.40),   // Luminous amber rim bevel
        0.0090, 0.018, 0.54,
        0.52 + 0.14 * mid, 0.30,
        px, isOverlay
    );

    // Warm valley light haze glowing directly behind Plane 3's storybook landmarks
    if (!isOverlay && sp.y > -0.34 && sp.y < 0.06) {
        float lowMist = exp(-pow((sp.y + 0.172) / 0.090, 2.0));
        float lmTex = vnoise2(vec2(p2WP.x * 3.1 - u_audioTime * 0.032, sp.y * 10.0));
        col = mix(col, vec3(1.00, 0.72, 0.38), lowMist * (0.40 + 0.60 * lmTex) * (0.24 + 0.12 * bass));
    }

    // -----------------------------------------------------------------
    // PLANE 3: MIDGROUND STORYBOOK WOODLAND LANDMARKS (0.84x)
    // -----------------------------------------------------------------
    vec2 p3WP = vec2(sp.x + scrollX * 0.84 + 0.84, sp.y);
    float midGlow = 0.0;
    float streamGlow = 0.0;
    float d3 = (sp.y < 0.36)
        ? evalPlane3Midground(p3WP, bass, drum, treb, spHigh, midGlow, streamGlow)
        : 0.065;

    if (streamGlow > 0.001) {
        vec3 streamCol = mix(vec3(1.00, 0.58, 0.18), vec3(1.00, 0.94, 0.66), clamp(streamGlow * 0.86, 0.0, 1.0));
        if (!isOverlay) {
            col = mix(col, streamCol, clamp(streamGlow * 0.94, 0.0, 0.97));
        } else {
            overlayCol = max(overlayCol, streamCol * streamGlow * 0.98);
        }
    }

    if (midGlow > 0.001) {
        vec3 glowHue = mix(vec3(1.00, 0.58, 0.18), vec3(1.00, 0.94, 0.64), clamp(midGlow * 0.72, 0.0, 1.0));
        if (!isOverlay) {
            float openMask = smoothstep(-px * 1.5, px * 1.5, d3);
            col = mix(col, max(col, glowHue * 1.12), clamp(midGlow * openMask * 0.95, 0.0, 1.0));
        } else {
            overlayCol = max(overlayCol, glowHue * clamp(midGlow, 0.0, 1.25));
        }
    }

    compositeCardstockPlane(
        col, overlayCol, d3, p3WP, sp, moonPos,
        vec3(0.22, 0.105, 0.29),  // Deep velvety indigo-plum cardstock
        vec3(0.095, 0.052, 0.19), // Deep midnight-violet cardstock
        vec3(1.00, 0.75, 0.38),   // Crisp molten-gold cut-edge rim!
        0.0110, 0.021, 0.62,
        0.72 + 0.18 * drum, 0.26,
        px, isOverlay
    );

    if (midGlow > 0.02) {
        vec3 spillCol = vec3(1.00, 0.68, 0.24) * midGlow * 0.22;
        if (!isOverlay) col += spillCol;
        else overlayCol += spillCol * 0.60;
    }

    // Midground Floating Paper Lanterns & Fireflies (gliding BETWEEN Plane 3 and Plane 4!)
    vec3 midLanterns = evalFloatingLanternLayer(vec2(sp.x + scrollX * 0.92, sp.y), 2.75, 0.036, 0.76, 1.0, drum, bass, px);
    vec3 midFlies    = evalFireflyLayer(vec2(sp.x + scrollX * 0.90, sp.y), 5.6, 0.024, 2.0, treb, drum, spHigh, px);
    if (!isOverlay) {
        col += midLanterns * 0.84 + midFlies * 0.88;
    } else {
        overlayCol += midLanterns * 0.95 + midFlies * 0.95;
    }

    // -----------------------------------------------------------------
    // PLANE 4: FOREGROUND BOTANICAL FERNS, WILDFLOWERS & LACY BOUGHS (1.00x)
    // -----------------------------------------------------------------
    vec2 p4WP = vec2(sp.x + scrollX * 1.00 + 0.31, sp.y);
    float fgLantGlow = 0.0;
    float d4 = (sp.y < -0.16 || sp.y > 0.18)
        ? evalPlane4Foreground(p4WP, sp, bass, drum, fgLantGlow)
        : 0.065;

    compositeCardstockPlane(
        col, overlayCol, d4, p4WP, sp, moonPos,
        vec3(0.115, 0.058, 0.185),// Dark charcoal-plum foreground cardstock
        vec3(0.045, 0.025, 0.100),// Deep nocturnal violet-charcoal
        vec3(1.00, 0.70, 0.32),   // Warm copper-gold edge catchlight
        0.0125, 0.023, 0.68,
        0.74 + 0.18 * drum, 0.18,
        px, isOverlay
    );

    if (fgLantGlow > 0.001) {
        vec3 fgLCol = mix(vec3(1.00, 0.52, 0.16), vec3(1.00, 0.94, 0.68), clamp(fgLantGlow * 0.70, 0.0, 1.0));
        if (!isOverlay) col += fgLCol * fgLantGlow * 0.82;
        else overlayCol += fgLCol * fgLantGlow * 1.05;
    }

    // -----------------------------------------------------------------
    // PLANE 5: CLOSEST FRAMING SILHOUETTES & FOREGROUND FLOATING LIGHTS (1.18x)
    // -----------------------------------------------------------------
    vec2 p5WP = vec2(sp.x + scrollX * 1.18 + 0.62, sp.y);
    float d5 = (sp.y < -0.24) ? evalPlane5Closest(p5WP, sp, bass) : 0.065;

    compositeCardstockPlane(
        col, overlayCol, d5, p5WP, sp, moonPos,
        vec3(0.072, 0.036, 0.125),
        vec3(0.025, 0.014, 0.062),
        vec3(1.00, 0.66, 0.28),
        0.0135, 0.024, 0.72,
        0.64 + 0.16 * drum, 0.14,
        px, isOverlay
    );

    // Foreground Drifting Glowing Paper Lanterns & Dancing Golden Fireflies!
    vec3 fgLanterns = evalFloatingLanternLayer(vec2(sp.x + scrollX * 1.12, sp.y), 1.95, 0.048, 1.04, 4.0, drum, bass, px);
    vec3 fgFlies    = evalFireflyLayer(vec2(sp.x + scrollX * 1.14, sp.y), 4.2, 0.034, 7.0, treb, drum, spAir, px);

    if (!isOverlay) {
        col += fgLanterns * 0.90 + fgFlies * 1.02;
        col = col / (1.0 + col * 0.12);
        col = pow(clamp(col, 0.0, 1.0), vec3(0.97, 0.99, 1.02));
        return clamp(col, 0.0, 1.0);
    } else {
        overlayCol += fgLanterns * 1.05 + fgFlies * 1.12;
        return clamp(overlayCol, 0.0, 1.0);
    }
}
