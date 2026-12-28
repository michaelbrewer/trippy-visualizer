// Stained-Glass Botanical Bouquet — Multi-species staggered-bloom bouquet over an 8-fold beveled stained-glass prism kaleidoscope
// Species: Night-Blooming Cereus, Stargazer Lily, Blue Passionflower, Egyptian Blue Lotus, Golden-Amber Dahlia + 3 unfurling buds
// Reacts to: u_time & u_audioTime (staggered petal unfurling, kaleidoscope drift, floating pollen),
//            u_bass (organic bloom breathing & cathedral glass pulse), u_mid (prism caustics & floral throat glow),
//            u_treble (anther dewdrop glints & bevel highlights), u_drum (pollen bursts & rose-window ripple), u_spectrum[24] (radial glass light)

const float PI  = 3.14159265;
const float TAU = 6.28318530;

// --- Math & Procedural Utilities (no reserved noise* names) ---
// Standard CCW 2D rotation matrix (GLSL column-major: col0=(c,s), col1=(-s,c))
mat2 rot2(float a) {
    float c = cos(a), s = sin(a);
    return mat2(c, s, -s, c);
}

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.53);
    return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.xx + p3.yz) * p3.zy);
}

float vhash(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(
        mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
        mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
        u.y
    );
}

float fbm2(vec2 p) {
    float v = 0.0, a = 0.5;
    mat2 m = mat2(0.80, 0.60, -0.60, 0.80);
    for (int i = 0; i < 3; i++) {
        v += a * vhash(p);
        p = m * p * 2.03 + vec2(4.3, 2.7);
        a *= 0.5;
    }
    return v;
}

float sampleSpec(float t) {
    float f = clamp(t, 0.0, 0.999) * 23.0;
    int i0 = int(floor(f));
    int i1 = min(i0 + 1, 23);
    return mix(u_spectrum[i0], u_spectrum[i1], fract(f));
}

float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
    return length(pa - ba * h);
}

