// Star Swarm — Original audio-reactive neon CRT arcade shooter (OpenGL 4.1 GLSL)
// Reacts to: u_bass (swarm pulse & shield glow), u_mid (fleet wave color), u_treble (enemy bolts & stars), u_drum (cannon blasts & supernovas!)

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Original 8x6 geometric star-drone sprite bitmasks (3 distinct ship classes, 2 animated engine/wing frames)
bool dronePixel(int kind, int frame, int px, int py) {
    if (px < 0 || px > 7 || py < 0 || py > 5) return false;
    int bits = 0;
    if (kind == 0) { // Delta Interceptor
        if (py == 0) bits = 24;               // ...##...
        else if (py == 1) bits = 60;          // ..####..
        else if (py == 2) bits = 102;         // .##..##.
        else if (py == 3) bits = 255;         // ########
        else if (py == 4) bits = (frame == 0) ? 189 : 153; // #.####.# / #..##..#
        else bits = (frame == 0) ? 129 : 36;  // #......# / ..#..#..
    } else if (kind == 1) { // Diamond Pulse Cruiser
        if (py == 0) bits = 24;               // ...##...
        else if (py == 1) bits = 126;         // .######.
        else if (py == 2) bits = 219;         // ##.##.##
        else if (py == 3) bits = 126;         // .######.
        else if (py == 4) bits = (frame == 0) ? 60 : 102;  // ..####.. / .##..##.
        else bits = (frame == 0) ? 24 : 66;   // ...##... / .#....#.
    } else { // Tri-Core Sentry Drone
        if (py == 0) bits = 153;              // #..##..#
        else if (py == 1) bits = 255;         // ########
        else if (py == 2) bits = 189;         // #.####.#
        else if (py == 3) bits = 126;         // .######.
        else if (py == 4) bits = (frame == 0) ? 90 : 36;   // .#.##.#. / ..#..#..
        else bits = (frame == 0) ? 66 : 129;  // .#....#. / #......#
    }
    return ((bits >> (7 - px)) & 1) == 1;
}

// Original orbital command cruiser (10x4)
bool mothershipPixel(int px, int py) {
    if (px < 0 || px > 9 || py < 0 || py > 3) return false;
    int bits = 0;
    if (py == 0) bits = 120;      // ...####...
    else if (py == 1) bits = 504; // .#######..
    else if (py == 2) bits = 1023;// ##########
    else bits = 342;              // .#.#.#.#..
    return ((bits >> (9 - px)) & 1) == 1;
}

