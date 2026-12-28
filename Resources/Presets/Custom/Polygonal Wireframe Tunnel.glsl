// Polygonal Wireframe Tunnel
// High-speed 3D perspective flight down a 14-sided curving, twisting, widely swaying
// neon wireframe corridor with concentric rings, 14 longitudinal radial spokes,
// 32 racing light speed streaks, angular audio jaggedness, and white-to-violet-magenta depth grading.

const float TUN_PI  = 3.14159265359;
const float TUN_TAU = 6.28318530718;
const int   TUN_SIDES = 14;
const float TUN_SEG_ANG = 6.28318530718 / 14.0;

float tunHash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

// Constant-indexed 4-band spectrum blend (avoids dynamic u_spectrum[i] register spill inside ring loops on Apple GPUs)
float tunFastSpec(float u) {
    float s0 = u_spectrum[2];
    float s1 = u_spectrum[8];
    float s2 = u_spectrum[14];
    float s3 = u_spectrum[20];
    float x = clamp(u, 0.0, 1.0) * 3.0;
    if (x < 1.0) return mix(s0, s1, x);
    if (x < 2.0) return mix(s1, s2, x - 1.0);
    return mix(s2, s3, x - 2.0);
}

// Grand, wide, gracefully curving & swaying 3D tunnel centerline in world XY as a function of Z.
// Spatial wavelengths are tuned so the corridor sweeps boldly left/right and up/down in a clean
// perspective arc without doubling back over its own foreground walls!
vec2 tunCenter(float z) {
    float x = 7.4 * sin(z * 0.041) + 2.8 * cos(z * 0.069 + 0.8);
    float y = 4.6 * cos(z * 0.035 + 0.3) + 1.9 * sin(z * 0.062 - 0.6);
    return vec2(x, y);
}

// Gentle continuous helical twist along Z
float tunTwist(float z) {
    return 0.032 * z + 0.28 * sin(z * 0.052);
}

// Radial radius of vertex v (0..13) on ring ringIdx at depth z:
// Sharp angular audio-reactive jaggedness around the 14 corners, flowing cleanly along the spokes!
float tunVertexRadius(int ringIdx, int v, float z, float beatWave) {
    int vm = v % TUN_SIDES;
    if (vm < 0) vm += TUN_SIDES;

    float baseR = 2.24 + 0.16 * u_bass;

    // Map each of the 14 corners smoothly into the spectrum without dynamic array indexing
    float spec = tunFastSpec(float(vm) / 13.0);

    // Traveling beat-pulse wave & sharp angular harmonic teeth along the corridor
    float zWave1 = sin(z * 0.32 - beatWave * 4.2 + float(vm) * 0.85);
    float zWave2 = cos(z * 0.52 - beatWave * 2.9 - float(vm) * 1.45);
    float beatShock = pow(0.5 + 0.5 * sin(z * 0.40 - beatWave * 5.0), 3.0) * (0.38 + 0.62 * u_drum);

    // Crisp alternating star-tooth jaggedness + per-vertex angular spikes smoothly correlated in Z
    float parity = ((vm & 1) == 0) ? 1.0 : -1.0;
    float cellZ = floor(z * 0.22);
    float fracZ = smoothstep(0.0, 1.0, fract(z * 0.22));
    float vSpike0 = tunHash11(float(vm) * 17.31 + cellZ * 3.17) - 0.5;
    float vSpike1 = tunHash11(float(vm) * 17.31 + (cellZ + 1.0) * 3.17) - 0.5;
    float smoothJag = mix(vSpike0, vSpike1, fracZ);

    float audioDrive = 0.36 + 0.68 * u_bass + 0.80 * u_drum;
    float jag = 0.0;
    jag += parity * (0.20 + 0.30 * u_drum) * (0.55 + 0.78 * spec) * (0.55 + 0.45 * zWave1);
    jag += (spec - 0.50) * (0.48 + 0.32 * u_mid);
    jag += smoothJag * (0.40 * audioDrive) + zWave2 * (0.14 * beatShock);

    return max(1.38, baseR + jag);
}

// Exact distance from point p to 2D line segment [a, b]
float tunDistSegment(vec2 p, vec2 a, vec2 b, out float segT) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float denom = max(dot(ba, ba), 1e-8);
    segT = clamp(dot(pa, ba) / denom, 0.0, 1.0);
    return length(pa - ba * segT);
}

