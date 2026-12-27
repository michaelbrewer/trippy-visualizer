// Flying Between Mountains — Audio-reactive 3D canyon flight (OpenGL 4.1 GLSL)
// Reacts to: u_bass (mountain surge & sun pulse), u_mid (ridge glow), u_treble (stars & sky shimmer), u_drum (warp flash)

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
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

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.52;
    mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 5; i++) {
        v += a * vnoise2(p);
        p = rot * p * 2.05 + vec2(13.7, 7.3);
        a *= 0.48;
    }
    return v;
}

float valleyCenter(float z) {
    return sin(z * 0.14) * 3.8 + cos(z * 0.065) * 2.2;
}

float terrainHeight(vec2 xz) {
    float cx = valleyCenter(xz.y);
    float distFromCenter = abs(xz.x - cx);
    // Smooth canyon floor that rises steeply into twin mountain ranges
    float canyon = smoothstep(1.1, 7.8, distFromCenter);

    float ridgeNoise = fbm(xz * 0.16);
    float peaks = pow(ridgeNoise, 1.35) * (6.2 + u_bass * 2.6 + u_drum * 1.4);

    // Spectrum waves rippling along mountain walls
    int specIdx = int(clamp(distFromCenter * 2.2, 0.0, 23.0));
    float specLift = u_spectrum[specIdx] * 1.35 * canyon;

    // Gentle reflective river/valley floor ripple
    float floorRipple = sin(xz.y * 0.9 - u_audioTime * 3.0) * 0.08 * (1.0 - canyon);
    return canyon * (peaks + 0.8 + specLift) + floorRipple;
}

vec3 calcNormal(vec2 xz, float eps) {
    float hL = terrainHeight(xz - vec2(eps, 0.0));
    float hR = terrainHeight(xz + vec2(eps, 0.0));
    float hD = terrainHeight(xz - vec2(0.0, eps));
    float hU = terrainHeight(xz + vec2(0.0, eps));
    return normalize(vec3(hL - hR, 2.0 * eps, hD - hU));
}

