// Black Hole — Relativistic gravitational lensing & plasma accretion disk (OpenGL 4.1 GLSL)
// Reacts to: u_bass (photon ring & gravity pulse), u_mid (plasma turbulence), u_treble (lensed star shimmer), u_drum (relativistic flare)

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

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < 4; i++) {
        v += a * vnoise2(p);
        p = rot * p * 2.08 + vec2(9.2, 4.7);
        a *= 0.5;
    }
    return v;
}

vec3 backgroundSky(vec3 dir) {
    vec2 sphereUV = vec2(atan(dir.z, dir.x) / 6.28318 + 0.5, asin(clamp(dir.y, -1.0, 1.0)) / 3.14159 + 0.5);
    vec3 col = vec3(0.008, 0.007, 0.02);

    // Subtle cosmic nebula behind the gravitational lens
    float neb = fbm(sphereUV * 6.5 + vec2(u_time * 0.008, 0.0));
    col += mix(vec3(0.06, 0.02, 0.16), vec3(0.18, 0.07, 0.28), neb) * pow(neb, 2.0) * (0.8 + u_mid * 0.5);

    // Crisp stars that stretch into Einstein arcs near the event horizon
    vec2 grid = floor(sphereUV * 220.0);
    vec2 gv = fract(sphereUV * 220.0) - 0.5;
    float rnd = hash21(grid);
    if (rnd > 0.962) {
        vec2 off = vec2(fract(rnd * 37.1), fract(rnd * 83.9)) - 0.5;
        float d = length(gv - off * 0.55);
        float star = smoothstep(0.22, 0.01, d);
        float tw = 0.6 + 0.4 * sin(u_time * 4.0 + rnd * 120.0);
        vec3 sCol = mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.86, 0.68), fract(rnd * 19.7));
        col += sCol * star * tw * (0.9 + u_treble * 1.4);
    }
    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Camera orbits at an inclined angle framed cleanly around the full accretion disk & lensed arches
    float camAngle = u_time * 0.16 + u_audioTime * 0.04;
    float camElev = 0.24 + sin(u_time * 0.19) * 0.10;
    float camDist = 11.8 - u_bass * 0.45;

    vec3 ro = vec3(sin(camAngle) * camDist, camElev * camDist, cos(camAngle) * camDist);
    vec3 fwd = normalize(-ro);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up = cross(fwd, right);
    vec3 rd = normalize(fwd + uv.x * right * 0.85 + uv.y * up * 0.85);

    // Geodesic ray integration around Schwarzschild black hole
    float horizonR = 1.05 + u_bass * 0.04;
    float diskInner = 1.62;
    float diskOuter = 5.4;

    vec3 pos = ro;
    vec3 vel = rd;
    vec3 accum = vec3(0.0);
    float minDist = 1e9;
    bool swallowed = false;

    for (int i = 0; i < 112; i++) {
        float r = length(pos);
        minDist = min(minDist, r);

        if (r < horizonR) {
            swallowed = true;
            break;
        }
        if (r > 24.0 && i > 18) {
            break;
        }

        // Gravitational deflection bends light around the singularity
        float stepSize = clamp(r * 0.068, 0.045, 0.42);
        vec3 prevPos = pos;
        vec3 gravAccel = -pos * (1.85 / pow(r, 3.0));
        vel = normalize(vel + gravAccel * stepSize);
        pos += vel * stepSize;

        // Detect crossing of the equatorial accretion disk plane (y = 0)
        if ((prevPos.y > 0.0 && pos.y <= 0.0) || (prevPos.y < 0.0 && pos.y >= 0.0)) {
            float frac = abs(prevPos.y) / max(0.0001, abs(prevPos.y - pos.y));
            vec3 hit = mix(prevPos, pos, frac);
            float hr = length(hit.xz);

            if (hr > diskInner && hr < diskOuter) {
                float theta = atan(hit.z, hit.x);
                // Keplerian shear: inner orbits spin much faster than outer rim
                float spin = theta + u_audioTime * (1.45 / pow(hr * 0.55, 0.85)) + 3.2 / hr;
                float normR = (hr - diskInner) / (diskOuter - diskInner);

                float swirl1 = fbm(vec2(spin * 2.2, hr * 2.4 - u_audioTime * 0.4));
                float swirl2 = fbm(vec2(spin * 5.0 - u_time * 0.6, hr * 4.5));
                float rings = 0.55 + 0.45 * sin(hr * 11.0 - u_audioTime * 3.0 + swirl1 * 3.5);

                int specIdx = int(clamp(normR * 23.0, 0.0, 23.0));
                float spec = u_spectrum[specIdx];

                float radialFade = smoothstep(diskInner, diskInner + 0.35, hr) * smoothstep(diskOuter, diskOuter - 1.5, hr);
                float density = radialFade * (0.42 + swirl1 * 0.7 + swirl2 * 0.35) * rings * (0.75 + spec * 1.25 + u_bass * 0.55);

                // Relativistic Doppler beaming: approaching plasma side burns white-gold, receding shifts deep red/magenta
                vec3 tangent = normalize(vec3(-hit.z, 0.0, hit.x));
                float doppler = clamp(dot(tangent, -vel), -1.0, 1.0);
                float beam = 0.72 + 0.58 * doppler;

                vec3 hotCol = vec3(1.0, 0.94, 0.82);
                vec3 midCol = mix(vec3(1.0, 0.42, 0.08), vec3(0.95, 0.22, 0.68), normR * 0.75);
                vec3 outerCol = vec3(0.32, 0.08, 0.58);

                vec3 diskCol = mix(hotCol, midCol, smoothstep(0.0, 0.42, normR));
                diskCol = mix(diskCol, outerCol, smoothstep(0.5, 1.0, normR));
                diskCol *= beam * (1.15 + u_drum * 0.95);

                accum += diskCol * density * 0.78;
            }
        }

        // Subtle glowing relativistic polar jets above & below the singularity on big bass/drums
        float axisDist = length(pos.xz);
        if (abs(pos.y) > horizonR * 1.1 && axisDist < 0.75) {
            float jet = exp(-axisDist * 6.5) * exp(-abs(pos.y) * 0.38);
            accum += vec3(0.38, 0.68, 1.0) * jet * (0.015 + (u_bass * 0.03 + u_drum * 0.06));
        }
    }

    // Lensed starry background for rays that escape the event horizon
    vec3 col = swallowed ? vec3(0.0) : backgroundSky(vel);

    // Incandescent photon-sphere ring tightly hugging the shadow edge
    float photonRing = exp(-abs(minDist - (horizonR * 1.28)) * 15.0);
    accum += vec3(1.0, 0.76, 0.42) * photonRing * (0.65 + u_bass * 0.95 + u_drum * 1.15);

    col += accum;

    // Filmic tone mapping
    col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
    return col;
}
