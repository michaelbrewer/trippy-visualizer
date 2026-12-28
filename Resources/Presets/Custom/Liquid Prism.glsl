// Liquid Prism — 3D raymarched liquid-chrome & iridescent glass metaballs (OpenGL 4.1 GLSL)
// Reacts to: u_bass (metaball merge swell & pulse), u_drum (radial mercury splash & core flash), u_mid (thin-film iridescence shift), u_treble (orbiting energy rings & prism sparkles), u_spectrum[24] (surface standing waves & smooth ring waveform)

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float hash21(vec2 p) {
    p = fract(p * vec2(234.34, 435.345));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

// Polynomial smooth-minimum for organic liquid mercury merging & tendrils
float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

// Smoothly interpolated 360-degree spectrum lookup (zero angular bin seams!)
float sampleSpectrumSmooth(float normPos) {
    float p = fract(normPos) * 24.0;
    int i0 = int(mod(floor(p), 24.0));
    int i1 = int(mod(float(i0) + 1.0, 24.0));
    float f = smoothstep(0.0, 1.0, fract(p));
    return mix(u_spectrum[i0], u_spectrum[i1], f);
}

// Vivid thin-film spectral iridescence palette (dichroic prism / liquid bismuth interference)
vec3 thinFilmSpectrum(float phase) {
    vec3 c = 0.50 + 0.50 * cos(6.2831853 * (phase + vec3(0.00, 0.33, 0.67)));
    return clamp(pow(max(c, 0.0), vec3(0.88)) * 1.22, 0.0, 1.45);
}

// High-contrast luxury studio reflection environment (deep obsidian valleys + blazing crisp softbox strips!)
vec3 studioEnv(vec3 d) {
    d = normalize(d);

    // True glossy obsidian dark base — essential for photoreal liquid chrome contrast!
    vec3 col = vec3(0.008, 0.010, 0.022);

    // 1. Razor-sharp overhead curved white softbox strip (classic automotive / liquid-chrome highlight)
    float topStrip = smoothstep(0.66, 0.88, d.y) * smoothstep(0.42, 0.06, abs(d.x - 0.14 * d.z));
    col += vec3(3.15, 3.22, 3.45) * topStrip;

    // 2. Secondary crisp angled architectural silver-white light strip
    float sideBar = exp(-abs(d.x * 0.72 + d.y * 0.69 - 0.40) * 28.0) * smoothstep(-0.3, 0.4, d.z);
    col += vec3(2.25, 2.55, 2.95) * sideBar;

    // 3. Electric cyan softbox lightbank on the left
    vec3 cyanAxis = normalize(vec3(-0.84, 0.34, 0.42));
    float cyanDot = dot(d, cyanAxis);
    col += vec3(0.06, 0.95, 1.0) * (smoothstep(0.82, 0.95, cyanDot) * 2.55 + pow(max(cyanDot, 0.0), 8.0) * 0.45) * (0.95 + u_treble * 0.35);

    // 4. Hot neon-magenta studio lightbank on the right
    vec3 magAxis = normalize(vec3(0.85, 0.20, -0.48));
    float magDot = dot(d, magAxis);
    col += vec3(1.0, 0.12, 0.64) * (smoothstep(0.80, 0.94, magDot) * 2.65 + pow(max(magDot, 0.0), 7.0) * 0.48) * (0.95 + u_bass * 0.42);

    // 5. Warm gold-amber floor reflector bounce for dramatic warm-vs-cool chrome richness
    vec3 goldAxis = normalize(vec3(0.24, -0.82, 0.52));
    float goldDot = dot(d, goldAxis);
    col += vec3(1.0, 0.56, 0.14) * (smoothstep(0.84, 0.96, goldDot) * 2.15 + pow(max(goldDot, 0.0), 9.0) * 0.32);

    // 6. Sharp undulating equatorial prism ribbon (produces crisp rainbow specular bands across mercury curves!)
    float az = atan(d.z, d.x);
    float waveY = 0.24 * sin(az * 2.0 + u_audioTime * 0.42) + 0.10 * cos(az * 3.0 - u_time * 0.35);
    float ribbonCore = exp(-abs(d.y - waveY) * 52.0);
    float ribbonGlow = exp(-abs(d.y - waveY) * 16.0);
    vec3 ribCol = thinFilmSpectrum(az * 0.3183 + u_audioTime * 0.08 + u_mid * 0.22);
    col += ribCol * (ribbonCore * 2.25 + ribbonGlow * 0.42) * (0.90 + u_mid * 0.45);

    // 7. Crisp upper-hemisphere ice-violet ring reflection
    float hiRibbon = exp(-abs(d.y - 0.54 + 0.07 * sin(az * 4.0 - u_time * 0.48)) * 42.0);
    col += vec3(0.75, 0.92, 1.0) * hiRibbon * (1.35 + u_treble * 0.55);

    return col;
}

// Sculptural metaball cluster: central liquid core + 6 merging chrome lobes + 5 splashing mercury droplets
float mapMetaballs(vec3 p) {
    float t = u_audioTime * 0.50 + u_time * 0.22;
    float splash = u_drum * 0.44 + u_bass * 0.16;
    float mergeK = 0.34 + u_bass * 0.12 - u_drum * 0.07;

    // Central breathing liquid-chrome core
    float coreR = 0.58 + u_bass * 0.11 + sin(t * 2.1) * 0.035;
    float d = length(p) - coreR;

    // 6 sculptural orbiting chrome lobes forming dynamic merging bridges & glossy domes
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float a = t * (0.62 + fi * 0.09) + fi * 1.0471975 + 0.4;
        float b = t * (0.44 - fi * 0.05) + fi * 1.618;
        float orbitR = (0.82 + 0.30 * sin(t * 0.90 + fi * 2.2)) + splash * (0.42 + 0.20 * mod(fi, 2.0));

        vec3 orbPos = vec3(
            cos(a) * cos(b * 0.58) * orbitR,
            sin(b) * (0.68 + splash * 0.28),
            sin(a) * cos(b * 0.58) * orbitR
        );
        int sIdx = int(mod(fi * 4.0, 24.0));
        float r = 0.33 + 0.07 * sin(fi * 2.5 + t) + u_spectrum[sIdx] * 0.085;
        d = smin(d, length(p - orbPos) - r, mergeK);
    }

    // 5 crisp splashing satellite mercury droplets orbiting just outside the core
    float dropK = 0.18 + u_bass * 0.07;
    for (int j = 0; j < 5; j++) {
        float fj = float(j);
        float a = -t * (0.95 + fj * 0.15) + fj * 1.256637 + 0.8;
        float rad = 1.18 + 0.24 * cos(t * 1.25 + fj * 2.1) + u_drum * 0.42;
        vec3 dropPos = vec3(
            cos(a) * rad,
            sin(a * 1.4 + fj * 1.3) * (0.78 + u_drum * 0.26),
            sin(a) * rad * 0.86
        );
        float r = 0.145 + 0.035 * sin(fj * 3.1) + u_treble * 0.035 + u_drum * 0.025;
        d = smin(d, length(p - dropPos) - r, dropK);
    }

    // Subtle acoustic standing-wave shimmer across the chrome skin
    float waveAmp = 0.011 + u_mid * 0.014 + u_spectrum[6] * 0.009;
    float ripple = sin(p.x * 5.6 + t * 2.2) * sin(p.y * 5.6 - t * 1.9) * sin(p.z * 5.6 + t * 1.7);
    d += ripple * waveAmp;

    return d;
}

