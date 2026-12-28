// Singularity Wireframe Funnel — 3D planar-triangulated neon-rainbow gravity-well terrain (OpenGL 4.1 GLSL)
// Reacts to: u_bass & u_spectrum[24] (damped rolling terrain waves & funnel pinch),
//            u_mid & u_drum (crisp wireframe brightness surges), u_treble (vertex highlight sparkles)

const float PI        = 3.14159265359;
const float TWO_PI    = 6.28318530718;
const float GRID_SIZE = 0.33;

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

float ridgedNoise1(vec2 p) {
    float n1 = 1.0 - abs(2.0 * vnoise2(p) - 1.0);
    return n1 * n1;
}

// Constant-indexed 4-band spectrum lookup (avoids dynamic u_spectrum[i] register spill inside raymarch loops)
float sampleSpectrumFast(float t) {
    float s0 = u_spectrum[2];
    float s1 = u_spectrum[8];
    float s2 = u_spectrum[14];
    float s3 = u_spectrum[20];
    float x = clamp(t, 0.0, 1.0) * 3.0;
    if (x < 1.0) return mix(s0, s1, x);
    if (x < 2.0) return mix(s1, s2, x - 1.0);
    return mix(s2, s3, x - 2.0);
}

// Smooth underlying gravity-well + rolling damped terrain wave field: vec2(totalH, waveH)
vec2 funnelFieldSmooth(vec2 xz) {
    float r = length(xz);

    // Steeply pinched central singularity gravity-well: y ~ -A / (r + eps) (no pow() inside raymarch!)
    float wellDepth = 6.75 + u_bass * 1.00;
    float eps = 0.30;
    float singularity = -wellDepth / (r + eps) + 0.82;

    float centerDamp = smoothstep(0.95, 3.05, r);
    float outerDamp  = 1.0 - smoothstep(7.8, 11.4, r) * 0.55;
    float env = centerDamp * outerDamp;

    float specRad = sampleSpectrumFast(clamp((r - 0.9) / 8.5, 0.0, 1.0));
    float radialWave = sin(r * 1.08 - u_audioTime * 1.75) * (0.45 + 0.55 * specRad);

    float sweep = sin(xz.x * 0.44 + u_audioTime * 0.22) * cos(xz.y * 0.36 - u_audioTime * 0.18);
    float sideRidges = smoothstep(2.4, 6.4, abs(xz.x)) * (0.65 + 0.35 * cos(xz.y * 0.48 + u_audioTime * 0.35));
    float backCrown  = smoothstep(-1.4, -5.2, xz.y) * exp(-max(-xz.y - 5.2, 0.0) * 0.22)
                     * (0.82 + 0.52 * cos(xz.x * 0.62 - u_audioTime * 0.26));

    // Crisp single-octave ridged noise + analytic micro-crest for 2x faster raymarch stepping
    float ridges = (ridgedNoise1(xz * 0.25 + vec2(0.0, -u_audioTime * 0.12)) - 0.46) * 1.38;

    // Keep foreground center smoothly scooped open so the viewer peers straight down into the singularity
    float fgOpen  = smoothstep(1.1, 5.2, xz.y) * exp(-xz.x * xz.x * 0.13) * 1.28;
    float fgWings = smoothstep(2.0, 5.8, xz.y) * smoothstep(2.0, 5.2, abs(xz.x)) * 0.62;

    float waveH = (radialWave * (0.58 + u_bass * 0.46)
                 + sweep * (0.72 + u_bass * 0.32)
                 + sideRidges * (0.78 + u_mid * 0.28)
                 + backCrown * (0.98 + u_bass * 0.32)
                 + ridges * (0.68 + u_drum * 0.22)
                 + fgWings - fgOpen) * env;

    return vec2(singularity + waveH, waveH);
}

float funnelHeightSmooth(vec2 xz) {
    return funnelFieldSmooth(xz).x;
}

// Exact piecewise-linear planar-triangulated mesh heightfield (flat triangles, razor-straight 3D edges!)
float funnelHeightMesh(vec2 xz) {
    vec2 gc   = xz / GRID_SIZE;
    vec2 cell = floor(gc);
    vec2 f    = gc - cell;

    float h10 = funnelHeightSmooth((cell + vec2(1.0, 0.0)) * GRID_SIZE);
    float h01 = funnelHeightSmooth((cell + vec2(0.0, 1.0)) * GRID_SIZE);

    if (f.x + f.y < 1.0) {
        float h00 = funnelHeightSmooth(cell * GRID_SIZE);
        return h00 + f.x * (h10 - h00) + f.y * (h01 - h00);
    } else {
        float h11 = funnelHeightSmooth((cell + vec2(1.0, 1.0)) * GRID_SIZE);
        return h11 + (1.0 - f.x) * (h01 - h11) + (1.0 - f.y) * (h10 - h11);
    }
}