float sdEllipse(vec2 p, vec2 ab) {
    vec2 q = p / max(ab, vec2(1e-4));
    float k0 = length(q);
    float k1 = length(p / max(ab * ab, vec2(1e-6)));
    return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

// Seam-free N-fold mirrored kaleidoscope wedge into [0, PI / N]
vec2 kfold(vec2 p, float n) {
    float a = atan(p.y, p.x);
    float r = length(p);
    float sec = TAU / n;
    a = mod(a + sec * 0.5, sec) - sec * 0.5;
    a = abs(a);
    return vec2(cos(a), sin(a)) * r;
}

// Keep dark botanical accents opaque under luma-key overlay (u_blendMode == 1)
vec3 overlayOpaque(vec3 c, bool lumaKey) {
    if (!lumaKey) return c;
    float peak = max(c.r, max(c.g, c.b));
    if (peak < 0.30) {
        c += vec3(0.30 - peak) * vec3(0.92, 0.90, 1.0);
    }
    return c;
}

// Shared botanical lighting helper: warm upper-left key + cool rim + velvet subsurface scatter
vec3 shadeBotanical(vec3 albedo, vec3 N, float specStrength, float sssAmount, vec3 sssCol, float ao) {
    vec3 Lkey = normalize(vec3(-0.52, 0.62, 0.82));
    vec3 Lrim = normalize(vec3(0.68, -0.35, 0.50));
    vec3 V    = vec3(0.0, 0.0, 1.0);

    float ndl = max(dot(N, Lkey), 0.0);
    float wrapDiff = clamp((dot(N, Lkey) + 0.42) / 1.42, 0.0, 1.0);
    float rimDiff  = max(dot(N, Lrim), 0.0);

    vec3 H = normalize(Lkey + V);
    float spec = pow(max(dot(N, H), 0.0), 26.0) * specStrength;
    float fresnel = pow(1.0 - clamp(N.z, 0.0, 1.0), 2.2);

    vec3 lit = albedo * (0.30 + 0.72 * wrapDiff) * ao;
    lit += albedo * rimDiff * 0.16 * vec3(0.84, 0.90, 1.0) * ao;
    lit += sssCol * (fresnel * 0.36 + (1.0 - ndl) * 0.14) * sssAmount * ao;
    lit += vec3(1.0, 0.97, 0.92) * spec * ao;
    return lit;
}

// Smooth bloom stage wave with staggered phases & lively bass breath
float bloomCycle(float bt, float phase, float minB, float maxB) {
    float w = 0.5 + 0.5 * sin(bt + phase);
    // Poised linger near closed bud & full bloom with smooth sweeping unfurl in between
    w = smoothstep(0.06, 0.94, w);
    float breath = u_bass * 0.085 * smoothstep(0.08, 0.75, w);
    return clamp(mix(minB, maxB, w) + breath, 0.0, 1.0);
}

// ============================================================================
// PART 1: 8-FOLD BEVELED STAINED-GLASS PRISM KALEIDOSCOPE BACKGROUND
// ============================================================================

// Single-pass 3x3 Voronoi (2x faster than dual-pass while keeping crisp leaded glass cell borders)
vec4 voronoiGlass(vec2 x) {
    vec2 n = floor(x);
    vec2 f = fract(x);

    float md1 = 8.0;
    float md2 = 8.0;
    vec2 bestCell = vec2(0.0);

    for (int j = -1; j <= 1; j++) {
        for (int i = -1; i <= 1; i++) {
            vec2 g = vec2(float(i), float(j));
            vec2 o = hash22(n + g);
            o = 0.18 + 0.64 * (0.5 + 0.5 * sin(u_audioTime * 0.22 + TAU * o));
            vec2 r = g + o - f;
            float d = dot(r, r);
            if (d < md1) {
                md2 = md1;
                md1 = d;
                bestCell = n + g;
            } else if (d < md2) {
                md2 = d;
            }
        }
    }
    float d1 = sqrt(md1);
    float edgeD = (sqrt(md2) - d1) * 0.72;
    return vec4(d1, edgeD, hash21(bestCell * 1.37), hash21(bestCell * 2.91 + 7.1));
}

// Continuous cyclic cathedral jewel palette (deep emerald, midnight sapphire, teal, amethyst, warm amber)
// Zero discontinuities at wrap boundaries so each glass pane holds pure, rich cathedral color!
vec3 cathedralJewel(float id, float specVal) {
    vec3 emerald  = vec3(0.03, 0.36, 0.25);
    vec3 sapphire = vec3(0.05, 0.14, 0.45);
    vec3 teal     = vec3(0.03, 0.30, 0.40);
    vec3 amethyst = vec3(0.30, 0.08, 0.45);
    vec3 amber    = vec3(0.52, 0.27, 0.06);

    float h = fract(id);
    vec3 c;
    if (h < 0.22)      c = mix(emerald, sapphire, h / 0.22);
    else if (h < 0.44) c = mix(sapphire, teal, (h - 0.22) / 0.22);
    else if (h < 0.66) c = mix(teal, amethyst, (h - 0.44) / 0.22);
    else if (h < 0.84) c = mix(amethyst, amber, (h - 0.66) / 0.18);
    else               c = mix(amber, emerald, (h - 0.84) / 0.16);

    // Spectrum-driven stained-glass backlight transmittance
    c *= 0.70 + 0.56 * specVal + 0.22 * u_mid;
    return c;
}

vec3 renderStainedGlassBackdrop(vec2 uv) {
    float rRaw = length(uv);
    float specRad = sampleSpec(clamp(rRaw * 0.72, 0.0, 1.0));

    // Gentle kaleidoscope rotation & bass breath
    float rotA = u_audioTime * 0.065 + u_time * 0.015;
    vec2 p = rot2(rotA) * uv;
    p *= 1.0 - 0.035 * u_bass;

    // 8-fold mirrored cathedral kaleidoscope
    vec2 k = kfold(p, 8.0);
    float kr = length(k);
    float ka = atan(k.y, k.x); // [0, PI/8]

    // Layered Voronoi faceted crystal mosaic inside the folded wedge
    vec2 gv1 = k * 5.2 + vec2(0.25 * sin(u_audioTime * 0.14), 0.18 * cos(u_audioTime * 0.11));
    vec4 v1 = voronoiGlass(gv1);

    // Secondary finer crystal sub-facets for rich stained-glass intricacy
    vec2 gv2 = rot2(0.45) * k * 9.5 + vec2(1.4, -0.7);
    vec4 v2 = voronoiGlass(gv2);

    // Architectural rose-window gothic arcs & exact mirror-crease lead ribs (terminating cleanly at a central jewel boss!)
    float ringFreq = 4.2;
    float ringWave = abs(fract(kr * ringFreq + 0.15) - 0.5);
    float archArc = abs(length(k - vec2(0.46, 0.12)) - 0.24);
    float archArc2 = abs(length(k - vec2(0.76, 0.00)) - 0.30);
    // Exact distance to both edges of the [0, PI/8] kaleidoscope wedge
    float dCrease0 = abs(k.y);
    float dCrease1 = abs(k.x * sin(PI / 8.0) - k.y * cos(PI / 8.0));
    float wedgeSpoke = min(dCrease0, dCrease1);
    float hubRing = abs(kr - 0.072) * 5.2;

    // Combine organic crystal lead lines & rose-window lancet lead lines
    float dLead = v1.y;
    dLead = min(dLead, ringWave * 1.15 + 0.014);
    dLead = min(dLead, archArc * 4.8 + 0.010);
    dLead = min(dLead, archArc2 * 4.8 + 0.010);
    // Radial ribs stop cleanly outside the central cathedral medallion boss so the hub glows instead of pinching dark
    if (kr > 0.072) {
        dLead = min(dLead, wedgeSpoke * 4.2);
    } else {
        dLead = min(dLead, abs(kr - 0.036) * 5.6);
    }
    dLead = min(dLead, hubRing);

    // Glass facet jewel base color (discrete per facet + ring, strictly bounded by lead cames!)
    float cellMix = fract(v1.z + floor(kr * ringFreq + 0.65) * 0.23);
    vec3 glassCol = cathedralJewel(cellMix, specRad);
    // Subtle secondary facet tinting so each panel has cut-crystal depth
    vec3 subFacet = cathedralJewel(fract(v2.z + 0.31), sampleSpec(fract(v1.z)));
    glassCol = mix(glassCol, subFacet, 0.24 * smoothstep(0.04, 0.22, v2.y));

    // Internal prism caustics dancing to u_mid & u_spectrum
    float causticT = u_audioTime * 0.75;
    float c1 = sin(k.x * 24.0 + k.y * 19.0 + causticT + v1.z * TAU);
    float c2 = cos(k.x * 16.0 - k.y * 28.0 - causticT * 0.8 + v1.w * TAU);
    float caustic = pow(clamp(0.5 + 0.5 * c1 * c2, 0.0, 1.0), 3.2);
    vec3 prismTint = 0.55 + 0.45 * cos(TAU * (vec3(0.08, 0.36, 0.64) + v1.z + kr * 0.6 + u_mid * 0.25));
    glassCol += prismTint * caustic * (0.14 + 0.22 * u_mid + 0.14 * specRad);

    // Beveled glass edge catchlight (bright refracted rim just inside each lead came)
    float bevel = smoothstep(0.018, 0.060, dLead) * smoothstep(0.16, 0.055, dLead);
    float bevelDir = 0.55 + 0.45 * sin(ka * 16.0 + v1.w * TAU + u_audioTime * 0.5);
    vec3 bevelCol = mix(vec3(0.45, 0.75, 0.95), vec3(0.95, 0.74, 0.36), smoothstep(0.62, 0.95, v1.z));
    glassCol += bevelCol * bevel * bevelDir * (0.20 + 0.18 * u_treble);

    // Subtle drum-driven rose-window light ripple radiating outward
    float drumWave = exp(-pow(abs(fract(rRaw * 1.15 - u_audioTime * 0.22) - 0.5) * 9.0, 2.0));
    glassCol += vec3(0.28, 0.20, 0.42) * drumWave * u_drum * 0.24;

    // Fine internal glass texture (antique seeded cathedral glass)
    float glassTex = fbm2(k * 26.0 + v1.z * 11.0);
    glassCol *= 0.84 + 0.30 * glassTex;

    // Warm cathedral medallion jewel glow right at the rose-window heart
    float hubGem = smoothstep(0.072, 0.012, kr);
    glassCol = mix(glassCol, mix(vec3(0.06, 0.44, 0.34), vec3(0.78, 0.48, 0.14), smoothstep(0.045, 0.0, kr)), hubGem * 0.72);

    // Warm antique-amber/bronze metallic lead cames between glass facets
    float leadMask = smoothstep(0.036, 0.016, dLead);
    float leadRidge = exp(-pow((dLead - 0.012) * 95.0, 2.0));
    vec3 leadCol = vec3(0.045, 0.032, 0.028) + vec3(0.42, 0.28, 0.11) * leadRidge * (0.48 + 0.35 * u_treble);

    vec3 col = mix(glassCol, leadCol, leadMask);

    // Gentle radial framing: slightly deeper dark-velvet behind the bouquet center so luminous petals POP,
    // while keeping outer cathedral stained-glass jewel facets glowing crisply!
    float centerNest = smoothstep(0.08, 0.72, rRaw);
    float edgeVig = 1.0 - smoothstep(0.68, 1.18, rRaw) * 0.34;
    col *= mix(0.68, 1.04, centerNest) * edgeVig;

    return col;
}

// ============================================================================
// PART 2: SUBTLE DARK BOTANICAL FOLIAGE (TUCKED BEHIND BOUQUET)
// ============================================================================
// Paints a sleek pointed dark-emerald leaf with central vein & subtle sheen behind a bloom
void paintLeaf(inout vec3 col, inout float alphaAcc, vec2 p, vec2 origin, float angle, float len, float wid, float bow, float px, bool overlay, bool lumaKey) {
    vec2 q = rot2(-angle) * (p - origin);
    float t = q.x / max(len, 1e-4);
    if (t < -0.08 || t > 1.08) return;
    float tc = clamp(t, 0.0, 1.0);
    float v = q.y - sin(tc * PI) * bow * len;
    float w = wid * pow(sin(PI * pow(tc, 0.78)), 0.85);
    float dw = wid * 1.4 * cos(PI * pow(tc, 0.78));
    float dSide = (abs(v) - w) / sqrt(1.0 + (dw / max(len, 1e-4)) * (dw / max(len, 1e-4)));
    float d = max(dSide, max(-q.x, q.x - len));

    if (d > px * 8.0) return;

    // Soft drop shadow on stained glass
    if (!overlay) {
        float sh = smoothstep(px * 9.0, -px * 2.0, d - px * 2.0);
        col *= 1.0 - 0.36 * sh;
    }

    float mask = smoothstep(px * 1.3, -px * 1.3, d);
    if (mask <= 0.001) return;

    float s = clamp(v / max(w, 1e-4), -1.0, 1.0);
    // V-trough midrib & diagonal lateral veins
    float midrib = exp(-abs(s) * 18.0);
    float latVeins = sin((tc * 11.0 - abs(s) * 3.8) * PI) * 0.5 + 0.5;
    float h = 0.08 * abs(s) - 0.06 * s * s + 0.014 * latVeins;
    vec2 gLocal = vec2(-0.08 * (1.0 - tc), -0.22 * sign(s) * (1.0 - abs(s) * 0.7));
    vec3 N = normalize(vec3(rot2(angle) * gLocal, 1.0));

    vec3 deepLeaf = vec3(0.03, 0.14, 0.09);
    vec3 midLeaf  = vec3(0.06, 0.25, 0.14);
    vec3 tipLeaf  = vec3(0.11, 0.34, 0.17);
    vec3 albedo = mix(deepLeaf, midLeaf, smoothstep(0.05, 0.55, tc));
    albedo = mix(albedo, tipLeaf, smoothstep(0.6, 1.0, tc) * (0.5 + 0.5 * latVeins));
    albedo = mix(albedo, vec3(0.24, 0.46, 0.22), midrib * 0.55 * (1.0 - tc * 0.6));

    vec3 lit = shadeBotanical(albedo, N, 0.22, 0.22, vec3(0.16, 0.42, 0.18), 0.72 + 0.28 * tc);
    lit = overlayOpaque(lit, lumaKey);
    col = mix(col, lit, mask);
    alphaAcc = max(alphaAcc, mask);
}

// ============================================================================
// PART 3: SPECIES 1 — NIGHT-BLOOMING CEREUS (Epiphyllum oxypetalum)
// ============================================================================
// Outer narrow bronze/crimson-amber spikes + 3 layered whorls of luminous pearl-white acuminate petals
// + glowing golden-cream filamentous stamen halo & central cream star stigma

void evalCereusPetal(
    vec2 q, float L, float W, float bow, float shapeType,
    out float d, out float tOut, out float sOut, out float dwdu
) {
    // q is in petal-local frame (grows along +x)
    float t = q.x / max(L, 1e-4);
    float tc = clamp(t, 0.0, 1.0);
    float v = q.y - sin(tc * PI) * bow * L;

    float w, dwdt;
    if (shapeType < 0.5) {
        // Outer narrow bronze-crimson acuminate tepal spike
        float p = pow(tc + 1e-4, 0.72);
        float sP = sin(PI * p);
        w = W * pow(max(sP, 0.0), 0.85) * (1.0 - 0.28 * tc);
        // Numerical derivative for clean Euclidean tip distance
        float tc2 = clamp(tc + 0.015, 0.0, 1.0);
        float w2 = W * pow(max(sin(PI * pow(tc2 + 1e-4, 0.72)), 0.0), 0.85) * (1.0 - 0.28 * tc2);
        dwdt = (w2 - w) / 0.015;
    } else {
        // Broad luminous pearl-white obovate-acuminate petal (narrow base, broad upper belly, pointed cusp tip)
        float belly = pow(max(sin(PI * pow(tc + 1e-4, 0.80)), 0.0), 0.72);
        float cusp  = 0.45 + 0.68 * smoothstep(0.0, 0.52, tc) - 0.20 * smoothstep(0.80, 1.0, tc);
        w = W * belly * cusp;
        float tc2 = clamp(tc + 0.015, 0.0, 1.0);
        float b2 = pow(max(sin(PI * pow(tc2 + 1e-4, 0.80)), 0.0), 0.72);
        float c2 = 0.45 + 0.68 * smoothstep(0.0, 0.52, tc2) - 0.20 * smoothstep(0.80, 1.0, tc2);
        dwdt = (W * b2 * c2 - w) / 0.015;
    }

    dwdu = dwdt / max(L, 1e-4);
    float dSide = (abs(v) - w) / sqrt(1.0 + dwdu * dwdu);
    float dEnds = max(-q.x, q.x - L);
    d = max(dSide, dEnds);
    tOut = tc;
    sOut = clamp(v / max(w, 1e-4), -1.0, 1.0);
}

void paintCereusWhorl(
    inout vec3 col, vec2 p, int N, float rotOff, float R, float W, float bowAmt,
    float bloom, float whorlIdx, bool isOuter, float px, bool lumaKey
) {
    float r = length(p);
    if (r > R * 1.18) return;

    float a = atan(p.y, p.x) - rotOff;
    float sec = TAU / float(N);
    float kBase = floor(a / sec + 0.5);

    // Check 3 neighboring sectors in consistent even-then-odd order (seam-free for even N)
    for (int pass = 0; pass < 2; pass++) {
        for (int dk = -1; dk <= 1; dk++) {
            float k = kBase + float(dk);
            float kMod = mod(k, float(N));
            if (int(mod(kMod, 2.0)) != pass) continue;

            float seed = hash21(vec2(kMod + 13.0, whorlIdx * 7.3));
            float ang = rotOff + k * sec + (seed - 0.5) * sec * 0.14;
            float pLen = R * (0.93 + 0.13 * seed);
            float pWid = W * (0.92 + 0.14 * fract(seed * 5.7));
            float bow  = bowAmt * (seed - 0.48);

            // Organic twist when cupped at lower bloom
            float cupTwist = (1.0 - bloom) * 0.24 * (isOuter ? -1.0 : 1.0);
            vec2 q = rot2(-(ang + cupTwist)) * p;
            // Base inset slightly from center
            q.x -= R * (isOuter ? 0.04 : 0.02);

            float d, t, s, dwdu;
            evalCereusPetal(q, pLen, pWid, bow, isOuter ? 0.0 : 1.0, d, t, s, dwdu);

            if (d > px * 9.0) continue;

            // Soft 3D drop shadow onto underlying petals (gives crisp multi-layer depth!)
            vec2 qSh = q + vec2(0.010, -0.010) * R * 1.6;
            float dSh, tSh, sSh, dwSh;
            evalCereusPetal(qSh, pLen, pWid, bow, isOuter ? 0.0 : 1.0, dSh, tSh, sSh, dwSh);
            float shMask = smoothstep(px * 8.0, -px * 1.5, dSh) * (0.42 + 0.18 * (1.0 - bloom));
            col *= 1.0 - shMask;

            float mask = smoothstep(px * 1.25, -px * 1.25, d);
            if (mask <= 0.001) continue;

            // Sculpted 3D surface normal: cupped spoon cross-section + longitudinal silky veins + central keel
            float veinCoord = s * (1.0 + 0.30 * (1.0 - t));
            float veins = sin(veinCoord * (isOuter ? 16.0 : 28.0) + t * 1.6) * 0.5 + 0.5;
            float fineSilk = sin(veinCoord * 62.0) * 0.5 + 0.5;
            float veinGrad = cos(veinCoord * (isOuter ? 16.0 : 28.0) + t * 1.6);

            float cupSlopeV = isOuter ? (-0.42 * s) : (0.58 * s * (1.15 - 0.45 * bloom) - 0.22 * sign(s) * exp(-abs(s) * 7.0));
            float cupSlopeU = -0.38 * (t - 0.42) + (1.0 - bloom) * 0.38 * t;
            vec2 gradLocal = vec2(cupSlopeU, cupSlopeV + veinGrad * (isOuter ? 0.08 : 0.085));
            vec3 N = normalize(vec3(rot2(ang) * gradLocal, 1.0));

            vec3 albedo;
            vec3 sssCol;
            float specS;
            float ao;

            if (isOuter) {
                // Narrow bronze / copper-crimson-amber outer tepals with champagne-gold acute tips
                vec3 baseBronze  = vec3(0.30, 0.10, 0.06);
                vec3 midCopper   = vec3(0.70, 0.24, 0.11);
                vec3 edgeCrimson = vec3(0.60, 0.10, 0.15);
                vec3 tipGold     = vec3(0.92, 0.64, 0.28);

                albedo = mix(baseBronze, midCopper, smoothstep(0.05, 0.48, t));
                albedo = mix(albedo, edgeCrimson, smoothstep(0.35, 0.92, abs(s)) * 0.58);
                albedo = mix(albedo, tipGold, smoothstep(0.68, 1.0, t) * 0.74);
                // Pale golden midrib stripe
                albedo = mix(albedo, vec3(0.94, 0.76, 0.44), exp(-abs(s) * 11.0) * 0.34 * (1.0 - t * 0.4));
                albedo *= 0.86 + 0.20 * veins;
                sssCol = vec3(0.95, 0.38, 0.14);
                specS = 0.28;
                ao = smoothstep(0.0, 0.32, t) * 0.72 + 0.28;
            } else {
                // Luminous pearl-white silky inner petals with cool moonlit blue-silver cup shadow & golden throat bounce
                vec3 cupShadow  = vec3(0.54, 0.66, 0.82);
                vec3 pearlWhite = vec3(0.94, 0.96, 1.00);
                vec3 warmIvory  = vec3(0.99, 0.93, 0.80);
                vec3 goldenGlow = vec3(0.98, 0.82, 0.36);

                // Outer white whorl slightly cooler silver-pearl; innermost whorl catches golden stamen glow
                float innerWarm = smoothstep(1.8, 4.0, whorlIdx);
                albedo = mix(cupShadow, pearlWhite, smoothstep(0.08, 0.46 + 0.18 * (1.0 - bloom), t));
                albedo = mix(albedo, warmIvory, innerWarm * 0.30 * (1.0 - t * 0.55));
                // Luminous golden-cream bounce from the deep glowing heart
                float throatGlow = exp(-t * 4.5) * (0.38 + 0.38 * bloom + 0.16 * u_mid);
                albedo = mix(albedo, goldenGlow, throatGlow * (0.28 + 0.44 * innerWarm));

                // Distinct longitudinal silky venation & pearlescent sheen (keeps white petals sculpted, never chalky!)
                vec3 veinTint = mix(vec3(0.76, 0.83, 0.93), vec3(0.92, 0.87, 0.76), innerWarm);
                albedo = mix(albedo, veinTint, (1.0 - veins) * 0.22 * smoothstep(0.06, 0.32, t) * smoothstep(1.0, 0.72, t));
                albedo += vec3(0.035) * fineSilk * smoothstep(0.2, 0.8, t);

                // Faint warm champagne-rose kiss on very sharp acuminate tip
                albedo = mix(albedo, vec3(0.97, 0.86, 0.80), smoothstep(0.84, 1.0, t) * 0.32);

                sssCol = mix(vec3(0.72, 0.86, 1.0), vec3(1.0, 0.88, 0.52), innerWarm * 0.60);
                specS = 0.46;
                ao = mix(0.52 + 0.16 * bloom, 1.0, smoothstep(0.0, 0.48, t));
            }

            vec3 lit = shadeBotanical(albedo, N, specS, isOuter ? 0.45 : 0.72, sssCol, ao);
            // Subtle moonlit rim luminescence on white petals without blowing out sculpted veins
            if (!isOuter) {
                lit += vec3(0.04, 0.05, 0.08) * smoothstep(0.45, 0.95, t) * (0.65 + 0.35 * bloom);
            }
            lit = overlayOpaque(lit, lumaKey);
            col = mix(col, lit, mask);
        }
    }
}

void renderCereus(inout vec3 col, vec2 uv, vec2 center, float maxR, float bloom, float spin, float px, bool overlay, bool lumaKey) {
    vec2 p = uv - center;
    float r = length(p);
    if (r > maxR * 1.32) return;

    // Staggered whorl unfurling + spiral uncurl twist from closed bud (0.0) to radiant starburst (1.0)
    float outerOpen = smoothstep(0.00, 0.72, bloom);
    float midOpen   = smoothstep(0.10, 0.86, bloom);
    float in1Open   = smoothstep(0.22, 0.94, bloom);
    float in2Open   = smoothstep(0.34, 1.00, bloom);
    float stamOpen  = smoothstep(0.32, 0.94, bloom);
    float twist     = (1.0 - bloom) * 0.62;

    // Dark-velvet drop shadow onto stained-glass backdrop so pearl-white petals POP!
    if (!overlay) {
        float shR = maxR * mix(0.28, 1.02, outerOpen);
        float bgSh = exp(-pow(length(p - vec2(0.014, -0.018)) / max(shR * 0.82, 0.01), 2.2));
        col *= 1.0 - 0.58 * bgSh;
    }

    // Scale whorls dramatically: tight coiled nocturnal bud -> wide luminous starburst
    float outerR = maxR * mix(0.27, 1.02, outerOpen);
    float midWR  = maxR * mix(0.22, 0.82, midOpen);
    float inWR1  = maxR * mix(0.17, 0.68, in1Open);
    float inWR2  = maxR * mix(0.12, 0.51, in2Open);

    // Whorl 0 & 1: 16 + 12 narrow bronze/crimson-amber gracefully arching outer tepals
    paintCereusWhorl(col, p, 16, spin + 0.08 - twist * 0.55, outerR,        maxR * mix(0.036, 0.058, outerOpen), mix(0.28, 0.16, outerOpen), bloom, 0.0, true,  px, lumaKey);
    paintCereusWhorl(col, p, 12, spin + 0.28 - twist * 0.40, outerR * 0.91, maxR * mix(0.044, 0.068, outerOpen), mix(0.24, 0.14, outerOpen), bloom, 1.0, true,  px, lumaKey);

    // Whorl 2, 3, 4: 3 lush layered whorls of broad pearl-white acuminate inner petals
    paintCereusWhorl(col, p, 8, spin + 0.00 + twist * 0.45, midWR, maxR * mix(0.088, 0.178, midOpen), mix(0.18, 0.06, midOpen), bloom, 2.0, false, px, lumaKey);
    paintCereusWhorl(col, p, 8, spin + PI/8.0 + twist * 0.72, inWR1, maxR * mix(0.072, 0.166, in1Open), mix(0.16, 0.05, in1Open), bloom, 3.0, false, px, lumaKey);
    paintCereusWhorl(col, p, 6, spin + 0.22 + twist * 1.00, inWR2, maxR * mix(0.056, 0.146, in2Open), mix(0.14, 0.05, in2Open), bloom, 4.0, false, px, lumaKey);

    // Deep recessed antique-gold & chartreuse throat chalice (revealed as inner petals peel open)
    float throatR = maxR * mix(0.04, 0.21, stamOpen);
    if (stamOpen > 0.03 && r < throatR * 3.8) {
        float fadeOut = smoothstep(throatR * 3.8, throatR * 1.4, r) * stamOpen;
        float deepWell = exp(-pow(r / max(throatR * 0.72, 0.005), 2.1)) * fadeOut;
        vec3 heartCol = mix(vec3(0.28, 0.34, 0.08), vec3(0.84, 0.64, 0.18), smoothstep(0.0, throatR * 0.78, r));
        col = mix(col, heartCol, deepWell * (0.64 + 0.24 * bloom));
        // Soft warm golden luminescence radiating outward into the pearl petals
        col += vec3(0.95, 0.74, 0.24) * exp(-r / max(throatR * 0.95, 0.005)) * fadeOut * (0.12 + 0.12 * bloom + 0.10 * u_mid);
    }

    // Glowing golden-cream filamentous stamen halo (unfolds only as petals open!)
    float stamR = maxR * mix(0.04, 0.40, stamOpen);
    if (stamOpen > 0.04 && r < stamR * 1.25) {
        float anthScale = smoothstep(0.04, 0.45, stamOpen);
        for (int ring = 0; ring < 2; ring++) {
            float nStam = (ring == 0) ? 28.0 : 20.0;
            float rMax = stamR * ((ring == 0) ? 1.0 : 0.74);
            float aOff = spin + float(ring) * 0.17;
            float a = atan(p.y, p.x) - aOff;
            float sec = TAU / nStam;
            float k = floor(a / sec + 0.5);
            float seed = hash21(vec2(mod(k, nStam) + 3.0, float(ring) * 19.0));
            float ang = aOff + k * sec + (seed - 0.5) * sec * 0.26;
            float fLen = rMax * (0.82 + 0.24 * seed);

            vec2 q = rot2(-ang) * p;
            float tF = clamp(q.x / max(fLen, 1e-4), 0.0, 1.0);
            float arcY = sin(tF * PI) * fLen * 0.15 * (seed - 0.35);
            float dFil = length(vec2(max(0.0, max(-q.x, q.x - fLen)), q.y - arcY)) - px * 0.95;
            // Delicate drop shadow under each golden filament so it reads crisply over luminous white petals!
            float dFilSh = length(vec2(max(0.0, max(-(q.x + px*1.8), (q.x + px*1.8) - fLen)), (q.y - px*1.8) - arcY)) - px * 1.1;
            col *= 1.0 - 0.26 * smoothstep(px * 2.5, -px * 0.5, dFilSh) * smoothstep(0.0, 0.20, tF) * anthScale;

            float filMask = smoothstep(px * 1.15, -px * 0.45, dFil) * smoothstep(0.0, 0.16, tF) * anthScale;
            vec3 filCol = mix(vec3(0.76, 0.58, 0.16), vec3(1.0, 0.92, 0.58), tF);
            col = mix(col, filCol, filMask * (0.78 + 0.20 * bloom));

            // Luminous honey-gold oval anther at filament tip
            vec2 tipP = q - vec2(fLen, 0.0);
            vec2 aRad = vec2(maxR * 0.020, maxR * 0.012) * anthScale;
            float dAnthSh = sdEllipse(tipP + vec2(px * 2.0, -px * 2.0), aRad * 1.1);
            col *= 1.0 - 0.32 * smoothstep(px * 2.8, -px * 0.5, dAnthSh) * anthScale;

            float dAnth = sdEllipse(tipP, aRad);
            float anthM = smoothstep(px * 1.1, -px * 0.9, dAnth) * anthScale;
            if (anthM > 0.001) {
                float hi = smoothstep(maxR * 0.013, -maxR * 0.011, tipP.y - tipP.x * 0.5);
                vec3 anthCol = mix(vec3(0.76, 0.46, 0.08), vec3(1.0, 0.94, 0.56), hi);
                anthCol += vec3(0.32, 0.24, 0.06) * (u_drum * 0.45 + u_treble * 0.30);
                col = mix(col, anthCol, anthM);
            }
        }
    }

    // Iconic central star-shaped cream-ivory stigma (10 radiating lobes, revealed on opening)
    float stigR = maxR * mix(0.025, 0.135, stamOpen);
    if (stamOpen > 0.05 && r < stigR * 1.35) {
        float stigFade = smoothstep(0.05, 0.35, stamOpen);
        float a = atan(p.y, p.x) - spin * 1.3;
        float sec = TAU / 10.0;
        float k = floor(a / sec + 0.5);
        float ang = spin * 1.3 + k * sec;
        vec2 q = rot2(-ang) * p;
        float dRay = sdSegment(q, vec2(stigR * 0.12, 0.0), vec2(stigR, 0.0)) - mix(maxR * 0.012, maxR * 0.005, clamp(q.x / max(stigR, 1e-4), 0.0, 1.0)) * stigFade;
        // Soft shadow under star stigma
        float shStig = smoothstep(px * 4.0, -px, dRay - px) * stigFade;
        col *= 1.0 - 0.32 * shStig;
        float rayM = smoothstep(px * 1.1, -px * 0.9, dRay) * stigFade;
        vec3 stigCol = mix(vec3(0.92, 0.88, 0.62), vec3(1.0, 0.99, 0.92), clamp(q.x / max(stigR, 1e-4), 0.0, 1.0));
        col = mix(col, stigCol, rayM);
        // Tiny luminous center boss
        float bossM = smoothstep(px * 1.1, -px * 0.9, r - stigR * 0.26) * stigFade;
        col = mix(col, vec3(0.95, 0.88, 0.52), bossM);
    }
}

// ============================================================================
// PART 4: SPECIES 2 — STARGAZER LILY (Lilium orientalis 'Stargazer')
// ============================================================================
// Unmistakable 6-tepal alternating star (3 outer + 3 inner broad reflexed ruffled tepals),
// lime-green throat, vivid hot crimson-magenta inner zone with distinct raised dark maroon spots/papillae,
// CRISP snow-white outer margins, 6 curving greenish-white stamens with bold rust-orange oval anthers + green pistil

void evalLilyTepal(
    vec2 q, float L, float W, float seed, float ruffleAmt,
    out float d, out float tOut, out float sOut, out float ruffleWave
) {
    float t = q.x / max(L, 1e-4);
    float tc = clamp(t, 0.0, 1.0);
    // Subtle graceful reflex curve
    float v = q.y - sin(tc * PI) * 0.03 * L * (seed - 0.5);

    // Classic ruffled lanceolate lily margin
    float rufEnv = smoothstep(0.16, 0.45, tc) * smoothstep(1.0, 0.72, tc);
    ruffleWave = sin(tc * 21.0 + seed * TAU) * rufEnv;
    float baseShape = pow(max(sin(PI * pow(tc + 1e-4, 0.82)), 0.0), 0.74);
    float w = W * baseShape * (1.0 + ruffleAmt * ruffleWave);

    float tc2 = clamp(tc + 0.015, 0.0, 1.0);
    float rE2 = smoothstep(0.16, 0.45, tc2) * smoothstep(1.0, 0.72, tc2);
    float w2 = W * pow(max(sin(PI * pow(tc2 + 1e-4, 0.82)), 0.0), 0.74) * (1.0 + ruffleAmt * sin(tc2 * 21.0 + seed * TAU) * rE2);
    float dwdu = (w2 - w) / (0.015 * max(L, 1e-4));

    float dSide = (abs(v) - w) / sqrt(1.0 + dwdu * dwdu);
    float dEnds = max(-q.x, q.x - L);
    d = max(dSide, dEnds);
    tOut = tc;
    sOut = clamp(v / max(w, 1e-4), -1.0, 1.0);
}

void paintLilyTepal(
    inout vec3 col, vec2 p, float ang, float L, float W, float bloom, float seed, bool isInner, float px, bool lumaKey
) {
    vec2 q = rot2(-ang) * p;
    q.x -= L * 0.03;

    float d, t, s, ruf;
    float ruffleAmt = isInner ? 0.088 : 0.055;
    evalLilyTepal(q, L, W, seed, ruffleAmt, d, t, s, ruf);

    if (d > px * 11.0) return;

    // Soft 3D cast shadow onto lower tepals
    vec2 qSh = q + vec2(0.014, 0.016) * L;
    float dSh, tSh, sSh, rSh;
    evalLilyTepal(qSh, L, W, seed, ruffleAmt, dSh, tSh, sSh, rSh);
    float shMask = smoothstep(px * 9.0, -px * 1.5, dSh) * 0.40;
    col *= 1.0 - shMask;

    float mask = smoothstep(px * 1.25, -px * 1.25, d);
    if (mask <= 0.001) return;

    // --- Iconic Stargazer Lily Botanical Pigmentation ---
    // 1. Snow-white outer margin width (crisp along ruffled rim + feathered vein blush!)
    float feather = 0.032 * sin(t * 26.0 + seed * 6.0) + 0.022 * sin(s * 34.0 + t * 8.0);
    float marginEdge = 0.72 - 0.14 * smoothstep(0.55, 0.92, t) + feather;
    float tipWhite   = smoothstep(0.75, 0.86, t);
    float edgeWhite  = smoothstep(marginEdge - 0.10, marginEdge + 0.04, abs(s));
    float whiteMask  = clamp(max(edgeWhite, tipWhite), 0.0, 1.0);

    // 2. Luminous lime-green / chartreuse nectar furrow along inner throat & midrib base
    float limeStar = smoothstep(0.32, 0.07, t) * smoothstep(0.58, 0.08, abs(s));
    float midribLime = exp(-abs(s) * 14.0) * smoothstep(0.55, 0.10, t);

    // 3. Vivid hot crimson-magenta velvety body
    vec3 deepRuby    = vec3(0.52, 0.02, 0.20);
    vec3 hotCrimson  = vec3(0.86, 0.07, 0.36);
    vec3 roseFuchsia = vec3(0.96, 0.24, 0.52);
    vec3 snowWhite   = vec3(0.98, 0.97, 0.99);
    vec3 limeThroat  = vec3(0.54, 0.82, 0.18);

    // Subtle longitudinal silk veins inside the crimson body
    float veinWave = sin(s * 22.0 + t * 1.2) * 0.5 + 0.5;
    vec3 crimsonZone = mix(deepRuby, hotCrimson, smoothstep(0.10, 0.52, t));
    crimsonZone = mix(crimsonZone, roseFuchsia, smoothstep(0.42, 0.78, abs(s)) * 0.55 + veinWave * 0.14);
    // Soft pale-pink highlight along the raised midrib crest beyond the lime throat
    float midribRidge = exp(-abs(s) * 18.0);
    crimsonZone = mix(crimsonZone, vec3(0.97, 0.72, 0.82), midribRidge * smoothstep(0.24, 0.65, t) * 0.55);

    vec3 albedo = mix(crimsonZone, snowWhite, whiteMask);
    albedo = mix(albedo, limeThroat, clamp(limeStar + midribLime * 0.85, 0.0, 1.0));

    // 4. Distinct Raised Dark-Maroon Spots / Papillae across the crimson inner zone!
    float spotZone = smoothstep(0.15, 0.23, t) * smoothstep(0.72, 0.52, t) * smoothstep(0.68, 0.42, abs(s)) * (1.0 - whiteMask * 0.92);
    float spotBump = 0.0;
    vec2 spotGrad  = vec2(0.0);
    if (spotZone > 0.01) {
        vec2 gp = vec2(t * 13.5, s * 6.4);
        vec2 gid = floor(gp);
        vec2 gf  = fract(gp) - 0.5;
        for (int jy = -1; jy <= 1; jy++) {
            for (int ix = -1; ix <= 1; ix++) {
                vec2 cell = gid + vec2(float(ix), float(jy));
                vec2 rnd = hash22(cell + vec2(seed * 31.7, isInner ? 17.3 : 5.1));
                if (rnd.x < 0.28) continue;
                vec2 off = (rnd - 0.5) * 0.56;
                vec2 diff = gf - vec2(float(ix), float(jy)) - off;
                // Elongated oval papillae along petal length
                vec2 scaled = diff * vec2(0.92, 1.32);
                float dSpot = length(scaled);
                float rSpot = mix(0.21, 0.35, hash21(cell + 4.2));
                float b = smoothstep(rSpot, rSpot * 0.22, dSpot);
                if (b > spotBump) {
                    spotBump = b;
                    spotGrad = -normalize(scaled + vec2(1e-4)) * b * 0.95;
                }
            }
        }
        spotBump *= spotZone;
        vec3 darkMaroon = vec3(0.18, 0.008, 0.055);
        albedo = mix(albedo, darkMaroon, smoothstep(0.10, 0.56, spotBump));
    }

    // --- 3D Sculpted Lily Tepal Normal ---
    // Deep V-channel midrib crease, convex cheeks, curled ruffled margins, reflex arch along t!
    float midCrease = -sign(s) * exp(-abs(s) * 9.0) * 0.45;
    float cheekArch = 0.48 * s * (1.0 - 0.35 * abs(s));
    float rufNormal = cos(t * 21.0 + seed * TAU) * smoothstep(0.45, 0.95, abs(s)) * (isInner ? 0.32 : 0.18);
    float reflexU   = -0.52 * (t - 0.46) + (1.0 - bloom) * 0.36 * t;
    float veinN     = cos(s * 22.0 + t * 1.2) * 0.055;

    vec2 gLocal = vec2(reflexU + rufNormal * 0.5, midCrease + cheekArch + veinN) + spotGrad * 0.55;
    vec3 N = normalize(vec3(rot2(ang) * gLocal, 1.0));

    float ao = mix(0.54 + 0.18 * bloom, 1.0, smoothstep(0.0, 0.36, t));
    vec3 sssCol = mix(vec3(1.0, 0.22, 0.48), vec3(1.0, 0.94, 0.97), whiteMask);
    vec3 lit = shadeBotanical(albedo, N, 0.38 + 0.25 * spotBump, 0.65, sssCol, ao);

    // Extra crisp bright catchlight on the white ruffled rim
    lit += vec3(0.08, 0.07, 0.09) * whiteMask * smoothstep(0.4, 0.95, abs(s));
    lit = overlayOpaque(lit, lumaKey);
    col = mix(col, lit, mask);
}

void renderStargazerLily(inout vec3 col, vec2 uv, vec2 center, float maxR, float bloom, float spin, float px, bool overlay, bool lumaKey) {
    vec2 p = uv - center;
    float r = length(p);
    if (r > maxR * 1.30) return;

    // Dramatic whorl-by-whorl unfurl: tight folded bud (0.0) -> outer sepals peel -> inner tepals open -> stamens emerge (1.0)
    float outerOpen = smoothstep(0.02, 0.78, bloom);
    float innerOpen = smoothstep(0.16, 0.96, bloom);
    float stamOpen  = smoothstep(0.32, 0.94, bloom);
    float budTwist  = (1.0 - bloom) * 0.52;

    // Soft dark-velvet drop shadow onto stained glass
    if (!overlay) {
        float shR = maxR * mix(0.28, 1.0, outerOpen);
        float bgSh = exp(-pow(length(p - vec2(0.016, -0.018)) / max(shR * 0.80, 0.01), 2.1));
        col *= 1.0 - 0.58 * bgSh;
    }

    // Tepal reach expands dramatically from tight closed bud to wide reflexed star
    float outerL = maxR * mix(0.24, 1.00, outerOpen);
    float outerW = maxR * mix(0.11, 0.27, outerOpen);
    float innerL = maxR * mix(0.18, 0.96, innerOpen);
    float innerW = maxR * mix(0.12, 0.33, innerOpen);

    // Whorl 0: 3 outer lanceolate sepals (120° apart, peeling back first)
    for (int i = 0; i < 3; i++) {
        float ang = spin - budTwist * 0.45 + float(i) * (TAU / 3.0);
        paintLilyTepal(col, p, ang, outerL, outerW, bloom, float(i) * 0.31 + 0.17, false, px, lumaKey);
    }

    // Whorl 1: 3 broader ruffled inner petals (offset by 60°, unfurling right behind outer sepals)
    for (int i = 0; i < 3; i++) {
        float ang = spin + budTwist * 0.55 + (float(i) + 0.5) * (TAU / 3.0);
        paintLilyTepal(col, p, ang, innerL, innerW, bloom, float(i) * 0.37 + 0.53, true, px, lumaKey);
    }

    // Deep luminous lime-green floral throat shadow & nectar star (appears as petals open)
    float throatR = maxR * mix(0.05, 0.14, innerOpen);
    if (r < throatR * 1.6) {
        float tM = exp(-pow(r / max(throatR * 0.68, 0.004), 2.0));
        col = mix(col, vec3(0.32, 0.54, 0.10), tM * mix(0.25, 0.55, innerOpen));
    }

    // 6 Long Curving Greenish-White Stamens + Bold Rust-Orange Anthers (tucked away when closed!)
    if (stamOpen > 0.03) {
        float stamFade = smoothstep(0.03, 0.34, stamOpen);
        float stamReach = maxR * mix(0.06, 0.57, stamOpen);
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float ang = spin + fi * (TAU / 6.0) + 0.16;
            vec2 q = rot2(-ang) * p;

            // Smooth curved filament spline (bows gracefully & tapers toward tip)
            float fLen = stamReach * (0.92 + 0.14 * sin(fi * 2.3));
            float bowDir = (mod(fi, 2.0) < 0.5 ? 1.0 : -1.0) * 0.14 * fLen;
            float tF = clamp(q.x / max(fLen, 1e-4), 0.0, 1.0);
            float curveY = sin(tF * PI) * bowDir;
            float filRad = mix(maxR * 0.013, maxR * 0.007, tF) * mix(0.55, 1.0, stamFade);
            float dFil = length(vec2(max(0.0, max(-q.x, q.x - fLen)), q.y - curveY)) - filRad;

            // Cast shadow of filament onto petals below
            float dFilSh = length(vec2(max(0.0, max(-(q.x + maxR*0.02), (q.x + maxR*0.02) - fLen)), (q.y - maxR*0.02) - curveY)) - filRad * 1.2;
            col *= 1.0 - 0.34 * smoothstep(px * 5.0, -px, dFilSh) * stamFade;

            float filM = smoothstep(px * 1.1, -px * 0.9, dFil) * stamFade;
            if (filM > 0.001) {
                float cyl = clamp((q.y - curveY) / max(filRad, 1e-4), -1.0, 1.0);
                vec3 filCol = mix(vec3(0.62, 0.82, 0.44), vec3(0.95, 0.97, 0.92), smoothstep(0.10, 0.72, tF));
                filCol *= 0.78 + 0.30 * (0.5 - 0.5 * cyl);
                col = mix(col, overlayOpaque(filCol, lumaKey), filM);
            }

            // Bold T-mounted oval / kidney-shaped rust-orange / cinnamon anther!
            vec2 anthCenter = vec2(fLen, 0.0);
            float anthTilt = 0.65 + 0.45 * sin(fi * 1.9);
            vec2 ap = rot2(-anthTilt) * (q - anthCenter);
            vec2 anthRad = vec2(maxR * 0.064, maxR * 0.028) * stamFade;

            // Anther shadow onto petal
            float dAnthSh = sdEllipse(ap + vec2(maxR * 0.015, -maxR * 0.015), anthRad * 1.08);
            col *= 1.0 - 0.44 * smoothstep(px * 5.5, -px, dAnthSh) * stamFade;

            float dAnth = sdEllipse(ap, anthRad);
            float anthM = smoothstep(px * 1.15, -px * 0.95, dAnth) * stamFade;
            if (anthM > 0.001) {
                vec2 an = ap / max(anthRad, vec2(1e-4));
                // Longitudinal pollen-sac groove down the center of the anther
                float groove = exp(-abs(an.y) * 6.5);
                vec3 Na = normalize(vec3(rot2(ang + anthTilt) * vec2(an.x * 0.65, an.y * 0.95 - sign(an.y) * groove * 0.35), 1.0));
                vec3 burntSienna = vec3(0.48, 0.13, 0.03);
                vec3 rustOrange  = vec3(0.84, 0.31, 0.06);
                vec3 cinnamonDust = vec3(0.96, 0.56, 0.16);
                float grain = vhash(ap * 240.0 + fi * 7.0);
                vec3 aCol = mix(burntSienna, rustOrange, smoothstep(-0.7, 0.6, -an.y + 0.3 * grain));
                aCol = mix(aCol, cinnamonDust, smoothstep(0.35, 0.95, grain) * 0.45 + groove * 0.35);
                vec3 litA = shadeBotanical(aCol, Na, 0.25, 0.30, vec3(1.0, 0.55, 0.14), 1.0);
                litA += vec3(0.28, 0.16, 0.04) * u_drum * 0.55;
                col = mix(col, overlayOpaque(litA, lumaKey), anthM);
            }
        }

        // Central Pistil: curved lime-green style + glossy 3-lobed magenta-tinted stigma
        float pistAng = spin + 0.72;
        vec2 pq = rot2(-pistAng) * p;
        float pLen = stamReach * 0.68;
        float pt = clamp(pq.x / max(pLen, 1e-4), 0.0, 1.0);
        float pCurve = sin(pt * PI) * pLen * 0.10;
        float pRad = mix(maxR * 0.018, maxR * 0.012, pt) * stamFade;
        float dPist = length(vec2(max(0.0, max(-pq.x, pq.x - pLen)), pq.y - pCurve)) - pRad;
        float pistM = smoothstep(px * 1.1, -px * 0.9, dPist) * stamFade;
        if (pistM > 0.001) {
            vec3 pCol = mix(vec3(0.45, 0.76, 0.24), vec3(0.74, 0.90, 0.50), pt);
            col = mix(col, overlayOpaque(pCol, lumaKey), pistM);
        }

        // 3-lobed glossy stigma at tip of pistil
        vec2 sp = pq - vec2(pLen, 0.0);
        float dStig = 1e5;
        for (int l = 0; l < 3; l++) {
            float la = float(l) * (TAU / 3.0) + 0.3;
            vec2 lo = vec2(cos(la), sin(la)) * maxR * 0.017 * stamFade;
            dStig = min(dStig, length(sp - lo) - maxR * 0.021 * stamFade);
        }
        float stigM = smoothstep(px * 1.1, -px * 0.9, dStig) * stamFade;
        if (stigM > 0.001) {
            vec3 Nst = normalize(vec3(rot2(pistAng) * (sp / max(maxR * 0.035 * stamFade, 1e-4)), 0.85));
            vec3 stCol = mix(vec3(0.42, 0.58, 0.18), vec3(0.58, 0.14, 0.30), smoothstep(0.0, maxR * 0.03 * stamFade, length(sp)));
            vec3 litSt = shadeBotanical(stCol, Nst, 0.75, 0.25, vec3(0.9, 0.5, 0.7), 1.0);
            col = mix(col, overlayOpaque(litSt, lumaKey), stigM);
        }
    }
}

