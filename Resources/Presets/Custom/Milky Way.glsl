// Milky Way — Volumetric 3D spiral galaxy & audio-reactive nebula (OpenGL 4.1 GLSL)
// Reacts to: u_bass (galactic core & spiral surge), u_mid (nebula filaments), u_treble (star sparkle), u_drum (supernova rings)

float hash31(vec3 p) {
    p = fract(p * vec3(443.897, 441.423, 437.195));
    p += dot(p, p.yzx + 19.19);
    return fract((p.x + p.y) * p.z);
}

float hash21(vec2 p) {
    p = fract(p * vec2(234.34, 435.345));
    p += dot(p, p + 34.23);
    return fract(p.x * p.y);
}

float vnoise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);

    float n000 = hash31(i + vec3(0, 0, 0));
    float n100 = hash31(i + vec3(1, 0, 0));
    float n010 = hash31(i + vec3(0, 1, 0));
    float n110 = hash31(i + vec3(1, 1, 0));
    float n001 = hash31(i + vec3(0, 0, 1));
    float n101 = hash31(i + vec3(1, 0, 1));
    float n011 = hash31(i + vec3(0, 1, 1));
    float n111 = hash31(i + vec3(1, 1, 1));

    float nx00 = mix(n000, n100, f.x);
    float nx10 = mix(n010, n110, f.x);
    float nx01 = mix(n001, n101, f.x);
    float nx11 = mix(n011, n111, f.x);

    float nxy0 = mix(nx00, nx10, f.y);
    float nxy1 = mix(nx01, nx11, f.y);
    return mix(nxy0, nxy1, f.z);
}

float fbm3(vec3 p) {
    float v = 0.0;
    float a = 0.5;
    for (int i = 0; i < 4; i++) {
        v += a * vnoise3(p);
        p = p * 2.07 + vec3(7.1, 13.3, 5.7);
        a *= 0.5;
    }
    return v;
}

mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

// Crisp round 3D direction-based stars (zero atan seam, zero horizontal stretching)
vec3 starField3D(vec3 rd, float scale, float densityCut, float sparkle) {
    vec3 p = rd * scale;
    vec3 id = floor(p);
    vec3 f = fract(p) - 0.5;
    float n = hash31(id);
    if (n < densityCut) return vec3(0.0);
    vec3 jitter = vec3(fract(n * 31.7), fract(n * 73.1), fract(n * 119.3)) - 0.5;
    float d = length(f - jitter * 0.55);
    float star = smoothstep(0.18, 0.015, d);
    float tw = 0.65 + 0.35 * sin(u_time * (2.5 + fract(n * 11.0) * 4.5) + n * 50.0);
    vec3 hue = mix(vec3(0.65, 0.84, 1.0), vec3(1.0, 0.86, 0.68), fract(n * 53.7));
    if (fract(n * 19.3) > 0.82) hue = vec3(0.95, 0.52, 1.0);
    return hue * star * tw * (0.55 + sparkle * 0.9);
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Elevated orbital perspective showing full 3D spiral arms cleanly
    float orbitAngle = u_time * 0.09 + u_audioTime * 0.04;
    float tilt = 0.78 + sin(u_time * 0.13) * 0.14;

    vec3 ro = vec3(sin(orbitAngle) * 5.2, sin(tilt) * 3.8, cos(orbitAngle) * 5.2);
    vec3 fwd = normalize(-ro);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 rd = normalize(fwd + uv.x * right * 1.0 + uv.y * up * 1.0);

    // Deep space background with crisp round 3D stars
    vec3 col = vec3(0.006, 0.005, 0.018);
    col += starField3D(rd, 75.0, 0.965, u_treble);
    col += starField3D(rd + vec3(0.37, 0.19, 0.61), 130.0, 0.975, u_treble * 1.1) * 0.7;

    // Volumetric raymarch through the spiral galaxy plane
    vec3 accum = vec3(0.0);
    float t = 1.6;
    for (int i = 0; i < 56; i++) {
        vec3 p = ro + rd * t;
        float r = length(p.xz);
        float y = p.y;

        // Vertical disk thickness tapers outward from the bright bulge
        float thickness = 0.20 + exp(-r * 1.6) * 0.36;
        float diskMask = exp(-(y * y) / (thickness * thickness));
        float radialMask = exp(-r * 0.48) * smoothstep(5.8, 1.8, r);

        if (diskMask * radialMask > 0.005) {
            float angle = atan(p.z, p.x);
            float swirl = angle + r * (2.55 + u_bass * 0.14) - u_audioTime * 0.22;

            // Distinct luminous twin spiral arms + secondary star-forming spurs
            float arms = pow(0.5 + 0.5 * cos(swirl * 2.0), 2.4);
            float spurs = pow(0.5 + 0.5 * cos(swirl * 4.0 + 1.3), 2.0);

            vec3 sampleP = vec3(rot2(r * 0.6 - u_audioTime * 0.08) * p.xz * 1.25, y * 3.2);
            float cloud = fbm3(sampleP);
            float dustLane = smoothstep(0.36, 0.72, fbm3(sampleP * 1.8 + vec3(4.2)));

            int specIdx = int(clamp(r * 4.5, 0.0, 23.0));
            float spec = u_spectrum[specIdx];

            float density = diskMask * radialMask * (0.14 + arms * 1.15 + spurs * 0.28) * cloud;
            density *= (1.0 - dustLane * 0.52);
            density *= (0.75 + spec * 0.95 + u_mid * 0.35);

            // Rich palette: warm amber-gold bulge -> electric cyan & magenta arms -> deep violet rim
            vec3 coreCol = vec3(1.0, 0.82, 0.54) * (1.2 + u_bass * 0.65 + u_drum * 0.45);
            vec3 armCol = mix(vec3(0.14, 0.72, 1.0), vec3(0.95, 0.22, 0.88), clamp(cloud * 1.35, 0.0, 1.0));
            vec3 rimCol = vec3(0.32, 0.12, 0.78);

            vec3 nebulaCol = mix(coreCol, armCol, smoothstep(0.35, 1.45, r));
            nebulaCol = mix(nebulaCol, rimCol, smoothstep(2.4, 4.6, r));

            float ringRadius = fract(u_beatCount * 0.17 + u_time * 0.18) * 3.8;
            float ring = exp(-abs(r - ringRadius) * 8.0) * u_drum * 0.85;
            nebulaCol += vec3(0.45, 0.92, 1.0) * ring;

            float starKnot = pow(max(0.0, vnoise3(sampleP * 5.8) - 0.74) / 0.26, 3.0);
            nebulaCol += vec3(0.92, 0.97, 1.0) * starKnot * (1.1 + u_treble * 2.2);

            accum += nebulaCol * density * 0.115;
        }

        t += 0.155;
    }

    // Tight galactic core bloom (keeps spiral arms crisp instead of washing them out)
    float coreAlign = max(dot(rd, normalize(-ro)), 0.0);
    accum += vec3(1.0, 0.82, 0.56) * pow(coreAlign, 95.0) * (0.85 + u_bass * 0.65 + u_drum * 0.55);
    accum += vec3(0.42, 0.24, 0.92) * pow(coreAlign, 12.0) * (0.16 + u_mid * 0.22);

    col += accum;

    col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
    return col;
}
