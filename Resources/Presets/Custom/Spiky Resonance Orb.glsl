// Spiky Resonance Orb
// Centered 3D raymarched spiky coral/anemone organic orb floating in pure black space:
// solid jet-black core occlusion, hundreds of sharp pointed crystalline/anemone tufts & feathery ridges,
// crisp 4-tap tetrahedron micro-mesh normals, and vibrant vertical pole rainbow gradient.

const float ORB_PI = 3.14159265359;

mat2 orbRot2(float a) {
    float c = cos(a);
    float s = sin(a);
    return mat2(c, -s, s, c);
}

// Orthonormal 3D rotation matrices to decorrelate multi-scale spiky ridges
const mat3 ORB_M1 = mat3(
     0.80,  0.60,  0.00,
    -0.48,  0.64,  0.60,
     0.36, -0.48,  0.80
);

const mat3 ORB_M2 = mat3(
     0.36, -0.48,  0.80,
     0.80,  0.60,  0.00,
    -0.48,  0.64,  0.60
);

const mat3 ORB_M3 = mat3(
     0.60,  0.00, -0.80,
     0.64,  0.60,  0.48,
     0.48, -0.80,  0.36
);

float orbSpectrumAt(float t) {
    float idx = clamp(t, 0.0, 1.0) * 23.0;
    int i0 = int(floor(idx));
    int i1 = min(i0 + 1, 23);
    float f = fract(idx);
    return mix(u_spectrum[i0], u_spectrum[i1], f);
}

// Sharp crystalline ridge field in [0, 1] peaking sharply along zero-crossings
float orbRidge3(vec3 p) {
    float g = dot(sin(p), cos(p.yzx));
    return max(0.0, 1.0 - abs(g) * 0.80);
}

// Intersected dual-ridge peak field: nonzero at sharp 3D needle intersections & crisp coral ridges.
// Produces hundreds of distinct spiky anemone/coral tufts separated by deep pitch-black crevices.
float orbTuftField(vec3 p, mat3 rotMat, float freq, float ridgeBridge) {
    vec3 pa = p * freq;
    vec3 pb = (rotMat * p) * (freq * 1.11) + vec3(1.7, -2.3, 0.9);
    float ra = orbRidge3(pa);
    float rb = orbRidge3(pb);
    float needles = pow(ra * rb, 1.32);
    float web = (pow(ra, 4.4) + pow(rb, 4.4)) * ridgeBridge;
    return needles + web;
}

// Clean, high-chroma vertical rainbow gradient from bottom pole (0) to top pole (1):
// deep royal cobalt blue -> electric cyan -> turquoise -> luminous lime -> golden yellow -> coral-orange -> fiery crimson
vec3 orbPolePalette(float yNorm) {
    float t = clamp(yNorm, 0.0, 1.0);
    vec3 c0 = vec3(0.07, 0.24, 1.00); // Deep royal cobalt blue (bottom pole)
    vec3 c1 = vec3(0.01, 0.70, 1.00); // Electric cyan
    vec3 c2 = vec3(0.02, 0.96, 0.74); // Electric turquoise
    vec3 c3 = vec3(0.50, 0.99, 0.10); // Luminous lime-green (equator)
    vec3 c4 = vec3(1.00, 0.84, 0.04); // Sunlit golden yellow
    vec3 c5 = vec3(1.00, 0.36, 0.05); // Warm coral-orange
    vec3 c6 = vec3(0.99, 0.08, 0.14); // Fiery crimson-red (top pole)

    if (t < 0.18) return mix(c0, c1, smoothstep(0.00, 0.18, t));
    if (t < 0.35) return mix(c1, c2, smoothstep(0.18, 0.35, t));
    if (t < 0.50) return mix(c2, c3, smoothstep(0.35, 0.50, t));
    if (t < 0.66) return mix(c3, c4, smoothstep(0.50, 0.66, t));
    if (t < 0.83) return mix(c4, c5, smoothstep(0.66, 0.83, t));
    return mix(c5, c6, smoothstep(0.83, 1.00, t));
}

// Multi-scale spiky coral/anemone extrusion on rotated sphere direction + subtle organic tip curl
// Fast constant-indexed spectrum blend along orb latitude (avoids dynamic u_spectrum[i] spill in raymarch)
float orbFastSpec(float yNorm) {
    float s0 = u_spectrum[2];
    float s1 = u_spectrum[8];
    float s2 = u_spectrum[14];
    float s3 = u_spectrum[20];
    float x = clamp(yNorm, 0.0, 1.0) * 3.0;
    if (x < 1.0) return mix(s0, s1, x);
    if (x < 2.0) return mix(s1, s2, x - 1.0);
    return mix(s2, s3, x - 2.0);
}