// ============================================================================
// PART 5: SPECIES 3 — BLUE PASSIONFLOWER (Passiflora caerulea)
// ============================================================================
// 10 ivory-white pointed tepals (5 outer + 5 inner), iconic concentric banded corona fringe
// (deep violet -> crisp white -> electric sapphire-blue tips), emerald/gold 5-anther crown & 3 purple stigmas

void renderPassionflower(inout vec3 col, vec2 uv, vec2 center, float maxR, float bloom, float spin, float px, bool overlay, bool lumaKey) {
    vec2 p = uv - center;
    float r = length(p);
    if (r > maxR * 1.28) return;

    float tepalOpen  = smoothstep(0.02, 0.78, bloom);
    float coronaOpen = smoothstep(0.20, 0.96, bloom);
    float heartOpen  = smoothstep(0.30, 0.92, bloom);
    float budTwist   = (1.0 - bloom) * 0.55;

    if (!overlay) {
        float shR = maxR * mix(0.26, 1.0, tepalOpen);
        float bgSh = exp(-pow(length(p - vec2(0.012, -0.014)) / max(shR * 0.84, 0.01), 2.1));
        col *= 1.0 - 0.56 * bgSh;
    }

    float tepalL = maxR * mix(0.22, 1.00, tepalOpen);
    float tepalW = maxR * mix(0.09, 0.22, tepalOpen);

    // 2 alternating rings of 5 ivory-white pointed tepals (= 10 tepals total)
    for (int ring = 0; ring < 2; ring++) {
        float off = spin + float(ring) * (PI / 5.0) + (ring == 0 ? -budTwist * 0.45 : budTwist * 0.55);
        float lenR = tepalL * (ring == 0 ? 1.0 : mix(0.76, 0.94, tepalOpen));
        float a = atan(p.y, p.x) - off;
        float sec = TAU / 5.0;
        float k = floor(a / sec + 0.5);
        float ang = off + k * sec;
        vec2 q = rot2(-ang) * p;
        q.x -= maxR * mix(0.02, 0.06, tepalOpen);

        float tc = clamp(q.x / max(lenR, 1e-4), 0.0, 1.0);
        float w = tepalW * pow(max(sin(PI * pow(tc + 1e-4, 0.80)), 0.0), 0.72);
        float tc2 = clamp(tc + 0.02, 0.0, 1.0);
        float w2 = tepalW * pow(max(sin(PI * pow(tc2 + 1e-4, 0.80)), 0.0), 0.72);
        float dwdu = (w2 - w) / (0.02 * max(lenR, 1e-4));
        float d = max((abs(q.y) - w) / sqrt(1.0 + dwdu * dwdu), max(-q.x, q.x - lenR));

        if (d < px * 6.0) {
            // Subtle shadow between rings
            if (ring == 1) {
                col *= 1.0 - 0.30 * smoothstep(px * 5.0, -px, d - px * 1.5);
            }
            float mask = smoothstep(px * 1.2, -px * 1.2, d);
            if (mask > 0.001) {
                float s = clamp(q.y / max(w, 1e-4), -1.0, 1.0);
                float keel = exp(-abs(s) * 11.0);
                vec3 N = normalize(vec3(rot2(ang) * vec2(-0.35 * (tc - 0.45), 0.42 * s - sign(s) * keel * 0.25), 1.0));
                vec3 ivory = mix(vec3(0.88, 0.94, 0.90), vec3(0.98, 0.98, 0.96), smoothstep(0.1, 0.6, tc));
                // Outer sepals carry a faint pale-celadon botanical tint along keel
                if (ring == 0) ivory = mix(ivory, vec3(0.80, 0.92, 0.80), keel * 0.38);
                vec3 lit = shadeBotanical(ivory, N, 0.30, 0.55, vec3(0.88, 0.95, 1.0), 0.65 + 0.35 * tc);
                col = mix(col, overlayOpaque(lit, lumaKey), mask);
            }
        }
    }

    // Iconic Concentric Radiating Corona Fringe (unfolds dramatically out of the tepal bud!)
    float coronaR = maxR * mix(0.12, 0.86, coronaOpen);
    float innerR  = maxR * mix(0.05, 0.14, coronaOpen);
    if (coronaOpen > 0.04 && r < coronaR * 1.12) {
        float cFade = smoothstep(0.04, 0.30, coronaOpen);
        // Dark violet shadow halo underneath the corona filaments
        float haloSh = smoothstep(coronaR * 0.96, innerR * 0.9, r) * 0.42 * cFade;
        col *= 1.0 - haloSh;

        // 2 staggered dense filament rings (64 outer + 52 inner slightly shorter) for lush feathery depth
        for (int cr = 0; cr < 2; cr++) {
            float nFil = (cr == 0) ? 64.0 : 48.0;
            float rTip = coronaR * (cr == 0 ? 1.0 : 0.78);
            float a = atan(p.y, p.x) - spin * 1.2 - float(cr) * 0.049;
            float sec = TAU / nFil;
            float k = floor(a / sec + 0.5);
            float kMod = mod(k, nFil);
            float seed = hash21(vec2(kMod + 11.0, float(cr) * 9.0));

            float ang = spin * 1.2 + float(cr) * 0.049 + k * sec + (seed - 0.5) * sec * 0.18;
            float fLen = rTip * (0.91 + 0.14 * seed);
            vec2 q = rot2(-ang) * p;
            float tF = clamp((q.x - innerR) / max(fLen - innerR, 1e-4), 0.0, 1.0);
            // Gentle wavy tips characteristic of Passiflora caerulea!
            float wave = sin(tF * 7.5 + seed * TAU + u_audioTime * 1.4) * maxR * 0.015 * smoothstep(0.35, 1.0, tF);
            float fRad = mix(maxR * 0.011, maxR * 0.0045, tF);
            float dFil = length(vec2(max(0.0, max(innerR - q.x, q.x - fLen)), q.y - wave)) - fRad;

            float filM = smoothstep(px * 1.1, -px * 0.85, dFil) * cFade;
            if (filM > 0.001) {
                float cyl = clamp((q.y - wave) / max(fRad, 1e-4), -1.0, 1.0);
                float shade = 0.74 + 0.34 * sqrt(max(0.0, 1.0 - cyl * cyl)) + 0.12 * (-cyl);

                // Signature 3-band color zoning along each filament!
                vec3 deepViolet   = vec3(0.16, 0.03, 0.36);
                vec3 royalPurple  = vec3(0.42, 0.09, 0.74);
                vec3 crispWhite   = vec3(0.97, 0.98, 1.00);
                vec3 electricBlue = vec3(0.06, 0.38, 1.00);
                vec3 cyanTip      = vec3(0.28, 0.72, 1.00);

                vec3 fCol = mix(deepViolet, royalPurple, smoothstep(0.0, 0.28, tF));
                // Sharp transition into iconic crisp white middle ring
                fCol = mix(fCol, crispWhite, smoothstep(0.30, 0.38, tF));
                // Crisp transition into electric sapphire-cobalt outer band!
                fCol = mix(fCol, electricBlue, smoothstep(0.55, 0.65, tF));
                fCol = mix(fCol, cyanTip, smoothstep(0.82, 1.00, tF) * 0.75);

                fCol *= shade;
                fCol += vec3(0.06, 0.18, 0.38) * smoothstep(0.55, 1.0, tF) * (0.25 + 0.35 * u_treble);
                col = mix(col, overlayOpaque(fCol, lumaKey), filM);
            }
        }
    }

    // Central Emerald & Gold Anther Crown + 3 Royal-Purple Club Stigmas (revealed as bloom opens)
    float hScale = mix(0.25, 1.0, heartOpen);
    float heartR = maxR * 0.25 * hScale;
    if (heartOpen > 0.04 && r < heartR * 1.6) {
        float hFade = smoothstep(0.04, 0.32, heartOpen);
        // Deep violet nectar ring + emerald center disc
        float discM = smoothstep(px * 1.2, -px * 1.0, r - maxR * 0.16 * hScale) * hFade;
        vec3 discCol = mix(vec3(0.16, 0.36, 0.18), vec3(0.22, 0.04, 0.38), smoothstep(maxR * 0.08 * hScale, maxR * 0.15 * hScale, r));
        col = mix(col, overlayOpaque(discCol, lumaKey), discM);

        // 5 bold golden-chartreuse hammerhead anthers
        float a5 = atan(p.y, p.x) - spin - 0.31;
        float sec5 = TAU / 5.0;
        float k5 = floor(a5 / sec5 + 0.5);
        float ang5 = spin + 0.31 + k5 * sec5;
        vec2 q5 = rot2(-ang5) * p;
        // Emerald stamen arm
        float dArm = sdSegment(q5, vec2(0.0, 0.0), vec2(maxR * 0.23 * hScale, 0.0)) - maxR * 0.015 * hScale;
        col = mix(col, vec3(0.42, 0.76, 0.34), smoothstep(px * 1.1, -px * 0.9, dArm) * hFade);
        // Golden oval anther head (transverse bar)
        vec2 ah = q5 - vec2(maxR * 0.24 * hScale, 0.0);
        float dAH = sdEllipse(ah, vec2(maxR * 0.032, maxR * 0.056) * hScale);
        col *= 1.0 - 0.35 * smoothstep(px * 4.0, -px, dAH - px) * hFade;
        float ahM = smoothstep(px * 1.1, -px * 0.9, dAH) * hFade;
        if (ahM > 0.001) {
            vec3 Na = normalize(vec3(rot2(ang5) * (ah / max(vec2(maxR * 0.035, maxR * 0.06) * hScale, vec2(1e-4))), 0.85));
            vec3 gCol = mix(vec3(0.84, 0.74, 0.16), vec3(1.0, 0.93, 0.36), smoothstep(-0.04 * hScale, 0.04 * hScale, -ah.y));
            col = mix(col, overlayOpaque(shadeBotanical(gCol, Na, 0.45, 0.3, vec3(1.0, 0.95, 0.4), 1.0), lumaKey), ahM);
        }

        // Elevated emerald-jade central ovary sphere
        float ovR = maxR * 0.095 * hScale;
        float ovM = smoothstep(px * 1.2, -px * 1.0, r - ovR) * hFade;
        if (ovM > 0.001) {
            vec3 Nov = normalize(vec3(p / max(ovR, 1e-4), sqrt(max(0.05, 1.0 - dot(p, p) / max(ovR * ovR, 1e-6)))));
            vec3 ovCol = shadeBotanical(vec3(0.44, 0.78, 0.36), Nov, 0.55, 0.3, vec3(0.6, 0.95, 0.5), 1.0);
            col = mix(col, overlayOpaque(ovCol, lumaKey), ovM);
        }

        // 3 Iconic Arching Deep-Purple Club-Shaped Stigmas
        float a3 = atan(p.y, p.x) - spin + 0.52;
        float sec3 = TAU / 3.0;
        float k3 = floor(a3 / sec3 + 0.5);
        float ang3 = spin - 0.52 + k3 * sec3;
        vec2 q3 = rot2(-ang3) * p;
        float dStyle = sdSegment(q3, vec2(0.0, 0.0), vec2(maxR * 0.21 * hScale, 0.0)) - maxR * 0.015 * hScale;
        float dClub  = sdEllipse(q3 - vec2(maxR * 0.22 * hScale, 0.0), vec2(maxR * 0.036, maxR * 0.028) * hScale);
        float dStig3 = min(dStyle, dClub);
        col *= 1.0 - 0.38 * smoothstep(px * 4.5, -px, dStig3 - px) * hFade;
        float m3 = smoothstep(px * 1.1, -px * 0.9, dStig3) * hFade;
        if (m3 > 0.001) {
            vec3 stCol = mix(vec3(0.45, 0.14, 0.52), vec3(0.28, 0.06, 0.36), smoothstep(0.0, maxR * 0.22 * hScale, q3.x));
            stCol += vec3(0.25, 0.12, 0.35) * smoothstep(maxR * 0.025 * hScale, -maxR * 0.025 * hScale, q3.y);
            col = mix(col, overlayOpaque(stCol, lumaKey), m3);
        }
    }
}