// Autonomous twin-wing defender starfighter (9x5)
bool defenderPixel(int px, int py) {
    if (px < 0 || px > 8 || py < 0 || py > 4) return false;
    int bits = 0;
    if (py == 0) bits = 16;       // ....#....
    else if (py == 1) bits = 56;  // ...###...
    else if (py == 2) bits = 124; // ..#####..
    else if (py == 3) bits = 511; // #########
    else bits = 439;              // ##.###.##
    return ((bits >> (8 - px)) & 1) == 1;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 normUV = fragCoord / u_resolution;
    vec2 c = normUV * 2.0 - 1.0;
    float r2 = dot(c, c);
    c *= 1.0 + r2 * 0.05;
    vec2 uv = c * 0.5 + 0.5;
    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        return vec3(0.0);
    }

    float aspect = u_resolution.x / u_resolution.y;
    float playAspect = 1.35;
    vec2 p = uv;
    if (aspect > playAspect) {
        p.x = (p.x - 0.5) * (aspect / playAspect) + 0.5;
    } else {
        p.y = (p.y - 0.5) * (playAspect / aspect) + 0.5;
    }

    // Transparent background when used as Layer 2 Overlay
    vec3 col = (u_blendMode == 0) ? vec3(0.01, 0.008, 0.028) : vec3(0.0);
    if (u_blendMode == 0) {
        vec2 starUV = uv * vec2(aspect, 1.0);
        for (int layer = 0; layer < 2; layer++) {
            float scale = (layer == 0) ? 55.0 : 105.0;
            float speed = (layer == 0) ? 0.06 : 0.025;
            vec2 sv = starUV * scale + vec2(0.0, u_audioTime * speed * scale);
            vec2 sid = floor(sv);
            vec2 sf = fract(sv) - 0.5;
            float rnd = hash21(sid + float(layer) * 31.0);
            if (rnd > 0.968) {
                float tw = 0.55 + 0.45 * sin(u_time * 5.0 + rnd * 80.0);
                col += vec3(0.65, 0.85, 1.0) * smoothstep(0.28, 0.02, length(sf)) * tw * (0.45 + u_treble * 1.1);
            }
        }
    }

    int specIdx = int(clamp(uv.x * 23.0, 0.0, 23.0));
    float specVal = u_spectrum[specIdx];
    float floorWave = smoothstep(0.012, 0.0, abs(uv.y - (0.075 + specVal * 0.08)));
    col += vec3(0.1, 0.85, 1.0) * floorWave * 0.55;
    if (u_blendMode == 0 && uv.y < 0.075 + specVal * 0.08) {
        col += vec3(0.18, 0.05, 0.35) * (0.35 + specVal * 0.5) * smoothstep(0.0, 0.14, uv.y);
    }

    if (p.x < 0.0 || p.x > 1.0 || p.y < 0.0 || p.y > 1.0) {
        return col;
    }

    float waveDuration = 18.0;
    float waveTime = mod(u_audioTime * 0.85 + u_time * 0.25, waveDuration);
    float waveNum = floor((u_audioTime * 0.85 + u_time * 0.25) / waveDuration);

    float marchStep = floor(u_audioTime * 1.65 + u_beatCount * 0.5);
    int animFrame = int(mod(marchStep, 2.0));
    float formationX = 0.5 + sin(marchStep * 0.26) * 0.135;
    float formationTop = 0.835 - (waveTime / waveDuration) * 0.14;

    float shotClock = u_audioTime * 1.65 + u_time * 0.7;
    float shotIndex = floor(shotClock);
    float shotProgress = fract(shotClock);

    int targetCol = int(mod(floor(hash21(vec2(shotIndex, waveNum + 3.0)) * 9.0), 9.0));
    int nextCol = int(mod(floor(hash21(vec2(shotIndex + 1.0, waveNum + 3.0)) * 9.0), 9.0));
    float targetX = formationX + (float(targetCol) - 4.0) * 0.078;
    float nextTargetX = formationX + (float(nextCol) - 4.0) * 0.078;
    float cannonX = mix(targetX, nextTargetX, smoothstep(0.55, 0.98, shotProgress));
    float cannonY = 0.115;

    // 1. 5x9 Geometric Star Swarm formation + beat-synced explosions
    const int ROWS = 5;
    const int COLS = 9;
    float cellW = 0.078;
    float cellH = 0.068;
    float activeLaserHitY = 0.94;

    for (int row = 0; row < ROWS; row++) {
        for (int colIdx = 0; colIdx < COLS; colIdx++) {
            float order = float(ROWS - 1 - row) * 9.0 + hash21(vec2(float(colIdx) + 7.0, float(row) + waveNum * 13.0)) * 8.5;
            float destroyAt = 0.8 + (order / 45.0) * (waveDuration - 2.4);

            vec2 center = vec2(
                formationX + (float(colIdx) - 4.0) * cellW,
                formationTop - float(row) * cellH
            );

            if (colIdx == targetCol && waveTime < destroyAt) {
                activeLaserHitY = min(activeLaserHitY, center.y);
            }

            float timeSinceDeath = waveTime - destroyAt;
            if (timeSinceDeath >= 0.0) {
                if (timeSinceDeath < 0.75) {
                    vec2 d = p - center;
                    float dist = length(d);
                    float radius = timeSinceDeath * 0.14;
                    float ring = exp(-abs(dist - radius) * 55.0) * (1.0 - timeSinceDeath / 0.75);
                    float ang = atan(d.y, d.x);
                    float rays = pow(max(0.0, cos(ang * 8.0 + float(colIdx))), 4.0);
                    vec3 expCol = mix(vec3(1.0, 0.95, 0.4), vec3(1.0, 0.18, 0.75), timeSinceDeath / 0.75);
                    col += expCol * (ring * 1.4 + rays * exp(-dist * 18.0) * (1.0 - timeSinceDeath / 0.75)) * (1.2 + u_drum * 0.8);
                }
                continue;
            }

            vec2 local = (p - center) / vec2(0.056, 0.042);
            if (abs(local.x) < 0.85 && abs(local.y) < 0.85) {
                int kind = (row == 0) ? 0 : (row <= 2 ? 1 : 2);
                int droneSpecIdx = int(clamp((float(colIdx) / 8.0) * 23.0, 0.0, 23.0));
                float dSpec = u_spectrum[droneSpecIdx];

                vec3 droneCol = (kind == 0)
                    ? vec3(1.0, 0.22, 0.78)
                    : (kind == 1 ? vec3(0.12, 0.95, 1.0) : vec3(0.35, 1.0, 0.48));
                droneCol = mix(droneCol, vec3(1.0, 0.9, 0.35), clamp(u_drum * 0.45 + dSpec * 0.3, 0.0, 1.0));

                col += droneCol * exp(-length(local) * 2.8) * (0.28 + u_bass * 0.45 + dSpec * 0.45);

                if (abs(local.x) < 0.5 && abs(local.y) < 0.5) {
                    int px = int(floor((local.x + 0.5) * 8.0));
                    int py = int(floor((0.5 - local.y) * 6.0));
                    if (dronePixel(kind, animFrame, px, py)) {
                        col = max(col, droneCol * (1.2 + u_mid * 0.4));
                    }
                }
            }
        }
    }

    // 2. Orbital command cruiser sweeping across top on bass surges
    float cruiserCycle = mod(u_time * 0.16, 1.4);
    if (cruiserCycle < 1.0) {
        vec2 cruiserPos = vec2(mix(-0.08, 1.08, cruiserCycle), 0.915);
        vec2 uLocal = (p - cruiserPos) / vec2(0.085, 0.036);
        if (abs(uLocal.x) < 0.9 && abs(uLocal.y) < 0.9) {
            vec3 cruiserCol = vec3(1.0, 0.26, 0.32) * (1.2 + u_bass * 0.8 + u_drum * 0.7);
            col += cruiserCol * exp(-length(uLocal) * 2.6) * 0.55;
            if (abs(uLocal.x) < 0.5 && abs(uLocal.y) < 0.5) {
                int px = int(floor((uLocal.x + 0.5) * 10.0));
                int py = int(floor((0.5 - uLocal.y) * 4.0));
                if (mothershipPixel(px, py)) {
                    col = max(col, cruiserCol);
                }
            }
        }
    }

    // 3. Four glowing neon hex-energy shields
    for (int b = 0; b < 4; b++) {
        vec2 bCenter = vec2(0.2 + float(b) * 0.2, 0.22);
        vec2 bp = p - bCenter;
        bool inShield = abs(bp.x) < 0.048 && abs(bp.y) < 0.022 && (abs(bp.x) + bp.y) < 0.056;
        bool archCut = abs(bp.x) < 0.022 && bp.y < -0.002;
        if (inShield && !archCut) {
            col = max(col, vec3(0.20, 0.96, 0.78) * (0.85 + u_bass * 0.4));
        }
        col += vec3(0.14, 0.88, 0.82) * exp(-length(bp * vec2(1.0, 2.0)) * 22.0) * (0.25 + u_bass * 0.35);
    }

    // 4. Autonomous defender starfighter + upward plasma bolt
    vec2 cLocal = (p - vec2(cannonX, cannonY)) / vec2(0.068, 0.038);
    if (abs(cLocal.x) < 0.9 && abs(cLocal.y) < 0.9) {
        vec3 shipCol = vec3(0.25, 1.0, 0.65) * (1.1 + u_drum * 0.65);
        col += shipCol * exp(-length(cLocal) * 2.8) * 0.45;
        if (abs(cLocal.x) < 0.5 && abs(cLocal.y) < 0.5) {
            int px = int(floor((cLocal.x + 0.5) * 9.0));
            int py = int(floor((0.5 - cLocal.y) * 5.0));
            if (defenderPixel(px, py)) {
                col = max(col, shipCol);
            }
        }
    }

    float boltY = mix(cannonY + 0.025, activeLaserHitY, shotProgress);
    vec2 boltD = p - vec2(targetX, boltY);
    if (shotProgress < 0.95 && abs(boltD.x) < 0.035 && abs(boltD.y) < 0.08) {
        float beam = exp(-abs(boltD.x) * 240.0) * smoothstep(0.032, 0.0, abs(boltD.y));
        col += vec3(0.4, 1.0, 0.9) * beam * (2.0 + u_drum * 1.4);
    }

    // 5. Zig-zag enemy energy bolts raining down on treble energy
    for (int e = 0; e < 3; e++) {
        float eSeed = float(e) * 17.3 + 5.0;
        float eProg = fract(u_audioTime * (0.55 + float(e) * 0.14) + float(e) * 0.37);
        float eCol = floor(hash21(vec2(floor(u_audioTime * 0.55 + float(e)), eSeed)) * 9.0);
        float ex = formationX + (eCol - 4.0) * cellW + sin(p.y * 95.0 + u_time * 12.0) * 0.004;
        float ey = mix(formationTop - 0.18, 0.10, eProg);
        vec2 ed = p - vec2(ex, ey);
        float eBolt = exp(-abs(ed.x) * 220.0) * smoothstep(0.028, 0.0, abs(ed.y));
        col += vec3(1.0, 0.25, 0.52) * eBolt * (1.2 + u_treble * 1.6);
    }

    if (u_blendMode == 0) {
        float scan = 0.87 + 0.13 * sin(fragCoord.y * 1.45);
        float vig = smoothstep(1.38, 0.35, r2);
        col *= scan * mix(0.65, 1.0, vig);
    }

    return col / (1.0 + col * 0.28);
}