// Vivid depth-graded palette:
// Foreground: razor-sharp pure white -> Mid: soft glowing lavender & electric violet -> Far: radiant neon violet-magenta
vec3 tunDepthColor(float depthT, bool isOddRing, float beatFlash) {
    float t = pow(clamp(depthT, 0.0, 1.0), 0.68);
    vec3 cNear   = vec3(1.00, 0.99, 1.00); // Razor-sharp pure incandescent white
    vec3 cLav    = vec3(0.80, 0.62, 1.00); // Soft glowing lavender
    vec3 cViolet = vec3(0.56, 0.16, 1.00); // Electric violet
    vec3 cMag    = vec3(1.00, 0.10, 0.94); // Blazing neon violet-magenta

    vec3 col;
    if (t < 0.22) {
        col = mix(cNear, cLav, smoothstep(0.00, 0.22, t));
    } else if (t < 0.58) {
        col = mix(cLav, cViolet, smoothstep(0.22, 0.58, t));
    } else {
        col = mix(cViolet, cMag, smoothstep(0.58, 1.00, t));
    }

    // Subtle alternating odd/even ring tinting (cool icy-violet vs warm orchid-magenta)
    if (isOddRing) {
        col = mix(col, col * vec3(1.14, 0.84, 1.04) + vec3(0.11, 0.00, 0.08) * t, 0.55);
    } else {
        col = mix(col, col * vec3(0.90, 0.98, 1.16), 0.45);
    }

    // Beat pulse shimmer
    col = mix(col, vec3(1.0, 0.86, 1.0), beatFlash * 0.28 * (1.0 - 0.5 * t));
    return col;
}

// Project a 3D world point through right-handed camera basis into 2D screen coordinates
bool tunProject(vec3 worldP, vec3 camPos, vec3 camRight, vec3 camUp, vec3 camFwd, float focal, out vec2 projXY, out float camZ) {
    vec3 rel = worldP - camPos;
    camZ = dot(rel, camFwd);
    if (camZ <= 0.08) {
        projXY = vec2(0.0);
        return false;
    }
    float invZ = focal / camZ;
    projXY = vec2(dot(rel, camRight), dot(rel, camUp)) * invZ;
    return true;
}

// Compute 3D world position using precomputed ring center & twist (avoids redundant trig per vertex)
vec3 tunRingVertex3DFast(int ringIdx, int v, float z, vec2 ringCenter, float ringTwist, float beatWave) {
    int vm = v % TUN_SIDES;
    if (vm < 0) vm += TUN_SIDES;
    float ang = float(vm) * TUN_SEG_ANG + ringTwist;
    float r = tunVertexRadius(ringIdx, vm, z, beatWave);
    return vec3(ringCenter + vec2(cos(ang), sin(ang)) * r, z);
}

