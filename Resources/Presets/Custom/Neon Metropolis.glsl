// Neon Metropolis — Low-altitude synthwave megacity flyover (OpenGL 4.1 GLSL)
// Reacts to: u_spectrum[24] (skyscraper heights & window EQ bands), u_bass (moon halo & road neon surge), u_mid (facade neon trims & holographic signage), u_treble (stars & sky traffic), u_drum (volumetric searchlights & neon pulse)

float hash21(vec2 p) {
    p = fract(p * vec2(234.34, 435.345));
    p += dot(p, p + 34.23);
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

float safeZero(float x) {
    return abs(x) < 1e-5 ? (x < 0.0 ? -1e-5 : 1e-5) : x;
}

vec3 safeInv(vec3 v) {
    return vec3(1.0 / safeZero(v.x), 1.0 / safeZero(v.y), 1.0 / safeZero(v.z));
}

const float CELL_W = 3.4;
const float CELL_D = 3.5;

vec2 intersectBox(vec3 ro, vec3 invRd, vec3 bMin, vec3 bMax, out vec3 outN) {
    vec3 t0 = (bMin - ro) * invRd;
    vec3 t1 = (bMax - ro) * invRd;
    vec3 tS = min(t0, t1);
    vec3 tB = max(t0, t1);
    float tNear = max(max(tS.x, tS.y), tS.z);
    float tFar  = min(min(tB.x, tB.y), tB.z);
    vec3 sgn = -sign(invRd);
    outN = vec3(0.0);
    if (tS.x >= tS.y && tS.x >= tS.z) outN.x = sgn.x;
    else if (tS.y >= tS.z) outN.y = sgn.y;
    else outN.z = sgn.z;
    return vec2(tNear, tFar);
}

struct BuildingInfo {
    vec3 bMin;
    vec3 bMax;
    float crownH;
    float spireH;
    float spec;
    float seed;
    float seed2;
    float rowDist;
    bool isPlaza;
};

BuildingInfo getBuilding(vec2 cell) {
    BuildingInfo b;
    float h1 = hash21(cell + vec2(13.7, 7.1));
    float h2 = hash21(cell * 1.73 + vec2(41.2, 19.8));
    b.seed = h1;
    b.seed2 = h2;

    // Grand boulevard occupies cell.x == -1.0 and cell.x == 0.0 (x in [-3.4, +3.4])
    float rowDist = (cell.x >= 1.0) ? (cell.x - 1.0) : (-2.0 - cell.x);
    b.rowDist = rowDist;

    // Smooth spectrum mapping along Z + row depth so towers rise & pulse as a 3D city equalizer
    float sWrap = abs(mod(abs(cell.y) * 1.6 + rowDist * 3.0, 46.0) - 23.0);
    int specIdx = int(clamp(sWrap, 0.0, 23.0));
    b.spec = u_spectrum[specIdx];

    // Occasional cross-street plaza gap on inner row for dramatic canyon depth
    b.isPlaza = (rowDist < 0.5 && mod(abs(cell.y + 3.0), 7.0) < 0.5);

    float baseH;
    if (b.isPlaza) {
        baseH = 1.3 + h1 * 1.1;
    } else if (rowDist < 0.5) {
        baseH = 4.8 + h1 * 6.8;
    } else if (rowDist < 1.5) {
        baseH = 9.0 + h1 * 9.2;
    } else {
        baseH = 12.5 + h1 * 11.5;
    }

    float height = baseH * (0.78 + b.spec * 0.56 + u_bass * 0.16);

    float marginX = 0.28 + fract(h2 * 5.3) * 0.30;
    float marginZ = 0.30 + fract(h1 * 7.1) * 0.32;
    vec2 cMin = cell * vec2(CELL_W, CELL_D);
    vec2 cMax = cMin + vec2(CELL_W, CELL_D);

    b.bMin = vec3(cMin.x + marginX, 0.0, cMin.y + marginZ);
    b.bMax = vec3(cMax.x - marginX, height, cMax.y - marginZ);
    b.crownH = (!b.isPlaza && h2 > 0.32) ? (1.2 + fract(h2 * 9.7) * 2.4 + b.spec * 1.35) : 0.0;
    b.spireH = (!b.isPlaza && h2 > 0.58) ? (2.0 + fract(h1 * 11.3) * 2.6 + u_treble * 0.9) : 0.0;
    return b;
}

vec3 buildingAccent(float seed, float seed2) {
    if (seed2 < 0.36) return vec3(0.04, 0.92, 1.0);       // Electric cyan
    if (seed2 < 0.70) return vec3(1.0, 0.12, 0.62);       // Hot synth magenta
    if (seed2 < 0.86) return vec3(0.58, 0.22, 1.0);       // Deep ultraviolet
    return mix(vec3(1.0, 0.52, 0.14), vec3(1.0, 0.22, 0.58), seed); // Cyber amber/coral
}

vec3 buildingSecondary(float seed2) {
    return (seed2 < 0.5) ? vec3(1.0, 0.16, 0.66) : vec3(0.06, 0.94, 1.0);
}

struct CityHit {
    bool hit;
    float t;
    vec3 pos;
    vec3 normal;
    vec2 cell;
    int part; // 0 = main tower, 1 = crown, 2 = spire
};

CityHit traceCity(vec3 ro, vec3 rd, float maxT, int maxSteps) {
    CityHit res;
    res.hit = false;
    res.t = maxT;
    res.pos = vec3(0.0);
    res.normal = vec3(0.0, 1.0, 0.0);
    res.cell = vec2(0.0);
    res.part = 0;

    vec3 invRd = safeInv(rd);
    vec2 cellScale = vec2(CELL_W, CELL_D);
    vec2 gRo = ro.xz / cellScale;
    vec2 gRd = rd.xz / cellScale;
    vec2 cell = floor(gRo);

    vec2 stepDir = vec2(gRd.x >= 0.0 ? 1.0 : -1.0, gRd.y >= 0.0 ? 1.0 : -1.0);
    vec2 tDelta = abs(1.0 / vec2(safeZero(gRd.x), safeZero(gRd.y)));
    vec2 nextBound = cell + max(stepDir, vec2(0.0));
    vec2 tMax = (nextBound - gRo) / vec2(safeZero(gRd.x), safeZero(gRd.y));

    float tEnter = 0.0;
    for (int i = 0; i < 38; i++) {
        if (i >= maxSteps || tEnter > maxT) break;
        float tExit = min(tMax.x, tMax.y);

        if (rd.y > 0.0 && (ro.y + rd.y * tEnter) > 38.0) break;

        if (cell.x <= -2.0 || cell.x >= 1.0) {
            BuildingInfo b = getBuilding(cell);
            float topY = b.bMax.y + b.crownH + b.spireH;
            float yEnter = ro.y + rd.y * tEnter;
            float yExit  = ro.y + rd.y * min(tExit, maxT);

            if (min(yEnter, yExit) <= topY + 0.05) {
                float bestT = min(tExit + 0.02, maxT);
                vec3 bestN = vec3(0.0, 1.0, 0.0);
                int bestPart = -1;

                vec3 n0;
                vec2 h0 = intersectBox(ro, invRd, b.bMin, b.bMax, n0);
                if (h0.x < h0.y && h0.y > 0.001) {
                    float th = max(h0.x, 0.0);
                    if (th < bestT) { bestT = th; bestN = n0; bestPart = 0; }
                }

                if (b.crownH > 0.01) {
                    vec3 cMin = vec3(b.bMin.x + 0.38, b.bMax.y, b.bMin.z + 0.38);
                    vec3 cMax = vec3(b.bMax.x - 0.38, b.bMax.y + b.crownH, b.bMax.z - 0.38);
                    if (cMax.x > cMin.x && cMax.z > cMin.z) {
                        vec3 n1;
                        vec2 h1 = intersectBox(ro, invRd, cMin, cMax, n1);
                        if (h1.x < h1.y && h1.y > 0.001) {
                            float th = max(h1.x, 0.0);
                            if (th < bestT) { bestT = th; bestN = n1; bestPart = 1; }
                        }
                    }
                }

                if (b.spireH > 0.01) {
                    vec2 mid = 0.5 * (b.bMin.xz + b.bMax.xz);
                    float spireBase = b.bMax.y + b.crownH;
                    vec3 sMin = vec3(mid.x - 0.075, spireBase, mid.y - 0.075);
                    vec3 sMax = vec3(mid.x + 0.075, spireBase + b.spireH, mid.y + 0.075);
                    vec3 n2;
                    vec2 h2 = intersectBox(ro, invRd, sMin, sMax, n2);
                    if (h2.x < h2.y && h2.y > 0.001) {
                        float th = max(h2.x, 0.0);
                        if (th < bestT) { bestT = th; bestN = n2; bestPart = 2; }
                    }
                }

                if (bestPart >= 0) {
                    res.hit = true;
                    res.t = bestT;
                    res.pos = ro + rd * bestT;
                    res.normal = bestN;
                    res.cell = cell;
                    res.part = bestPart;
                    return res;
                }
            }
        }

        if (tMax.x < tMax.y) {
            tEnter = tMax.x;
            tMax.x += tDelta.x;
            cell.x += stepDir.x;
        } else {
            tEnter = tMax.y;
            tMax.y += tDelta.y;
            cell.y += stepDir.y;
        }
    }

    return res;
}

// Dramatic retro-futuristic moon, deep synthwave night sky & twinkling starfield
vec3 renderSky(vec3 rd) {
    if (u_blendMode != 0) return vec3(0.0);

    float yUp = max(rd.y, 0.0);
    // Deep dramatic midnight indigo-violet zenith so searchlights, stars & moon pop vividly
    vec3 zenith  = vec3(0.006, 0.008, 0.032);
    vec3 midSky  = vec3(0.055, 0.014, 0.145) * (1.0 + u_mid * 0.22);
    vec3 horMag  = vec3(0.76, 0.10, 0.44) * (0.42 + u_bass * 0.34 + u_drum * 0.18);
    vec3 horCyan = vec3(0.04, 0.56, 0.85) * (0.22 + u_mid * 0.28);

    vec3 col = mix(zenith, midSky, pow(1.0 - clamp(yUp * 1.9, 0.0, 1.0), 1.8));
    float horBand = exp(-abs(rd.y - 0.015) * 11.0);
    col += mix(horMag, horCyan, clamp(abs(rd.x) * 1.5, 0.0, 1.0)) * horBand * 0.72;

    // Retro-futuristic synthwave moon framed cleanly above the skyscraper canyon
    vec3 moonDir = normalize(vec3(0.0, 0.275, 1.0));
    float moonDot = dot(rd, moonDir);
    float moonAng = acos(clamp(moonDot, -1.0, 1.0));
    float moonR = 0.114 + u_bass * 0.006;

    // Dramatic layered atmospheric corona around the moon
    col += vec3(0.92, 0.14, 0.62) * exp(-moonAng * 7.5) * (0.38 + u_bass * 0.32 + u_drum * 0.22);
    col += vec3(0.08, 0.78, 1.0) * exp(-moonAng * 15.0) * (0.24 + u_mid * 0.24);

    float disc = smoothstep(moonR + 0.003, moonR - 0.003, moonAng);
    if (disc > 0.001) {
        vec2 mUV = (rd.xy - moonDir.xy * (rd.z / moonDir.z)) / moonR;
        float grad = clamp(mUV.y * 0.5 + 0.5, 0.0, 1.0);

        // Subtle procedural lunar crater mares for retro-futuristic texture
        float mare = vnoise2(mUV * 3.8 + vec2(1.4, 2.7)) * 0.6 + vnoise2(mUV * 8.6 + 3.1) * 0.4;

        // Rich saturated synthwave moon gradient: warm amber-gold crown -> electric coral-rose -> hot magenta -> deep violet base
        vec3 moonTop = vec3(1.0, 0.82, 0.36);
        vec3 moonMid = vec3(1.0, 0.22, 0.56);
        vec3 moonBot = vec3(0.38, 0.06, 0.72);
        vec3 moonCol = mix(moonBot, moonMid, smoothstep(0.06, 0.56, grad));
        moonCol = mix(moonCol, moonTop, smoothstep(0.48, 0.98, grad));
        moonCol *= 0.74 + 0.36 * mare;

        // Crisp luminous limb sheen on upper crescent
        float rim = smoothstep(0.76, 1.0, length(mUV)) * smoothstep(0.32, 0.90, grad);
        moonCol += vec3(1.0, 0.92, 0.70) * rim * 0.32;

        // Iconic retro-futuristic horizontal scanline cutouts across lower 48% of moon
        float slatMask = 1.0;
        if (grad < 0.48) {
            float t = grad / 0.48;
            float band = fract(t * 6.0 - u_time * 0.05);
            float gap = mix(0.48, 0.05, t);
            slatMask = smoothstep(gap, gap + 0.08, band);
        }

        // Deep midnight sky peeks cleanly through the cutouts
        vec3 slatBg = col * 0.40;
        vec3 finalMoon = mix(slatBg, moonCol * (1.12 + u_drum * 0.22), slatMask);
        col = mix(col, finalMoon, disc);
    }

    // Subtle high-altitude cyber cloud wisps + crisp twinkling stars
    if (rd.y > 0.03) {
        vec2 cUV = rd.xz / (rd.y + 0.18) * 0.52 + vec2(u_time * 0.014, u_time * 0.018);
        float cl = vnoise2(cUV) * 0.65 + vnoise2(cUV * 2.4 + 4.1) * 0.35;
        float cloudMask = smoothstep(0.58, 0.84, cl) * smoothstep(0.04, 0.22, rd.y) * smoothstep(0.72, 0.16, rd.y);
        vec3 cloudCol = mix(vec3(0.18, 0.04, 0.34), vec3(0.85, 0.22, 0.58), exp(-moonAng * 3.5));
        col += cloudCol * cloudMask * 0.26;

        vec2 sCoord = rd.xy / max(rd.z, 0.28) * 84.0;
        vec2 sId = floor(sCoord);
        vec2 sF = fract(sCoord) - 0.5;
        float sRnd = hash21(sId);
        if (sRnd > 0.958) {
            vec2 jit = vec2(fract(sRnd * 43.1), fract(sRnd * 89.7)) - 0.5;
            float star = smoothstep(0.20, 0.02, length(sF - jit * 0.5));
            float tw = 0.55 + 0.45 * sin(u_time * 4.5 + sRnd * 90.0);
            float starVis = smoothstep(0.06, 0.28, rd.y) * (1.0 - disc);
            vec3 starCol = mix(vec3(0.72, 0.94, 1.0), vec3(1.0, 0.80, 0.94), fract(sRnd * 17.3));
            col += starCol * star * tw * starVis * (0.75 + u_treble * 1.35);
        }
    }

    return col;
}

// Volumetric sky searchlight beams rising from behind the skyline, pulsing on u_drum
vec3 volumetricSearchlights(vec3 ro, vec3 rd, float maxT) {
    vec3 acc = vec3(0.0);
    float pulse = 0.78 + u_drum * 1.75 + u_bass * 0.38;

    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float side = (mod(fi, 2.0) < 0.5) ? -1.0 : 1.0;
        float zOff = 18.0 + fi * 8.5;
        float sweep = sin(u_time * (0.52 + fi * 0.11) + fi * 1.7 + u_audioTime * 0.18) * 0.40;

        vec3 basePos = vec3(side * (6.8 + mod(fi, 3.0) * 3.4), 1.5, ro.z + zOff);
        vec3 beamDir = normalize(vec3(-side * (0.42 + sweep * 0.42), 1.0, -0.08 + cos(u_time * 0.4 + fi) * 0.10));

        vec3 w0 = ro - basePos;
        float a = dot(rd, rd);
        float b = dot(rd, beamDir);
        float c = dot(beamDir, beamDir);
        float d = dot(rd, w0);
        float e = dot(beamDir, w0);
        float denom = max(a * c - b * b, 1e-4);

        float tRay = (b * e - c * d) / denom;
        float tBeam = (a * e - b * d) / denom;

        if (tRay > 1.0 && tRay < maxT && tBeam > 0.0 && tBeam < 54.0) {
            vec3 pRay = ro + rd * tRay;
            vec3 pBeam = basePos + beamDir * tBeam;
            float dist = length(pRay - pBeam);
            float coneR = 0.24 + tBeam * 0.058 * (1.0 + u_drum * 0.22);
            float core = exp(-(dist * dist) / (coneR * coneR * 0.26));
            float halo = exp(-dist / (coneR * 1.25));
            float heightFade = smoothstep(0.0, 3.2, tBeam) * exp(-tBeam * 0.040);
            float distFade = exp(-tRay * 0.013);

            vec3 bCol = (mod(fi, 3.0) < 0.5) ? vec3(0.08, 0.95, 1.0)
                      : (mod(fi, 3.0) < 1.5) ? vec3(1.0, 0.16, 0.72)
                      : vec3(0.68, 0.46, 1.0);

            acc += bCol * (core * 0.56 + halo * 0.18) * heightFade * distFade * pulse;
        }
    }
    return acc;
}

