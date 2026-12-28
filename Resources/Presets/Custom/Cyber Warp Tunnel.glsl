// Cyber Warp Tunnel — Infinite twisting neon-geometry hyperspace wormhole (OpenGL 4.1 GLSL)
// Reacts to: u_bass (wall breathing & bend surge), u_mid (tunnel curvature & plasma veins), u_treble (hyper-speed star streaks & circuit glints), u_drum (shockwave rings & core flash), u_spectrum[24] (24-band radial equalizer arcs)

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
    for (int i = 0; i < 3; i++) {
        v += a * vnoise2(p);
        p = m * p * 2.05 + vec2(7.3, 3.1);
        a *= 0.5;
    }
    return v;
}

// Saturation-preserving neon tone mapper (keeps electric cyan/magenta vivid, hot cores crisp)
vec3 neonTonemap(vec3 c) {
    float peak = max(c.r, max(c.g, c.b));
    if (peak <= 0.0001) return vec3(0.0);
    float mapped = peak / (1.0 + peak * 0.44);
    vec3 scaled = c * (mapped / peak);
    float hot = smoothstep(1.9, 4.8, peak);
    return clamp(mix(scaled, vec3(mapped), hot * 0.42), 0.0, 1.0);
}

// Vivid cyberpunk spectrum color across 24 radial EQ bands (cyan -> violet -> magenta -> gold)
vec3 eqBandColor(float t) {
    vec3 c0 = vec3(0.00, 0.94, 1.00); // Electric Cyan
    vec3 c1 = vec3(0.45, 0.22, 1.00); // Ultraviolet
    vec3 c2 = vec3(1.00, 0.08, 0.68); // Hot Magenta
    vec3 c3 = vec3(1.00, 0.78, 0.12); // Plasma Gold
    if (t < 0.333) return mix(c0, c1, t * 3.0);
    if (t < 0.666) return mix(c1, c2, (t - 0.333) * 3.0);
    return mix(c2, c3, (t - 0.666) * 3.0);
}

// Smoothly curving 3D hyperspace centerline bending dynamically to bass & mids
vec2 tunnelPath(float z) {
    float amp = 0.58 + u_mid * 0.42 + u_bass * 0.22;
    return vec2(
        sin(z * 0.105 + u_time * 0.25) * 1.48 + cos(z * 0.056 - u_time * 0.17) * 0.68,
        cos(z * 0.088 + u_time * 0.21) * 1.08 + sin(z * 0.050 + u_time * 0.14) * 0.52
    ) * amp;
}

float tunnelTwist(float z) {
    return z * 0.115 + sin(z * 0.055 + u_audioTime * 0.22) * 0.34;
}

// Exact seamless hexagonal tiling with horizontal period 1.0
vec4 hexGrid(vec2 p) {
    const vec2 s = vec2(1.0, 1.7320508);
    vec2 h = s * 0.5;
    vec2 a = mod(p, s) - h;
    vec2 b = mod(p - h, s) - h;
    vec2 gv = (dot(a, a) < dot(b, b)) ? a : b;
    vec2 id = p - gv;
    vec2 ag = abs(gv);
    float hexD = max(dot(ag, normalize(s)), ag.x);
    float edge = 0.5 - hexD;
    return vec4(edge, length(gv), id.x, id.y);
}

// Crisp chamfered hexagon cross-section
float hexRadius(vec2 p) {
    vec2 a = abs(p);
    float hx = max(a.x * 0.8660254 + a.y * 0.5, a.y);
    return mix(hx, length(p), 0.15);
}

// Interior tunnel wall SDF (positive inside, 0 on wall)
float mapTunnel(vec3 p) {
    vec2 q = p.xy - tunnelPath(p.z);
    q = rot2(tunnelTwist(p.z)) * q;

    float hr = hexRadius(q);

    // Breathing ribbed walls pulsing to bass & mids
    float wave = sin(p.z * 0.50 - u_audioTime * 2.4) * (0.14 + u_bass * 0.16)
               + cos(p.z * 1.02 + u_time * 1.2) * (0.04 + u_mid * 0.06);
    float baseR = 2.34 + wave;

    // Periodic beveled Tron bulkhead ribs every 2.8 units
    float ribCell = abs(fract(p.z / 2.8) - 0.5) * 2.8;
    float rib = smoothstep(0.24, 0.02, ribCell) * 0.16;

    // Six sleek structural corner spines
    float ang = atan(q.y, q.x);
    float corner = pow(abs(cos(ang * 3.0)), 22.0) * 0.08;

    return baseR - hr - rib - corner;
}

