// Kaleidoscope Mandala — 12-fold sacred-geometry neon mandala & liquid plasma filigree (OpenGL 4.1 GLSL)
// Reacts to: u_bass (radial symmetry breathing & lotus bloom), u_mid (iridescent plasma veins & petal morph), u_treble (sparkling fine filigree & star glints), u_drum (strobe core pulse & shockwave rings), u_spectrum[24] (radial harmonic resonance)

const float PI  = 3.14159265;
const float TAU = 6.28318530;

mat2 rot2(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, -s, s, c);
}

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.53);
    return fract(p.x * p.y);
}

float vnoise2(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm2(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 m = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * vnoise2(p);
        p = m * p * 2.04 + vec2(5.7, 2.9);
        a *= 0.5;
    }
    return v;
}

// Saturation-preserving neon tone mapper (keeps jewel hues ultra-rich, zero chalky whiteout)
vec3 neonTonemap(vec3 c) {
    float peak = max(c.r, max(c.g, c.b));
    if (peak <= 0.0001) return vec3(0.0);
    float mapped = peak / (1.0 + peak * 0.48);
    vec3 scaled = c * (mapped / peak);
    float hot = smoothstep(2.0, 5.2, peak);
    return clamp(mix(scaled, vec3(mapped), hot * 0.40), 0.0, 1.0);
}

// Seam-free N-fold mirrored kaleidoscope fold into [0, PI / N]
vec2 kfold(vec2 p, float n) {
    float a = atan(p.y, p.x);
    float r = length(p);
    float sector = TAU / n;
    a = mod(a + sector * 0.5, sector) - sector * 0.5;
    a = abs(a);
    return vec2(cos(a), sin(a)) * r;
}

float sampleSpec(float t) {
    float f = clamp(t, 0.0, 1.0) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    return mix(u_spectrum[i0], u_spectrum[i1], fract(f));
}

// High-saturation psychedelic jewel palette (sapphire -> electric cyan -> violet -> magenta -> gold)
vec3 jewelPalette(float t) {
    vec3 a = vec3(0.45, 0.26, 0.52);
    vec3 b = vec3(0.55, 0.48, 0.48);
    vec3 c = vec3(1.0, 1.0, 1.0);
    vec3 d = vec3(0.05, 0.34, 0.66);
    return clamp(a + b * cos(TAU * (c * t + d)), 0.0, 1.0);
}

// Signed distance to a pointed lotus petal (vesica piscis) centered at (cx, 0)
float sdPetal(vec2 p, float centerX, float halfLen, float bulge) {
    vec2 q = vec2(p.x - centerX, abs(p.y));
    float r = (halfLen * halfLen + bulge * bulge) / max(2.0 * bulge, 0.001);
    float dOffset = r - bulge;
    if (abs(q.x) * dOffset > (r - bulge) * halfLen) {
        return length(vec2(abs(q.x) - halfLen, q.y));
    }
    return length(vec2(q.x, q.y + dOffset)) - r;
}

// Signed distance to a crisp sacred diamond / rhombus centered at (cx, 0)
float sdDiamond(vec2 p, float cx, vec2 size) {
    vec2 q = abs(vec2(p.x - cx, p.y));
    return (q.x / size.x + q.y / size.y - 1.0) * min(size.x, size.y) * 0.7071;
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-5), 0.0, 1.0);
    return length(pa - ba * h);
}

// Razor-sharp 4-point star sparkle for treble filigree
float starGlint(vec2 p, float size) {
    float r = length(p);
    float core = exp(-r * (88.0 / size));
    float spikes = exp(-abs(p.x) * (185.0 / size)) * exp(-abs(p.y) * (28.0 / size))
                 + exp(-abs(p.y) * (185.0 / size)) * exp(-abs(p.x) * (28.0 / size));
    return core * 0.95 + spikes * 0.70;
}