// ============================================================================
// PART 6: SPECIES 4 — EGYPTIAN BLUE LOTUS (Nymphaea caerulea)
// ============================================================================
// Slender acute spear-petals (creamy pearl base -> luminous sky-cerulean -> royal indigo-violet tips)
// surrounding a radiant golden-saffron stamen crown

void paintLotusWhorl(
    inout vec3 col, vec2 p, int N, float rotOff, float R, float W, float bloom, float whorlIdx, float px, bool lumaKey
) {
    if (length(p) > R * 1.15) return;
    float a = atan(p.y, p.x) - rotOff;
    float sec = TAU / float(N);
    float kBase = floor(a / sec + 0.5);

    for (int pass = 0; pass < 2; pass++) {
        for (int dk = -1; dk <= 1; dk++) {
            float k = kBase + float(dk);
            float kMod = mod(k, float(N));
            if (int(mod(kMod, 2.0)) != pass) continue;

            float seed = hash21(vec2(kMod + 29.0, whorlIdx * 11.1));
            float ang = rotOff + k * sec + (seed - 0.5) * sec * 0.10;
            float pLen = R * (0.94 + 0.11 * seed);
            float pWid = W * (0.93 + 0.12 * fract(seed * 4.3));

            vec2 q = rot2(-ang) * p;
            q.x -= R * 0.04;
            float tc = clamp(q.x / max(pLen, 1e-4), 0.0, 1.0);
            // Slender lotus spear profile: widest around t = 0.34, tapering smoothly to an acute point
            float w = pWid * pow(max(sin(PI * pow(tc + 1e-4, 0.68)), 0.0), 0.85);
            float tc2 = clamp(tc + 0.018, 0.0, 1.0);
            float w2 = pWid * pow(max(sin(PI * pow(tc2 + 1e-4, 0.68)), 0.0), 0.85);
            float dwdu = (w2 - w) / (0.018 * max(pLen, 1e-4));
            float d = max((abs(q.y) - w) / sqrt(1.0 + dwdu * dwdu), max(-q.x, q.x - pLen));

            if (d > px * 8.0) continue;

            // Cast shadow onto lower petals
            col *= 1.0 - 0.34 * smoothstep(px * 6.5, -px, d - px * 1.5);

            float mask = smoothstep(px * 1.2, -px * 1.2, d);
            if (mask <= 0.001) continue;

            float s = clamp(q.y / max(w, 1e-4), -1.0, 1.0);
            float veins = sin(s * 20.0 + tc * 1.2) * 0.5 + 0.5;
            vec3 N = normalize(vec3(rot2(ang) * vec2(-0.34 * (tc - 0.40) + (1.0 - bloom) * 0.35 * tc, 0.50 * s + cos(s * 20.0) * 0.05), 1.0));

            vec3 creamBase   = vec3(0.96, 0.96, 0.90);
            vec3 skyCerulean = vec3(0.28, 0.62, 0.96);
            vec3 royalIndigo = vec3(0.24, 0.22, 0.82);
            vec3 tipViolet   = vec3(0.36, 0.16, 0.78);

            vec3 albedo = mix(creamBase, skyCerulean, smoothstep(0.14, 0.56, tc));
            albedo = mix(albedo, royalIndigo, smoothstep(0.55, 0.88, tc));
            albedo = mix(albedo, tipViolet, smoothstep(0.80, 1.00, tc) * 0.70);
            // Delicate pearl-blue veins
            albedo = mix(albedo, vec3(0.76, 0.90, 1.0), veins * 0.14 * smoothstep(0.2, 0.85, tc));

            float ao = mix(0.58 + 0.18 * bloom, 1.0, smoothstep(0.0, 0.40, tc));
            vec3 lit = shadeBotanical(albedo, N, 0.40, 0.65, vec3(0.45, 0.78, 1.0), ao);
            col = mix(col, overlayOpaque(lit, lumaKey), mask);
        }
    }
}