vec3 calcNormal(vec3 p) {
    const float h = 0.0024;
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * mapMetaballs(p + k.xyy * h) +
        k.yyx * mapMetaballs(p + k.yyx * h) +
        k.yxy * mapMetaballs(p + k.yxy * h) +
        k.xxx * mapMetaballs(p + k.xxx * h)
    );
}

vec2 intersectSphere(vec3 ro, vec3 rd, float r) {
    float b = dot(ro, rd);
    float c = dot(ro, ro) - r * r;
    float h = b * b - c;
    if (h < 0.0) return vec2(-1.0);
    h = sqrt(h);
    return vec2(-b - h, -b + h);
}

// 3 razor-crisp tilted 3D orbiting treble energy rings with smooth interpolated spectrum waveform & exact 3D depth occlusion
vec3 evalOrbitRings(vec3 ro, vec3 rd, float maxT) {
    vec3 acc = vec3(0.0);
    float t = u_audioTime * 0.55 + u_time * 0.25;
    float trebleBoost = 0.72 + u_treble * 1.35 + u_drum * 0.45;

    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float tiltX = 0.52 + fi * 0.46 + sin(t * 0.34 + fi * 2.0) * 0.14;
        float tiltZ = (i == 0 ? 0.42 : (i == 1 ? -0.68 : 1.04)) + cos(t * 0.26 + fi) * 0.12;
        float spin  = t * (0.48 - fi * 0.18) + fi * 2.1;

        vec3 n = vec3(0.0, 1.0, 0.0);
        n.yz = rot2(tiltX) * n.yz;
        n.xy = rot2(tiltZ) * n.xy;
        n = normalize(n);

        vec3 refUp = (abs(n.y) < 0.95) ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
        vec3 rX = normalize(cross(refUp, n));
        vec3 rY = cross(n, rX);

        float denom = dot(rd, n);
        float edgeFade = smoothstep(0.015, 0.14, abs(denom));
        if (edgeFade <= 0.001) continue;
        float tPlane = -dot(ro, n) / denom;
        if (tPlane <= 0.1 || tPlane >= maxT) continue;

        vec3 q = ro + rd * tPlane;
        vec2 p2 = vec2(dot(q, rX), dot(q, rY));
        float r = length(p2);
        float ang = atan(p2.y, p2.x) + spin;
        float angNorm = fract(ang / 6.2831853);

        // Smoothly interpolated spectrum wave around the full 360° ring (zero radial bin seams!)
        float specW = sampleSpectrumSmooth(angNorm + fi * 0.33);
        float baseRadius = 1.46 + fi * 0.23 + u_bass * 0.05 + u_drum * 0.05;
        float waveOff = (sin(ang * (5.0 + fi * 2.0) - t * 3.0) * 0.022 + specW * 0.062) * (0.45 + u_treble * 0.85);
        float ringR = baseRadius + waveOff;

        // Angle-compensated razor-crisp optical laser filament
        float edgeComp = clamp(1.0 / max(abs(denom), 0.20), 1.0, 2.5);
        float dr = abs(r - ringR) / edgeComp;

        float filament = exp(-dr * 118.0);
        float tightGlow = exp(-dr * 28.0);
        float softAura = exp(-dr * 9.5);

        // Fast-orbiting luminous treble energy comets & micro-spark beads along each ring
        float comet1 = pow(0.5 + 0.5 * cos(ang * 2.0 - t * (2.8 + fi * 0.7)), 18.0);
        float comet2 = pow(0.5 + 0.5 * cos(ang * 4.0 + t * (2.1 + fi * 0.5) + fi), 32.0);
        float sparkBeads = pow(0.5 + 0.5 * cos(ang * 18.0 - t * 5.2 + fi * 2.0), 14.0) * u_treble;
        float arcFade = 0.42 + 0.58 * pow(0.5 + 0.5 * sin(ang * (2.0 + fi) - t * 1.4), 1.5);

        vec3 ringHue = thinFilmSpectrum(angNorm + fi * 0.32 + u_audioTime * 0.10);
        vec3 coreCol = mix(ringHue, vec3(0.96, 0.99, 1.0), 0.68);

        acc += (coreCol * filament * (1.45 + comet1 * 1.9 + comet2 * 1.6 + sparkBeads * 1.4)
              + ringHue * tightGlow * (0.42 + comet1 * 0.55)
              + ringHue * softAura * 0.09) * arcFade * edgeFade * trebleBoost;
    }

    return acc;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Cinematic studio orbit camera framing all 3 rings & floating liquid-chrome sculpture cleanly
    float camAng = u_time * 0.15 + u_audioTime * 0.075;
    float camElev = 0.22 + sin(u_time * 0.21) * 0.16;
    float camDist = 5.45 - u_bass * 0.18;

    vec3 ro = vec3(
        sin(camAng) * cos(camElev) * camDist,
        sin(camElev) * camDist,
        cos(camAng) * cos(camElev) * camDist
    );
    vec3 fwd = normalize(-ro);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 rd = normalize(fwd + uv.x * right * 0.95 + uv.y * up * 0.95);

    // Background: deep luxury dark studio void (standalone) OR pure black (Layer 2 Overlay mode)
    vec3 col = vec3(0.0);
    if (u_blendMode == 0) {
        float rad = length(uv);
        vec3 voidEdge = vec3(0.004, 0.005, 0.013);
        vec3 voidCore = vec3(0.016, 0.015, 0.038);
        col = mix(voidCore, voidEdge, smoothstep(0.0, 0.92, rad));

        // Subtle studio radial backlight behind the chrome sculpture
        float aura = exp(-rad * 3.4);
        vec3 auraCol = mix(vec3(0.06, 0.42, 0.88), vec3(0.76, 0.12, 0.58), 0.5 + 0.5 * sin(uv.x * 2.4 + u_time * 0.35));
        col += auraCol * aura * (0.075 + u_bass * 0.085 + u_drum * 0.055);

        // Crisp delicate floating studio prism dust motes twinkling on treble
        vec2 dustUV = uv * 32.0 + vec2(u_time * 0.10, -u_time * 0.07);
        vec2 dId = floor(dustUV);
        vec2 dF = fract(dustUV) - 0.5;
        float dRnd = hash21(dId);
        if (dRnd > 0.958) {
            vec2 jit = vec2(fract(dRnd * 47.3), fract(dRnd * 91.7)) - 0.5;
            float mote = smoothstep(0.17, 0.015, length(dF - jit * 0.55));
            float tw = 0.45 + 0.55 * sin(u_time * 3.8 + dRnd * 70.0);
            col += thinFilmSpectrum(dRnd + u_time * 0.05) * mote * tw * (0.20 + u_treble * 0.48);
        }
    }

    // Raymarch liquid-chrome metaballs inside tight bounding sphere (<= 48 steps)
    vec2 bounds = intersectSphere(ro, rd, 2.75);
    bool hit = false;
    float hitT = 100.0;
    vec3 hitPos = vec3(0.0);
    float minGlowD = 10.0;

    if (bounds.y > 0.0) {
        float t = max(bounds.x, 0.05);
        float tEnd = bounds.y;
        for (int i = 0; i < 48; i++) {
            vec3 p = ro + rd * t;
            float d = mapMetaballs(p);
            minGlowD = min(minGlowD, d);
            if (d < 0.0018) {
                hit = true;
                hitT = t;
                hitPos = p;
                break;
            }
            t += d * 0.90;
            if (t > tEnd) break;
        }
    }

    if (hit) {
        vec3 N = calcNormal(hitPos);
        vec3 V = -rd;
        float ndv = clamp(dot(N, V), 0.0, 1.0);

        // Sculptural crease AO gives deep liquid-mercury folds where metaballs merge
        float ao = clamp(mapMetaballs(hitPos + N * 0.16) / 0.16, 0.0, 1.0);
        ao = 0.24 + 0.76 * smoothstep(0.0, 1.0, ao);

        // 1. High-contrast liquid-chrome mirror reflection + subtle prismatic edge dispersion
        vec3 R = reflect(-V, N);
        float dispAmt = 0.026 + (1.0 - ndv) * 0.030;
        vec3 Rr = normalize(R + N * dispAmt);
        vec3 Rb = normalize(R - N * dispAmt);
        vec3 chromeRefl = vec3(
            studioEnv(Rr).r,
            studioEnv(R).g,
            studioEnv(Rb).b
        );

        // 2. Iridescent optical glass chromatic dispersion (distinct R/G/B refractive paths!)
        vec3 refrR = refract(-V, N, 0.62);
        vec3 refrG = refract(-V, N, 0.70);
        vec3 refrB = refract(-V, N, 0.78);
        if (dot(refrR, refrR) < 0.001) refrR = R;
        if (dot(refrG, refrG) < 0.001) refrG = R;
        if (dot(refrB, refrB) < 0.001) refrB = R;
        vec3 glassDisp = vec3(
            studioEnv(refrR).r,
            studioEnv(refrG).g,
            studioEnv(refrB).b
        );
        // Physically bend any background energy rings right through the curved liquid-glass lens!
        glassDisp += evalOrbitRings(hitPos + refrG * 0.04, refrG, 12.0) * 0.45;

        // 3. Physical thin-film rainbow interference driven by view angle, curvature & mid energy
        float filmPhase = 2.45 * pow(1.0 - ndv, 1.4)
                        + dot(hitPos, vec3(0.36, 0.52, 0.28))
                        + u_audioTime * 0.14 + u_mid * 0.36;
        vec3 irid = thinFilmSpectrum(filmPhase);
        vec3 iridRim = thinFilmSpectrum(filmPhase + 0.38);

        // Fresnel blend: crisp dispersive prism crystal inside -> blazing iridescent liquid chrome toward the rim
        float fresnel = 0.34 + 0.66 * pow(1.0 - ndv, 2.4);

        // Subtle deep-prism caustic core glint pulsing cleanly on bass/drum (without washing out dark chrome valleys!)
        float caustic = pow(max(dot(reflect(-V, N), normalize(vec3(0.2, 0.8, 0.5))), 0.0), 4.0);
        vec3 innerPrism = irid * (0.14 + caustic * 0.45) * (0.45 + u_bass * 0.65 + u_drum * 0.55);

        vec3 chromeTint = mix(vec3(0.95, 0.98, 1.0), irid, 0.42 + (1.0 - ndv) * 0.38 + u_mid * 0.16);
        vec3 surf = mix(glassDisp * mix(vec3(0.85), irid, 0.55) + innerPrism, chromeRefl * chromeTint, fresnel);
        surf *= ao;

        // 4. Razor-crisp multi-point studio specular highlights (true liquid-metal sparkle!)
        vec3 L1 = normalize(vec3(0.52, 0.84, 0.42));   // Blazing white key light
        vec3 L2 = normalize(vec3(-0.80, 0.36, 0.48));  // Electric cyan fill
        vec3 L3 = normalize(vec3(0.78, -0.20, -0.58)); // Hot magenta rim

        float spec1 = pow(max(dot(N, normalize(L1 + V)), 0.0), 220.0);
        float spec2 = pow(max(dot(N, normalize(L2 + V)), 0.0), 120.0);
        float spec3 = pow(max(dot(N, normalize(L3 + V)), 0.0), 96.0);

        surf += vec3(1.0, 0.99, 1.0) * spec1 * 2.8;
        surf += vec3(0.14, 0.96, 1.0) * spec2 * (1.35 + u_treble * 0.65);
        surf += vec3(1.0, 0.18, 0.72) * spec3 * (1.25 + u_bass * 0.60);

        // Vivid dichroic rainbow Fresnel edge highlight
        float rimGlow = pow(1.0 - ndv, 3.8);
        surf += iridRim * rimGlow * (1.55 + u_mid * 0.60 + u_drum * 0.55);

        // Keep chrome silhouette solid above lumaKey floor in Layer 2 Overlay mode
        if (u_blendMode == 1) {
            surf = max(surf, irid * 0.15);
        }

        col = surf;
    } else if (minGlowD < 1.2) {
        // Tight, sleek optical prism aura hugging the liquid-chrome contour (never muddy!)
        float halo = exp(-minGlowD * 16.5);
        vec3 haloCol = thinFilmSpectrum(atan(uv.y, uv.x) * 0.159 + u_audioTime * 0.14);
        float haloGain = (u_blendMode == 0) ? (0.30 + u_bass * 0.24 + u_drum * 0.22) : (0.20 + u_bass * 0.18);
        col += haloCol * halo * haloGain;
    }

    // Add 3D orbiting treble energy rings in front of the metaballs (or across the studio void)
    col += evalOrbitRings(ro, rd, hit ? hitT : 100.0);

    // ACES filmic tone map preserving razor-crisp specular peaks & deep liquid-chrome contrast
    col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
    return clamp(col, 0.0, 1.0);
}