float orbDisplacement(vec3 dirRot, float rRel, float worldY, float flowT, float beatPulse, out float outDetailTag) {
    vec3 sway = vec3(
        sin(dirRot.y * 7.2 + flowT * 0.88) * cos(dirRot.z * 6.4 - flowT * 0.62),
        sin(dirRot.z * 6.8 - flowT * 0.72) * cos(dirRot.x * 6.6 + flowT * 0.68),
        sin(dirRot.x * 7.0 + flowT * 0.78) * cos(dirRot.y * 6.5 - flowT * 0.58)
    );
    vec3 q = normalize(dirRot + sway * (0.038 + 0.022 * rRel));

    float yNorm = clamp(worldY * 0.5 + 0.5, 0.0, 1.0);
    float specLat = orbFastSpec(yNorm);
    float latRipple = 0.5 + 0.5 * sin(worldY * 10.5 - u_audioTime * 3.8);

    // Layer 1: Hundreds of crisp primary sea-anemone needle tufts across the entire sphere
    vec3 p1 = q + vec3(flowT * 0.020, -flowT * 0.016, flowT * 0.014);
    float tufts1 = orbTuftField(p1, ORB_M1, 12.6, 0.13);

    // Layer 2: Dense secondary feathery coral spires filling between tufts
    vec3 p2 = ORB_M2 * q + sway * 0.030 + vec3(-flowT * 0.022, flowT * 0.018, 0.0);
    float tufts2 = orbTuftField(p2, ORB_M3, 23.5, 0.16);

    // Fast analytic cluster modulation (saves 3 extra 3D noise evals per raymarch step!)
    float cluster = 0.5 + 0.5 * sin(q.x * 8.0 + flowT * 0.4) * cos(q.y * 8.0 - flowT * 0.3) * sin(q.z * 8.0);
    float clusterMod = 0.62 + 0.38 * cluster;

    float rawH = tufts1 * (0.33 * clusterMod) + tufts2 * (0.20 + 0.16 * tufts1);
    float canyonCut = smoothstep(0.045, 0.19, rawH);
    rawH *= canyonCut;

    float audioScale = 0.86 + 0.28 * specLat + 0.18 * beatPulse + 0.06 * latRipple * u_mid;
    rawH *= audioScale;

    float maxH = 0.39;
    float h = maxH * (rawH / (rawH + maxH * 0.78));

    outDetailTag = clamp(tufts2 * 0.85 + tufts1 * 0.35, 0.0, 1.0);
    return h;
}

// Fine crystalline micro-mesh ridges evaluated only at hit point for crisp normal & treble sparkle
float orbMicroMesh(vec3 dirRot, float flowT) {
    vec3 pm1 = ORB_M2 * (dirRot * 76.0) + vec3(flowT * 0.34, -flowT * 0.24, 0.15);
    float m1 = pow(orbRidge3(pm1), 2.5);
    vec3 pm2 = ORB_M1 * (dirRot * 122.0) - vec3(0.12, flowT * 0.38, -flowT * 0.28);
    float m2 = pow(orbRidge3(pm2), 2.2);
    return m1 * 0.009 + m2 * 0.0048;
}

vec3 orbToLocal(vec3 p, mat2 rx, mat2 ry, mat2 rz) {
    p.xz = ry * p.xz;
    p.yz = rx * p.yz;
    p.xy = rz * p.xy;
    return p;
}

float orbMap(vec3 p, mat2 rx, mat2 ry, mat2 rz, float rCore, float flowT, float beatPulse, out float outH, out float outTag) {
    float r = length(p);
    vec3 worldDir = p / max(r, 1e-5);
    vec3 dirRot = orbToLocal(worldDir, rx, ry, rz);
    float rRel = clamp((r - rCore) / 0.39, 0.0, 1.0);
    float disp = orbDisplacement(dirRot, rRel, worldDir.y, flowT, beatPulse, outTag);
    outH = disp;
    return r - (rCore + disp);
}