void renderBlueLotus(inout vec3 col, vec2 uv, vec2 center, float maxR, float bloom, float spin, float px, bool overlay, bool lumaKey) {
    vec2 p = uv - center;
    float r = length(p);
    if (r > maxR * 1.25) return;

    float o0 = smoothstep(0.00, 0.76, bloom);
    float o1 = smoothstep(0.14, 0.88, bloom);
    float o2 = smoothstep(0.28, 0.98, bloom);
    float cOpen = smoothstep(0.32, 0.96, bloom);
    float twist = (1.0 - bloom) * 0.58;

    if (!overlay) {
        float shR = maxR * mix(0.24, 0.98, o0);
        float bgSh = exp(-pow(length(p - vec2(0.012, -0.014)) / max(shR * 0.82, 0.01), 2.1));
        col *= 1.0 - 0.55 * bgSh;
    }

    float r0 = maxR * mix(0.22, 1.00, o0);
    float r1 = maxR * mix(0.17, 0.85, o1);
    float r2 = maxR * mix(0.12, 0.66, o2);

    paintLotusWhorl(col, p, 10, spin + 0.00 - twist * 0.4,   r0, maxR * mix(0.075, 0.155, o0), bloom, 0.0, px, lumaKey);
    paintLotusWhorl(col, p, 10, spin + PI/10. + twist * 0.4, r1, maxR * mix(0.065, 0.142, o1), bloom, 1.0, px, lumaKey);
    paintLotusWhorl(col, p, 8,  spin + 0.18 + twist * 0.8,   r2, maxR * mix(0.052, 0.125, o2), bloom, 2.0, px, lumaKey);

    // Radiant Golden-Saffron Stamen Crown (tucked inside bud until open!)
    float crownR = maxR * mix(0.04, 0.34, cOpen);
    if (cOpen > 0.04 && r < crownR * 1.25) {
        float cFade = smoothstep(0.04, 0.34, cOpen);
        // Warm golden nectar cup
        float glow = exp(-pow(r / max(crownR * 0.72, 0.004), 2.0)) * cFade;
        col = mix(col, vec3(0.92, 0.62, 0.08), glow * 0.65);

        float a = atan(p.y, p.x) - spin * 1.4;
        float sec = TAU / 28.0;
        float k = floor(a / sec + 0.5);
        float seed = hash21(vec2(mod(k, 28.0), 41.0));
        float ang = spin * 1.4 + k * sec;
        float sLen = crownR * (0.82 + 0.24 * seed);
        vec2 q = rot2(-ang) * p;
        float tS = clamp(q.x / max(sLen, 1e-4), 0.0, 1.0);
        float dStam = sdSegment(q, vec2(crownR * 0.16, 0.0), vec2(sLen, 0.0)) - mix(maxR * 0.015, maxR * 0.009, tS) * cFade;
        // Delicate stamen shadow onto lotus cup
        float dStamSh = sdSegment(q + vec2(px * 1.8, -px * 1.8), vec2(crownR * 0.16, 0.0), vec2(sLen, 0.0)) - mix(maxR * 0.016, maxR * 0.010, tS) * cFade;
        col *= 1.0 - 0.28 * smoothstep(px * 3.0, -px * 0.5, dStamSh) * cFade;

        float mS = smoothstep(px * 1.1, -px * 0.85, dStam) * cFade;
        vec3 sCol = mix(vec3(0.92, 0.60, 0.05), vec3(1.0, 0.95, 0.45), tS);
        sCol += vec3(0.28, 0.22, 0.04) * u_drum * 0.5;
        col = mix(col, overlayOpaque(sCol, lumaKey), mS);

        // Sculpted 3D golden saffron lotus receptacle boss with dimpled pollen texture
        float bRad = crownR * 0.30;
        float bM = smoothstep(px * 1.1, -px * 0.9, r - bRad) * cFade;
        if (bM > 0.001) {
            vec3 Nb = normalize(vec3(p / max(bRad, 1e-4), sqrt(max(0.08, 1.0 - dot(p, p) / max(bRad * bRad, 1e-6)))));
            float dots = 0.5 + 0.5 * sin(p.x * 240.0) * cos(p.y * 240.0);
            vec3 bAlb = mix(vec3(0.88, 0.52, 0.05), vec3(1.0, 0.88, 0.28), 0.45 + 0.55 * dots);
            vec3 bLit = shadeBotanical(bAlb, Nb, 0.35, 0.40, vec3(1.0, 0.85, 0.22), 1.0);
            col = mix(col, overlayOpaque(bLit, lumaKey), bM);
        }
    }
}

