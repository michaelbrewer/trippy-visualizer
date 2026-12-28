// Spiral Particle Basin — 3D concave logarithmic-spiral particle-lattice vortex (OpenGL 4.1 GLSL)
// Reacts to: u_spectrum[24] (outward spiral waterfall ripples), u_bass (basin depth & wave swell),
//            u_mid (domain-warped organic undulations), u_drum (hot gold/rose bloom crests), u_treble (pinpoint glints)

const float PI     = 3.14159265359;
const float TWO_PI = 6.28318530718;

float hash21(vec2 p) {
    p = fract(p * vec2(127.13, 311.71));
    p += dot(p, p + 34.57);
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
    float a = 0.52;
    mat2 m = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 3; i++) {
        v += a * vnoise2(p);
        p = m * p * 2.02 + vec2(9.2, 5.7);
        a *= 0.48;
    }
    return v;
}

// Constant-indexed 4-band spectrum blend (eliminates dynamic u_spectrum[i] register spill inside raymarch loop)
float sampleSpectrum(float t) {
    float s0 = u_spectrum[2];
    float s1 = u_spectrum[8];
    float s2 = u_spectrum[14];
    float s3 = u_spectrum[20];
    float x = clamp(t, 0.0, 1.0) * 3.0;
    if (x < 1.0) return mix(s0, s1, x);
    if (x < 2.0) return mix(s1, s2, x - 1.0);
    return mix(s2, s3, x - 2.0);
}

// Evaluate curved concave spiral basin heightfield: vec3(height, ridgeCrest, waterfallPulse)
vec3 basinField(vec2 xz) {
    float r = length(xz);
    float theta = atan(xz.y, xz.x);
    float logR = log(r + 0.24);

    // Deep concave curved bowl/vortex plunging steeply downward into the central abyss
    float bowlDepth = 5.15 + u_bass * 1.15;
    float bowl = -bowlDepth / (1.0 + 0.145 * r * r) + 0.036 * r * r;

    // 8 sweeping logarithmic spiral arms (x*sqrt(x) replaces exp2/log2 pow() in hot loop!)
    float armTwist = 6.95;
    float spiralPhase = 8.0 * theta - armTwist * logR - u_audioTime * 0.92;
    float armSin = sin(spiralPhase);
    float armHalf = 0.5 + 0.5 * armSin;
    float armCrest = armHalf * sqrt(armHalf);

    // Radial waterfall ripples driven by u_spectrum marching outward along the 8 arms
    float specCoord  = fract(logR * 0.44 - u_audioTime * 0.20);
    float specBin    = sampleSpectrum(clamp((r - 0.25) / 8.0, 0.0, 1.0));
    float specTravel = sampleSpectrum(specCoord);
    float ripplePhase = r * 1.18 - u_audioTime * 2.65 - armSin * 0.45;
    float waterfall = (0.5 + 0.5 * sin(ripplePhase)) * (0.44 + 0.56 * specTravel);

    // Fast single-octave warped organic undulation driven by u_mid
    vec2 warpUv = xz * 0.24 + vec2(cos(u_audioTime * 0.21), sin(u_audioTime * 0.17)) * 0.75;
    float organic = (vnoise2(warpUv) - 0.5) * (0.58 + u_mid * 0.76)
                  + 0.14 * sin(xz.x * 0.55 - u_audioTime * 0.4) * cos(xz.y * 0.55 + u_audioTime * 0.3);

    float innerFade = smoothstep(0.14, 1.05, r);
    float outerFade = 1.0 - smoothstep(7.2, 11.6, r) * 0.40;
    float waveEnv   = innerFade * outerFade;

    float armAmp = (0.70 + u_bass * 0.48 + u_drum * 0.28) * (0.68 + 0.58 * specBin);
    float waveH = (armCrest - 0.39) * armAmp * waveEnv
                + (waterfall - 0.45) * (0.28 + u_bass * 0.20) * waveEnv
                + organic * waveEnv;

    float h = bowl + waveH;
    float crestEnergy = clamp(armCrest * (0.64 + 0.52 * specBin) + waterfall * 0.38, 0.0, 1.42);
    return vec3(h, crestEnergy, waterfall * specBin);
}

