// Bioluminescent Abyss — Deep-sea glowing jellyfish, caustic rays & reef spectrum (OpenGL 4.1 GLSL)
// Reacts to: u_bass & u_drum (jellyfish bell pulse & upward surge), u_mid (caustic rays & inner glow), u_treble (plankton shimmer), u_spectrum[24] (bioluminescent coral reef wave)

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 41.32);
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
        p = r * p * 2.03 + vec2(11.3, 5.7);
        a *= 0.5;
    }
    return v;
}

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// Smoothly interpolated 24-band spectrum lookup for x in [0, 1]
float sampleSpectrum(float x) {
    float f = clamp(x, 0.0, 1.0) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    float frac = f - float(i0);
    return mix(u_spectrum[i0], u_spectrum[i1], frac * frac * (3.0 - 2.0 * frac));
}

// Volumetric underwater cathedral caustic light shafts streaming down from the sunlit surface
vec3 causticRays(vec2 uv) {
    vec2 lightOrigin = vec2(0.14 + sin(u_time * 0.16) * 0.08, 1.25);
    vec2 d = uv - lightOrigin;
    float angle = atan(d.x, -d.y);
    float dist = length(d);

    float t = u_time * 0.34 + u_audioTime * 0.15;
    float n1 = vnoise2(vec2(angle * 8.5 + t * 0.52, dist * 0.55 - t * 0.22));
    float n2 = vnoise2(vec2(angle * 18.0 - t * 0.78, dist * 1.15 + t * 0.16));
    float n3 = vnoise2(vec2(angle * 32.0 + t * 0.95, dist * 1.9));

    // Crisp sunbeam shafts fanning down into the abyss
    float shaftPattern = pow(clamp(n1 * 0.48 + n2 * 0.36 + n3 * 0.26, 0.0, 1.0), 2.0);
    float cathedral = 0.40 + 0.60 * pow(0.5 + 0.5 * sin(angle * 14.0 + n1 * 2.4 + t * 0.35), 2.2);
    float cone = 1.0 - smoothstep(0.18, 1.12, abs(angle));

    float depthFade = exp(-max(0.0, 0.56 - uv.y) * 1.72);
    float rays = shaftPattern * cathedral * cone * depthFade * (1.05 + u_mid * 0.58 + u_bass * 0.30);

    // Organic domain-warped surface caustic shimmer near the top of the ocean (no harsh wireframe lines)
    vec2 wp = uv * vec2(5.2, 7.5) + vec2(t * 0.28, -t * 0.16);
    float warp = fbm2(wp * 0.75 + vec2(t * 0.18, 0.0));
    float causticNet = pow(1.0 - abs(vnoise2(wp + warp * 1.45) * 2.0 - 1.0), 4.0);
    float upperFade = exp(-max(0.0, 0.52 - uv.y) * 5.2);

    // Rippling turquoise surface radiance at the top edge
    float surfaceGlow = exp(-max(0.0, 0.50 - uv.y) * 8.5) * (0.52 + 0.48 * n2);

    vec3 deepCyan = vec3(0.03, 0.46, 0.78);
    vec3 brightAqua = vec3(0.16, 0.96, 1.0);
    vec3 rayCol = mix(deepCyan, brightAqua, clamp(uv.y * 1.15 + 0.55, 0.0, 1.0));

    return rayCol * (rays * 1.55 + causticNet * upperFade * (0.48 + u_mid * 0.45) + surfaceGlow * 0.42);
}