// ============================================================================
// PART 7: SPECIES 5 — GOLDEN-AMBER & SUNSET-CORAL DAHLIA
// ============================================================================
// Lush concentric cupped quill-tipped petals transitioning from deep coral-crimson heart
// through molten tangerine-coral to sunlit golden-amber tips!

void paintDahliaWhorl(
    inout vec3 col, vec2 p, int N, float rotOff, float R, float W, float bloom, float whorlNorm, float px, bool lumaKey
) {
    if (length(p) > R * 1.15) return;
    float a = atan(p.y, p.x) - rotOff;
    float sec = TAU / float(N);
    float kBase = floor(a / sec + 0.5);

    for (int pass = 0; pass < 2; pass++) {
        for (int dk = -1; dk <= 1; dk++) {
            float k = kBase + float(dk);
            float kMod = mod(k, float(N));
            if (int(mod(kMod, 2.0)) != pass) continue;

            float seed = hash21(vec2(kMod + 51.0, whorlNorm * 17.0));
            float ang = rotOff + k * sec + (seed - 0.5) * sec * 0.09;
            float pLen = R * (0.94 + 0.10 * seed);
            float pWid = W * (0.94 + 0.10 * fract(seed * 6.1));

            vec2 q = rot2(-ang) * p;
            q.x -= R * 0.03;
            float tc = clamp(q.x / max(pLen, 1e-4), 0.0, 1.0);
            // Cupped rounded-point Dahlia petal profile
            float w = pWid * pow(max(sin(PI * pow(tc + 1e-4, 0.78)), 0.0), 0.62);
            float tc2 = clamp(tc + 0.02, 0.0, 1.0);
            float w2 = pWid * pow(max(sin(PI * pow(tc2 + 1e-4, 0.78)), 0.0), 0.62);
            float dwdu = (w2 - w) / (0.02 * max(pLen, 1e-4));
            float d = max((abs(q.y) - w) / sqrt(1.0 + dwdu * dwdu), max(-q.x, q.x - pLen));

            if (d > px * 8.0) continue;

            col *= 1.0 - 0.38 * smoothstep(px * 6.0, -px, d - px * 1.2);
            float mask = smoothstep(px * 1.2, -px * 1.2, d);
            if (mask <= 0.001) continue;

            float s = clamp(q.y / max(w, 1e-4), -1.0, 1.0);
            // Deep spooned Dahlia petal concavity!
            float spoon = 0.68 * s;
            float veins = sin(s * 18.0) * 0.5 + 0.5;
            vec3 N = normalize(vec3(rot2(ang) * vec2(-0.42 * (tc - 0.38), spoon + cos(s * 18.0) * 0.06), 1.0));

            vec3 deepRuby    = vec3(0.58, 0.06, 0.12);
            vec3 sunsetCoral = vec3(0.95, 0.28, 0.14);
            vec3 warmAmber   = vec3(1.00, 0.62, 0.10);
            vec3 sunlitGold  = vec3(1.00, 0.88, 0.34);

            // Inner whorls richer coral-crimson, outer petals glowing amber-gold tips
            vec3 albedo = mix(deepRuby, sunsetCoral, smoothstep(0.05, 0.45, tc));
            albedo = mix(albedo, warmAmber, smoothstep(0.42, 0.82, tc) * (1.0 - whorlNorm * 0.35));
            albedo = mix(albedo, sunlitGold, smoothstep(0.74, 1.00, tc) * (0.85 - whorlNorm * 0.30));
            albedo *= 0.90 + 0.14 * veins;

            float ao = mix(0.52 + 0.16 * bloom, 1.0, smoothstep(0.0, 0.44, tc));
            vec3 lit = shadeBotanical(albedo, N, 0.34, 0.65, vec3(1.0, 0.58, 0.14), ao);
            col = mix(col, overlayOpaque(lit, lumaKey), mask);
        }
    }
}