vec3 skyColor(vec3 rd, vec3 fwd, vec2 uv) {
    float horizon = exp(-max(rd.y, 0.0) * 5.0);
    vec3 zenith = vec3(0.02, 0.015, 0.08);
    vec3 midSky = vec3(0.14, 0.03, 0.28) * (1.0 + u_mid * 0.45);
    vec3 glow = vec3(1.0, 0.24, 0.56) * (0.65 + u_bass * 0.5 + u_drum * 0.35);

    vec3 col = mix(zenith, midSky, clamp(1.0 - rd.y * 2.4, 0.0, 1.0));
    col += glow * horizon * 0.85;

    // Striped synthwave sun framed straight down the canyon horizon
    vec3 sunDir = normalize(vec3(fwd.x * 0.85, 0.21 + u_bass * 0.025, max(0.35, fwd.z)));
    float sunDot = dot(rd, sunDir);
    float sunDisc = smoothstep(0.985 - u_bass * 0.004, 0.990, sunDot);
    float stripes = smoothstep(0.0, 0.22, sin((rd.y - 0.12) * 165.0 - u_time * 1.5) + (rd.y - 0.18) * 8.0);
    vec3 sunCol = mix(vec3(1.0, 0.18, 0.52), vec3(1.0, 0.88, 0.35), clamp((rd.y - 0.10) * 6.0, 0.0, 1.0));
    col += sunCol * sunDisc * mix(0.22, 1.0, stripes) * (1.3 + u_drum * 0.55);
    col += vec3(1.0, 0.35, 0.65) * pow(max(sunDot, 0.0), 18.0) * (0.45 + u_bass * 0.55);

    // Audio-reactive aurora ribbons & round twinkling starfield
    if (rd.y > 0.04) {
        vec2 starCoord = rd.xy / max(rd.z, 0.25) * 65.0;
        vec2 starGrid = floor(starCoord);
        vec2 starF = fract(starCoord) - 0.5;
        float starRnd = hash21(starGrid);
        if (starRnd > 0.955) {
            vec2 off = vec2(fract(starRnd * 37.1), fract(starRnd * 79.3)) - 0.5;
            float star = smoothstep(0.24, 0.03, length(starF - off * 0.45));
            float twinkle = 0.55 + 0.45 * sin(u_time * 5.0 + starRnd * 90.0);
            col += vec3(0.78, 0.92, 1.0) * star * twinkle * (0.65 + u_treble * 1.3);
        }
        float aurora = sin(rd.x * 7.0 + u_time * 0.6) * cos(rd.x * 13.0 - u_audioTime * 0.4);
        float auroraBand = exp(-abs(rd.y - 0.32 - aurora * 0.06) * 18.0);
        col += vec3(0.1, 0.95, 0.85) * auroraBand * (0.12 + u_treble * 0.45);
    }

    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    float travelZ = u_audioTime * 5.2 + u_time * 1.5;
    float camX = valleyCenter(travelZ);
    float lookX = valleyCenter(travelZ + 6.5);
    float bankAngle = clamp((lookX - camX) * -0.09, -0.35, 0.35);

    vec3 ro = vec3(camX, 1.75 + sin(u_time * 0.8) * 0.2 + u_drum * 0.18, travelZ);
    vec3 target = vec3(lookX, 1.35 + u_bass * 0.15, travelZ + 7.5);

    vec3 fwd = normalize(target - ro);
    vec3 worldUp = vec3(sin(bankAngle), cos(bankAngle), 0.0);
    vec3 right = normalize(cross(worldUp, fwd));
    vec3 up = cross(fwd, right);

    vec3 rd = normalize(fwd + uv.x * right * 1.15 + uv.y * up * 1.15);

    // Raymarch terrain
    float t = 0.2;
    float maxT = 56.0;
    bool hit = false;
    vec3 hitPos = vec3(0.0);

    for (int i = 0; i < 84; i++) {
        vec3 p = ro + rd * t;
        float h = terrainHeight(p.xz);
        float d = p.y - h;
        if (d < 0.025 * t) {
            hit = true;
            hitPos = p;
            break;
        }
        t += max(0.08, d * 0.48);
        if (t > maxT) break;
    }

    vec3 bg = skyColor(rd, fwd, uv);
    if (!hit) {
        return bg;
    }

    vec3 n = calcNormal(hitPos.xz, 0.14);
    vec3 sunDir = normalize(vec3(0.0, 0.32, 1.0));
    float diff = max(dot(n, sunDir), 0.0);
    float rim = pow(1.0 - max(dot(n, -rd), 0.0), 3.0);

    // Neon topographic + wireframe synth grid over the mountains
    vec2 gridUV = abs(fract(hitPos.xz * 0.65 - 0.5) - 0.5) / fwidth(hitPos.xz * 0.65);
    float gridLine = 1.0 - min(min(gridUV.x, gridUV.y), 1.0);
    float contour = smoothstep(0.92, 0.99, abs(sin(hitPos.y * 4.5 - u_audioTime * 1.2)));

    float distCenter = abs(hitPos.x - valleyCenter(hitPos.z));
    float isValleyFloor = 1.0 - smoothstep(1.2, 2.6, distCenter);

    vec3 rockBase = mix(vec3(0.04, 0.02, 0.1), vec3(0.14, 0.05, 0.26), diff);
    vec3 gridCol = mix(vec3(0.05, 0.92, 1.0), vec3(1.0, 0.16, 0.72), clamp(hitPos.y * 0.22, 0.0, 1.0));
    vec3 floorGlow = vec3(0.1, 0.85, 1.0) * (0.4 + u_bass * 0.9);

    vec3 surf = rockBase;
    surf += gridCol * gridLine * (0.55 + u_mid * 0.65 + u_drum * 0.55);
    surf += vec3(1.0, 0.3, 0.8) * contour * (0.25 + u_treble * 0.8);
    surf += vec3(0.25, 0.8, 1.0) * rim * (0.4 + u_treble * 0.6);
    surf = mix(surf, surf + floorGlow * gridLine, isValleyFloor);

    // Snow/plasma tips on high peaks
    float peakHighlight = smoothstep(3.2, 6.2, hitPos.y);
    surf += vec3(0.85, 0.5, 1.0) * peakHighlight * (0.35 + u_bass * 0.65);

    // Distance atmospheric fog blending into horizon glow
    float fog = 1.0 - exp(-t * 0.042);
    vec3 fogCol = mix(vec3(0.18, 0.04, 0.3), vec3(0.95, 0.26, 0.55), clamp(0.4 + u_bass * 0.4, 0.0, 1.0));
    vec3 col = mix(surf, mix(bg, fogCol, 0.45), clamp(fog, 0.0, 1.0));

    // Subtle filmic tone map
    col = col / (1.0 + col * 0.35);
    return pow(max(col, 0.0), vec3(0.95));
}