float distSeg2D(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

vec2 projectToPx(vec3 pt, vec3 ro, vec3 right, vec3 up, vec3 fwd, float focalResY) {
    vec3 rel = pt - ro;
    float z = max(dot(rel, fwd), 0.05);
    return vec2(dot(rel, right), dot(rel, up)) * (focalResY / z);
}

// Vivid full-spectrum rainbow terrain color mapping against pure black:
//   high crests -> neon magenta & crisp white peaks
//   sweeping foreground valleys -> electric cyan & emerald
//   side ridges -> neon yellow & lime
//   recessed troughs & deep singularity -> deep violet fading into pitch-black shadow
vec3 terrainRainbow(vec3 P, float waveH) {
    float r = length(P.xz);

    vec3 cViolet  = vec3(0.48, 0.08, 1.00);
    vec3 cCyan    = vec3(0.02, 0.92, 1.00);
    vec3 cEmerald = vec3(0.04, 0.98, 0.52);
    vec3 cLime    = vec3(0.54, 1.00, 0.10);
    vec3 cYellow  = vec3(1.00, 0.95, 0.10);
    vec3 cMagenta = vec3(1.00, 0.08, 0.78);
    vec3 cWhite   = vec3(1.00, 0.98, 1.00);

    float elev     = clamp((P.y + 1.40) / 3.65, 0.0, 1.0);
    float peakElev = clamp((waveH + 0.50) / 2.25, 0.0, 1.0);

    vec3 col;
    if (elev < 0.25) {
        col = mix(cViolet, cCyan, smoothstep(0.02, 0.25, elev));
    } else if (elev < 0.50) {
        col = mix(cCyan, cEmerald, smoothstep(0.25, 0.50, elev));
    } else if (elev < 0.72) {
        col = mix(cEmerald, cYellow, smoothstep(0.50, 0.72, elev));
    } else {
        col = mix(cYellow, cMagenta, smoothstep(0.72, 0.94, elev));
    }

    // Sweeping foreground valleys: vivid electric cyan & emerald
    float fgMask = smoothstep(-0.3, 4.5, P.z) * smoothstep(1.30, 2.95, r) * (1.0 - smoothstep(0.54, 0.88, peakElev));
    vec3 fgCol = mix(cCyan, cEmerald, 0.5 + 0.5 * sin(P.x * 0.52 + P.z * 0.36));
    col = mix(col, fgCol, fgMask * 0.74);

    // Side ridges: neon yellow & glowing lime
    float sideMask = smoothstep(2.6, 6.2, abs(P.x)) * smoothstep(0.26, 0.76, peakElev) * (1.0 - smoothstep(0.84, 0.98, peakElev));
    vec3 sideCol = mix(cLime, cYellow, smoothstep(0.30, 0.70, peakElev));
    col = mix(col, sideCol, sideMask * 0.78);

    // High crests: blazing neon magenta & crisp white peaks
    float highCrest = smoothstep(0.58, 0.86, peakElev);
    col = mix(col, cMagenta, highCrest * 0.88);
    float ultraPeak = smoothstep(0.80, 1.00, peakElev);
    col = mix(col, cWhite, ultraPeak * 0.88);

    // Central singularity funnel wall: luminous cyan/magenta lip plunging through deep violet into pitch black
    float funnelWall = 1.0 - smoothstep(0.35, 2.70, r);
    vec3 throatHue = mix(cViolet, mix(cCyan, cMagenta, 0.45 + 0.35 * sin(atan(P.z, P.x) * 2.0 + u_time * 0.4)), smoothstep(-6.2, -0.9, P.y));
    col = mix(col, throatHue, funnelWall * 0.84);

    // Deep violet fading into pitch-black shadow in recessed troughs & deepest singularity throat
    float troughVis = smoothstep(-1.60, 0.25, waveH + 0.55);
    float throatVis = smoothstep(-11.8, -1.6, P.y);
    float shadowFac = mix(0.24, 1.0, troughVis) * mix(0.015, 1.0, throatVis);
    col = mix(cViolet * 0.22, col, smoothstep(0.05, 0.56, shadowFac));

    return col * shadowFac;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 fragP = fragCoord - 0.5 * u_resolution;
    vec2 uv = fragP / u_resolution.y;

    // Heroic architectural 3/4 overhead camera:
    //   - gazes cleanly over foreground cyan/emerald valleys directly into the steeply pinched singularity
    //   - frames soaring neon-magenta & white back peaks silhouetted against pure black void at top!
    float swayX = sin(u_time * 0.16) * 0.48;
    vec3 ro = vec3(swayX, 7.45 + sin(u_time * 0.24) * 0.16, 9.85 - u_bass * 0.18);
    vec3 target = vec3(0.0, -0.92, -0.55);

    vec3 fwd   = normalize(target - ro);
    vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
    vec3 up    = cross(fwd, right);

    float focal = 1.14;
    float focalResY = focal * u_resolution.y;
    vec3 rd = normalize(fwd * focal + uv.x * right + uv.y * up);
    // Upper pitch-black sky above the highest terrain peaks skips all raymarch steps instantly
    if (rd.y > 0.18) return vec3(0.0);

    // Front-to-back raymarch against smooth field (1x height call/step), then refine exact planar mesh in 5-step bisection
    float t = 1.2;
    float tMax = 28.0;
    float prevT = t;
    bool hit = false;

    for (int i = 0; i < 52; i++) {
        vec3 p = ro + rd * t;
        float r = length(p.xz);

        if (p.y < -18.5 && r < 0.45) break;

        float surfY = funnelHeightSmooth(p.xz);
        float h = p.y - surfY;

        if (h < 0.004) {
            hit = true;
            break;
        }

        prevT = t;

        float rEps = r + 0.30;
        float slopeMax = 2.3 + 6.4 / (rEps * rEps + 0.08);
        float stepDist = max(0.024, h / sqrt(1.0 + slopeMax * slopeMax));
        t += min(stepDist, 0.54);
        if (t > tMax) break;
    }

    vec3 col = vec3(0.0);

    if (hit) {
        float tLo = prevT;
        float tHi = t;
        for (int j = 0; j < 5; j++) {
            float tMid = 0.5 * (tLo + tHi);
            vec3 pMid = ro + rd * tMid;
            if (pMid.y - funnelHeightMesh(pMid.xz) > 0.0) {
                tLo = tMid;
            } else {
                tHi = tMid;
            }
        }
        float hitT = 0.5 * (tLo + tHi);
        vec3 P = ro + rd * hitT;
        float r = length(P.xz);

        // Sculpted horizon silhouette boundary: wide foreground/sides, dramatic silhouetted crest horizon at back
        float backClip = 1.0 - smoothstep(-6.2, -8.2, P.z);
        float maxRadius = 10.6 + 0.75 * sin(atan(P.z, P.x) * 3.0 + 0.6);
        float outerMask = (1.0 - smoothstep(maxRadius - 1.7, maxRadius, r)) * backClip;

        if (outerMask > 0.001 && r > 0.08) {
            // Reconstruct exact 3D vertices (A, B, C) of the flat planar triangle containing P.xz
            vec2 gc   = P.xz / GRID_SIZE;
            vec2 cell = floor(gc);
            vec2 f    = gc - cell;

            vec2 xz10 = (cell + vec2(1.0, 0.0)) * GRID_SIZE;
            vec2 xz01 = (cell + vec2(0.0, 1.0)) * GRID_SIZE;
            vec3 V10  = vec3(xz10.x, funnelHeightSmooth(xz10), xz10.y);
            vec3 V01  = vec3(xz01.x, funnelHeightSmooth(xz01), xz01.y);

            vec3 A, B, C; // Edges A-B and A-C are quad grid lines; edge B-C is the diagonal triangulation line
            vec2 idxA, idxB, idxC;
            if (f.x + f.y < 1.0) {
                vec2 xz00 = cell * GRID_SIZE;
                A = vec3(xz00.x, funnelHeightSmooth(xz00), xz00.y);
                B = V10;
                C = V01;
                idxA = cell;
                idxB = cell + vec2(1.0, 0.0);
                idxC = cell + vec2(0.0, 1.0);
            } else {
                vec2 xz11 = (cell + vec2(1.0, 1.0)) * GRID_SIZE;
                A = vec3(xz11.x, funnelHeightSmooth(xz11), xz11.y);
                B = V01;
                C = V10;
                idxA = cell + vec2(1.0, 1.0);
                idxB = cell + vec2(0.0, 1.0);
                idxC = cell + vec2(1.0, 0.0);
            }

            // Exact flat-triangle architectural normal
            vec3 N = normalize(cross(C - A, B - A));
            if (N.y < 0.0) N = -N;

            // Project exact 3D triangle vertices into exact 2D screen pixels -> razor-sharp straight wireframe!
            vec2 pA = projectToPx(A, ro, right, up, fwd, focalResY);
            vec2 pB = projectToPx(B, ro, right, up, fwd, focalResY);
            vec2 pC = projectToPx(C, ro, right, up, fwd, focalResY);

            float dAB = distSeg2D(fragP, pA, pB); // quad edge 1
            float dAC = distSeg2D(fragP, pA, pC); // quad edge 2
            float dBC = distSeg2D(fragP, pB, pC); // diagonal triangulation edge

            // Exact screen-space triangle altitude anti-aliasing (zero moire in deep throat & far horizon!)
            float area2 = abs((pB.x - pA.x) * (pC.y - pA.y) - (pB.y - pA.y) * (pC.x - pA.x));
            float altAB = area2 / max(length(pB - pA), 1e-3);
            float altAC = area2 / max(length(pC - pA), 1e-3);
            float altBC = area2 / max(length(pC - pB), 1e-3);

            float aaAB = smoothstep(0.55, 2.6, altAB);
            float aaAC = smoothstep(0.55, 2.6, altAC);
            float aaBC = smoothstep(0.55, 2.8, altBC);

            // Distance-aware razor-sharp architectural wireframe widths
            float distW = clamp(1.08 - hitT * 0.015, 0.66, 1.10);
            float quadW = 0.70 * distW;
            float diagW = 0.48 * distW;

            float lineAB = (1.0 - smoothstep(quadW, quadW + 0.84, dAB)) * aaAB;
            float lineAC = (1.0 - smoothstep(quadW, quadW + 0.84, dAC)) * aaAC;
            float lineBC = (1.0 - smoothstep(diagW, diagW + 0.80, dBC)) * aaBC * 0.74;

            float wireCore = max(max(lineAB, lineAC), lineBC);

            // Clean tight architectural neon line sheen (crisp & laser-sharp, zero heavy fog)
            float glowAB = exp(-dAB * 0.82) * aaAB;
            float glowAC = exp(-dAC * 0.82) * aaAC;
            float glowBC = exp(-dBC * 1.00) * aaBC * 0.46;
            float wireGlow = max(max(glowAB, glowAC), glowBC);

            // Crisp pinpoint vertex dots at grid intersections with treble highlight sparkles!
            float dVA = length(fragP - pA);
            float dVB = length(fragP - pB);
            float dVC = length(fragP - pC);
            float dV  = dVA;
            vec2 nearestIdx = idxA;
            if (dVB < dV) { dV = dVB; nearestIdx = idxB; }
            if (dVC < dV) { dV = dVC; nearestIdx = idxC; }

            float vRnd     = hash21(nearestIdx + vec2(17.3, 41.9));
            float vTwinkle = 0.55 + 0.45 * sin(u_time * (4.8 + vRnd * 7.5) + vRnd * 50.0);
            float vSparkle = smoothstep(0.70, 0.99, vRnd * vTwinkle) * (0.52 + 1.55 * u_treble);
            float vAA      = min(aaAB, aaAC);
            float vDot     = (1.0 - smoothstep(1.25, 2.35, dV)) * vAA;

            vec2 fld = funnelFieldSmooth(P.xz);
            float waveH = fld.y;
            vec3 baseCol = terrainRainbow(P, waveH);

            vec3 lightDir = normalize(vec3(0.32, 0.86, 0.40));
            float ridgeLight = 0.70 + 0.38 * clamp(dot(N, lightDir), 0.0, 1.0);
            float audioBoost = 1.0 + u_mid * 0.44 + u_drum * 0.36;

            // Near-black solid surface fill: cleanly hides back-facing/farther hidden valleys
            // while remaining well below the 0.08 luma-key threshold for Layer 2 Overlay!
            vec3 surfaceFill = baseCol * 0.015 * ridgeLight;

            vec3 wireColor = baseCol * (wireCore * 1.54 + wireGlow * 0.24) * ridgeLight * audioBoost;

            // Crisp white peak boost on tallest neon-magenta crests & drum hits
            float crestHot = smoothstep(0.74, 1.10, (waveH + 0.50) / 2.20);
            wireColor += vec3(1.0, 0.97, 1.0) * wireCore * crestHot * (0.52 + 0.35 * u_drum);

            // Crisp pinpoint vertex dots at grid intersections
            vec3 vertColor = mix(baseCol * 1.35, vec3(1.0, 0.99, 1.0), 0.62 + 0.35 * vSparkle)
                           * vDot * (0.98 + 1.35 * vSparkle + 0.34 * u_treble);

            float farFade = exp(-max(hitT - 14.5, 0.0) * 0.058);

            col = (surfaceFill + wireColor + vertColor) * outerMask * farFade;
        }
    }

    // Crisp architectural tone-mapping preserving vivid neon hues and pure black void
    col = max(col, 0.0);
    float maxC = max(col.r, max(col.g, col.b));
    if (maxC > 1e-4) {
        float mapped = maxC / (1.0 + maxC * 0.46);
        col = col * (mapped / maxC);
    }
    col = pow(clamp(col, 0.0, 1.0), vec3(0.95));
    return col;
}