void renderAmberDahlia(inout vec3 col, vec2 uv, vec2 center, float maxR, float bloom, float spin, float px, bool overlay, bool lumaKey) {
    vec2 p = uv - center;
    float r = length(p);
    if (r > maxR * 1.25) return;

    float o0 = smoothstep(0.00, 0.74, bloom);
    float o1 = smoothstep(0.10, 0.84, bloom);
    float o2 = smoothstep(0.22, 0.92, bloom);
    float o3 = smoothstep(0.34, 1.00, bloom);
    float twist = (1.0 - bloom) * 0.55;

    if (!overlay) {
        float shR = maxR * mix(0.24, 0.98, o0);
        float bgSh = exp(-pow(length(p - vec2(0.012, -0.014)) / max(shR * 0.82, 0.01), 2.1));
        col *= 1.0 - 0.55 * bgSh;
    }

    float r0 = maxR * mix(0.24, 1.00, o0);
    float r1 = maxR * mix(0.19, 0.84, o1);
    float r2 = maxR * mix(0.14, 0.65, o2);
    float r3 = maxR * mix(0.09, 0.45, o3);

    paintDahliaWhorl(col, p, 12, spin + 0.00 - twist * 0.3,   r0, maxR * mix(0.095, 0.185, o0), bloom, 0.00, px, lumaKey);
    paintDahliaWhorl(col, p, 12, spin + PI/12. + twist * 0.3, r1, maxR * mix(0.082, 0.165, o1), bloom, 0.33, px, lumaKey);
    paintDahliaWhorl(col, p, 10, spin + 0.14 + twist * 0.6,   r2, maxR * mix(0.068, 0.145, o2), bloom, 0.66, px, lumaKey);
    paintDahliaWhorl(col, p, 8,  spin + 0.35 + twist * 0.9,   r3, maxR * mix(0.052, 0.115, o3), bloom, 1.00, px, lumaKey);

    // Sculpted warm golden-pollen rosette heart nestled with scalloped florets
    float heartR = maxR * mix(0.05, 0.20, o3);
    if (r < heartR * 1.35) {
        float a = atan(p.y, p.x);
        float scallop = heartR * (0.94 + 0.08 * cos(a * 12.0 + spin * 4.0));
        // Soft shadow ring anchoring florets into inner petals
        col *= 1.0 - 0.38 * smoothstep(px * 5.0, -px, r - scallop - px * 2.0);
        float hm = smoothstep(px * 1.2, -px * 1.0, r - scallop);
        if (hm > 0.001) {
            vec3 Nh = normalize(vec3(p / max(heartR, 1e-4) * 0.85, 0.85));
            float florets = 0.5 + 0.5 * sin(r * 175.0 - a * 8.0) * cos(a * 13.0 + r * 120.0);
            vec3 hAlb = mix(vec3(0.64, 0.16, 0.04), vec3(1.0, 0.84, 0.18), 0.28 + 0.72 * florets * (1.0 - 0.45 * r / max(heartR, 1e-4)));
            vec3 hCol = shadeBotanical(hAlb, Nh, 0.30, 0.35, vec3(1.0, 0.72, 0.14), 1.0);
            hCol += vec3(0.24, 0.16, 0.02) * u_drum * 0.45;
            col = mix(col, overlayOpaque(hCol, lumaKey), hm);
        }
    }
}

// ============================================================================
// PART 8: SIDE-VIEW UNFURLING BOTANICAL BUDS (around bouquet periphery)
// ============================================================================
// Renders a 3/4 side-profile tight spiraled bud that peels its calyx sepals back as `unfurl` increases!
// speciesMode: 0 = Crimson-White Lily bud, 1 = Bronze-Pearl Cereus bud, 2 = Coral-Gold Dahlia bud
void renderUnfurlingBud(
    inout vec3 col, vec2 uv, vec2 basePos, float angle, float size, float unfurl, int speciesMode, float px, bool overlay, bool lumaKey
) {
    vec2 p = rot2(-angle) * (uv - basePos);
    if (length(p - vec2(size * 0.45, 0.0)) > size * 0.95) return;

    // Subtle dark-velvet shadow onto stained glass
    if (!overlay) {
        float bgSh = exp(-pow(length((p - vec2(size * 0.46, -size * 0.08))) / max(size * 0.46, 0.01), 2.1));
        col *= 1.0 - 0.50 * bgSh;
    }

    // Slender curved emerald stem + swollen receptacle bulb into calyx
    float dStem = sdSegment(p, vec2(-size * 0.36, sin(-0.36 * 3.0) * size * 0.04), vec2(size * 0.06, 0.0)) - size * 0.038;
    float dBulb = sdEllipse(p - vec2(size * 0.05, 0.0), vec2(size * 0.12, size * 0.105));
    float dBase = min(dStem, dBulb);
    float stemM = smoothstep(px * 1.2, -px * 1.0, dBase);
    if (stemM > 0.001) {
        vec3 stCol = mix(vec3(0.08, 0.28, 0.12), vec3(0.28, 0.54, 0.22), smoothstep(-size * 0.07, size * 0.07, p.y));
        col = mix(col, overlayOpaque(stCol, lumaKey), stemM);
    }

    // Unfurling inner petals (3 overlapping folded teardrop lobes that spread open as `unfurl` grows!)
    float spread = mix(0.06, 0.48, unfurl);
    float budL = size * mix(0.86, 1.04, unfurl);
    float budW = size * mix(0.25, 0.30, unfurl);

    // Draw side-left, side-right, then central front petal
    for (int i = 0; i < 3; i++) {
        float side = (i == 0) ? -1.0 : ((i == 1) ? 1.0 : 0.0);
        float pAng = side * spread;
        vec2 q = rot2(-pAng) * (p - vec2(size * 0.04, 0.0));
        float L = budL * (i == 2 ? 1.0 : 0.94);
        float W = budW * (i == 2 ? 0.96 : 0.85);
        float tc = clamp(q.x / max(L, 1e-4), 0.0, 1.0);
        float w = W * pow(max(sin(PI * pow(tc + 1e-4, 0.72)), 0.0), 0.78);
        float tc2 = clamp(tc + 0.02, 0.0, 1.0);
        float w2 = W * pow(max(sin(PI * pow(tc2 + 1e-4, 0.72)), 0.0), 0.78);
        float dwdu = (w2 - w) / (0.02 * max(L, 1e-4));
        float d = max((abs(q.y) - w) / sqrt(1.0 + dwdu * dwdu), max(-q.x, q.x - L));

        if (d < px * 6.0) {
            if (i == 2) col *= 1.0 - 0.34 * smoothstep(px * 5.0, -px, d - px);
            float mask = smoothstep(px * 1.2, -px * 1.2, d);
            if (mask > 0.001) {
                float s = clamp(q.y / max(w, 1e-4), -1.0, 1.0);
                float veins = sin(s * 16.0 + tc * 1.5) * 0.5 + 0.5;
                vec3 N = normalize(vec3(rot2(angle + pAng) * vec2(-0.35 * (tc - 0.42), 0.72 * s), 1.0));
                vec3 albedo, sssCol;
                if (speciesMode == 0) {
                    // Crimson-magenta & snow-white Stargazer Lily bud
                    albedo = mix(vec3(0.50, 0.76, 0.24), vec3(0.88, 0.12, 0.40), smoothstep(0.06, 0.42, tc));
                    albedo = mix(albedo, vec3(0.98, 0.96, 0.98), smoothstep(0.60, 0.95, abs(s)) + smoothstep(0.78, 1.0, tc) * 0.8);
                    sssCol = vec3(1.0, 0.30, 0.55);
                } else if (speciesMode == 1) {
                    // Bronze-tipped luminous pearl-white Cereus bud
                    albedo = mix(vec3(0.68, 0.30, 0.16), vec3(0.96, 0.97, 1.0), smoothstep(0.18, 0.65, tc));
                    albedo = mix(albedo, vec3(0.84, 0.46, 0.24), smoothstep(0.72, 1.0, abs(s)) * 0.55);
                    sssCol = vec3(0.90, 0.95, 1.0);
                } else {
                    // Coral-amber Dahlia/Lotus bud
                    albedo = mix(vec3(0.66, 0.12, 0.14), vec3(0.98, 0.48, 0.14), smoothstep(0.12, 0.62, tc));
                    albedo = mix(albedo, vec3(1.0, 0.86, 0.30), smoothstep(0.65, 1.0, tc));
                    sssCol = vec3(1.0, 0.62, 0.18);
                }
                albedo *= 0.90 + 0.12 * veins;
                vec3 lit = shadeBotanical(albedo, N, 0.36, 0.60, sssCol, 0.65 + 0.35 * tc);
                col = mix(col, overlayOpaque(lit, lumaKey), mask);
            }
        }
    }

    // Clasped green/bronze calyx sepals curving organically outward from receptacle bulb with `unfurl`!
    for (int sIdx = 0; sIdx < 2; sIdx++) {
        float side = (sIdx == 0) ? -1.0 : 1.0;
        float peel = side * mix(0.16, 0.44, unfurl);
        vec2 q = rot2(-peel) * (p - vec2(size * 0.04, side * size * 0.035));
        float L = size * 0.56;
        float W = size * 0.11;
        float tc = clamp(q.x / max(L, 1e-4), 0.0, 1.0);
        // Smooth reflex curl of peeling sepal tips
        float curlY = q.y - side * pow(tc, 1.8) * L * (0.12 + 0.34 * unfurl);
        float w = W * pow(max(sin(PI * pow(tc + 1e-4, 0.68)), 0.0), 0.85);
        float d = max(abs(curlY) - w, max(-q.x, q.x - L));
        col *= 1.0 - 0.26 * smoothstep(px * 4.5, -px, d - px);
        float m = smoothstep(px * 1.2, -px * 1.0, d);
        if (m > 0.001) {
            float sSep = clamp(curlY / max(w, 1e-4), -1.0, 1.0);
            vec3 Nsep = normalize(vec3(rot2(angle + peel) * vec2(-0.3 * (tc - 0.4), 0.55 * sSep), 1.0));
            vec3 sepAlb = (speciesMode == 1)
                ? mix(vec3(0.24, 0.34, 0.14), vec3(0.64, 0.28, 0.14), tc)
                : mix(vec3(0.10, 0.36, 0.14), vec3(0.36, 0.60, 0.22), tc);
            vec3 sepCol = shadeBotanical(sepAlb, Nsep, 0.24, 0.30, vec3(0.4, 0.7, 0.25), 0.75 + 0.25 * tc);
            col = mix(col, overlayOpaque(sepCol, lumaKey), m);
        }
    }
}

