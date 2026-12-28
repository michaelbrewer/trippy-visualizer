// Fiber-Optic Cascade — Sweeping 3D waterfall of hundreds of curved glowing fiber-optic light ribbons
// Reacts to: u_bass & u_drum (luminous surge packets & overlapping bend radiance),
//            u_spectrum[24] (ribbon-band frequency lighting), u_treble (ice-white & neon magenta spark packets)

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float sampleSpec(float normIdx) {
    float c = clamp(normIdx, 0.0, 1.0) * 23.0;
    int i0 = int(floor(c));
    int i1 = min(i0 + 1, 23);
    float f = fract(c);
    f = f * f * (3.0 - 2.0 * f);
    return mix(u_spectrum[i0], u_spectrum[i1], f);
}

// Build orthonormal basis from a cylinder axis direction
void makeBasis(vec3 axis, out vec3 uAx, out vec3 vAx) {
    vec3 up = abs(axis.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    uAx = normalize(cross(up, axis));
    vAx = cross(axis, uAx);
}

// Saturation-preserving HDR neon tonemapper for razor-crisp electric blues, cyans, magentas & ice-white cores
vec3 tonemapFiber(vec3 c) {
    float peak = max(c.r, max(c.g, c.b));
    if (peak <= 0.0001) return vec3(0.0);
    float mapped = peak / (1.0 + peak * 0.42);
    vec3 scaled = c * (mapped / peak);
    float hot = smoothstep(2.2, 5.8, peak);
    return clamp(mix(scaled, vec3(mapped), hot * 0.48), 0.0, 1.0);
}

// Sparse, razor-crisp pinpoint starfield drifting subtly in the pitch-black negative space
vec3 renderStars(vec2 uv, float t, float treble, float px) {
    vec3 stars = vec3(0.0);
    for (int layer = 0; layer < 2; layer++) {
        float scale = (layer == 0) ? 20.0 : 36.0;
        vec2 drift = vec2(-0.010, -0.007) * t * (layer == 0 ? 1.0 : 0.65);
        vec2 g = (uv + drift) * scale;
        vec2 id = floor(g);
        vec2 f = fract(g) - 0.5;

        float rnd = hash21(id + float(layer) * 73.1);
        if (rnd > 0.935) {
            vec2 off = (vec2(hash21(id + 13.7), hash21(id + 41.2)) - 0.5) * 0.72;
            // Convert cell distance to actual screen units for pinpoint crispness
            float d = length(f - off) / scale;
            float rStar = max(mix(0.0007, 0.0016, hash21(id + 97.1)), 0.75 * px);
            float tw = 0.62 + 0.38 * sin(t * (1.6 + rnd * 3.2) + rnd * 55.0);
            float core = exp(-(d * d) / (rStar * rStar));
            float halo = exp(-d / (rStar * 2.8)) * 0.18;

            vec3 tint = mix(vec3(0.65, 0.86, 1.0), vec3(0.96, 0.82, 1.0), hash21(id + 5.3));
            float br = (0.38 + 0.62 * hash21(id + 29.4)) * tw * (0.85 + 0.35 * treble);
            stars += tint * (core + halo) * br;
        }
    }
    return stars;
}

// Evaluate glowing parallel fiber-optic trails on a curved 3D waterfall sheet hit
vec3 shadeFiberSheet(
    vec3 rd, vec3 nrm, float tDist,
    float ang, float w, float dzW,
    float sheetIdx, float sheetNorm, float px,
    float t, float at, float bass, float mid, float treble, float drum
) {
    // True quarter-arc waterfall sweep: plunges steeply from upper-left (~2.20 rad),
    // curves smoothly through lower-left bend (~3.85 rad), sweeps cleanly toward bottom-right (~5.05 rad)
    // without curling back upward into a U-turn!
    float arcEnv = smoothstep(2.00, 2.55, ang) * smoothstep(5.32, 4.72, ang);
    if (arcEnv <= 0.001) return vec3(0.0);

    // Depth span along the receding 3D waterfall curtain (soft smooth far fade eliminates edge banding!)
    float wMin = -1.15;
    float wMax = 4.90;
    float wEnv = smoothstep(wMin, wMin + 0.55, w) * smoothstep(wMax, wMax - 2.15, w);
    if (wEnv <= 0.001) return vec3(0.0);

    // Soft grazing silhouette fade prevents aliasing along the concave inner horizon
    float ndv = abs(dot(rd, nrm));
    float grazing = smoothstep(0.03, 0.24, ndv);
    float opticalDensity = mix(1.22, 0.84, smoothstep(0.14, 0.72, ndv));

    // Exact analytic world-space pixel footprint along w
    float pxW = tDist * px * sqrt(1.0 + (dzW * dzW) / (ndv * ndv + 0.04));

    // Parallel fiber spacing along w: foreground sheets slightly bolder/spaced, mid/deep sheets denser!
    float fiberDensity = mix(8.8, 14.2, sheetNorm);
    float pitch = 1.0 / fiberDensity;

    // Smooth analytic Nyquist band-limiting when receding fibers pack tighter than ~1.6 pixels:
    // eliminates moiré completely while preserving silky optical light continuity!
    float nyquist = smoothstep(pitch * 0.92, pitch * 0.34, pxW);

    float wScaled = w * fiberDensity + sheetIdx * 1.618;
    float baseStrand = floor(wScaled);

    float flowTime = t * 0.46 + at * 0.94;

    // Concentrated specular brilliance along the sweeping inner curve
    float bendBoost = exp(-pow((ang - 3.92) * 1.25, 2.0));

    vec3 accum = vec3(0.0);

    for (int dk = -1; dk <= 1; dk++) {
        float sId = baseStrand + float(dk);
        float h1 = hash21(vec2(sId, sheetIdx * 13.7 + 1.3));
        float h2 = hash21(vec2(sId * 2.13, sheetIdx * 7.9 + 5.7));
        float h3 = hash21(vec2(sId * 0.71, sheetIdx * 19.1 + 11.2));

        // Subtle organic jitter so parallel strands bundle naturally
        float centerW = sId + 0.5 + (h1 - 0.5) * 0.24;
        float distW = abs(wScaled - centerW) * pitch;

        // Spectrum slice lookup per ribbon band
        float bandPos = clamp(fract(sId * 0.036 + sheetNorm * 0.52), 0.0, 1.0);
        float spec = sampleSpec(bandPos);

        // Foreground strands are thicker & razor-crisp; mid/background strands are finer
        float baseRadius = mix(0.0068, 0.0029, sheetNorm) * (0.72 + 0.52 * h2);
        float effRadius = max(baseRadius, pxW * 0.85);
        float aaComp = clamp(baseRadius / effRadius, 0.26, 1.0);

        float coreRaw = exp(-pow(distW / (effRadius * 0.72), 2.0));
        // Blend gracefully into smooth band-limited sheet glow at extreme receding compression (zero moiré!)
        float core = mix(0.32, coreRaw, nyquist);
        float halo = exp(-distW / (effRadius * 2.4 + pxW * 1.3));

        // --- Segmented glowing fiber-optic light pulses streaming down the arcs ---
        float speed = 0.50 + h1 * 0.74;
        float phase1 = ang * (1.85 + h2 * 1.85) - flowTime * speed + h3 * 13.0;
        float p1 = fract(phase1 * 0.27);
        float pulse1 = smoothstep(0.0, 0.12, p1) * pow(1.0 - p1, 2.3);

        float phase2 = ang * (3.4 + h3 * 2.5) - flowTime * (speed * 1.52) + h1 * 21.0;
        float p2 = fract(phase2 * 0.35);
        float pulse2 = smoothstep(0.0, 0.09, p2) * pow(1.0 - p2, 3.6);

        // Bass & drum surging luminous wave packets cascading down the waterfall
        float surgePos = fract(at * 0.32 - sheetNorm * 0.16 + h1 * 0.07);
        float surgeAng = mix(2.30, 5.05, surgePos);
        float surge = exp(-pow((ang - surgeAng) * 3.1, 2.0)) * (0.45 * bass + 0.90 * drum);

        // Treble high-velocity crisp ice-white & magenta pinpoint spark packets
        float sparkPhase = fract((ang * (6.2 + h2 * 3.8) - flowTime * (2.6 + h1 * 1.5) + h3 * 37.0) * 0.30);
        float spark = smoothstep(0.0, 0.028, sparkPhase) * pow(1.0 - sparkPhase, 12.0) * (0.35 + 1.25 * treble);

        // Continuous thin architectural filament + crisp segmented bright light pulses
        float baseTrack = 0.11 + 0.13 * spec;
        float pulseAmp = (0.88 * pulse1 + 0.68 * pulse2) * (0.42 + 0.98 * spec)
                       + surge * (0.62 + 0.58 * bendBoost)
                       + spark * 1.45;

        // Bioluminescent palette: deep electric cobalt (#004c94..#0b48ff), vibrant cyan, ice-white core, neon magenta & royal violet
        vec3 deepCobalt  = vec3(0.00, 0.27, 0.84);
        vec3 elecBlue    = vec3(0.04, 0.34, 1.00);
        vec3 elecCyan    = vec3(0.03, 0.85, 1.00);
        vec3 iceWhite    = vec3(0.90, 0.98, 1.00);
        vec3 royalViolet = vec3(0.48, 0.10, 1.00);
        vec3 neonMagenta = vec3(1.00, 0.07, 0.74);

        vec3 strandCol;
        if (h3 > 0.83) {
            // Vivid neon magenta accent ribbon (~17% of strands)
            strandCol = mix(royalViolet, neonMagenta, 0.56 + 0.44 * h2);
        } else if (h3 > 0.73) {
            // Royal violet to electric cobalt ribbon (~10% of strands)
            strandCol = mix(elecBlue, royalViolet, 0.48 + 0.40 * h1);
        } else if (h3 > 0.34) {
            // Vibrant electric cyan-cobalt ribbon (~39% of strands)
            strandCol = mix(elecBlue, elecCyan, 0.36 + 0.60 * h2);
        } else {
            // Deep electric cobalt anchor ribbon (~34% of strands)
            strandCol = mix(deepCobalt, elecBlue, 0.30 + 0.65 * h1);
        }

        // Crisp ice-white specular streak cores on peak pulses (magenta ribbons flash pink-white)
        float hotness = clamp((pulseAmp - 0.56) * 0.74 + bendBoost * 0.30 * (bass + drum * 0.60), 0.0, 1.0);
        vec3 coreCol = mix(strandCol, mix(elecCyan, iceWhite, 0.75), hotness * 0.85);
        if (h3 > 0.83) {
            coreCol = mix(strandCol, vec3(1.0, 0.82, 0.97), hotness * 0.72);
        }

        vec3 sparkCol = (h2 > 0.48) ? iceWhite : mix(neonMagenta, iceWhite, 0.38);

        float totalI = (baseTrack + pulseAmp) * aaComp;
        accum += coreCol * core * totalI * 1.12;
        accum += strandCol * halo * (baseTrack * 0.26 + pulseAmp * 0.17) * aaComp;
        accum += sparkCol * coreRaw * spark * 0.95 * aaComp * nyquist;
    }

    // Distance perspective attenuation (bold crisp foreground, clean luminous depth layers)
    float depthFade = exp(-max(tDist - 1.5, 0.0) * 0.15);
    float bendGlow = 1.0 + 0.36 * bendBoost * (0.45 + 0.55 * bass + 0.35 * drum);

    return accum * arcEnv * wEnv * grazing * opticalDensity * depthFade * bendGlow;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 res = u_resolution;
    float px = 1.0 / res.y;
    vec2 uv = (fragCoord - 0.5 * res) / res.y;

    float t = u_time;
    float at = u_audioTime;
    float bass = clamp(u_bass, 0.0, 1.5);
    float mid = clamp(u_mid, 0.0, 1.5);
    float treble = clamp(u_treble, 0.0, 1.5);
    float drum = clamp(u_drum, 0.0, 1.5);

    vec3 ro = vec3(
        sin(t * 0.19) * 0.035,
        cos(t * 0.15) * 0.028,
        0.0
    );
    vec3 rd = normalize(vec3(uv, 1.22));

    // Sparse crisp pinpoint stars in pitch-black void
    float starDim = (u_blendMode == 0) ? 1.0 : 0.42;
    vec3 stars = renderStars(uv, t, treble, px) * starDim;

    // 10 overlapping 3D curved fiber-optic waterfall curtains in sweeping top-left -> bottom-right perspective
    const int NUM_SHEETS = 10;
    vec3 cascade = vec3(0.0);
    float sheetCover = 0.0;

    for (int j = 0; j < NUM_SHEETS; j++) {
        float jf = float(j);
        float sNorm = jf / float(NUM_SHEETS - 1); // 0 = bold foreground sweeping left/bottom, 1 = dense inner curve

        float breathe = 0.032 * bass * sin(t * 0.78 + jf * 0.62);

        // Positioned further upper-right with generous outer radius so foreground ribbons sweep boldly
        // across the left & bottom while leaving a dramatic pitch-black starry negative space in the upper-right
        vec3 cylOrigin = vec3(
            1.32 + sNorm * 0.24 + sin(jf * 2.1 + t * 0.11) * 0.042,
            1.08 + sNorm * 0.22 + cos(jf * 1.7 - t * 0.09) * 0.038,
            1.62 + sNorm * 0.60
        );

        // Receding 3D perspective axis aimed toward upper-right vanishing depth so inner curves pack tightly
        vec3 axis = normalize(vec3(
            0.30 + sNorm * 0.08 + 0.022 * sin(jf * 1.9 + t * 0.13),
            0.24 + sNorm * 0.07 + 0.018 * cos(jf * 2.3),
            1.0
        ));

        vec3 uAx, vAx;
        makeBasis(axis, uAx, vAx);

        vec3 rel = ro - cylOrigin;
        vec3 oL = vec3(dot(rel, uAx), dot(rel, vAx), dot(rel, axis));
        vec3 dL = vec3(dot(rd, uAx),  dot(rd, vAx),  dot(rd, axis));

        // Architectural plunging waterfall ellipse (steep vertical drop upper-left, sweeping graceful curve bottom-right)
        vec2 ellScale = vec2(0.88, 1.12);
        vec2 oE = oL.xy * ellScale;
        vec2 dE = dL.xy * ellScale;

        // Staggered radii across 10 depth curtains: outer sheets fill left/bottom foreground, inner sheets converge tightly
        float R = mix(2.42, 1.32, sNorm) + breathe;

        float A = dot(dE, dE);
        float B = dot(oE, dE);
        float C = dot(oE, oE) - R * R;
        float disc = B * B - A * C;

        if (disc > 0.0 && A > 1e-6) {
            float sq = sqrt(disc);
            float t0 = (-B - sq) / A;
            float t1 = (-B + sq) / A;

            for (int rIdx = 0; rIdx < 2; rIdx++) {
                float th = (rIdx == 0) ? t0 : t1;
                if (th <= 0.18 || th > 14.0) continue;

                vec3 pL = oL + dL * th;
                float ang = atan(pL.y * ellScale.y, pL.x * ellScale.x);
                if (ang < 0.0) ang += TAU;

                if (ang < 1.98 || ang > 5.34) continue;

                vec2 n2 = normalize(pL.xy * ellScale * ellScale);
                vec3 nrm = normalize(n2.x * uAx + n2.y * vAx);

                vec3 contribution = shadeFiberSheet(
                    rd, nrm, th,
                    ang, pL.z, dL.z,
                    jf + float(rIdx) * 0.37, sNorm, px,
                    t, at, bass, mid, treble, drum
                );

                cascade += contribution;
                sheetCover += max(contribution.r, max(contribution.g, contribution.b));
            }
        }
    }

    // Subtle deep cobalt optical shimmer localized strictly where overlapping sheets converge
    float hazeAmt = clamp(sheetCover * 0.09, 0.0, 0.20);
    vec3 bendHaze = vec3(0.00, 0.16, 0.56) * hazeAmt * (0.75 + 0.45 * bass);

    float starMask = exp(-sheetCover * 2.6);
    vec3 col = stars * starMask + cascade + bendHaze;

    return tonemapFiber(col);
}