// Shade a hit skyscraper facade: sleek dark glass curtain walls, high-density audio-reactive windows & neon architecture
vec3 shadeBuilding(CityHit h, vec3 rd, bool isReflection) {
    BuildingInfo b = getBuilding(h.cell);
    vec3 accent = buildingAccent(b.seed, b.seed2);
    vec3 secCol = buildingSecondary(b.seed2);

    // Rooftop antenna spire: glowing neon needle + pulsing red aviation beacon
    if (h.part == 2) {
        float topY = b.bMax.y + b.crownH + b.spireH;
        float tip = smoothstep(0.40, 0.0, topY - h.pos.y);
        float blink = 0.5 + 0.5 * sin(u_time * 5.0 + b.seed * 40.0);
        vec3 col = accent * (0.85 + u_mid * 0.5);
        col += vec3(1.0, 0.20, 0.40) * tip * (1.5 + blink * 1.6 + u_drum * 1.2);
        return col;
    }

    vec3 boxMin = (h.part == 1) ? vec3(b.bMin.x + 0.38, b.bMax.y, b.bMin.z + 0.38) : b.bMin;
    vec3 boxMax = (h.part == 1) ? vec3(b.bMax.x - 0.38, b.bMax.y + b.crownH, b.bMax.z - 0.38) : b.bMax;
    vec3 boxSize = max(boxMax - boxMin, vec3(0.01));
    vec3 local = h.pos - boxMin;

    float aaFade = exp(-h.t * 0.026);

    // Sleek dark obsidian-blue architectural glass base (pure black in overlay mode so only neons layer over MilkDrop)
    vec3 col = vec3(0.0);
    if (u_blendMode == 0) {
        float fresnel = pow(1.0 - max(dot(h.normal, -rd), 0.0), 2.8);
        vec3 glassBase = vec3(0.011, 0.013, 0.032);
        // Street-level pink/cyan neon uplight gradient climbing the lower stories
        float uplight = exp(-h.pos.y * 0.26) * (0.40 + u_bass * 0.40);
        vec3 bounceCol = mix(vec3(0.92, 0.14, 0.58), vec3(0.06, 0.78, 1.0), step(0.0, h.pos.x));
        col = glassBase + bounceCol * uplight * 0.16;
        // Subtle reflected sky shimmer on dark glass
        vec3 rDir = reflect(rd, h.normal);
        float skySheen = smoothstep(-0.2, 0.6, rDir.y);
        col += mix(vec3(0.08, 0.06, 0.22), accent * 0.45, skySheen * 0.5) * (0.22 + fresnel * 0.55);
    }

    // Roof surface with glowing neon parapet trim
    if (h.normal.y > 0.5) {
        float edgeX = min(local.x, boxSize.x - local.x);
        float edgeZ = min(local.z, boxSize.z - local.z);
        float rim = smoothstep(0.14, 0.02, min(edgeX, edgeZ));
        col += accent * rim * (1.25 + u_mid * 0.65 + u_drum * 0.55);
        return col;
    }

    float uCoord = (abs(h.normal.x) > 0.5) ? local.z : local.x;
    float uSpan  = (abs(h.normal.x) > 0.5) ? boxSize.z : boxSize.x;
    float vCoord = local.y;
    float vSpan  = boxSize.y;

    // 1. Razor-sharp neon corner light-rails + glowing roofline crown band
    float edgeU = min(uCoord, uSpan - uCoord);
    float topDist = vSpan - vCoord;
    float cornerRail = smoothstep(0.075, 0.012, edgeU);
    float cornice = smoothstep(0.13, 0.018, topDist);
    // Optional central vertical architectural neon spine on select towers
    float centerRib = (b.seed > 0.52) ? smoothstep(0.055, 0.01, abs(uCoord - uSpan * 0.5)) : 0.0;

    col += accent * cornerRail * (0.95 + u_mid * 0.70 + u_drum * 0.55);
    col += secCol * centerRib * (0.65 + u_mid * 0.55) * smoothstep(0.4, 1.8, vCoord);
    col += mix(accent, vec3(1.0, 0.94, 1.0), 0.35) * cornice * (1.45 + b.spec * 0.85 + u_drum * 0.65);

    // 2. High-density sleek skyscraper curtain-wall window grid + u_spectrum equalizer illumination
    float colsPerFace = (h.part == 1) ? 7.0 : 11.0;
    float winU = (uCoord / max(uSpan, 0.2)) * colsPerFace;
    float winV = vCoord * 3.35;

    vec2 winId = floor(vec2(winU, winV));
    vec2 winF = fract(vec2(winU, winV));

    // Crisp dark architectural mullions + realistic interior ceiling-to-floor light falloff
    float paneMask = smoothstep(0.10, 0.20, winF.x) * smoothstep(0.90, 0.80, winF.x)
                   * smoothstep(0.22, 0.34, winF.y) * smoothstep(0.86, 0.74, winF.y);
    float interiorGrad = 0.65 + 0.35 * winF.y;

    float winRnd = hash21(winId + h.cell * 17.3 + float(h.part) * 31.0);
    float floorRnd = hash21(vec2(winId.y, h.cell.x * 11.0 + h.cell.y * 5.7));

    // Equalizer illumination climbing each tower proportional to its u_spectrum[24] bin!
    float normH = clamp(h.pos.y / max(b.bMax.y + b.crownH, 1.0), 0.0, 1.0);
    float eqLevel = 0.14 + b.spec * 0.82;
    float inEq = smoothstep(eqLevel + 0.06, eqLevel - 0.04, normH);
    float eqCrest = exp(-abs(normH - eqLevel) * 24.0);

    // Distinguish lit equalizer bands vs sparse ambient office windows above the EQ crest
    float isNeonRibbonFloor = step(0.66, fract(floorRnd * 4.3 + b.seed));
    float isLitRoom = step(0.56 - inEq * 0.34, winRnd);
    float roomBrightness = mix(0.28, 1.0, fract(winRnd * 19.7));

    // Above EQ level: moody dark glass with sparse warm/cool office windows
    // Below EQ level: vibrant glowing cyber-neon equalizer window strips & illuminated offices!
    float eqPower = mix(isLitRoom * 0.32, mix(isLitRoom * 0.72, 1.0, isNeonRibbonFloor * 0.88), inEq);

    vec3 warmOffice = mix(vec3(1.0, 0.82, 0.54), vec3(0.65, 0.88, 1.0), step(0.55, fract(winRnd * 7.3)));
    vec3 neonBandCol = mix(accent, secCol, smoothstep(0.35, 0.92, normH) * 0.68);
    vec3 winCol = mix(warmOffice, neonBandCol, mix(0.25, 0.82, inEq * (0.45 + 0.55 * isNeonRibbonFloor)));

    float paneVal = mix(0.34, paneMask * interiorGrad, aaFade);
    float winEmit = paneVal * eqPower * roomBrightness * (0.55 + inEq * (0.85 + b.spec * 0.85));
    col += winCol * winEmit * (1.0 - cornerRail * 0.6);

    // Glowing spectrum equalizer crest stripe dancing horizontally across every tower!
    float crestPane = mix(0.6, smoothstep(0.16, 0.30, winF.y) * smoothstep(0.88, 0.74, winF.y), aaFade);
    col += mix(secCol, vec3(1.0), 0.42) * eqCrest * crestPane * (1.05 + b.spec * 1.15 + u_drum * 0.55);

    // 3. Select holographic neon signage panels on ~35% of boulevard-facing towers (varied designs!)
    bool facesBoulevard = (b.rowDist < 0.5 && h.part == 0 && abs(h.normal.x) > 0.5 && (h.normal.x * h.pos.x < 0.0));
    if (facesBoulevard && !b.isPlaza && b.seed > 0.60) {
        float signY0 = 1.9 + fract(b.seed * 13.0) * 2.6;
        float signH = 1.35;
        float padU = 0.42;
        if (vCoord > signY0 && vCoord < signY0 + signH && edgeU > padU) {
            vec2 sUV = vec2((uCoord - padU) / max(uSpan - 2.0 * padU, 0.2), (vCoord - signY0) / signH);
            float border = smoothstep(0.065, 0.015, min(min(sUV.x, 1.0 - sUV.x), min(sUV.y, 1.0 - sUV.y)));
            float scan = 0.76 + 0.24 * sin(sUV.y * 42.0 - u_time * 9.0);
            vec3 signCol = mix(secCol, accent, sUV.x);

            float graphic = 0.0;
            if (b.seed2 < 0.5) {
                // Sleek neon audio waveform + glowing horizon chevrons
                float wave = 0.5 + 0.30 * sin(sUV.x * 16.0 - u_audioTime * 5.0) * (0.4 + u_bass * 0.8);
                graphic = exp(-abs(sUV.y - wave) * 24.0) * 1.35;
                graphic += exp(-abs(sUV.y - 0.5) * 40.0) * 0.45;
            } else {
                // Futuristic geometric cyber-emblem (concentric neon rings + crosshairs)
                vec2 gp = (sUV - 0.5) * vec2(1.5, 1.0);
                float gr = length(gp);
                graphic = exp(-abs(gr - (0.30 + u_bass * 0.06)) * 34.0) * 1.4
                        + exp(-abs(gr - 0.14) * 38.0) * 1.1
                        + smoothstep(0.04, 0.01, abs(gp.y)) * step(0.16, abs(gp.x)) * 0.7;
            }

            col = mix(col, signCol * 0.09, 0.88);
            col += signCol * (border * 1.5 + graphic * scan * 1.35) * (0.95 + u_mid * 0.55 + u_drum * 0.35);
        }
    }

    // Moody deep-violet atmospheric perspective fog (pure black fade in overlay mode)
    float fog = 1.0 - exp(-h.t * (isReflection ? 0.025 : 0.015));
    if (u_blendMode == 0) {
        vec3 fogCol = mix(vec3(0.055, 0.015, 0.135), vec3(0.36, 0.06, 0.28), clamp(0.35 + u_bass * 0.30, 0.0, 1.0));
        col = mix(col, fogCol, fog * 0.80);
    } else {
        col *= (1.0 - fog * 0.78);
    }

    return col;
}