float basinHeight(vec2 xz) {
    return basinField(xz).x;
}

vec3 basinNormal(vec2 xz) {
    float e = 0.05;
    float hL = basinHeight(xz - vec2(e, 0.0));
    float hR = basinHeight(xz + vec2(e, 0.0));
    float hD = basinHeight(xz - vec2(0.0, e));
    float hU = basinHeight(xz + vec2(0.0, e));
    return normalize(vec3(hL - hR, 2.0 * e, hD - hU));
}

// Rich warm metallic gold, glowing amber, vibrant chartreuse/olive-green, and dusty rose-magenta
vec3 spiralPalette(float armBand, float radialLog, float crest, float hotSpot) {
    vec3 cGold    = vec3(1.00, 0.78, 0.14); // warm metallic gold
    vec3 cAmber   = vec3(1.00, 0.46, 0.04); // luminous amber
    vec3 cChartr  = vec3(0.58, 0.94, 0.10); // glowing chartreuse / olive-green
    vec3 cOlive   = vec3(0.42, 0.74, 0.08); // rich olive-green
    vec3 cRose    = vec3(0.98, 0.24, 0.56); // dusty rose-magenta
    vec3 cHotGold = vec3(1.00, 0.94, 0.68); // incandescent gold highlight

    // 4-band cycle sweeping richly along the 8 spiral ridges (2 full lush cycles around 360 deg)
    float p = fract(armBand);
    vec3 col;
    if (p < 0.24) {
        col = mix(cGold, cAmber, smoothstep(0.0, 0.24, p));
    } else if (p < 0.54) {
        col = mix(cAmber, cChartr, smoothstep(0.24, 0.54, p));
    } else if (p < 0.78) {
        col = mix(cChartr, cRose, smoothstep(0.54, 0.78, p));
    } else {
        col = mix(cRose, cGold, smoothstep(0.78, 1.0, p));
    }

    // Accentuate luminous olive/chartreuse along spiral flanks and metallic gold/rose along high crests
    float flankTint = 1.0 - smoothstep(0.20, 0.72, crest);
    col = mix(col, mix(cOlive, cChartr, 0.5 + 0.5 * sin(radialLog * 3.8 + armBand * TWO_PI)), flankTint * 0.42);

    // Flowing dusty rose-magenta & warm gold counter-bands spiraling radially outward
    float roseBand = smoothstep(0.55, 0.94, 0.5 + 0.5 * sin(radialLog * 4.4 - armBand * TWO_PI));
    col = mix(col, mix(cRose, cGold, 0.24), roseBand * 0.34);

    // Incandescent gold-cream highlight on hottest audio crests while keeping hues rich & metallic
    col = mix(col, cHotGold, clamp(hotSpot * 0.48, 0.0, 0.56));
    return col;
}

