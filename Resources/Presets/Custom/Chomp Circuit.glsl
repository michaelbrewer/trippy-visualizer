// Chomp Circuit — Original audio-reactive neon maze arcade visualization (OpenGL 4.1 GLSL)
// Reacts to: u_bass (circuit wall glow & tempo), u_mid (data node pulse), u_treble (drone visors), u_drum (overload surge mode!)

const int MAZE_W = 19;
const int MAZE_H = 15;

// 19-bit symmetric circuit corridor bitmasks (1 = wall, 0 = open corridor)
int mazeRowBits(int y) {
    if (y == 0 || y == 14) return 524287;
    if (y == 1 || y == 4 || y == 10 || y == 13) return 262145;
    if (y == 2 || y == 3 || y == 11 || y == 12) return 384477;
    if (y == 5 || y == 9) return 381021;
    if (y == 6 || y == 8) return 268097;
    if (y == 7) return 382301;
    return 524287;
}

bool isWall(int x, int y) {
    if (x < 0 || x >= MAZE_W || y < 0 || y >= MAZE_H) return true;
    return ((mazeRowBits(y) >> x) & 1) == 1;
}

// Closed 72-tile corridor patrol route strictly along open corridors
void sampleRoute(float dist, out vec2 pos, out vec2 dir) {
    float d = mod(dist, 72.0);
    if (d < 16.0) { pos = vec2(1.0 + d, 1.0); dir = vec2(1.0, 0.0); return; } d -= 16.0;
    if (d < 3.0)  { pos = vec2(17.0, 1.0 + d); dir = vec2(0.0, 1.0); return; } d -= 3.0;
    if (d < 4.0)  { pos = vec2(17.0 - d, 4.0); dir = vec2(-1.0, 0.0); return; } d -= 4.0;
    if (d < 6.0)  { pos = vec2(13.0, 4.0 + d); dir = vec2(0.0, 1.0); return; } d -= 6.0;
    if (d < 4.0)  { pos = vec2(13.0 + d, 10.0); dir = vec2(1.0, 0.0); return; } d -= 4.0;
    if (d < 3.0)  { pos = vec2(17.0, 10.0 + d); dir = vec2(0.0, 1.0); return; } d -= 3.0;
    if (d < 16.0) { pos = vec2(17.0 - d, 13.0); dir = vec2(-1.0, 0.0); return; } d -= 16.0;
    if (d < 3.0)  { pos = vec2(1.0, 13.0 - d); dir = vec2(0.0, -1.0); return; } d -= 3.0;
    if (d < 4.0)  { pos = vec2(1.0 + d, 10.0); dir = vec2(1.0, 0.0); return; } d -= 4.0;
    if (d < 6.0)  { pos = vec2(5.0, 10.0 - d); dir = vec2(0.0, -1.0); return; } d -= 6.0;
    if (d < 4.0)  { pos = vec2(5.0 - d, 4.0); dir = vec2(-1.0, 0.0); return; } d -= 4.0;
    pos = vec2(1.0, 4.0 - d); dir = vec2(0.0, -1.0);
}

void sampleInnerRoute(float dist, out vec2 pos, out vec2 dir) {
    float d = mod(dist, 28.0);
    if (d < 8.0) { pos = vec2(5.0 + d, 4.0); dir = vec2(1.0, 0.0); return; } d -= 8.0;
    if (d < 6.0) { pos = vec2(13.0, 4.0 + d); dir = vec2(0.0, 1.0); return; } d -= 6.0;
    if (d < 8.0) { pos = vec2(13.0 - d, 10.0); dir = vec2(-1.0, 0.0); return; } d -= 8.0;
    pos = vec2(5.0, 10.0 - d); dir = vec2(0.0, -1.0);
}

float routeProgressForCell(int x, int y) {
    if (y == 1 && x >= 1 && x <= 17) return float(x - 1);
    if (x == 17 && y > 1 && y <= 4) return 16.0 + float(y - 1);
    if (y == 4 && x >= 13 && x < 17) return 19.0 + float(17 - x);
    if (x == 13 && y > 4 && y <= 10) return 23.0 + float(y - 4);
    if (y == 10 && x > 13 && x <= 17) return 29.0 + float(x - 13);
    if (x == 17 && y > 10 && y <= 13) return 33.0 + float(y - 10);
    if (y == 13 && x >= 1 && x < 17) return 36.0 + float(17 - x);
    if (x == 1 && y >= 10 && y < 13) return 52.0 + float(13 - y);
    if (y == 10 && x > 1 && x <= 5) return 55.0 + float(x - 1);
    if (x == 5 && y >= 4 && y < 10) return 59.0 + float(10 - y);
    if (y == 4 && x >= 1 && x < 5) return 65.0 + float(5 - x);
    if (x == 1 && y > 1 && y < 4) return 69.0 + float(4 - y);
    return -1.0;
}