vec3 calcNormal(vec3 p) {
    vec2 e = vec2(0.014, 0.0);
    return normalize(vec3(
        mapTunnel(p + e.xyy) - mapTunnel(p - e.xyy),
        mapTunnel(p + e.yxy) - mapTunnel(p - e.yxy),
        mapTunnel(p + e.yyx) - mapTunnel(p - e.yyx)
    ));
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;
    bool overlay = (u_blendMode != 0);

    float travelZ = u_audioTime * 4.8 + u_time * 1.2;
    vec3 ro = vec3(tunnelPath(travelZ), travelZ);
    vec3 lookAt = vec3(tunnelPath(travelZ + 6.2), travelZ + 6.2);

    vec3 fwd = normalize(lookAt - ro);
    float camRoll = sin(u_time * 0.22) * 0.22 + u_audioTime * 0.06;
    vec3 upHint = vec3(sin(camRoll), cos(camRoll), 0.0);
    vec3 right = normalize(cross(upHint, fwd));
    vec3 up = cross(fwd, right);

    float fov = 0.86 - u_bass * 0.06 - u_drum * 0.03;
    vec3 rd = normalize(fwd * fov + uv.x * right + uv.y * up);

    // 1. Raymarch the 3D curved hexagonal ribbed tunnel with surface refinement
    float t = 0.25;
    float prevT = t;
    float hitT = 48.0;
    bool hit = false;
    for (int i = 0; i < 72; i++) {
        vec3 pos = ro + rd * t;
        float d = mapTunnel(pos);
        if (d < 0.008) {
            // Single bisection refinement removes silhouette step jaggies on ribs
            float lo = prevT;
            float hi = t;
            for (int r = 0; r < 2; r++) {
                float midT = 0.5 * (lo + hi);
                if (mapTunnel(ro + rd * midT) < 0.0) hi = midT;
                else lo = midT;
            }
            hitT = 0.5 * (lo + hi);
            hit = true;
            break;
        }
        prevT = t;
        t += max(d * 0.58, 0.026);
        if (t > 48.0) break;
    }

    vec3 col = vec3(0.0);

    // Drum-triggered shockwave Z positions racing down the wormhole
    float shockPhase = fract(-u_audioTime * 0.44 + u_beatCount * 0.14);
    float shockZ0 = travelZ + shockPhase * 26.0 + 4.4;
    float shockZ1 = travelZ + fract(shockPhase + 0.5) * 26.0 + 4.4;

    // 2. Shade dark obsidian hex-grid walls with razor-sharp neon geometry & liquid plasma veins
    if (hit) {
        vec3 p = ro + rd * hitT;
        vec3 n = calcNormal(p);
        vec2 q = p.xy - tunnelPath(p.z);
        q = rot2(tunnelTwist(p.z)) * q;

        float ang = atan(q.y, q.x);
        float ang01 = fract(ang / TAU + 0.5);
        float depthFade = exp(-hitT * (overlay ? 0.095 : 0.068));

        // Seamless hex honeycomb grid (12 cols around circumference = 2 per flat face)
        vec2 wallUV = vec2(ang01 * 12.0, p.z * 0.62);
        vec4 hx = hexGrid(wallUV);
        float edgeW = (overlay ? 0.022 : 0.032) + hitT * 0.0010;
        float hexEdge = smoothstep(edgeW, 0.004, hx.x);
        float hexTightGlow = overlay ? 0.0 : exp(-hx.x * 38.0) * 0.22;
        float cellRnd = hash21(hx.zw);

        // Sharp domain-warped MilkDrop liquid plasma veins flowing inside the tunnel walls
        vec2 pUV = vec2(ang01 * 6.0, p.z * 0.20 - u_audioTime * 0.45);
        float w1 = fbm2(pUV + vec2(u_time * 0.10, 0.0));
        float w2 = fbm2(pUV * 2.2 + vec2(w1 * 1.9, -w1 * 1.5));
        float plasmaVein = pow(1.0 - abs(w2 * 2.0 - 1.0), overlay ? 11.5 : 8.0);

        // Distance-anti-aliased bulkhead rib crest
        float ribCell = abs(fract(p.z / 2.8) - 0.5) * 2.8;
        float ribCrest = smoothstep(0.072 + hitT * 0.0022, 0.010, ribCell);
        float ribBevel = smoothstep(0.22, 0.06, ribCell) * (1.0 - ribCrest);

        // Six razor-sharp longitudinal neon spine rails along hexagon vertices
        float spine = pow(abs(cos(ang * 3.0)), 96.0);
        float spineHalo = overlay ? 0.0 : pow(abs(cos(ang * 3.0)), 26.0) * 0.16;

        // 24-band radial spectrum lookup around circumference
        float bandF = ang01 * 24.0;
        int bandIdx = int(clamp(floor(bandF), 0.0, 23.0));
        float bandFrac = fract(bandF);
        float spec = u_spectrum[bandIdx];
        vec3 eqCol = eqBandColor(float(bandIdx) / 23.0);

        // Wall-recessed 24-band LED spectrum meters centered between ribs
        float bayPos = fract(p.z / 2.8);
        float barMaskX = smoothstep(0.15, 0.23, bandFrac) * smoothstep(0.85, 0.77, bandFrac);
        float barLen = 0.08 + spec * 0.58;
        float barDist = abs(bayPos - 0.5) * 2.0;
        float segTicks = step(0.30, fract(barDist * 7.0));
        float wallEqBars = overlay ? 0.0 : (barMaskX * smoothstep(barLen + 0.02, barLen - 0.02, barDist)
                         * smoothstep(0.06, 0.12, barDist) * (0.30 + 0.70 * segTicks));
        float wallEqTip = barMaskX * exp(-abs(barDist - barLen) * 58.0);

        vec3 cyanCol = vec3(0.00, 0.92, 1.00);
        vec3 magCol  = vec3(1.00, 0.08, 0.68);
        vec3 violCol = vec3(0.45, 0.14, 1.00);
        vec3 goldCol = vec3(1.00, 0.78, 0.14);

        vec3 surf = vec3(0.0);

        // Glossy deep obsidian-indigo metallic panels ONLY in standalone mode (pure zero in overlay!)
        if (!overlay) {
            vec3 lightDir = normalize(vec3(tunnelPath(p.z + 5.0) - p.xy, 5.0));
            float fresnel = pow(1.0 - max(dot(n, -rd), 0.0), 3.5);
            float specLit = pow(max(dot(reflect(-lightDir, n), -rd), 0.0), 30.0);
            surf += vec3(0.007, 0.009, 0.026);
            surf += mix(violCol, cyanCol, 0.5) * (fresnel * 0.065 + specLit * 0.20 + ribBevel * 0.085);
        }

        // Crisp Tron hexagonal wireframe
        vec3 wireCol = mix(cyanCol, magCol, 0.5 + 0.5 * sin(p.z * 0.16 + u_time * 0.55));
        surf += wireCol * (hexEdge * (0.95 + u_bass * 0.55) + hexTightGlow);

        // Sparse energized hex circuit tiles (standalone only for crisp overlay transparency)
        if (!overlay) {
            float cellActive = smoothstep(0.85 - u_mid * 0.14, 0.97, fract(cellRnd + floor(u_audioTime * 1.2) * 0.17));
            float innerHex = smoothstep(0.08, 0.14, hx.x) * smoothstep(0.32, 0.20, hx.x);
            surf += mix(violCol, magCol, cellRnd) * cellActive * innerHex * (0.52 + spec * 0.72);
        }

        // Sharp liquid plasma veins slithering across the dark panels
        vec3 veinCol = mix(magCol, cyanCol, smoothstep(0.25, 0.75, w1));
        surf += veinCol * plasmaVein * (overlay ? 0.90 : 1.05) * (0.45 + u_mid * 0.85);

        // Blazing bulkhead rib lines & crisp longitudinal laser rails
        vec3 ribCol = mix(cyanCol, vec3(0.55, 0.96, 1.0), ribCrest * 0.45);
        surf += ribCol * ribCrest * (1.20 + u_bass * 0.70);
        vec3 spineCol = mix(magCol, goldCol, 0.45 + 0.45 * sin(p.z * 0.22));
        surf += spineCol * (spine * (1.15 + u_treble * 0.75) + spineHalo);

        // Recessed wall 24-band LED EQ bars & peak tips
        surf += eqCol * (wallEqBars * (0.42 + spec * 0.65) + wallEqTip * (0.90 + spec * 0.80));

        // Drum shockwave flash sweeping across the hexagonal grid & ribs
        float swW = exp(-abs(p.z - shockZ0) * 2.1) + exp(-abs(p.z - shockZ1) * 2.1);
        surf += mix(magCol, goldCol, 0.35) * swW * (hexEdge * 1.35 + ribCrest * 1.6 + (overlay ? 0.0 : 0.08)) * (0.50 + u_drum * 2.05);

        col += surf * depthFade;
    }

    // 3. Analytic 3D Floating Holographic 24-Band Radial Equalizer Arcs lining the tunnel
    if (rd.z > 0.05) {
        float ringSpacing = 4.2;
        float firstRing = (floor(travelZ / ringSpacing) + 1.0) * ringSpacing;
        int ringCount = overlay ? 4 : 6;
        for (int k = 0; k < 6; k++) {
            if (k >= ringCount) break;
            float rz = firstRing + float(k) * ringSpacing;
            float rt = (rz - ro.z) / rd.z;
            if (rt > 0.8 && rt < hitT + 0.25) {
                vec3 rp = ro + rd * rt;
                vec2 rq = rp.xy - tunnelPath(rz);
                rq = rot2(tunnelTwist(rz)) * rq;

                float rr = length(rq);
                float ra = atan(rq.y, rq.x);
                float ra01 = fract(ra / TAU + 0.5);

                float bf = ra01 * 24.0;
                int bIdx = int(clamp(floor(bf), 0.0, 23.0));
                float bFrac = fract(bf);
                float bSpec = u_spectrum[bIdx];

                // Crisp separated 24-band radial arcs hovering cleanly inside the hex tunnel
                float segGap = smoothstep(0.12, 0.20, bFrac) * smoothstep(0.88, 0.80, bFrac);
                float outerR = 1.94;
                float innerR = outerR - (0.09 + bSpec * 0.48);

                // Segmented holographic arc bars + sharp peak-cap arc
                float arcBody = smoothstep(outerR + 0.014, outerR - 0.014, rr)
                              * smoothstep(innerR - 0.014, innerR + 0.014, rr);
                float ledTicks = smoothstep(0.24, 0.38, fract(rr * 11.0));
                float arcCap = exp(-abs(rr - innerR) * 68.0);
                float arcFrame = exp(-abs(rr - outerR) * 62.0) * 0.38;

                float ringFade = exp(-rt * (overlay ? 0.11 : 0.085)) * smoothstep(0.8, 2.8, rt);
                vec3 arcCol = eqBandColor(float(bIdx) / 23.0);

                float bodyScale = overlay ? (0.45 * ledTicks) : ((0.26 + 0.54 * ledTicks) * (0.45 + bSpec * 0.75));
                float arcMask = segGap * (arcBody * bodyScale + arcCap * (1.20 + bSpec * 0.95) + arcFrame);
                col += arcCol * arcMask * ringFade * (0.80 + u_bass * 0.28);
            }
        }

        // 4. Drum-Triggered Plasma Shockwave Rings bursting down the wormhole
        for (int s = 0; s < 2; s++) {
            float sz = (s == 0) ? shockZ0 : shockZ1;
            float st = (sz - ro.z) / rd.z;
            if (st > 1.2 && st < hitT + 0.8) {
                vec3 sp = ro + rd * st;
                vec2 sq = sp.xy - tunnelPath(sz);
                sq = rot2(tunnelTwist(sz)) * sq;

                float sr = hexRadius(sq);
                float sa = atan(sq.y, sq.x);
                float waveR = 1.54 + sin(sa * 6.0 + u_time * 5.0) * 0.045 + sin(sa * 18.0 - u_time * 12.0) * 0.018;

                // Razor-sharp chromatic shockwave ring (hot magenta/gold inner + electric cyan outer)
                float ringCore = exp(-abs(sr - waveR) * 38.0);
                float ringCyan = exp(-abs(sr - (waveR + 0.09)) * 32.0);
                float electric = 0.76 + 0.24 * sin(sa * 24.0 - u_time * 18.0);
                float swFade = exp(-st * 0.062) * smoothstep(1.2, 3.4, st);

                vec3 swCol = vec3(1.00, 0.12, 0.74) * ringCore * 1.65
                           + vec3(0.02, 0.96, 1.00) * ringCyan * 1.30
                           + vec3(1.00, 0.92, 0.52) * pow(ringCore, 3.0) * 1.35;
                col += swCol * electric * swFade * (0.35 + u_drum * 1.85);
            }
        }
    }

    // 5. Deep Hyperspace Vanishing Portal Vortex aligned cleanly inside the tunnel mouth
    vec3 portalCenter = vec3(tunnelPath(travelZ + 22.0), travelZ + 22.0);
    vec3 portalDir = normalize(portalCenter - ro);
    float portalAng = acos(clamp(dot(rd, portalDir), -1.0, 1.0));

    float vortexRing = exp(-abs(portalAng - (0.048 + u_bass * 0.014)) * 68.0);
    float vortexPin  = exp(-portalAng * 32.0);
    vec3 portalRingCol = mix(vec3(0.04, 0.94, 1.0), vec3(1.0, 0.14, 0.76), 0.5 + 0.5 * sin(u_time * 0.7));

    if (!overlay) {
        col += vec3(0.16, 0.04, 0.40) * exp(-portalAng * 6.5) * (0.38 + u_bass * 0.25);
        col += portalRingCol * vortexRing * (1.05 + u_drum * 1.15);
        col += vec3(0.65, 0.96, 1.0) * vortexPin * (0.80 + u_drum * 1.35);
    } else {
        col += portalRingCol * vortexRing * (0.90 + u_drum * 1.0);
    }

    // 6. Hyper-Speed Star Streaks zipping past inside the wormhole
    vec3 pRight = normalize(cross(vec3(0.0, 1.0, 0.0), portalDir));
    vec3 pUp = cross(portalDir, pRight);
    vec2 pRel = vec2(dot(rd, pRight), dot(rd, pUp));
    float pRad = length(pRel);
    float pAng = atan(pRel.y, pRel.x);

    for (int layer = 0; layer < 2; layer++) {
        float fl = float(layer);
        float angCount = (layer == 0) ? 56.0 : 96.0;
        float speed = (layer == 0) ? 3.2 : 5.4;

        float sector = floor((pAng / TAU + 0.5) * angCount);
        float sectorFrac = fract((pAng / TAU + 0.5) * angCount) - 0.5;
        float rnd = hash21(vec2(sector, fl * 41.0 + 7.0));

        if (rnd > 0.38) {
            float logR = log(max(pRad, 0.015)) * 2.5 - u_audioTime * speed - u_time * 0.8 - rnd * 12.0;
            float streakId = floor(logR);
            float streakFrac = fract(logR);
            float sRnd = hash21(vec2(sector, streakId + fl * 97.0));

            if (sRnd > 0.64) {
                float angOff = (fract(sRnd * 23.7) - 0.5) * 0.52;
                float streakLen = 0.20 + u_treble * 0.34 + u_bass * 0.14;
                float radialMask = smoothstep(0.0, 0.06, streakFrac) * smoothstep(streakLen, 0.03, streakFrac);
                float lineWidth = 0.025 / max(pRad * 1.8, 0.28);
                float angularMask = exp(-abs(sectorFrac - angOff) / max(lineWidth, 0.014));
                float fadeCenter = smoothstep(0.08, 0.24, pRad);

                vec3 starCol = mix(vec3(0.08, 0.94, 1.0), vec3(1.0, 0.22, 0.84), fract(sRnd * 17.3));
                starCol = mix(starCol, vec3(1.0, 0.96, 0.88), smoothstep(0.06, 0.0, streakFrac) * 0.7);
                col += starCol * radialMask * angularMask * fadeCenter * (0.80 + u_treble * 1.15 + u_drum * 0.4);
            }
        }
    }

    if (!overlay) {
        float vig = 1.0 - dot(uv, uv) * 0.20;
        col *= clamp(vig, 0.64, 1.0);
    }

    return neonTonemap(col);
}