// Speeding futuristic light-cars & glowing motion streaks on the cyber-avenue
vec3 trafficGlow(vec2 xz, float distT, bool isRoadReflection) {
    vec3 col = vec3(0.0);
    float fade = exp(-distT * 0.018);
    if (fade < 0.02) return col;

    float laneX[4];
    laneX[0] = -2.25; laneX[1] = -1.05; laneX[2] = 1.05; laneX[3] = 2.25;

    for (int l = 0; l < 4; l++) {
        float lx = laneX[l];
        float dx = abs(xz.x - lx);
        if (dx > 0.85) continue;

        bool outbound = (l >= 2);
        float speed = outbound ? (15.0 + float(l) * 3.0) : -(19.0 + float(l) * 3.5);
        float spacing = 10.5 + float(l) * 1.8;
        float zMove = xz.y - (u_audioTime * speed + u_time * speed * 0.35 + float(l) * 5.7);
        float slotId = floor(zMove / spacing);
        float slotF = fract(zMove / spacing) * spacing;

        if (hash21(vec2(slotId, float(l) * 19.3)) < 0.16) continue;

        // Place car near the leading edge of its slot so long light trails NEVER clip at slot boundaries
        float carZ = outbound ? (spacing * 0.86) : (spacing * 0.14);
        float dz = slotF - carZ;
        float trailCoord = outbound ? -dz : dz;
        float slotEdgeFade = smoothstep(0.0, 1.4, min(slotF, spacing - slotF));

        float twinX = abs(dx - 0.19);
        float lamp = exp(-twinX * (isRoadReflection ? 10.0 : 22.0)) * exp(-abs(dz) * (isRoadReflection ? 0.85 : 2.6));
        float streak = 0.0;
        if (trailCoord > 0.0) {
            float trailLen = (isRoadReflection ? 4.8 : 3.8) * (1.0 + u_bass * 0.32 + u_drum * 0.25);
            streak = exp(-twinX * (isRoadReflection ? 8.5 : 18.0)) * exp(-trailCoord / trailLen) * slotEdgeFade;
        }
        // Subtle center light-bar connecting the twin lamps (iconic futuristic cyber-car silhouette!)
        float bar = smoothstep(0.22, 0.14, dx) * exp(-abs(dz) * (isRoadReflection ? 1.2 : 4.5));

        vec3 lampCol = outbound ? vec3(1.0, 0.10, 0.38) : vec3(0.16, 0.94, 1.0);
        vec3 coreCol = outbound ? vec3(1.0, 0.68, 0.80) : vec3(0.92, 0.99, 1.0);
        float boost = isRoadReflection ? (1.10 + u_bass * 0.55) : (2.15 + u_drum * 0.65);

        col += (coreCol * (lamp * 1.55 + bar * 0.75) + lampCol * streak * 1.25) * boost * fade;
    }

    return col;
}