// Original geometric neon security visor-drone (faceted hexagon chassis + scanning cyber-visor)
vec3 drawCyberDrone(vec2 gridPos, vec2 center, vec2 dir, vec3 baseColor, bool overloaded, float flash) {
    vec2 p = gridPos - center;
    float r = length(p);
    if (r > 1.2) return vec3(0.0);

    // Subtle hover bob + faceted hexagonal hull SDF
    p.y += sin(u_audioTime * 7.0 + center.x) * 0.03;
    vec2 q = abs(p);
    float hexD = max(q.x * 0.866 + q.y * 0.5, q.y) - 0.40;

    vec3 bodyCol = overloaded
        ? mix(vec3(0.10, 0.42, 1.0), vec3(0.95, 0.98, 1.0), flash)
        : baseColor;

    vec3 col = bodyCol * exp(-r * 3.8) * (0.38 + u_bass * 0.45);

    if (hexD < 0.0) {
        // Dark core with neon bevel border
        float rim = smoothstep(-0.12, -0.01, hexD);
        col = mix(bodyCol * 0.55, bodyCol * (1.25 + u_mid * 0.35), rim);

        // Glowing directional scanner visor slit
        vec2 visorCenter = dir * 0.07 + vec2(0.0, 0.04);
        vec2 vp = p - visorCenter;
        if (abs(vp.x) < 0.25 && abs(vp.y) < 0.075) {
            float scan = 0.7 + 0.3 * sin(vp.x * 28.0 + u_time * 14.0);
            col = overloaded
                ? vec3(1.0, 0.85, 0.45) * scan
                : vec3(0.95, 1.0, 1.0) * (1.1 + u_treble * 0.5) * scan;
        }
    }
    return col;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 normUV = fragCoord / u_resolution;
    vec2 centered = normUV * 2.0 - 1.0;
    float crtR2 = dot(centered, centered);
    centered *= 1.0 + crtR2 * 0.055;
    vec2 uv = centered * 0.5 + 0.5;

    if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
        return vec3(0.0);
    }

    float aspect = u_resolution.x / u_resolution.y;
    float mazeAspect = float(MAZE_W) / float(MAZE_H);
    vec2 boardUV = uv;
    if (aspect > mazeAspect) {
        boardUV.x = (boardUV.x - 0.5) * (aspect / mazeAspect) + 0.5;
    } else {
        boardUV.y = (boardUV.y - 0.5) * (mazeAspect / aspect) + 0.5;
    }
    boardUV = (boardUV - 0.5) * 1.12 + 0.5;

    vec3 col = (u_blendMode == 0) ? vec3(0.012, 0.008, 0.032) : vec3(0.0);
    if (u_blendMode == 0) {
        int edgeSpecIdx = int(clamp(uv.x * 23.0, 0.0, 23.0));
        float bgPulse = exp(-abs(uv.y - 0.5) * 2.5) * u_spectrum[edgeSpecIdx] * 0.16;
        col += mix(vec3(0.15, 0.04, 0.4), vec3(0.05, 0.45, 0.75), uv.x) * bgPulse;
    }

    if (boardUV.x >= 0.0 && boardUV.x <= 1.0 && boardUV.y >= 0.0 && boardUV.y <= 1.0) {
        vec2 gridPos = boardUV * vec2(float(MAZE_W), float(MAZE_H));
        ivec2 cell = ivec2(floor(gridPos));
        vec2 cellF = fract(gridPos) - 0.5;

        float runnerDist = u_audioTime * 4.2 + u_time * 1.8;
        float runnerLoopPos = mod(runnerDist, 72.0);
        vec2 orbPos, orbDir;
        sampleRoute(runnerDist, orbPos, orbDir);
        orbPos += 0.5;

        float surgePulse = smoothstep(0.28, 0.75, u_drum) + smoothstep(0.75, 0.95, sin(u_time * 0.45));
        bool overloaded = surgePulse > 0.35;
        float flash = 0.5 + 0.5 * sin(u_time * 22.0);

        // 1. Neon circuit board walls
        if (isWall(cell.x, cell.y)) {
            bool wL = isWall(cell.x - 1, cell.y);
            bool wR = isWall(cell.x + 1, cell.y);
            bool wD = isWall(cell.x, cell.y - 1);
            bool wU = isWall(cell.x, cell.y + 1);

            float edgeDist = 1.0;
            if (!wL) edgeDist = min(edgeDist, cellF.x + 0.5);
            if (!wR) edgeDist = min(edgeDist, 0.5 - cellF.x);
            if (!wD) edgeDist = min(edgeDist, cellF.y + 0.5);
            if (!wU) edgeDist = min(edgeDist, 0.5 - cellF.y);

            float neonLine = exp(-abs(edgeDist - 0.14) * 26.0);
            float innerFill = smoothstep(0.18, 0.45, edgeDist);

            int wallSpecIdx = int(clamp((float(cell.x) / float(MAZE_W)) * 23.0, 0.0, 23.0));
            float wallSpec = u_spectrum[wallSpecIdx];

            vec3 wallHue = mix(vec3(0.10, 0.42, 1.0), vec3(0.78, 0.14, 1.0), clamp(u_mid * 0.7 + wallSpec * 0.5, 0.0, 1.0));
            if (overloaded) wallHue = mix(wallHue, vec3(0.1, 0.98, 0.92), 0.55);

            col += wallHue * neonLine * (1.15 + u_bass * 0.85 + u_drum * 0.7);
            if (u_blendMode == 0) col += wallHue * 0.12 * innerFill;
        } else {
            // 2. Data nodes & corner surge capacitors
            float dotD = length(cellF);
            bool isSurgeNode = (cell.x == 1 || cell.x == 17) && (cell.y == 1 || cell.y == 13);
            bool isCenterCore = (cell.x >= 7 && cell.x <= 11 && cell.y >= 6 && cell.y <= 8);

            float cellRoute = routeProgressForCell(cell.x, cell.y);
            bool eaten = false;
            if (cellRoute >= 0.0) {
                float behind = mod(runnerLoopPos - cellRoute + 72.0, 72.0);
                eaten = (behind > 0.3 && behind < 42.0);
            }

            if (!isCenterCore && !eaten) {
                if (isSurgeNode) {
                    float pulse = 0.24 + 0.07 * sin(u_time * 9.0) + u_bass * 0.07;
                    float glow = exp(-dotD * 5.0) * (0.7 + u_drum * 0.9);
                    float core = smoothstep(pulse, pulse - 0.05, dotD);
                    col += vec3(0.35, 1.0, 0.85) * (core * 1.4 + glow);
                } else {
                    int sIdx = int(clamp((float(cell.x) / float(MAZE_W)) * 23.0, 0.0, 23.0));
                    float dotR = 0.095 + u_spectrum[sIdx] * 0.045;
                    float core = smoothstep(dotR, dotR - 0.035, dotD);
                    float aura = exp(-dotD * 9.0) * (0.25 + u_mid * 0.45);
                    col += vec3(1.0, 0.85, 0.45) * (core + aura);
                }
            }
        }

        // 3. Chomping golden cyber-orb
        vec2 pm = gridPos - orbPos;
        float pmDist = length(pm);
        float chomp = 0.14 + 0.46 * abs(sin(runnerDist * 3.14159));
        float facing = atan(orbDir.y, orbDir.x);
        float ang = atan(pm.y, pm.x) - facing;
        ang = atan(sin(ang), cos(ang));

        col += vec3(1.0, 0.84, 0.14) * exp(-pmDist * 3.4) * (0.45 + u_bass * 0.55 + u_drum * 0.65);
        if (pmDist < 0.46 && abs(ang) > chomp) {
            float ringGrad = smoothstep(0.18, 0.45, pmDist);
            col = mix(vec3(1.0, 0.98, 0.55), vec3(1.0, 0.78, 0.08), ringGrad) * (1.1 + u_drum * 0.35);
            vec2 eyeOffset = vec2(-orbDir.y, orbDir.x) * 0.16 + orbDir * 0.08;
            if (length(pm - eyeOffset) < 0.055) {
                col = vec3(0.05, 0.02, 0.12);
            }
        }

        // 4. Four neon cyber-drones patrolling the circuit
        vec2 g1Pos, g1Dir, g2Pos, g2Dir, g3Pos, g3Dir, g4Pos, g4Dir;
        sampleRoute(runnerDist - 7.5, g1Pos, g1Dir);
        sampleRoute(runnerDist + 18.0, g2Pos, g2Dir);
        sampleInnerRoute(u_audioTime * 3.1 + 4.0, g3Pos, g3Dir);
        sampleInnerRoute(-u_audioTime * 2.7 + 19.0, g4Pos, g4Dir);

        vec3 drones = vec3(0.0);
        drones += drawCyberDrone(gridPos, g1Pos + 0.5, g1Dir, vec3(1.0, 0.18, 0.34), overloaded, flash);
        drones += drawCyberDrone(gridPos, g2Pos + 0.5, g2Dir, vec3(1.0, 0.35, 0.92), overloaded, flash);
        drones += drawCyberDrone(gridPos, g3Pos + 0.5, g3Dir, vec3(0.08, 0.95, 1.0), overloaded, flash);
        drones += drawCyberDrone(gridPos, g4Pos + 0.5, g4Dir, vec3(1.0, 0.62, 0.12), overloaded, flash);
        col = max(col, drones) + drones * 0.25;
    }

    if (uv.y < 0.065) {
        int bIdx = int(clamp(uv.x * 24.0, 0.0, 23.0));
        float barH = u_spectrum[bIdx] * 0.058 + 0.006;
        if (uv.y < barH) {
            col += mix(vec3(0.15, 0.9, 1.0), vec3(1.0, 0.22, 0.78), uv.x) * 0.75;
        }
    }

    if (u_blendMode == 0) {
        float scan = 0.88 + 0.12 * sin(fragCoord.y * 1.4);
        float vig = smoothstep(1.35, 0.35, crtR2);
        col *= scan * mix(0.65, 1.0, vig);
    }

    return col / (1.0 + col * 0.25);
}