float orbMapDetail(vec3 p, mat2 rx, mat2 ry, mat2 rz, float rCore, float flowT, float beatPulse) {
    float r = length(p);
    vec3 worldDir = p / max(r, 1e-5);
    vec3 dirRot = orbToLocal(worldDir, rx, ry, rz);
    float rRel = clamp((r - rCore) / 0.39, 0.0, 1.0);
    float tag;
    float disp = orbDisplacement(dirRot, rRel, worldDir.y, flowT, beatPulse, tag);
    float micro = orbMicroMesh(dirRot, flowT) * smoothstep(0.025, 0.20, disp);
    return r - (rCore + disp + micro);
}

// 4-tap tetrahedron finite-difference normal including crystalline micro-mesh
vec3 orbCalcNormal(vec3 p, mat2 rx, mat2 ry, mat2 rz, float rCore, float flowT, float beatPulse) {
    const float e = 0.0016;
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * orbMapDetail(p + k.xyy * e, rx, ry, rz, rCore, flowT, beatPulse) +
        k.yyx * orbMapDetail(p + k.yyx * e, rx, ry, rz, rCore, flowT, beatPulse) +
        k.yxy * orbMapDetail(p + k.yxy * e, rx, ry, rz, rCore, flowT, beatPulse) +
        k.xxx * orbMapDetail(p + k.xxx * e, rx, ry, rz, rCore, flowT, beatPulse)
    );
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution.xy) / u_resolution.y;

    // Centered orb geometry filling ~80% of screen height with crisp pure-black margin on all sides
    float beatPulse = u_bass * 0.52 + u_drum * 0.62;
    float rCore = 0.86 + 0.03 * u_bass;
    float rOuter = rCore + 0.37; // Tight analytical bounding sphere hugging the tallest spike tips

    vec3 ro = vec3(0.0, 0.0, 4.18);
    vec3 rd = normalize(vec3(uv, -1.62));

    // Analytical bounding-sphere early-out: background pixels are 100% free & pure vec3(0.0)
    vec3 oc = ro;
    float b = dot(oc, rd);
    float cOuter = dot(oc, oc) - rOuter * rOuter;
    float discOuter = b * b - cOuter;
    if (discOuter < 0.0) {
        return vec3(0.0);
    }

    float sqrtOuter = sqrt(discOuter);
    float tEnter = max(0.0, -b - sqrtOuter);
    float tExit = -b + sqrtOuter;
    if (tExit <= 0.0) {
        return vec3(0.0);
    }

    // Clamp march directly at the front of the solid jet-black inner core sphere
    float cCore = dot(oc, oc) - rCore * rCore;
    float discCore = b * b - cCore;
    float tCoreHit = (discCore > 0.0) ? max(0.0, -b - sqrt(discCore)) : tExit;
    float tMax = min(tExit, tCoreHit + 0.004);

    // Slow hypnotic 3D tumble rotation driven by u_time + u_audioTime
    float rotTime = u_time * 0.20 + u_audioTime * 0.13;
    float flowT = u_time * 0.36 + u_audioTime * 0.28;
    mat2 rx = orbRot2(rotTime * 0.58 + 0.22 * sin(rotTime * 0.35));
    mat2 ry = orbRot2(rotTime * 0.85);
    mat2 rz = orbRot2(rotTime * 0.31);

    // Tight, Lipschitz-safe adaptive raymarch strictly inside the thin spiky shell (46 steps max)
    float t = tEnter;
    float prevT = t;
    float prevD = 1.0;
    bool hit = false;
    float hitDisp = 0.0;
    float hitTag = 0.0;

    for (int i = 0; i < 36; i++) {
        vec3 p = ro + rd * t;
        float disp, tag;
        float d = orbMap(p, rx, ry, rz, rCore, flowT, beatPulse, disp, tag);

        if (d <= 0.0018) {
            if (d < 0.0 && prevD > 0.0) {
                float lo = prevT;
                float hi = t;
                for (int j = 0; j < 3; j++) {
                    float midT = 0.5 * (lo + hi);
                    float md = orbMap(ro + rd * midT, rx, ry, rz, rCore, flowT, beatPulse, disp, tag);
                    if (md < 0.0) {
                        hi = midT;
                    } else {
                        lo = midT;
                    }
                }
                t = 0.5 * (lo + hi);
                orbMap(ro + rd * t, rx, ry, rz, rCore, flowT, beatPulse, hitDisp, hitTag);
            } else {
                hitDisp = disp;
                hitTag = tag;
            }
            hit = true;
            break;
        }

        prevT = t;
        prevD = d;

        float stepScale = mix(0.26, 0.38, smoothstep(0.015, 0.12, d));
        float stepLen = clamp(d * stepScale, 0.0068, 0.030);
        t += stepLen;
        if (t > tMax) {
            break;
        }
    }

    if (!hit) {
        return vec3(0.0);
    }

    vec3 p = ro + rd * t;
    float rHit = length(p);
    float extrude = max(0.0, rHit - rCore);

    // Solid jet-black core occlusion: deepest recesses drop straight to pure black
    if (extrude < 0.014) {
        return vec3(0.0);
    }

    float hNorm = clamp(extrude / 0.31, 0.0, 1.0);
    vec3 n = orbCalcNormal(p, rx, ry, rz, rCore, flowT, beatPulse);
    vec3 v = -rd;
    vec3 worldDir = p / max(rHit, 1e-5);

    // 1-tap geometric + height crevice ambient occlusion -> razor-sharp pitch-black crevices
    float tmpH, tmpTag;
    vec3 aoDir = normalize(mix(worldDir, n, 0.52));
    float s1 = orbMap(p + aoDir * 0.048, rx, ry, rz, rCore, flowT, beatPulse, tmpH, tmpTag);
    float geoAO = clamp(s1 / 0.048, 0.0, 1.0);
    float heightAO = smoothstep(0.05, 0.48, hNorm);
    float ao = pow(clamp(heightAO * (0.18 + 0.82 * geoAO), 0.0, 1.0), 1.52);

    // Vibrant vertical pole rainbow gradient cleanly mapped across world Y
    float yNorm = clamp(worldDir.y * 0.53 + 0.50 + (hitTag - 0.5) * 0.024, 0.0, 1.0);
    vec3 baseCol = orbPolePalette(yNorm);

    // Balanced dual directional lights illuminating top crimson-coral & bottom royal-cobalt poles vividly
    vec3 lKey = normalize(vec3(-0.36, 0.54, 0.88));
    vec3 lFill = normalize(vec3(0.46, -0.56, 0.78));
    float ndlKey = max(dot(n, lKey), 0.0);
    float ndlFill = max(dot(n, lFill), 0.0);
    float wrapKey = max(0.0, (dot(n, lKey) + 0.22) / 1.22);
    float wrapFill = max(0.0, (dot(n, lFill) + 0.24) / 1.24);

    // Sculpted 3D diffuse keeping pure high-chroma saturation
    vec3 lit = baseCol * (0.08 + 0.76 * wrapKey + 0.48 * wrapFill + 0.44 * ndlKey + 0.26 * ndlFill);

    // Vivid tip energy in the spike's own saturated hue on protruding coral tips
    float tipMask = smoothstep(0.34, 0.95, hNorm);
    lit += baseCol * (0.56 * tipMask * (0.58 + 0.65 * hitTag));

    // Crisp crystalline Fresnel rim lighting gated strictly to protruding spike ridges
    float ndv = max(dot(n, v), 0.0);
    float fresnel = pow(clamp(1.0 - ndv, 0.0, 1.0), 2.7);
    vec3 rimCol = mix(baseCol * 1.48, vec3(1.0), 0.24);
    lit += rimCol * fresnel * (0.76 + 0.40 * u_treble) * smoothstep(0.16, 0.68, hNorm);

    // Razor-crisp crystalline specular highlights & treble-reactive diamond sparkles on spike tips
    vec3 hKey = normalize(lKey + v);
    vec3 hFill = normalize(lFill + v);
    float spec1 = pow(max(dot(n, hKey), 0.0), 56.0);
    float spec2 = pow(max(dot(n, hFill), 0.0), 42.0);
    vec3 dirRot = orbToLocal(worldDir, rx, ry, rz);
    float microVal = clamp(orbMicroMesh(dirRot, flowT) * 86.0, 0.0, 1.0);
    float sparkle = pow(microVal, 3.0) * (0.40 + 1.45 * u_treble) * tipMask;

    vec3 specTint = mix(baseCol, vec3(1.0, 0.99, 0.96), 0.72);
    lit += specTint * (spec1 * 1.22 + spec2 * 0.64);
    lit += mix(baseCol, vec3(1.0), 0.88) * sparkle * (0.42 + 1.05 * (spec1 + fresnel));

    // Apply steep crevice AO so interior valleys drop straight to jet black
    vec3 col = lit * ao;

    // Punchy high-contrast curve preserving saturated rainbow highs and pitch-black valleys
    col = max(col, vec3(0.0));
    col = col / (1.0 + 0.26 * col);
    col = pow(col, vec3(1.03));

    float peak = max(col.r, max(col.g, col.b));
    col *= smoothstep(0.008, 0.030, peak);
    return col;
}