// Elevated flying hover-traffic streaking down the upper skyscraper canyon
vec3 skyTraffic(vec3 ro, vec3 rd, float maxT) {
    vec3 col = vec3(0.0);
    for (int lvl = 0; lvl < 2; lvl++) {
        float yPlane = (lvl == 0) ? 4.8 : 7.8;
        if (abs(rd.y) < 1e-4) continue;
        float t = (yPlane - ro.y) / rd.y;
        if (t <= 1.0 || t >= maxT) continue;

        vec3 p = ro + rd * t;
        if (abs(p.x) > 3.2) continue;

        float lx = (lvl == 0) ? -1.65 : 1.75;
        float dx = abs(p.x - lx);
        if (dx > 0.6) continue;

        float dir = (lvl == 0) ? -1.0 : 1.0;
        float speed = dir * (22.0 + float(lvl) * 6.0);
        float spacing = 16.0;
        float zm = p.z - (u_audioTime * speed + u_time * speed * 0.3);
        float zf = fract(zm / spacing) * spacing - spacing * 0.5;
        float trail = dir * (-zf);

        float core = exp(-dx * 22.0) * exp(-abs(zf) * 2.0);
        float tail = (trail > 0.0) ? exp(-dx * 18.0) * exp(-trail * 0.24) : 0.0;
        vec3 cCol = (lvl == 0) ? vec3(0.14, 0.96, 1.0) : vec3(1.0, 0.20, 0.70);
        col += cCol * (core * 1.65 + tail * 0.95) * exp(-t * 0.016) * (0.8 + u_treble * 1.2);
    }
    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;

    // Low-altitude cruising flyover down the neon megacity boulevard
    float travelZ = u_audioTime * 5.2 + u_time * 1.8;
    float camX = sin(u_time * 0.24) * 0.65;
    float camY = 1.92 + sin(u_time * 0.42) * 0.14 + u_bass * 0.12;
    float roll = -cos(u_time * 0.24) * 0.028;

    vec3 ro = vec3(camX, camY, travelZ);
    vec3 target = vec3(sin(u_time * 0.24 + 0.45) * 0.28, 2.18 + u_bass * 0.10, travelZ + 15.0);

    vec3 fwd = normalize(target - ro);
    vec3 worldUp = vec3(sin(roll), cos(roll), 0.0);
    vec3 right = normalize(cross(worldUp, fwd));
    vec3 up = cross(fwd, right);
    vec3 rd = normalize(fwd + uv.x * right * 1.06 + uv.y * up * 1.06);

    float maxT = 96.0;
    float tRoad = (rd.y < -0.0005) ? (-ro.y / rd.y) : maxT;
    float cityMaxT = min(tRoad, maxT);

    // Primary 2D DDA trace through megacity skyscrapers (max 36 steps)
    CityHit hit = traceCity(ro, rd, cityMaxT, 36);
    float sceneT = hit.hit ? hit.t : cityMaxT;

    vec3 col = vec3(0.0);

    if (hit.hit) {
        col = shadeBuilding(hit, rd, false);
    } else if (rd.y < -0.0005 && tRoad < maxT) {
        // Wet asphalt boulevard at y = 0 with glossy anisotropic rain-slicked reflections
        vec3 pRoad = ro + rd * tRoad;
        float distFade = exp(-tRoad * 0.015);

        // Smooth rain puddles + fine horizontal wet-tarmac micro-ripples (silky vertical reflections, no harsh blob edges)
        float puddle = smoothstep(0.22, 0.82, vnoise2(pRoad.xz * vec2(0.36, 0.16)));
        float grainA = vnoise2(pRoad.xz * vec2(5.0, 1.1) + vec2(0.0, u_time * 0.18)) - 0.5;
        float tarmacRip = sin(pRoad.z * 16.0 + vnoise2(pRoad.xz * 4.5) * 6.28) * 0.5;
        float rough = mix(0.024, 0.008, puddle);
        vec3 roadN = normalize(vec3(grainA * rough * 0.85, 1.0, (grainA * 0.55 + tarmacRip * 0.45) * rough * 3.1));

        vec3 rdRef = reflect(rd, roadN);
        rdRef.y = max(rdRef.y, 0.012);
        rdRef = normalize(rdRef);

        // Real planar skyscraper + moon + searchlight reflection (18 DDA steps -> 36 + 18 = 54 <= 56 max)
        CityHit refHit = traceCity(pRoad + vec3(0.0, 0.02, 0.0), rdRef, 72.0, 18);
        vec3 refCol = refHit.hit ? shadeBuilding(refHit, rdRef, true) : renderSky(rdRef);
        refCol += volumetricSearchlights(pRoad, rdRef, refHit.hit ? refHit.t : 72.0) * 0.65;

        // Wet obsidian asphalt Fresnel + puddle mirror sheen
        float ndv = clamp(dot(roadN, -rd), 0.0, 1.0);
        float fresnel = 0.12 + 0.88 * pow(1.0 - ndv, 2.8);
        float reflWeight = fresnel * mix(0.46, 0.92, puddle);

        vec3 asphalt = (u_blendMode == 0) ? vec3(0.009, 0.010, 0.022) : vec3(0.0);
        col = asphalt + refCol * reflWeight * (0.74 + u_bass * 0.22);

        // Boulevard neon lane strips, glowing curb rails & anisotropic pink/cyan neon rain-streaks
        float ax = abs(pRoad.x);
        if (ax < 3.42) {
            float curbPink = exp(-abs(ax - 3.30) * 26.0);
            float curbCyan = exp(-abs(ax - 3.04) * 32.0);
            col += vec3(1.0, 0.12, 0.62) * curbPink * (1.25 + u_bass * 0.70 + u_drum * 0.45) * distFade;
            col += vec3(0.05, 0.92, 1.0) * curbCyan * (0.85 + u_mid * 0.60) * distFade;

            // Twin glowing cyan center median lines
            float centerLine = exp(-abs(ax - 0.08) * 52.0);
            col += vec3(0.12, 0.88, 1.0) * centerLine * (0.78 + u_mid * 0.45) * distFade;

            // Dashed hot-magenta lane markers at x = +/- 1.65
            float dash = smoothstep(0.40, 0.50, fract(pRoad.z * 0.20));
            float laneMark = exp(-abs(ax - 1.65) * 46.0) * dash;
            col += vec3(0.95, 0.24, 0.76) * laneMark * (0.58 + u_treble * 0.45) * distFade;

            // Glossy wet-asphalt pink & cyan neon puddle shimmer along both curbs
            float shimmer = 0.55 + 0.45 * sin(pRoad.z * 0.9 + grainA * 4.0);
            float neonWash = exp(-abs(ax - 2.65) * 1.9) * (0.30 + puddle * 0.45) * shimmer;
            vec3 washCol = (pRoad.x > 0.0) ? vec3(1.0, 0.14, 0.62) : vec3(0.06, 0.86, 1.0);
            col += washCol * neonWash * (0.28 + u_bass * 0.28) * distFade;
        }

        // Stretched glossy wet-asphalt reflections of the speeding light-cars
        col += trafficGlow(pRoad.xz, tRoad, true) * mix(0.70, 1.30, puddle);

        // Moody atmospheric horizon mist
        float roadFog = 1.0 - exp(-tRoad * 0.015);
        if (u_blendMode == 0) {
            vec3 horFog = mix(vec3(0.07, 0.018, 0.16), vec3(0.45, 0.08, 0.34), 0.45 + u_bass * 0.25);
            col = mix(col, horFog, roadFog * 0.85);
        } else {
            col *= (1.0 - roadFog * 0.85);
        }
    } else {
        col = renderSky(rd);
    }

    // Speeding street-level light-cars (plane y = 0.24) occluded by foreground towers
    if (rd.y < -0.0005) {
        float tCar = (0.24 - ro.y) / rd.y;
        if (tCar > 0.5 && tCar < sceneT) {
            vec3 pCar = ro + rd * tCar;
            if (abs(pCar.x) < 3.25) {
                col += trafficGlow(pCar.xz, tCar, false);
            }
        }
    }

    // Elevated flying cyber-traffic streams down the upper skyscraper canyon
    col += skyTraffic(ro, rd, sceneT);

    // Volumetric searchlight beams rising from behind the megacity skyline (occluded by sceneT)
    col += volumetricSearchlights(ro, rd, sceneT);

    // Subtle vanishing-point neon bloom
    if (u_blendMode == 0) {
        float vanish = pow(max(dot(rd, normalize(vec3(0.0, 0.03, 1.0))), 0.0), 14.0);
        col += vec3(0.88, 0.18, 0.58) * vanish * (0.12 + u_bass * 0.14 + u_drum * 0.10);
    }

    // ACES filmic tone map
    col = (col * (2.51 * col + 0.03)) / (col * (2.43 * col + 0.59) + 0.14);
    return clamp(col, 0.0, 1.0);
}