vec3 shadeParticlesAtHit(vec3 ro, vec3 rd, vec3 hitP, float hitT, float pxAngle, vec3 lightDir) {
    float rHit = length(hitP.xz);
    if (rHit < 0.07 || rHit > 12.6) return vec3(0.0);

    float thetaHit = atan(hitP.z, hitP.x);

    // High-density conformal logarithmic-spiral particle lattice (256 spokes = 32 per spiral arm)
    const float N_SPOKES = 256.0;
    const float R0       = 0.11;
    const float DU       = 0.0295;
    const float TWIST    = 6.95 / 8.0;
    float spinTime = u_audioTime * (0.92 / 8.0);

    float uHit = log(max(rHit, 1e-4) / R0);
    float fr   = uHit / DU;
    float ir0  = floor(fr);

    vec3 accum = vec3(0.0);
    // Surface normal varies smoothly across one 0.03-rad cell; compute once per hit instead of per-particle
    vec3 N = basinNormal(hitP.xz);

    // Evaluate exact 2x2 bracketing lattice vertices (4 instead of 9: >2x faster with zero missing halos!)
    for (int dr = 0; dr <= 1; dr++) {
        float ir = ir0 + float(dr);
        if (ir < -3.0 || ir > 164.0) continue;

        float uRing = ir * DU;
        float rV    = R0 * exp(uRing);
        if (rV < 0.085 || rV > 12.2) continue;

        float angTwist = TWIST * uRing + spinTime;
        float aLocal   = thetaHit - angTwist;
        float ft       = aLocal * (N_SPOKES / TWO_PI);
        float it0      = floor(ft);

        float cellStep = rV * DU;

        for (int dt = 0; dt <= 1; dt++) {
            float it = it0 + float(dt);
            float thetaV = it * (TWO_PI / N_SPOKES) + angTwist;

            vec2 xzV = rV * vec2(cos(thetaV), sin(thetaV));
            vec3 fld = basinField(xzV);
            vec3 V   = vec3(xzV.x, fld.x, xzV.y);

            vec3 toV   = V - ro;
            float proj = dot(toV, rd);
            if (proj <= 0.15) continue;

            vec3 rayDiff = V - (ro + rd * proj);

            // Subtle outer radial perspective stretch along the curved rim tangent
            vec3 radDir  = normalize(vec3(xzV.x, 0.22 * rV, xzV.y));
            vec3 radPerp = radDir - rd * dot(radDir, rd);
            float radLen = length(radPerp);
            float stretchAmt = 1.0 + smoothstep(3.0, 9.5, rV) * 0.52;
            float dRay;
            if (radLen > 0.05) {
                vec3 rHat = radPerp / radLen;
                float alongR = dot(rayDiff, rHat);
                vec3 orthoR  = rayDiff - rHat * alongR;
                dRay = length(orthoR + rHat * (alongR / stretchAmt));
            } else {
                dRay = length(rayDiff);
            }

            float pxWorld = proj * pxAngle;

            // Seamless particle hash across +/-pi seam
            float itWrap = mod(it + N_SPOKES * 64.0, N_SPOKES);
            float rnd = hash21(vec2(ir * 1.13 + 7.0, itWrap * 0.73 + 3.0));

            float crest = fld.y;
            float water = fld.z;

            // Razor-sharp crystalline pinpoint core (1.0px to 1.72px)
            float coreRad = mix(1.02, 1.72, clamp(crest * 0.76, 0.0, 1.0)) * pxWorld;
            coreRad = min(coreRad, cellStep * 0.33);
            coreRad = max(coreRad, pxWorld * 0.78);

            // Luminous colored bloom halo tightly concentrated around bright active crest particles
            float haloRad = min(coreRad * (2.55 + crest * 1.55 + u_drum * 1.15), cellStep * 0.88);

            float dNormCore = dRay / max(coreRad, 1e-5);
            float dNormHalo = dRay / max(haloRad, 1e-5);
            float cellWindow = smoothstep(cellStep * 1.38, cellStep * 0.28, dRay);

            float core = exp(-dNormCore * dNormCore * 2.05);
            float halo = exp(-dNormHalo * dNormHalo * 1.55) * cellWindow;
            if (core + halo < 0.002) continue;

            // 3D metallic specular sheen along raised spiral ridges (uses precomputed hit normal N)
            vec3 viewDir = normalize(ro - V);
            vec3 halfVec = normalize(lightDir + viewDir);
            float ndl  = 0.52 + 0.56 * clamp(dot(N, lightDir), 0.0, 1.0);
            float spec = pow(max(dot(N, halfVec), 0.0), 18.0);

            // Vivid color bands sweeping cleanly along the 8 spiral arms
            float logRV = log(rV + 0.24);
            float spiralBand = (4.0 * thetaV - (6.95 * 0.5) * logRV) / TWO_PI
                             - u_audioTime * 0.055 + 0.14 * sin(rV * 0.52);

            float hotSpot = smoothstep(0.68, 1.28, crest + water * 0.52 + spec * 0.78)
                          * (0.58 + 0.78 * u_drum + 0.32 * u_bass);

            vec3 pCol = spiralPalette(spiralBand, logRV, crest, hotSpot);

            // Crisp u_treble sparkling diamond glints
            float sparkleWave = 0.5 + 0.5 * sin(u_time * (5.2 + rnd * 9.5) + rnd * 62.0);
            float glint = smoothstep(0.84, 0.994, rnd * sparkleWave) * (0.55 + 1.85 * u_treble);

            // Smooth abyssal vortex throat fade & gentle outer rim fade into pure black void
            float throatFade = smoothstep(0.085, 0.56, rV);
            float rimFade    = 1.0 - smoothstep(8.6, 12.0, rV);
            float depthAtten = exp(-max(proj - 6.0, 0.0) * 0.036);
            float vis = throatFade * rimFade * depthAtten;

            float lumCore = (0.68 + 1.55 * crest + 0.95 * water + spec * 1.15 + glint * 1.85) * ndl;
            float lumHalo = (0.14 + 0.68 * hotSpot + 0.28 * crest * crest + glint * 0.55) * (0.68 + 0.62 * u_drum);

            vec3 dotColor = pCol * (core * lumCore * 1.95 + halo * lumHalo * 0.88)
                          + mix(pCol, vec3(1.0, 0.95, 0.76), 0.68)
                            * (core * (spec * 0.95 + glint * 1.45 + hotSpot * 0.62));

            accum += dotColor * vis;
        }
    }

    return accum;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Immersive overhead-angled 3D camera looking straight down into the deep concave spiral basin
    float camOrbit = u_time * 0.05;
    float camSway  = sin(u_time * 0.22) * 0.22;
    vec3 ro = vec3(
        sin(camOrbit) * 0.54 + camSway,
        8.35 - u_bass * 0.30,
        4.10 + cos(camOrbit) * 0.30
    );
    vec3 target = vec3(0.0, -2.55, -0.25);

    vec3 fwd   = normalize(target - ro);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up    = cross(fwd, right);

    float focal = 1.16;
    vec3 rd = normalize(fwd * focal + uv.x * right + uv.y * up);
    float pxAngle = 1.0 / (focal * u_resolution.y);

    // Conservative Lipschitz-safe heightfield raymarch (zero ridge skip-over artifacts)
    float t = 1.0;
    float tMax = 28.0;
    float prevT = t;
    bool hit = false;

    for (int i = 0; i < 44; i++) {
        vec3 p = ro + rd * t;
        float r = length(p.xz);
        float surfY = basinHeight(p.xz);
        float h = p.y - surfY;

        if (h < 0.006) {
            hit = true;
            break;
        }

        prevT = t;

        float slopeMax = 2.2 + 3.6 / (1.0 + r * r * 0.38);
        float stepDist = max(0.030, h / sqrt(1.0 + slopeMax * slopeMax));
        t += min(stepDist, 0.56);
        if (t > tMax) break;
    }

    vec3 col = vec3(0.0);

    if (hit) {
        // 4-step binary search bisection for exact 3D surface intersection
        float tLo = prevT;
        float tHi = t;
        for (int j = 0; j < 4; j++) {
            float tMid = 0.5 * (tLo + tHi);
            vec3 pMid = ro + rd * tMid;
            if (pMid.y - basinHeight(pMid.xz) > 0.0) {
                tLo = tMid;
            } else {
                tHi = tMid;
            }
        }
        float hitT = 0.5 * (tLo + tHi);
        vec3 hitP  = ro + rd * hitT;

        vec3 lightDir = normalize(vec3(-0.42, 0.84, 0.36));
        col = shadeParticlesAtHit(ro, rd, hitP, hitT, pxAngle, lightDir);
    }

    // Hue-preserving luminous tone-mapping: vibrant metallic gold/amber/chartreuse/rose with incandescent bloom hotspots!
    col = max(col, 0.0);
    float maxC = max(col.r, max(col.g, col.b));
    if (maxC > 1e-4) {
        float mapped = maxC / (1.0 + maxC * 0.52);
        // Incandescent white-gold core lift strictly on extreme specular/drum peaks
        float hotLift = smoothstep(1.65, 5.2, maxC) * 0.36;
        col = col * (mapped / maxC);
        col = mix(col, vec3(mapped), hotLift);
    }
    col = pow(clamp(col, 0.0, 1.0), vec3(0.88));

    // Pure vec3(0.0) void for seamless Layer 2 Overlay keying
    float peak = max(col.r, max(col.g, col.b));
    col *= smoothstep(0.006, 0.024, peak);
    return col;
}
