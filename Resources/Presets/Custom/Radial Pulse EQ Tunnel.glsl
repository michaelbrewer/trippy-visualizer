// Radial Pulse EQ Tunnel — One-point-perspective 50-spoke concentric light-ray equalizer tunnel
// Reacts to: u_spectrum[24] (asymmetric incandescent radial EQ hotspots), u_audioTime (outward pulse waves),
//            u_bass (central eye breathing & radial streak length), u_drum (golden-white core ring flares), u_treble (crystalline ring shimmer)

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;
const float NUM_SPOKES = 50.0;

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

// Smoothly interpolated spectrum lookup (0..23)
float sampleSpec(float idx) {
    float c = clamp(idx, 0.0, 23.0);
    int i0 = int(floor(c));
    int i1 = min(i0 + 1, 23);
    float f = fract(c);
    f = f * f * (3.0 - 2.0 * f);
    return mix(u_spectrum[i0], u_spectrum[i1], f);
}

// Sculpted, seamless, high-contrast asymmetric radial EQ profile around the 50 spokes
float spokeSpectrum(float angle, float t) {
    // Seamless mirrored lookup of u_spectrum[24] with asymmetric multi-band angular weighting
    float a1 = fract(angle / TAU + 0.08);
    float tri1 = 1.0 - abs(a1 * 2.0 - 1.0);
    float sLow = sampleSpec(pow(tri1, 1.35) * 10.0);

    float a2 = fract(angle / TAU - 0.36);
    float tri2 = 1.0 - abs(a2 * 2.0 - 1.0);
    float sMid = sampleSpec(6.0 + tri2 * 12.0);

    float a3 = fract(angle / TAU + 0.58);
    float tri3 = 1.0 - abs(a3 * 2.0 - 1.0);
    float sHi  = sampleSpec(13.0 + tri3 * 10.0);

    // 3 sculpted asymmetric incandescent audio peaks + vibrant rose-magenta valleys between them
    float pk1 = pow(0.5 + 0.5 * cos(angle - 0.58 + sin(t * 0.22) * 0.28), 3.8) * (0.40 + 1.05 * sLow);
    float pk2 = pow(0.5 + 0.5 * cos(angle + 2.02 - t * 0.16), 4.4) * (0.38 + 0.98 * sMid);
    float pk3 = pow(0.5 + 0.5 * cos(angle - 2.38 + t * 0.19), 4.8) * (0.34 + 0.92 * sHi);
    float pk4 = pow(0.5 + 0.5 * cos(angle * 2.0 - 0.85 + t * 0.14), 5.2) * (0.22 + 0.60 * sMid);
    float eqSpikes = pow(0.5 + 0.5 * sin(angle * 9.0 + t * 0.45), 3.0) * 0.20 * (0.4 + 0.6 * u_treble);

    float raw = 0.10 * sLow + 0.08 * sMid + 0.78 * pk1 + 0.72 * pk2 + 0.62 * pk3 + 0.36 * pk4 + eqSpikes;
    return clamp(raw, 0.0, 1.42);
}

// Fiery incandescent white-gold -> molten amber -> coral-orange -> hot rose-pink -> neon crimson-magenta -> deep violet-plum
vec3 tunnelPalette(float heat, float radNorm) {
    vec3 deepPlum   = vec3(0.42, 0.04, 0.56);
    vec3 crimsonMag = vec3(0.92, 0.05, 0.48);
    vec3 hotRose    = vec3(1.00, 0.18, 0.56);
    vec3 coralOrg   = vec3(1.00, 0.36, 0.12);
    vec3 moltenAmb  = vec3(1.00, 0.70, 0.14);
    vec3 whiteGold  = vec3(1.00, 0.96, 0.80);

    // Rich mid-to-outer radial progression: hot rose-pink -> neon crimson-magenta -> deep violet-plum
    vec3 outerCol = mix(hotRose, crimsonMag, smoothstep(0.12, 0.50, radNorm));
    outerCol = mix(outerCol, deepPlum, smoothstep(0.48, 1.02, radNorm));

    // Incandescent audio-energy heat ramp
    vec3 c = outerCol;
    c = mix(c, coralOrg,  smoothstep(0.32, 0.60, heat));
    c = mix(c, moltenAmb, smoothstep(0.58, 0.84, heat));
    c = mix(c, whiteGold, smoothstep(0.84, 1.15, heat));
    return c;
}