// Single translucent bioluminescent jellyfish: blown-glass 3D dome, scalloped skirt, ribs, oral arms & trailing tentacles
vec3 drawJellyfish(
    vec2 uv,
    vec2 pos,
    float scale,
    float tilt,
    float seed,
    vec3 rimCol,
    vec3 coreCol,
    vec3 tentCol,
    float depthFade
) {
    // Rhythmic swimming contraction boosted by bass and drum hits
    float swimPhase = u_audioTime * 2.1 + u_time * 0.95 + seed * 6.2831;
    float cycle = sin(swimPhase);
    float beatBoost = u_bass * 0.30 + u_drum * 0.38;
    float squeeze = (0.5 + 0.5 * cycle) * 0.15 + beatBoost * 0.12;

    // Gentle upward propulsion surge on contraction
    vec2 swimPos = pos + vec2(
        sin(swimPhase * 0.42 + seed) * 0.025,
        (cos(swimPhase - 0.55) * 0.022 + beatBoost * 0.030) * scale
    );

    vec2 p = (uv - swimPos) / scale;
    if (abs(p.x) > 1.15 || p.y > 0.95 || p.y < -1.65) return vec3(0.0);

    p = rot2(tilt + sin(swimPhase * 0.48 + seed) * 0.075) * p;

    // Volume-preserving bell squash & stretch
    vec2 bp = vec2(p.x * (1.0 + squeeze * 0.85), p.y / (1.0 + squeeze * 0.42));

    vec3 glow = vec3(0.0);
    float R = 0.35;
    float H = 0.35;

    // --- 1. Trailing gossamer outer tentacles (8 slender undulating strands from bell rim) ---
    if (p.y < 0.09 && p.y > -1.45) {
        float down = max(0.0, -p.y);
        float lenFade = (1.0 - smoothstep(0.18, 1.34, down)) * (1.0 - smoothstep(-0.02, 0.06, p.y));
        float swayAmp = 0.032 + pow(down, 1.2) * (0.13 + u_bass * 0.055);

        for (int i = 0; i < 8; i++) {
            float fi = float(i) - 3.5;
            float frac = fi / 3.5;
            float anchorX = frac * R * 0.86 / (1.0 + squeeze * 0.78);
            float phase = seed * 11.3 + fi * 1.19;
            float wave = sin(down * 6.2 - swimPhase * 1.3 + phase) * swayAmp
                       + sin(down * 13.0 - swimPhase * 2.05 + phase * 1.6) * swayAmp * 0.28;
            float tx = anchorX * (1.0 - down * 0.24) + wave;
            float d = abs(p.x - tx);

            float width = mix(0.0072, 0.0024, clamp(down * 0.85, 0.0, 1.0));
            float strand = exp(-d / width) * 0.36 + (1.0 - smoothstep(0.0, width * 1.75, d)) * 0.56;

            // Bioluminescent bead pulses traveling down tentacles on treble & drum
            float beads = pow(0.5 + 0.5 * sin(down * 26.0 - u_audioTime * 5.8 + phase * 2.0), 6.0);
            vec3 tCol = mix(tentCol, rimCol, 0.38 + 0.32 * sin(down * 4.2 + fi));
            tCol += coreCol * beads * (0.48 + u_treble * 1.18 + u_drum * 0.65);

            float edgeWeight = 1.0 - abs(frac) * 0.28;
            glow += tCol * strand * lenFade * edgeWeight * 0.33;
        }
    }

    // --- 2. Central ruffled translucent oral arms (4 lush sinuous ribbons hanging from bell core) ---
    if (p.y < 0.21 && p.y > -1.05) {
        float down = max(0.0, 0.15 - p.y);
        float armFade = (1.0 - smoothstep(0.14, 0.98, down)) * (1.0 - smoothstep(0.10, 0.20, p.y));
        for (int j = 0; j < 4; j++) {
            float fj = float(j) - 1.5;
            float phase = seed * 7.1 + fj * 1.65;
            float amp = 0.018 + pow(down, 1.12) * (0.09 + u_mid * 0.042);
            float cx = fj * 0.032 + sin(down * 7.6 - swimPhase * 1.15 + phase) * amp;
            float ruffle = 0.014 + 0.009 * sin(down * 34.0 - swimPhase * 2.1 + phase);
            float d = abs(p.x - cx);
            float ribbon = (1.0 - smoothstep(0.0, ruffle * 1.85, d)) * 0.44 + exp(-d / (ruffle * 0.85)) * 0.38;
            vec3 aCol = mix(coreCol, rimCol, clamp(down * 1.1, 0.0, 1.0));
            glow += aCol * ribbon * armFade * (0.31 + u_mid * 0.20);
        }
    }

    // --- 3. Smooth Blown-Glass 3D Dome + Scalloped Bottom Margin ---
    // Completely smooth dome coordinate yDome so the upper crown is a pristine curved hemisphere!
    float yDome = clamp(bp.y / H, 0.0, 1.0);
    float flare = 1.0 + 0.095 * exp(-yDome * yDome * 20.0) * (1.0 - squeeze * 1.25);
    float halfW = R * flare * pow(max(0.0, 1.0 - yDome * yDome), 0.45);

    // Scalloped frill applies ONLY to the lower bell rim (never distorting the smooth crown apex!)
    float rimScallop = -0.012 + 0.015 * cos(bp.x / R * 15.0 + swimPhase * 1.15) * (1.0 - smoothstep(0.20, 0.40, abs(bp.x)));

    float dSide = abs(bp.x) - halfW;
    float sideMask = 1.0 - smoothstep(-0.012, 0.012, dSide);
    float topMask  = 1.0 - smoothstep(H - 0.018, H + 0.010, bp.y);
    float botMask  = smoothstep(rimScallop - 0.010, rimScallop + 0.020, bp.y);
    float insideBell = sideMask * topMask * botMask;

    if (insideBell > 0.001) {
        // Reconstruct true 3D curved dome normal for crisp translucent Fresnel edge glow
        float nx = clamp(bp.x / max(halfW, 0.001), -1.0, 1.0);
        float ny = clamp(yDome * 0.86, 0.0, 0.94);
        float nz = sqrt(max(0.0, 1.0 - min(0.992, nx * nx * 0.85 + ny * ny * 0.34)));
        float fresnel = pow(1.0 - nz, 2.2);

        // Crisp 3D meridian bioluminescent canals curving gracefully over the smooth glass dome
        float lon = asin(nx);
        float ribMask = smoothstep(0.04, 0.26, yDome) * (1.0 - smoothstep(0.78, 0.99, yDome));
        float ribs = pow(0.5 + 0.5 * cos(lon * 12.0), 6.0) * ribMask;
        float ribPulse = 0.55 + 0.45 * sin(yDome * 10.0 + swimPhase * 2.1 - seed * 3.0);
        ribs *= ribPulse * (0.72 + u_bass * 0.72 + u_drum * 0.65);

        // Fine glowing bioluminescent micro-dots across the translucent dome
        float spots = pow(vnoise2(vec2(lon * 11.0, yDome * 14.0 - swimPhase * 0.2) + seed * 17.0), 4.8);

        // Vibrant glowing inner nucleus / clover-shaped gonads suspended inside the dome
        vec2 cCenter = bp - vec2(0.0, 0.145);
        float innerVeil = exp(-dot(cCenter * vec2(1.45, 1.85), cCenter * vec2(1.45, 1.85)) * 12.5);
        float clover = exp(-length((bp - vec2(0.056, 0.165)) * vec2(1.75, 1.35)) * 18.0)
                     + exp(-length((bp - vec2(-0.056, 0.165)) * vec2(1.75, 1.35)) * 18.0)
                     + exp(-length((bp - vec2(0.0, 0.215)) * vec2(1.55, 1.55)) * 17.0);

        // Translucent glassy membrane with vivid Fresnel outline & luminous inner organs
        vec3 bell = rimCol * (0.075 + fresnel * 1.05);
        bell += mix(rimCol, vec3(0.88, 0.98, 1.0), 0.32) * ribs * 0.58;
        bell += rimCol * spots * 0.42 * (0.55 + u_treble * 0.88);
        bell += coreCol * (innerVeil * 0.54 + clover * 0.44) * (0.85 + u_bass * 0.44 + u_mid * 0.30);

        // Crisp glowing scalloped bell margin lip
        float lipDist = abs(bp.y - (rimScallop + 0.014));
        float lipGlow = exp(-lipDist * 62.0) * (0.45 + 0.55 * nz);
        bell += mix(rimCol, coreCol, 0.38) * lipGlow * (0.82 + u_drum * 0.45);

        // Glossy top-right underwater caustic reflection gleam on the smooth glass dome
        vec2 specP = bp - vec2(halfW * 0.34, H * 0.64);
        float spec = exp(-dot(specP, specP) * 78.0) * nz;
        bell += mix(rimCol, vec3(0.84, 0.98, 1.0), 0.70) * spec * 0.42;

        glow += bell * insideBell;
    }

    // Seamless radial outer bioluminescent aura around the bell (zero box cutoff!)
    vec2 auraP = (bp - vec2(0.0, H * 0.42)) / vec2(R * 1.04, H * 0.60);
    float auraDist = max(0.0, length(auraP) - 0.80);
    float halo = exp(-auraDist * 3.8) * (1.0 - smoothstep(0.65, 1.45, auraDist));
    glow += mix(rimCol, coreCol, 0.38) * halo * (0.17 + u_bass * 0.14 + u_drum * 0.12);

    // Subtle 3D back-rim underside ellipse showing the hollow bell opening
    vec2 backLip = vec2(bp.x / (R * 0.96), (bp.y + 0.012) / 0.052);
    float ringD = abs(length(backLip) - 1.0);
    float backRing = exp(-ringD * 15.0) * (1.0 - smoothstep(-0.025, 0.018, bp.y));
    glow += coreCol * backRing * 0.22;

    return glow * depthFade;
}