// ============================================================================
// PART 9: DRIFTING GOLDEN POLLEN MOTES & TREBLE SPARKLES
// ============================================================================
vec3 renderPollenMotes(vec2 uv, vec2 c1, vec2 c2, vec2 c3, vec2 c4, vec2 c5) {
    vec3 glow = vec3(0.0);
    // 32 luminous golden pollen motes & tiny 4-point star glints drifting outward from open blooms on u_drum!
    for (int i = 0; i < 32; i++) {
        float fi = float(i);
        vec2 origin = (i < 9) ? c1 : ((i < 18) ? c2 : ((i < 23) ? c3 : ((i < 28) ? c4 : c5)));
        float seedA = hash21(vec2(fi, 3.17));
        float seedB = hash21(vec2(fi, 9.41));

        float life = fract(u_audioTime * (0.065 + 0.045 * seedA) + seedB);
        float ang  = seedA * TAU + sin(u_audioTime * 0.45 + fi) * 0.42;
        float dist = (0.04 + 0.38 * life) * (0.82 + 0.28 * u_drum);
        vec2 pos = origin + vec2(cos(ang), sin(ang)) * dist + vec2(0.0, life * 0.065);

        vec2 dp = uv - pos;
        float size = mix(0.0036, 0.0085, seedB) * (0.85 + 0.42 * u_drum);
        float d2 = dot(dp, dp);
        float maxD = size * 9.0;
        if (d2 > maxD * maxD) continue;
        float d = sqrt(d2);
        float fade = sin(life * PI);
        float core = exp(-d2 / max(size * size * 0.48, 1e-6));
        float halo = exp(-d / max(size * 3.6, 1e-4)) * 0.36;
        // Delicate 4-point prism glint on the brightest motes driven by u_treble
        float star = (mod(fi, 3.0) < 1.0)
            ? (exp(-abs(dp.x) / max(size * 0.42, 1e-4)) * exp(-abs(dp.y) / max(size * 2.8, 1e-4))
             + exp(-abs(dp.y) / max(size * 0.42, 1e-4)) * exp(-abs(dp.x) / max(size * 2.8, 1e-4))) * 0.55 * u_treble
            : 0.0;
        float twinkle = 0.65 + 0.35 * sin(u_time * 4.8 + fi * 4.1);

        // Rich golden pollen dust + occasional pearlescent champagne-blue prism mote
        vec3 mCol = (mod(fi, 5.0) < 4.0) ? vec3(1.0, 0.84, 0.30) : vec3(0.84, 0.94, 1.0);
        glow += mCol * (core + halo + star) * fade * twinkle * (0.48 + 0.65 * u_drum + 0.25 * u_treble);
    }
    return glow;
}

// ============================================================================
// MAIN SCENE COMPOSITION
// ============================================================================
vec3 renderScene(vec2 fragCoord) {
    vec2 uv = (fragCoord - 0.5 * u_resolution) / u_resolution.y;
    float px = 1.0 / u_resolution.y;
    bool overlay = (u_blendMode != 0);
    bool lumaKey = (u_blendMode == 1);

    // 1. Background: 8-fold beveled stained-glass prism kaleidoscope (or pure black in overlay mode)
    vec3 col = overlay ? vec3(0.0) : renderStainedGlassBackdrop(uv);

    // Continuous smooth time driving lively staggered open-and-close bloom cycles (~7.5s per full cycle)
    float bt = u_time * 0.48 + u_audioTime * 0.36;

    // Gentle living botanical float/sway for each bloom (generous edge breathing room in 16:9!)
    float swayT = u_audioTime * 0.55;
    vec2 posCereus  = vec2(-0.31,  0.12) + vec2(0.008 * sin(swayT),        0.009 * cos(swayT * 0.8));
    vec2 posLily    = vec2( 0.29, -0.04) + vec2(0.009 * cos(swayT * 0.9),  0.008 * sin(swayT * 0.7));
    vec2 posPassion = vec2(-0.61, -0.22) + vec2(0.007 * sin(swayT + 1.4),  0.007 * cos(swayT + 1.1));
    vec2 posLotus   = vec2( 0.61,  0.23) + vec2(0.007 * cos(swayT + 2.2),  0.008 * sin(swayT + 0.6));
    vec2 posDahlia  = vec2(-0.06, -0.255)+ vec2(0.007 * sin(swayT + 3.1),  0.006 * cos(swayT + 2.5));

    // Full 0.0 -> 1.0 staggered open/close cycles across all 5 front flowers + 3 buds
    float bloomCereus  = bloomCycle(bt,  0.65, 0.02, 1.00);
    float bloomLily    = bloomCycle(bt, -1.95, 0.02, 1.00);
    float bloomPassion = bloomCycle(bt, -0.85, 0.02, 1.00);
    float bloomLotus   = bloomCycle(bt, -2.55, 0.02, 1.00);
    float bloomDahlia  = bloomCycle(bt,  1.65, 0.02, 1.00);

    float bud1Unfurl   = bloomCycle(bt * 1.12, -2.40, 0.04, 0.88); // Upper-center Lily bud
    float bud2Unfurl   = bloomCycle(bt * 1.08,  1.25, 0.04, 0.85); // Upper-left Cereus bud
    float bud3Unfurl   = bloomCycle(bt * 1.18, -1.45, 0.04, 0.90); // Lower-right Coral bud

    // 2. Subtle tucked dark-emerald foliage leaves staying anchored to each bloom/bud as it opens & closes
    float leafAlpha = 0.0;
    float lC = mix(0.32, 1.0, bloomCereus);
    float lL = mix(0.32, 1.0, bloomLily);
    float lP = mix(0.32, 1.0, bloomPassion);
    float lB = mix(0.32, 1.0, bloomLotus);
    paintLeaf(col, leafAlpha, uv, posCereus  + vec2(-0.15,  0.14) * lC,  2.35, 0.24 * mix(0.68, 1.0, bloomCereus),  0.064,  0.08, px, overlay, lumaKey);
    paintLeaf(col, leafAlpha, uv, posCereus  + vec2( 0.14,  0.14) * lC,  0.85, 0.21 * mix(0.68, 1.0, bloomCereus),  0.056, -0.07, px, overlay, lumaKey);
    paintLeaf(col, leafAlpha, uv, posLily    + vec2( 0.16, -0.14) * lL, -0.68, 0.25 * mix(0.68, 1.0, bloomLily),    0.064,  0.08, px, overlay, lumaKey);
    paintLeaf(col, leafAlpha, uv, posLily    + vec2(-0.12, -0.16) * lL, -2.25, 0.21 * mix(0.68, 1.0, bloomLily),    0.056, -0.06, px, overlay, lumaKey);
    paintLeaf(col, leafAlpha, uv, posPassion + vec2(-0.08,  0.10) * lP,  2.65, 0.19 * mix(0.68, 1.0, bloomPassion), 0.050,  0.06, px, overlay, lumaKey);
    paintLeaf(col, leafAlpha, uv, posLotus   + vec2( 0.10,  0.06) * lB,  0.34, 0.19 * mix(0.68, 1.0, bloomLotus),   0.050, -0.06, px, overlay, lumaKey);

    // 3. Three periphery unfurling botanical buds pointing gracefully outward from the bouquet!
    renderUnfurlingBud(col, uv, vec2( 0.03,  0.26),  1.42 + 0.05 * sin(swayT),        0.175, bud1Unfurl, 0, px, overlay, lumaKey);
    renderUnfurlingBud(col, uv, vec2(-0.62,  0.23),  2.52 + 0.05 * cos(swayT + 1.0),  0.185, bud2Unfurl, 1, px, overlay, lumaKey);
    renderUnfurlingBud(col, uv, vec2( 0.62, -0.25), -0.58 + 0.05 * sin(swayT + 2.0),  0.175, bud3Unfurl, 2, px, overlay, lumaKey);

    // 4. Secondary accent blooms (back-to-midground depth layering)
    renderBlueLotus(col, uv, posLotus,   0.205, bloomLotus,   0.24 + u_audioTime * 0.03, px, overlay, lumaKey);
    renderAmberDahlia(col, uv, posDahlia, 0.185, bloomDahlia, -0.18 - u_audioTime * 0.03, px, overlay, lumaKey);

    // 5. Twin Hero Blooms + Featured Passionflower!
    renderCereus(col, uv, posCereus, 0.305, bloomCereus, 0.12 + u_audioTime * 0.025, px, overlay, lumaKey);
    renderPassionflower(col, uv, posPassion, 0.215, bloomPassion, 0.15 + u_audioTime * 0.035, px, overlay, lumaKey);
    renderStargazerLily(col, uv, posLily, 0.320, bloomLily, 0.28 - u_audioTime * 0.022, px, overlay, lumaKey);

    // 6. Floating golden pollen motes & prism glow
    vec3 pollen = renderPollenMotes(uv, posCereus, posLily, posPassion, posLotus, posDahlia);
    col += pollen;

    // Gentle filmic shoulder to protect luminous pearl-white highlights without washing out saturated crimson/cobalt
    col = col / (1.0 + max(col - 0.85, 0.0) * 0.42);
    return clamp(col, 0.0, 1.0);
}