// Accumulate razor-sharp wireframe edge + chromatic neon glow halo into color buffer
void tunDrawWire(inout vec3 accum, vec2 uv, vec2 a, vec2 b, float width, vec3 col, float intensity, float glowAmt, float whiteMix) {
    float margin = width * 10.0 + 0.038;
    vec2 lo = min(a, b) - margin;
    vec2 hi = max(a, b) + margin;
    if (uv.x < lo.x || uv.x > hi.x || uv.y < lo.y || uv.y > hi.y) {
        return;
    }

    float segT;
    float d = tunDistSegment(uv, a, b, segT);

    // Smoothly window rational glow to exact zero before the AABB margin so zero faint glow-box seams appear
    float win = smoothstep(margin, margin * 0.25, d);
    float core = smoothstep(width * 1.72, width * 0.18, d);
    float g1 = d / max(width * 2.0, 1e-4);
    float g2 = d / max(width * 4.8, 1e-4);
    float innerGlow = (0.40 / (1.0 + g1 * g1)) * win;
    float outerGlow = (glowAmt / (1.0 + g2 * g2 * 1.5)) * win;

    vec3 wireCol = mix(col, vec3(1.0), core * whiteMix);
    accum += wireCol * (core * 1.18 + innerGlow) * intensity;
    accum += col * outerGlow * intensity;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution.xy) / u_resolution.y;
    float px = 1.0 / u_resolution.y;

    // Rapid forward camera flight along Z driven by u_time + u_audioTime
    float flyZ = u_time * 9.5 + u_audioTime * 6.8;
    float beatWave = u_audioTime * 1.65 + u_beatCount * 0.35;

    // Camera rides along the curved centerline and aims gracefully into the sweeping bend ahead
    vec3 camPos = vec3(tunCenter(flyZ), flyZ);
    vec2 lookCenter = tunCenter(flyZ + 7.4);
    vec3 camFwd = normalize(vec3(lookCenter - camPos.xy, 7.4));

    // Dynamic banking roll leaning smoothly into the wide turns (right-handed basis)
    vec2 cPrev = tunCenter(flyZ - 0.5);
    vec2 cNext = tunCenter(flyZ + 0.5);
    float bankAngle = clamp((cNext.x - cPrev.x) * -0.18, -0.25, 0.25) + 0.12 * sin(flyZ * 0.042);
    vec3 worldUp = vec3(sin(bankAngle), cos(bankAngle), 0.0);
    vec3 camRight = normalize(cross(worldUp, camFwd));
    vec3 camUp = cross(camFwd, camRight);

    // Exact screen-space projections of world +X and +Y axes for bulletproof sector lookup
    vec2 screenXAxis = vec2(camRight.x, camUp.x);
    vec2 screenYAxis = vec2(camRight.y, camUp.y);

    float focal = 1.04;
    vec3 accum = vec3(0.0);

    // Concentric 14-gon wireframe rings receding deep into the glowing curving vanishing core
    const float RING_STEP = 2.18;
    const int   NUM_RINGS = 22;
    float maxDepth = float(NUM_RINGS) * RING_STEP;
    int baseRing = int(floor(flyZ / RING_STEP)) + 1;

    // Blazing radiant neon violet-magenta vanishing core centered directly on the deep bend
    float farZ = flyZ + maxDepth * 0.98;
    vec2 farProj;
    float farCamZ;
    if (tunProject(vec3(tunCenter(farZ), farZ), camPos, camRight, camUp, camFwd, focal, farProj, farCamZ)) {
        float dCore = length(uv - farProj);
        float corePulse = 0.88 + 0.30 * u_bass + 0.30 * u_drum;
        float coreCut = smoothstep(0.42, 0.01, dCore);
        float hotHeart = exp(-dCore * 30.0) * 0.58 * corePulse;
        float neonMag  = exp(-dCore * 10.5) * 0.72 * corePulse;
        float deepVio  = exp(-dCore * 4.6)  * 0.34 * corePulse;
        accum += vec3(1.00, 0.48, 1.00) * hotHeart * coreCut;
        accum += vec3(0.96, 0.08, 1.00) * neonMag  * coreCut;
        accum += vec3(0.46, 0.04, 1.00) * deepVio  * coreCut;
    }

    // Render all 48 concentric 14-gon rings + their 14 longitudinal radial wireframe spokes
    for (int i = 0; i < NUM_RINGS; i++) {
        int rIdx = baseRing + i;
        float z0 = float(rIdx) * RING_STEP;
        float z1 = z0 + RING_STEP;
        float relZ0 = z0 - flyZ;
        if (relZ0 < 0.22) continue;

        vec2 ctr0 = tunCenter(z0);
        vec2 ctr1 = tunCenter(z1);
        vec2 cProj0, cProj1;
        float cz0, cz1;
        bool ok0 = tunProject(vec3(ctr0, z0), camPos, camRight, camUp, camFwd, focal, cProj0, cz0);
        bool ok1 = tunProject(vec3(ctr1, z1), camPos, camRight, camUp, camFwd, focal, cProj1, cz1);
        if (!ok0) continue;

        float depthT0 = clamp((cz0 - 0.35) / (maxDepth * 0.96), 0.0, 1.0);
        float depthT1 = clamp((cz1 - 0.35) / (maxDepth * 0.96), 0.0, 1.0);

        // Tight split radial reject: skip ring completely if pixel is outside both ring band and spoke bridge
        float approxR0 = 2.95 * focal / max(cz0, 0.18);
        float approxR1 = ok1 ? (2.95 * focal / max(cz1, 0.18)) : approxR0;
        float distC0 = length(uv - cProj0);
        float distMid = length(uv - 0.5 * (cProj0 + cProj1));
        float maxBand = max(approxR0, approxR1) * 1.18 + 0.045;
        float minBand = min(approxR0, approxR1) * 0.62 - 0.045;
        if (distC0 > maxBand && distMid > maxBand) continue;
        if (distC0 < minBand && distMid < minBand) continue;

        float tw0 = tunTwist(z0);
        // Exact world-aligned angular sector lookup
        vec2 relUV0 = uv - cProj0;
        float localX0 = dot(relUV0, screenXAxis);
        float localY0 = dot(relUV0, screenYAxis);
        float ang0 = atan(localY0, localX0) - tw0;
        int k0 = int(floor(ang0 / TUN_SEG_ANG));

        float ringPulse = pow(0.5 + 0.5 * sin(float(rIdx) * 0.50 - beatWave * 3.8), 4.0) * (0.35 + 0.65 * u_drum);
        bool isOdd = ((rIdx & 1) != 0);
        vec3 ringCol = tunDepthColor(depthT0, isOdd, ringPulse);

        float ringWidth = max(px * 1.02, (0.0040 / (0.55 + 0.13 * cz0)));
        float nearFade = smoothstep(0.22, 0.95, relZ0);
        float farAtten = mix(1.08, 0.24, pow(depthT0, 0.78)) * (1.0 + 0.36 * ringPulse);
        float glowAmt = mix(0.14, 0.44, pow(depthT0, 0.85));
        float whiteMix = mix(0.90, 0.08, smoothstep(0.04, 0.62, depthT0));

        // Project 3 vertices around sector (k0-1, k0, k0+1 -> covers exact sector edge + neighbor corner)
        vec2 vp0[3];
        bool vOk0[3];
        float vCz0[3];
        for (int s = 0; s < 3; s++) {
            vec3 w3 = tunRingVertex3DFast(rIdx, k0 - 1 + s, z0, ctr0, tw0, beatWave);
            vOk0[s] = tunProject(w3, camPos, camRight, camUp, camFwd, focal, vp0[s], vCz0[s]);
        }

        // Only evaluate ring wires if pixel is close to this ring's radius
        if (abs(distC0 - approxR0) < approxR0 * 0.34 + 0.045) {
            if (vOk0[0] && vOk0[1]) {
                tunDrawWire(accum, uv, vp0[0], vp0[1], ringWidth, ringCol, nearFade * farAtten, glowAmt, whiteMix);
            }
            if (vOk0[1] && vOk0[2]) {
                tunDrawWire(accum, uv, vp0[1], vp0[2], ringWidth, ringCol, nearFade * farAtten, glowAmt, whiteMix);
            }
        }

        // Reuse vp0[1] (k0) & vp0[2] (k0+1) to draw connecting longitudinal spokes (skip far core where spokes merge into glow)
        if (ok1 && i < 15) {
            float tw1 = tunTwist(z1);
            float depthMid = 0.5 * (depthT0 + depthT1);
            vec3 spokeCol = tunDepthColor(depthMid, false, ringPulse * 0.42);
            float spokeWidth = max(px * 0.82, ringWidth * 0.60);
            float spokeIntensity = nearFade * mix(0.74, 0.18, depthMid) * (1.0 + 0.25 * u_treble);
            float spokeWhite = mix(0.78, 0.06, smoothstep(0.04, 0.60, depthMid));

            for (int s = 1; s <= 2; s++) {
                if (!vOk0[s]) continue;
                int vIdx = k0 - 1 + s;
                vec2 spB;
                float sczB;
                if (tunProject(tunRingVertex3DFast(rIdx + 1, vIdx, z1, ctr1, tw1, beatWave), camPos, camRight, camUp, camFwd, focal, spB, sczB)) {
                    tunDrawWire(accum, uv, vp0[s], spB, spokeWidth, spokeCol, spokeIntensity, glowAmt * 0.72, spokeWhite);
                }
            }
        }
    }

    // 18 razor-crisp linear light speed streaks racing rapidly past the camera across all 14 walls
    const int NUM_STREAKS = 18;
    const float STREAK_SPAN = 32.0;
    float streakSpeed = 26.0 + 10.0 * u_bass + 8.0 * u_drum;

    for (int s = 0; s < NUM_STREAKS; s++) {
        float fs = float(s);
        float h1 = tunHash11(fs * 13.71 + 2.1);
        float h2 = tunHash11(fs * 29.17 + 7.3);
        float h3 = tunHash11(fs * 41.93 + 5.9);

        // Evenly stratified front-weighted depth distribution so 20+ crisp streaks always fly past
        float basePhase = fract((fs + 0.35 + 0.55 * h1) / float(NUM_STREAKS));
        float phase = fract(basePhase - (u_time * 0.42 + u_audioTime * 0.34) * (0.48 + 0.30 * h2) * (streakSpeed / 36.0));
        float relHead = 0.28 + pow(phase, 1.42) * STREAK_SPAN;
        float streakLen = (2.4 + 3.4 * h2) * (0.90 + 0.42 * u_bass + 0.35 * u_drum);
        float zHead = flyZ + relHead;
        float zTail = zHead + streakLen;

        // Distributed evenly 360 deg around all 14 dark wall panels between the longitudinal spokes
        float facetIdx = mod(fs * 3.0 + floor(h3 * 2.0), float(TUN_SIDES));
        float baseAng = (facetIdx + 0.5 + (h2 - 0.5) * 0.38) * TUN_SEG_ANG;
        float wallR = 1.54 + 0.38 * tunHash11(fs * 53.3 + 1.4);

        vec3 wHead = vec3(tunCenter(zHead) + vec2(cos(baseAng + tunTwist(zHead)), sin(baseAng + tunTwist(zHead))) * wallR, zHead);
        vec3 wTail = vec3(tunCenter(zTail) + vec2(cos(baseAng + tunTwist(zTail)), sin(baseAng + tunTwist(zTail))) * wallR, zTail);

        vec3 rHead = wHead - camPos;
        vec3 rTail = wTail - camPos;
        float czH = dot(rHead, camFwd);
        float czT = dot(rTail, camFwd);
        if (czT <= 0.16) continue;
        if (czH < 0.16) {
            float clipFrac = (0.16 - czH) / max(czT - czH, 1e-4);
            rHead = mix(rHead, rTail, clipFrac);
            czH = 0.16;
        }

        vec2 pH = vec2(dot(rHead, camRight), dot(rHead, camUp)) * (focal / czH);
        vec2 pT = vec2(dot(rTail, camRight), dot(rTail, camUp)) * (focal / czT);

        float sWidth = max(px * 0.92, 0.0026 / (0.48 + 0.095 * czH));
        float margin = sWidth * 8.0 + 0.024;
        vec2 lo = min(pH, pT) - margin;
        vec2 hi = max(pH, pT) + margin;
        if (uv.x < lo.x || uv.x > hi.x || uv.y < lo.y || uv.y > hi.y) continue;

        float segT;
        float d = tunDistSegment(uv, pH, pT, segT);

        // Sharp laser-bolt taper: crisp incandescent leading tip fading to electric lavender-magenta tail
        float headPinch = smoothstep(0.0, 0.05, segT);
        float tailFade = pow(1.0 - segT, 1.75);
        float taper = headPinch * tailFade;
        float wLocal = sWidth * (0.35 + 0.85 * (1.0 - segT));

        float depthFade = smoothstep(STREAK_SPAN + 2.0, 6.0, czH) * smoothstep(0.16, 0.55, czH);
        float dNorm = clamp(czH / STREAK_SPAN, 0.0, 1.0);

        vec3 sCol = mix(vec3(1.00, 0.99, 1.00), vec3(0.92, 0.24, 1.00), smoothstep(0.08, 0.70, dNorm));
        sCol = mix(vec3(1.00, 1.00, 1.00), sCol, segT * 0.85);

        float core = smoothstep(wLocal * 1.55, wLocal * 0.18, d) * (0.38 + 0.85 * taper);
        float glow = exp(-d / max(wLocal * 4.2, 1e-4)) * 0.44 * taper;
        float boost = (1.10 + 0.55 * u_treble) * depthFade;

        accum += mix(sCol, vec3(1.0), core * 0.78) * core * 1.42 * boost;
        accum += sCol * glow * boost;
    }

    // Hue-preserving highlight rolloff: keeps distant bend crisp radiant violet-magenta without pastel washout
    float luma = max(accum.r, max(accum.g, accum.b));
    vec3 col = accum;
    if (luma > 0.0001) {
        float mapped = 1.0 - exp(-luma * 1.15);
        vec3 chroma = accum / luma;
        float hotWhiten = smoothstep(2.1, 5.6, luma) * 0.46;
        col = mix(chroma, vec3(1.0), hotWhiten) * mapped;
    }

    // Pure pitch-black vec3(0.0) void cutoff for crisp standalone & Layer 2 Overlay rendering
    float peak = max(col.r, max(col.g, col.b));
    col *= smoothstep(0.004, 0.018, peak);
    return col;
}