// Multi-layer organic bioluminescent plankton motes (rotated grids so zero grid regularity)
vec3 planktonLayer(vec2 uv, float scale, float speed, float angle, float seed, vec3 colA, vec3 colB) {
    vec2 p = rot2(angle) * (uv * scale);
    p.y -= u_time * speed + u_audioTime * speed * 0.55;
    p.x += sin(p.y * 0.38 + u_time * 0.55 + seed) * 0.42;

    vec2 id = floor(p);
    vec2 f = fract(p) - 0.5;

    float r = hash21(id + seed * 37.0);
    if (r < 0.72) return vec3(0.0);

    vec2 off = vec2(fract(r * 19.3), fract(r * 73.1)) - 0.5;
    vec2 d = f - off * 0.76;
    float dist = length(d);

    float size = mix(0.026, 0.090, fract(r * 41.7));
    float core = 1.0 - smoothstep(size * 0.15, size, dist);
    float halo = exp(-dist * 14.5) * 0.32;

    float twinkle = 0.48 + 0.52 * sin(u_time * (2.6 + fract(r * 13.0) * 4.2) + r * 90.0);
    vec3 col = mix(colA, colB, fract(r * 29.7));
    return col * (core + halo) * twinkle * (0.48 + u_treble * 1.15 + u_drum * 0.22);
}