vec3 renderScene(vec2 fragCoord) {
    // Centered coordinates slightly scaled so the sacred crown breathes cleanly in 16:9
    vec2 uv = (fragCoord - 0.5 * u_resolution) / (0.47 * u_resolution.y);
    bool overlay = (u_blendMode != 0);

    float rawR = length(uv);
    float specRad = sampleSpec(clamp(rawR * 0.58, 0.0, 1.0));

    // Bass-breathing radial symmetry
    float breath = 1.0 - u_bass * 0.072 + sin(rawR * 5.0 - u_audioTime * 2.5) * (0.02 + u_bass * 0.042);
    vec2 p = uv * breath;
    float r = length(p);

    // Majestic slow rotation + harmonically phase-locked half-sector interlocking tier
    float mainRot = u_time * 0.075 + u_audioTime * 0.028;
    float altRot  = mainRot + PI / 12.0 + sin(u_time * 0.24 + u_audioTime * 0.10) * 0.055;

    // 12-fold primary fold, half-sector interlocking fold, and 24-fold filigree fold
    vec2 kp   = kfold(rot2(mainRot) * p, 12.0);
    vec2 kp2  = kfold(rot2(altRot) * p, 12.0);
    vec2 kp24 = kfold(rot2(mainRot) * p, 24.0);

    float sectorAng = atan(kp.y, max(kp.x, 1e-5));
    float morph = 0.5 + 0.5 * sin(u_audioTime * 0.55 + u_time * 0.25);

    // 1. Domain-Warped Iridescent Liquid Plasma Veins in 12-fold mirrored space
    vec2 warpIn = kp * (3.2 + u_bass * 0.25);
    vec2 qWarp = vec2(
        fbm2(warpIn + vec2(u_audioTime * 0.16, -u_time * 0.10)),
        fbm2(warpIn + vec2(-u_time * 0.12 + 3.7, u_audioTime * 0.15 + 1.4))
    );
    float plasmaVal = fbm2(warpIn * 1.4 + qWarp * (1.35 + u_mid * 0.85) - vec2(u_audioTime * 0.22, 0.0));
    float veinsPrimary = pow(1.0 - abs(plasmaVal * 2.0 - 1.0), overlay ? 10.5 : 8.5);
    float finePlasma = fbm2(kp * 8.6 + qWarp * 2.2 + vec2(0.0, u_time * 0.18));
    float veinsFine = pow(1.0 - abs(finePlasma * 2.0 - 1.0), overlay ? 11.5 : 9.5);

    // Vivid jewel-tone accents
    vec3 neonCyan = vec3(0.00, 0.94, 1.00);
    vec3 neonMag  = vec3(1.00, 0.10, 0.70);
    vec3 neonViol = vec3(0.50, 0.12, 1.00);
    vec3 neonGold = vec3(1.00, 0.78, 0.14);

    float colorShift = r * 0.62 - u_time * 0.06 + plasmaVal * 0.38 + u_mid * 0.16;
    vec3 palMain = jewelPalette(colorShift);
    vec3 palHot  = jewelPalette(colorShift + 0.35);

    // Deep obsidian-indigo void in standalone mode, pure zero in overlay mode
    vec3 col = overlay ? vec3(0.0) : vec3(0.010, 0.005, 0.024);

    // 2. Four Balanced Radial Tiers of Sacred Morphing Neon Petals
    // Tier 1: Inner Sacred Crystal Lotus (r ~ 0.11..0.35)
    float dPetal1 = sdPetal(kp, 0.235 + u_bass * 0.016, 0.125 + morph * 0.018, 0.040 + u_mid * 0.010);

    // Tier 2: Grand Blooming Morphing Lotus Petals (r ~ 0.31..0.73)
    float p2Center = 0.52 + u_bass * 0.026;
    float p2Len = 0.215 + morph * 0.028 + specRad * 0.025;
    float p2Bulge = 0.088 + (1.0 - morph) * 0.022 + u_mid * 0.014;
    float dPetal2 = sdPetal(kp, p2Center, p2Len, p2Bulge);
    float dPetal2In = sdPetal(kp, p2Center - 0.012, p2Len * 0.70, p2Bulge * 0.62);

    // Tier 3: Harmonically Interlocking Cathedral Arches (r ~ 0.45..0.93)
    float p3Center = 0.69 + u_bass * 0.032;
    float p3Len = 0.235 + (1.0 - morph) * 0.026 + specRad * 0.030;
    float p3Bulge = 0.105 + morph * 0.022;
    float dPetal3 = sdPetal(kp2, p3Center, p3Len, p3Bulge);

    // Tier 4: Outer Rose-Window Crown & Symmetric Widescreen Lotus Wings
    float dPetal4 = sdPetal(kp, 1.14 + u_bass * 0.038, 0.33 + specRad * 0.05, 0.142 + morph * 0.026);
    float dPetal4Alt = sdPetal(kp2, 1.32 + u_bass * 0.036, 0.31 + specRad * 0.04, 0.132);

    float maskP1 = smoothstep(0.008, -0.010, dPetal1);
    float maskP2 = smoothstep(0.010, -0.014, dPetal2);
    float maskP3 = smoothstep(0.012, -0.016, dPetal3);
    float maskP4 = smoothstep(0.015, -0.020, min(dPetal4, dPetal4Alt));
    float anyPetal = clamp(maskP1 + maskP2 + maskP3 + maskP4, 0.0, 1.0);

    // Rich dark stained-glass petal interiors (ONLY in standalone mode; pure black in overlay!)
    if (!overlay) {
        vec3 fill1 = mix(vec3(0.32, 0.04, 0.28), neonGold * 0.32, plasmaVal) * maskP1;
        vec3 fill2 = mix(vec3(0.04, 0.14, 0.38), vec3(0.36, 0.05, 0.42), plasmaVal) * maskP2 * (1.0 - maskP1 * 0.6);
        vec3 fill3 = mix(vec3(0.26, 0.04, 0.38), vec3(0.04, 0.24, 0.34), 1.0 - plasmaVal) * maskP3 * (1.0 - maskP2 * 0.5);
        vec3 fill4 = mix(vec3(0.18, 0.03, 0.28), vec3(0.04, 0.18, 0.30), plasmaVal) * maskP4;
        col += (fill1 + fill2 + fill3 + fill4) * (0.65 + u_mid * 0.35 + specRad * 0.25);

        // Subtle dark outer fractal mist framing the 16:9 widescreen wings
        float outerVeins = pow(1.0 - abs(plasmaVal * 2.0 - 1.0), 6.2) * smoothstep(0.78, 1.40, r);
        col += mix(neonGold * 0.45, neonViol * 0.55, plasmaVal) * outerVeins * 0.58;
    }

    // Flowing iridescent liquid plasma veins inside the stained-glass petals
    vec3 veinCol = mix(neonCyan, neonMag, smoothstep(0.2, 0.8, plasmaVal));
    veinCol = mix(veinCol, neonGold, smoothstep(0.62, 1.0, veinsPrimary));
    float innerAtten = smoothstep(0.08, 0.30, r);
    col += veinCol * veinsPrimary * anyPetal * innerAtten * (0.88 + u_mid * 0.95 + specRad * 0.35);
    col += palHot * veinsFine * anyPetal * innerAtten * (0.35 + u_treble * 0.65);

    // Razor-sharp glowing neon petal rims (clean dark separation in overlay mode!)
    float haloScale = overlay ? 0.0 : 0.18;
    float rim1   = exp(-abs(dPetal1) * 175.0) + exp(-abs(dPetal1) * 44.0) * haloScale;
    float rim2   = exp(-abs(dPetal2) * 160.0) + exp(-abs(dPetal2) * 40.0) * (haloScale * 1.1);
    float rim2In = exp(-abs(dPetal2In) * 195.0) * 0.72;
    float rim3   = exp(-abs(dPetal3) * 155.0) + exp(-abs(dPetal3) * 38.0) * haloScale;
    float rim4   = exp(-abs(dPetal4) * 120.0) + exp(-abs(dPetal4) * 32.0) * (haloScale * 0.9);
    float rim4B  = exp(-abs(dPetal4Alt) * 125.0) * 0.76;

    vec3 rims = vec3(0.0);
    rims += mix(neonGold, neonMag, 0.30) * rim1 * (0.95 + u_bass * 0.45);
    rims += mix(neonCyan, palMain, 0.32) * rim2 * (1.05 + u_bass * 0.45 + specRad * 0.35);
    rims += neonMag * rim2In * (0.85 + u_mid * 0.50);
    rims += mix(neonMag, neonViol, 0.35) * rim3 * (0.95 + u_mid * 0.50);
    rims += mix(neonCyan, palMain, 0.40) * rim4 * (0.82 + specRad * 0.50) * smoothstep(2.05, 1.05, r);
    rims += mix(neonGold, neonMag, 0.45) * rim4B * (0.72 + u_mid * 0.45) * smoothstep(2.10, 1.15, r);
    col += rims;

    // 3. Crisp Sacred Geometry Lattice, Spine Veins & Jewel Medallions
    float spine1 = sdSegment(kp, vec2(0.14, 0.0), vec2(0.68 + u_bass * 0.03, 0.0));
    float spine2 = sdSegment(kp2, vec2(0.48, 0.0), vec2(0.92 + u_bass * 0.03, 0.0));
    col += neonGold * exp(-spine1 * 215.0) * (0.58 + u_mid * 0.38);
    col += neonCyan * exp(-spine2 * 205.0) * (0.52 + u_treble * 0.42);

    // Interlocking 12-point sacred star chords
    vec2 cA = vec2(0.36 + u_bass * 0.018, 0.0);
    vec2 cB = vec2(cos(PI / 12.0), sin(PI / 12.0)) * (0.52 + u_bass * 0.026);
    vec2 cC = vec2(0.84 + u_bass * 0.032, 0.0);
    float dChord = min(sdSegment(kp, cA, cB), sdSegment(kp, cB, cC));
    col += mix(neonGold, neonCyan, 0.42) * exp(-dChord * 200.0) * (0.62 + u_treble * 0.55);

    // Glowing jewel diamonds nested inside petals
    float dGem1 = sdDiamond(kp, 0.52 + u_bass * 0.025, vec2(0.068, 0.026));
    float dGem2 = sdDiamond(kp2, 0.72 + u_bass * 0.030, vec2(0.078, 0.030));
    float dGem3 = sdDiamond(kp, 1.10 + u_bass * 0.038, vec2(0.095, 0.038));

    col += neonMag  * (exp(-abs(dGem1) * 185.0) * 0.95 + smoothstep(0.004, -0.012, dGem1) * (overlay ? 0.18 : 0.42)) * (0.85 + u_mid * 0.45);
    col += neonGold * (exp(-abs(dGem2) * 175.0) * 0.95 + smoothstep(0.004, -0.012, dGem2) * (overlay ? 0.15 : 0.35)) * (0.85 + u_treble * 0.55);
    col += neonCyan * (exp(-abs(dGem3) * 155.0) * 0.85 + smoothstep(0.005, -0.014, dGem3) * (overlay ? 0.14 : 0.30)) * (0.80 + specRad * 0.50);

    // Concentric sacred golden filigree rings
    float ringR1 = 0.360 + u_bass * 0.018;
    float ringR2 = 0.755 + u_bass * 0.030 + specRad * 0.014;
    float ringR3 = 0.985 + u_bass * 0.038;
    float ringLines = exp(-abs(r - ringR1) * 190.0) * 0.82
                    + exp(-abs(r - ringR2) * 170.0) * 0.85
                    + exp(-abs(r - ringR3) * 150.0) * 0.72;
    col += neonGold * ringLines * (0.75 + u_bass * 0.35);

    // 4. Treble-Sparkling Fine Filigree Lacework & Star Glints (u_treble)
    float laceWave = sin(atan(kp24.y, max(kp24.x, 1e-5)) * 24.0) * 0.022;
    float lace1 = exp(-abs(r - (0.382 + laceWave + u_bass * 0.018)) * 215.0);
    float lace2 = exp(-abs(r - (0.790 + laceWave * 1.45 + u_bass * 0.030)) * 200.0);
    float lace3 = exp(-abs(r - (1.180 + laceWave * 1.85 + u_bass * 0.038)) * 175.0);

    float trebleGlow = 0.45 + u_treble * 1.25;
    col += mix(neonGold, vec3(0.45, 0.96, 1.0), 0.38) * (lace1 * 0.85 + lace2 + lace3 * 0.75) * trebleGlow;

    // 24-fold dotted pearl orbits at mid & outer filigree radii
    float pearlMid = smoothstep(0.013, 0.003, length(kp24 - vec2(0.625 + u_bass * 0.025, 0.0)));
    float pearlOut = smoothstep(0.012, 0.003, length(kp24 - vec2(1.045 + u_bass * 0.036, 0.0)));
    col += neonCyan * pearlMid * (0.85 + u_treble * 1.25);
    col += neonGold * pearlOut * (0.75 + u_treble * 1.35);

    // Twinkling sharp 4-point star sparkles at sacred intersections
    float tw1 = 0.62 + 0.38 * sin(u_time * 9.0 + 1.2);
    float tw2 = 0.62 + 0.38 * sin(u_time * 11.5 + 3.4);
    float tw3 = 0.62 + 0.38 * sin(u_time * 13.0 + 5.1);

    float glints = starGlint(kp - vec2(0.360 + u_bass * 0.018, 0.0), 0.34) * tw1
                 + starGlint(kp2 - vec2(0.755 + u_bass * 0.030, 0.0), 0.46) * tw2
                 + starGlint(kp - vec2(cos(PI / 12.0), sin(PI / 12.0)) * (0.58 + u_bass * 0.026), 0.40) * tw3
                 + starGlint(kp24 - vec2(0.985 + u_bass * 0.038, 0.0), 0.44) * tw1;
    col += vec3(1.0, 0.95, 0.74) * glints * (0.48 + u_treble * 1.45 + u_drum * 0.35);

    // 5. Drum Strobe Sanctuary Core Pulse & Crisp Outward Shockwave Rings (u_drum)
    if (!overlay) {
        col *= mix(0.32, 1.0, smoothstep(0.09, 0.16, r));
    }

    float coreStarR = 0.095 + 0.028 * cos(sectorAng * 12.0) + u_bass * 0.014 + u_drum * 0.022;
    float corePin   = exp(-r * (34.0 - u_drum * 8.0));
    float coreRim   = exp(-abs(r - coreStarR) * 160.0);
    float coreRays  = pow(max(cos(sectorAng * 12.0), 0.0), 12.0) * exp(-r * 13.5);

    vec3 coreCol = mix(neonGold, vec3(1.0, 0.96, 0.88), clamp(u_drum * 0.75, 0.0, 1.0));
    col += mix(neonMag, neonGold, 0.55) * coreRim * (1.25 + u_drum * 1.15);
    col += coreCol * (corePin * (1.45 + u_drum * 1.55) + coreRays * (0.75 + u_drum * 1.25));

    // Crisp chromatic drum shockwave rings expanding across the 12-fold petals
    float swR1 = fract(u_audioTime * 0.42 + u_beatCount * 0.18) * 1.48;
    float swR2 = fract(u_audioTime * 0.42 + u_beatCount * 0.18 + 0.5) * 1.48;
    float sw1 = exp(-abs(r - swR1) * 62.0) * smoothstep(0.12, 0.25, swR1) * (1.0 - swR1 / 1.54);
    float sw2 = exp(-abs(r - swR2) * 62.0) * smoothstep(0.12, 0.25, swR2) * (1.0 - swR2 / 1.54);
    float swMod = 0.65 + 0.35 * cos(sectorAng * 12.0);
    col += mix(neonCyan, neonMag, 0.5) * (sw1 + sw2) * swMod * (0.35 + u_drum * 1.45);

    if (!overlay) {
        float vig = smoothstep(2.25, 0.60, r);
        col *= mix(0.68, 1.0, vig);
    }

    return neonTonemap(col);
}