// Saturation-preserving HDR bloom tonemapper (keeps plum/magenta rich while white-gold peaks blaze cleanly)
vec3 tonemapGlow(vec3 c) {
    float peak = max(c.r, max(c.g, c.b));
    if (peak <= 0.0001) return vec3(0.0);
    float mapped = peak / (1.0 + peak * 0.46);
    vec3 scaled = c * (mapped / peak);
    float hot = smoothstep(2.2, 5.6, peak);
    return clamp(mix(scaled, vec3(mapped), hot * 0.42), 0.0, 1.0);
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

    // Gentle off-center breathing drift reacting to bass
    vec2 drift = vec2(
        sin(t * 0.43) * 0.016 + cos(t * 0.21) * 0.009,
        cos(t * 0.37) * 0.013 + sin(t * 0.29) * 0.007
    ) * (0.65 + 0.80 * bass);
    vec2 p = uv - drift;

    float r = length(p);
    float theta = atan(p.y, p.x);

    // Dark pulsing circular central eye
    float rEye = 0.108 + 0.011 * bass + 0.005 * drum + 0.003 * sin(at * 2.4);
    float rOuter = 1.08;

    // Perspective depth coordinate: z = 1 / r
    // ~90 concentric rings between foreground corners (z ~ 0.93) and central eye rim (z ~ 8.6)
    const float RING_DENSITY = 11.4;
    // Constant-angle logarithmic spiral twist (~0.10): subtle hypnotic grace, stays crisp one-point radial into the eye!
    const float TWIST_RATE   = 0.10;
    float scroll = at * 3.0 + t * 0.42; // Outward rushing concentric rings

    float rClamp = max(r, rEye * 0.65);
    float zExact = 1.0 / rClamp;
    float zMax   = 1.0 / rEye;

    // Subtle logarithmic spiral twist (constant ~5.7 deg slant relative to radial rays)
    float twistNow = TWIST_RATE * log(rOuter / rClamp);
    float thetaBase = theta - twistNow;
    float contSpec = spokeSpectrum(thetaBase, t);
    float radNorm = clamp((r - rEye) / (0.90 - rEye), 0.0, 1.35);

    // Deep velvet dark plum-magenta background fading to pitch black at corners (pure 0 in overlay mode)
    vec3 col = vec3(0.0);
    if (u_blendMode == 0) {
        float bgFalloff = exp(-r * r * 1.15);
        vec3 velvet = vec3(0.068, 0.004, 0.052) * bgFalloff;
        // Soft rich plum-magenta atmospheric dome radiating through the tunnel
        float midAtmos = exp(-max(r - rEye, 0.0) * 1.85) * smoothstep(rEye * 0.62, rEye * 1.30, r);
        velvet += vec3(0.11, 0.008, 0.085) * midAtmos * (0.65 + 0.35 * bass);
        // Keep the central eye interior deep dark plum-black
        float eyeCut = smoothstep(rEye * 0.55, rEye * 1.28, r);
        col = velvet * (0.14 + 0.86 * eyeCut);
    }

    // Localized atmospheric radial light glow around active incandescent EQ hotspots
    float eyeDist = max(r - rEye * 1.02, 0.0);
    float atmosWave = 0.5 + 0.5 * sin(zExact * 1.9 + at * 4.6);
    float innerHalo = exp(-eyeDist * 6.0) * (0.16 + 0.88 * contSpec) * smoothstep(rEye * 0.78, rEye * 1.15, r);
    float outerAtmos = exp(-eyeDist * 2.15) * (0.14 + 0.30 * contSpec) * smoothstep(rEye * 0.65, rEye * 1.32, r);
    float drumHalo = drum * exp(-pow((r - (rEye + 0.028 + 0.022 * bass)) * 16.0, 2.0));

    vec3 haloCol = tunnelPalette(0.32 + 0.72 * contSpec + 0.32 * drumHalo, radNorm * 0.72);
    float atmosScale = (u_blendMode == 0) ? 1.0 : 0.35;
    col += haloCol * (innerHalo * 0.54 + outerAtmos * (0.22 + 0.15 * atmosWave)) * atmosScale;
    col += vec3(1.0, 0.86, 0.50) * drumHalo * 0.42 * smoothstep(rEye * 0.82, rEye * 1.08, r);

    // Evaluate crisp 50-spoke concentric perspective capsules (neighbor rings & spokes for seamless optical bloom)
    float ringCoord = zExact * RING_DENSITY + scroll;
    float baseRingIdx = floor(ringCoord);
    float spokeStep = TAU / NUM_SPOKES;
    float baseSpoke = floor((thetaBase + PI) / spokeStep);

    // Crisp dash duty cycle: clear dark gap between consecutive concentric rings, pulsing longer on bass!
    float baseDutyHalf = clamp(0.185 + 0.042 * bass + 0.020 * drum, 0.16, 0.25);

    vec3 capsuleSum = vec3(0.0);

    if (r > rEye * 0.76) {
        for (int dr = -2; dr <= 2; dr++) {
            float k = baseRingIdx + float(dr);
            float zCenter = (k + 0.5 - scroll) / RING_DENSITY;

            if (zCenter < 0.72 || zCenter > zMax * 1.15) continue;

            // Smooth dark central eye aperture falloff for deepest inner rings
            float eyeFade = smoothstep(zMax * 1.10, zMax * 0.86, zCenter);
            if (eyeFade <= 0.001) continue;

            // Perspective ring center radius
            float rCenter = 1.0 / zCenter;
            float ringRadNorm = clamp((rCenter - rEye) / (0.90 - rEye), 0.0, 1.35);

            // Travelling concentric pulse waves rippling continuously outward from the dark eye
            float wave1 = pow(0.5 + 0.5 * sin(zCenter * 2.05 + at * 4.8), 3.6);
            float wave2 = pow(0.5 + 0.5 * sin(zCenter * 4.30 + at * 7.6 + 1.7), 4.5);
            // Drum golden-white shockwave ring blasting outward from the eye rim
            float drumRingR = rEye + 0.018 + fract(at * 0.72) * 0.14;
            float drumRing = drum * exp(-pow((rCenter - drumRingR) * 20.0, 2.0));

            // Dynamic dash length: outer foreground dashes stretch sleekly; active wave pulses elongate slightly
            float dutyHalf = baseDutyHalf * (0.92 + 0.22 * wave1 + 0.14 * drumRing);
            float dzHalf = dutyHalf / RING_DENSITY;
            float zNear = max(zCenter - dzHalf, 0.45);
            float zFar  = zCenter + dzHalf;
            float rNear = 1.0 / zNear;
            float rFar  = 1.0 / zFar;
            float rMid  = 0.5 * (rNear + rFar);
            float rHalf = 0.5 * (rNear - rFar);

            // Exact screen-space radial distance from pixel to this capsule's segment
            float dRad = max(0.0, abs(r - rMid) - rHalf);

            // Crisp glowing capsule width: fuller pill profile in foreground, jewel-fine bead near center
            float coreW = max(mix(0.0013, 0.0044, smoothstep(0.0, 0.95, ringRadNorm)), 0.95 * px);
            float glowW = mix(0.0042, 0.0135, smoothstep(0.0, 0.95, ringRadNorm));

            // Logarithmic spiral twist evaluated along this capsule's radius
            float rTwist = clamp(r, rFar, rNear);
            float segTwist = TWIST_RATE * log(rOuter / max(rTwist, rEye * 0.65));

            for (int ds = -1; ds <= 1; ds++) {
                float sIdx = mod(baseSpoke + float(ds), NUM_SPOKES);
                float spokeAng0 = -PI + (sIdx + 0.5) * spokeStep;
                float spokeAng = spokeAng0 + segTwist;

                float dAng = mod(theta - spokeAng + PI, TAU) - PI;
                float dTan = r * abs(dAng);

                // Rounded glowing capsule distance (slightly tighter radial end-cap keeps concentric ring gaps razor-crisp!)
                float dist = length(vec2(dRad * 1.18, dTan));

                // Live asymmetric audio spectrum energy for this spoke
                float specE = spokeSpectrum(spokeAng0, t);
                float cellHash = hash11(sIdx * 19.17 + k * 0.37);

                // Active EQ reach: bright audio peaks extend scorching gold/coral further out along those spokes,
                // while quieter spokes transition quickly to vibrant hot rose-pink & crimson-magenta!
                float eqReach = 0.06 + 0.26 * pow(specE, 1.35) + 0.08 * wave1 * bass + 0.06 * drumRing;
                float innerFire = smoothstep(eqReach + 0.14, 0.0, ringRadNorm);

                // Concentric ring wave energy + spectrum boost
                float ringEnergy = 0.48
                    + 0.76 * innerFire * (0.45 + 0.78 * specE)
                    + 0.78 * wave1 * (0.45 + 0.65 * specE)
                    + 0.32 * wave2 * (0.35 + 0.65 * treble)
                    + 1.25 * drumRing * (0.55 + 0.55 * specE);

                // Subtle crystalline shimmer along the 50 spokes
                float shimmer = 0.88 + 0.24 * sin(k * 0.85 + sIdx * 2.3 - at * 3.8);
                ringEnergy *= shimmer;

                // Slight glowing swell on peak active hotspots
                float wHot = coreW * (1.0 + 0.36 * innerFire * specE + 0.22 * drumRing);

                // Crisp pill core + localized halo (keeps concentric rings unmistakably distinct!)
                float core = smoothstep(wHot + 1.15 * px, max(wHot * 0.22 - 0.4 * px, 0.0), dist);
                float midGlow = exp(-(dist * dist) / (glowW * glowW * 0.32));
                float wideGlow = exp(-dist / (glowW * 1.08));

                // Graceful fade near far screen corners while keeping mid-to-outer magenta/plum dashes vivid!
                float edgeFade = smoothstep(1.30, 0.58, rMid);
                // Prevent dense inner rings from saturating into a flat featureless white band
                float densityComp = mix(0.24, 1.0, smoothstep(0.0, 0.20, ringRadNorm));

                // Heat temperature: blazing white-gold/amber/coral ONLY where innerFire + specE + drum peak!
                float heat = innerFire * (0.30 + 0.92 * pow(specE, 1.12))
                           + 0.46 * wave1 * (1.0 - ringRadNorm * 0.62) * (0.42 + 0.58 * specE)
                           + 0.78 * drumRing
                           + 0.08 * (cellHash - 0.5);

                vec3 cDash = tunnelPalette(heat, ringRadNorm);
                // Hot inner specular core: crisp white-gold on active hotspots, bright rose-pink on outer dashes
                vec3 coreTint = mix(mix(cDash, vec3(1.0, 0.78, 0.92), 0.35), vec3(1.0, 0.98, 0.86), smoothstep(0.55, 1.05, heat));

                float amp = eyeFade * edgeFade * densityComp * ringEnergy;
                capsuleSum += coreTint * core * amp * 1.26;
                capsuleSum += cDash * (midGlow * 0.40 + wideGlow * 0.14) * amp;
            }
        }
    }

    col += capsuleSum;

    // Crisp hypnotic dark central eye pupil
    float pupilMask = smoothstep(rEye * 0.78, rEye * 1.04, r);
    col *= mix(0.02, 1.0, pupilMask);

    // Gentle dark corner vignette in normal mode (keeps plum-magenta center luminous, corners deep black)
    if (u_blendMode == 0) {
        float cornerVig = smoothstep(1.42, 0.56, r);
        col *= 0.54 + 0.46 * cornerVig;
    }

    return tonemapGlow(col);
}