// Organic bioluminescent abyssal coral reef, swaying sea-anemones & spectrum wave driven by u_spectrum[24]
vec3 renderReef(vec2 uv, vec2 normUV, inout vec3 col) {
    float spec = sampleSpectrum(normUV.x);
    float specSmooth = sampleSpectrum(clamp(normUV.x + 0.025, 0.0, 1.0)) * 0.25
                     + spec * 0.5
                     + sampleSpectrum(clamp(normUV.x - 0.025, 0.0, 1.0)) * 0.25;

    // Multi-scale undulating deep-sea coral reef ridge + smooth spectrum swell
    float terrain = -0.452
        + 0.036 * sin(uv.x * 2.5 + 0.5)
        + 0.022 * sin(uv.x * 6.1 - 1.1)
        + 0.034 * fbm2(vec2(uv.x * 4.8 + u_time * 0.025, 2.3))
        + specSmooth * (0.092 + u_bass * 0.030);

    // Organic coral heads & rocky formations along the reef crest
    float coralHeads = pow(vnoise2(vec2(uv.x * 14.0, 1.4)), 1.8) * 0.036 * (0.55 + spec * 0.85)
                     + pow(vnoise2(vec2(uv.x * 29.0 + sin(u_time * 1.2 + uv.x * 5.0) * 0.18, 4.7)), 2.2) * 0.018 * (0.4 + spec);
    float crestY = terrain + coralHeads;
    float dCrest = uv.y - crestY;

    // Bioluminescent palette sweeping smoothly from aquamarine -> cyan -> orchid violet -> coral pink
    vec3 reefCol = mix(
        vec3(0.04, 0.92, 0.86),
        vec3(0.76, 0.20, 0.98),
        0.5 + 0.5 * sin(normUV.x * 4.8 - u_time * 0.35 + spec * 1.4)
    );
    reefCol = mix(reefCol, vec3(1.0, 0.24, 0.68), smoothstep(0.58, 0.92, spec));

    // Standalone dark volcanic seabed silhouette with glowing bioluminescent coral veins inside
    if (u_blendMode == 0 && dCrest < 0.01) {
        float rockMask = 1.0 - smoothstep(-0.007, 0.005, dCrest);
        vec3 rockCol = vec3(0.005, 0.011, 0.026);
        float rimPen = exp(min(0.0, dCrest) * 20.0);
        float veins = pow(vnoise2(vec2(uv.x * 19.0, uv.y * 25.0 - u_time * 0.12)), 3.5);
        rockCol += reefCol * (0.14 + veins * (0.58 + spec * 0.95)) * rimPen;
        col = mix(col, rockCol, rockMask);
    }

    // Silky bioluminescent spectrum wave crest & soft upward underwater scatter
    float crestRibbon = exp(-abs(dCrest) * 85.0) * (0.72 + spec * 0.95);
    float crestGlow = exp(-max(0.0, dCrest) * 18.0) * smoothstep(-0.022, 0.003, dCrest) * (0.28 + spec * 0.52);

    // Delicate swaying sea-anemone wisps curving gently in underwater currents above coral clusters
    vec3 fronds = vec3(0.0);
    if (dCrest > -0.008 && dCrest < 0.075) {
        float hAbove = max(0.0, dCrest);
        float sway = sin(u_time * 1.8 + u_audioTime * 0.75 + uv.x * 8.0 + hAbove * 28.0) * hAbove * 9.5;
        float cluster = smoothstep(0.38, 0.75, vnoise2(vec2(uv.x * 9.5, 2.7)));
        float tendrils = pow(vnoise2(vec2(uv.x * 54.0 + sway, hAbove * 14.0 + 3.1)), 3.2);
        float heightMask = smoothstep(-0.004, 0.006, dCrest) * (1.0 - smoothstep(0.012, 0.036 + spec * 0.036, dCrest));
        vec3 frondCol = mix(vec3(0.10, 1.0, 0.88), vec3(1.0, 0.30, 0.82), vnoise2(vec2(uv.x * 6.0, 8.1)));
        fronds = frondCol * tendrils * cluster * heightMask * (0.85 + u_treble * 0.78 + spec * 0.55);
    }

    return reefCol * (crestRibbon + crestGlow * 0.58) + fronds;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 normUV = fragCoord / u_resolution;
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Layer 2 Overlay support: pure black background when u_blendMode != 0
    vec3 col = vec3(0.0);
    if (u_blendMode == 0) {
        // Lush deep-sea midnight-to-twilight vertical gradient
        float h = clamp(normUV.y, 0.0, 1.0);
        vec3 abyss = vec3(0.003, 0.009, 0.028);
        vec3 midSea = vec3(0.009, 0.048, 0.118);
        vec3 twilight = vec3(0.018, 0.148, 0.255);
        col = mix(abyss, midSea, smoothstep(0.0, 0.56, h));
        col = mix(col, twilight, smoothstep(0.52, 1.0, h));

        // Subtle ambient underwater current haze
        float haze = fbm2(uv * vec2(2.2, 3.0) + vec2(u_time * 0.05, -u_time * 0.08));
        col += vec3(0.014, 0.082, 0.145) * haze * (0.40 + h * 0.75) * (0.8 + u_mid * 0.35);

        // Volumetric underwater caustic light rays from above
        col += causticRays(uv);
    }

    // Far-depth drifting bioluminescent plankton
    col += planktonLayer(uv, 16.0, 0.14, 0.37, 1.3, vec3(0.10, 0.88, 1.0), vec3(0.68, 0.32, 1.0)) * 0.55;
    col += planktonLayer(uv, 9.5,  0.20, 1.18, 3.1, vec3(0.16, 1.0, 0.86), vec3(0.95, 0.30, 0.82)) * 0.62;

    // 5 translucent neon jellyfish arranged in rich depth parallax with graceful visual separation
    float bob = u_time * 0.28 + u_audioTime * 0.16;

    // 5. Distant deep sapphire-violet jelly (upper-left background)
    col += drawJellyfish(
        uv,
        vec2(-0.68 + sin(bob * 0.45 + 1.2) * 0.06, 0.24 + sin(bob * 0.65 + 2.1) * 0.08),
        0.33, 0.20, 4.1,
        vec3(0.28, 0.56, 1.0), vec3(0.88, 0.26, 1.0), vec3(0.20, 0.68, 1.0),
        0.66
    );

    // 4. Mid-far emerald-aqua jelly (upper-right background)
    col += drawJellyfish(
        uv,
        vec2(0.65 + sin(bob * 0.52 + 2.7) * 0.06, 0.22 + sin(bob * 0.72 + 0.6) * 0.08),
        0.38, -0.20, 2.7,
        vec3(0.08, 0.96, 0.82), vec3(0.36, 0.52, 1.0), vec3(0.12, 0.88, 0.98),
        0.80
    );

    // 3. Mid-ground ultraviolet-indigo jelly (lower-left foreground flank)
    col += drawJellyfish(
        uv,
        vec2(-0.52 + sin(bob * 0.58 + 4.0) * 0.06, -0.04 + sin(bob * 0.78 + 4.4) * 0.07),
        0.44, 0.14, 1.8,
        vec3(0.64, 0.26, 1.0), vec3(0.12, 0.96, 0.98), vec3(0.86, 0.26, 0.94),
        0.92
    );

    // 2. Hero Foreground Right: Electric Magenta-Rose bell with Glowing Cyan-Aqua core
    col += drawJellyfish(
        uv,
        vec2(0.27 + sin(bob * 0.48 + 0.8) * 0.06, 0.08 + sin(bob * 0.68 + 1.5) * 0.08),
        0.56, -0.15, 0.9,
        vec3(1.0, 0.18, 0.72), vec3(0.14, 0.96, 1.0), vec3(0.95, 0.34, 0.92),
        1.02
    );

    // 1. Hero Foreground Center-Left: Radiant Electric Cyan bell with Hot Magenta-Violet core
    col += drawJellyfish(
        uv,
        vec2(-0.14 + sin(bob * 0.44 + 3.2) * 0.055, 0.17 + sin(bob * 0.62 + 3.6) * 0.075),
        0.62, 0.11, 0.15,
        vec3(0.06, 0.94, 1.0), vec3(1.0, 0.20, 0.70), vec3(0.24, 0.78, 1.0),
        1.08
    );

    // Foreground sparkling plankton bokeh motes
    col += planktonLayer(uv, 5.4, 0.28, 2.05, 5.7, vec3(0.20, 1.0, 0.92), vec3(1.0, 0.36, 0.85)) * 0.75;

    // Bioluminescent coral/anemone reef wave at the ocean floor driven by u_spectrum[24]
    col += renderReef(uv, normUV, col);

    // Subtle deep-sea framing vignette (standalone only)
    if (u_blendMode == 0) {
        float vig = 1.0 - dot(uv * vec2(0.48, 0.64), uv * vec2(0.48, 0.64));
        col *= clamp(vig * 1.06, 0.46, 1.0);
    }

    // Color-preserving filmic roll-off so intense neon cores stay vividly saturated
    float luma = max(col.r, max(col.g, col.b));
    col = col * (1.0 / (1.0 + luma * 0.42));
    return pow(max(col, 0.0), vec3(0.96));
}
