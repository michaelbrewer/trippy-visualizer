// Synth Runner — Original audio-reactive 16-bit side-scrolling platformer (OpenGL 4.1 GLSL)
// Works standalone (vibrant retro sky & equalizer hills) AND as a Layer 2 Overlay (transparent sky over MilkDrop).
// Reacts to: u_bass (hill bounce & pillar glow), u_mid (block/orb shimmer), u_treble (gem glints), u_drum (Hyper-Dash rainbow cape!)

float hash21(vec2 p) {
    p = fract(p * vec2(127.1, 311.7));
    p += dot(p, p + 34.53);
    return fract(p.x * p.y);
}

vec3 rainbow(float t) {
    return 0.55 + 0.45 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

// 12x14 original cyber-visor runner with flowing neon scarf-cape
// Palette: 0=none, 1=violet helmet/suit, 2=cyan glowing visor, 3=dark boots/trim, 4=electric magenta scarf/cape, 5=neon gold accents
int runnerPixel(int px, int py, bool jumping, int runFrame) {
    if (px < 0 || px > 11 || py < 0 || py > 13) return 0;

    // Flowing neon energy scarf/cape trailing behind
    if (px <= 3 && py >= 4 && py <= 9) {
        int wave = jumping ? -1 : (runFrame == 0 ? 1 : 0);
        if (px == 3 && py >= 5 && py <= 7 + max(0, wave)) return 4;
        if (px == 2 && py >= 5 + wave && py <= 8 + max(0, wave)) return 4;
        if (px == 1 && py >= 6 + wave && py <= 8) return 4;
        if (px == 0 && jumping && py >= 5 && py <= 7) return 5;
    }

    // Sleek cyber-helmet (rows 0..4)
    if (py == 0 && px >= 5 && px <= 8) return 1;
    if (py == 1 && px >= 4 && px <= 9) return 1;
    if (py == 2) {
        if (px >= 4 && px <= 6) return 1;
        if (px >= 7 && px <= 10) return 2; // glowing cyan visor
    }
    if (py == 3) {
        if (px >= 4 && px <= 6) return 1;
        if (px >= 7 && px <= 10) return 2;
    }
    if (py == 4 && px >= 4 && px <= 9) return 1;

    // Armored synth-suit torso & raised jump fist (rows 5..9)
    if (jumping && py >= 1 && py <= 3 && px == 11) return 2; // glowing energy fist
    if (jumping && py >= 4 && py <= 6 && px == 10) return 1;

    if (py == 5) {
        if (px >= 4 && px <= 9) return 4; // collar scarf
    }
    if (py == 6 || py == 7) {
        if (px >= 4 && px <= 8) return 1;
        if (py == 6 && px == 6) return 5; // chest core
        if (!jumping && py == 7 && px == 9) return 2;
    }
    if (py == 8) {
        if (px >= 4 && px <= 8) return 5; // belt
    }
    if (py == 9 && px >= 4 && px <= 8) return 1;

    // Animated sprint legs & hover-boots (rows 10..13)
    if (jumping) {
        if (py == 10 && ((px >= 3 && px <= 5) || (px >= 8 && px <= 10))) return 1;
        if (py == 11 && ((px >= 2 && px <= 4) || (px >= 9 && px <= 11))) return 3;
        if (py == 12 && (px == 2 || px == 11)) return 2; // boot thruster sparks
    } else if (runFrame == 0) {
        if (py == 10 && ((px >= 3 && px <= 5) || (px >= 7 && px <= 9))) return 1;
        if (py == 11 && ((px >= 2 && px <= 4) || (px >= 8 && px <= 10))) return 3;
        if (py == 12 && ((px >= 2 && px <= 4) || (px >= 8 && px <= 10))) return 3;
    } else {
        if (py == 10 && px >= 4 && px <= 8) return 1;
        if (py == 11 && px >= 5 && px <= 8) return 3;
        if (py == 12 && px >= 5 && px <= 9) return 3;
    }
    return 0;
}

// 10x8 original bouncing plasma slime bot
int slimePixel(int px, int py, int frame) {
    if (px < 0 || px > 9 || py < 0 || py > 7) return 0;
    int squash = (frame == 0) ? 0 : 1;
    int sy = py - squash;
    if (sy < 0) return 0;
    if (sy == 0 && px >= 3 && px <= 6) return 1;
    if (sy == 1 && px >= 2 && px <= 7) return 1;
    if (sy == 2) {
        if (px == 3 || px == 6) return 2; // bright eyes
        if (px >= 1 && px <= 8) return 1;
    }
    if (sy == 3) {
        if (px == 3 || px == 6) return 3;
        if (px >= 1 && px <= 8) return 1;
    }
    if (sy >= 4 && sy <= 6 && px >= 1 && px <= 8) return 1;
    return 0;
}

// 8x8 star emblem inside floating synth beat-blocks
bool starGlyph(int px, int py) {
    if ((px == 3 || px == 4) && (py >= 1 && py <= 6)) return true;
    if ((py == 3 || py == 4) && (px >= 1 && px <= 6)) return true;
    if ((px == 2 || px == 5) && (py == 2 || py == 5)) return true;
    return false;
}

// Deterministic vault trajectory clearing every synth crystal pillar & bonking star blocks
float runnerJumpHeight(float worldX, out bool isJumping) {
    float sx = mod(worldX, 16.0);
    float h = 0.0;

    if (sx > 2.8 && sx < 7.2) {
        float t = (sx - 2.8) / 4.4;
        h = max(h, sin(t * 3.14159) * (3.15 + u_bass * 0.35));
    }
    if (sx > 7.3 && sx < 9.7) {
        float t = (sx - 7.3) / 2.4;
        h = max(h, sin(t * 3.14159) * 2.15);
    }
    if (sx > 10.6 && sx < 15.0) {
        float t = (sx - 10.6) / 4.4;
        h = max(h, sin(t * 3.14159) * (3.45 + u_drum * 0.45));
    }

    isJumping = h > 0.12;
    return h;
}

vec3 renderScene(vec2 fragCoord) {
    vec2 uv = fragCoord / u_resolution;
    float aspect = u_resolution.x / u_resolution.y;

    float tilesY = 10.0;
    float tilesX = tilesY * aspect;
    float scrollX = u_audioTime * 3.8 + u_time * 1.4;

    vec2 screenTile = vec2(uv.x * tilesX, uv.y * tilesY);
    vec2 world = vec2(screenTile.x + scrollX, screenTile.y);
    float groundY = 1.65;

    // Pure black sky when used as Layer 2 Overlay so base MilkDrop/shaders shine right behind!
    vec3 col = vec3(0.0);
    if (u_blendMode == 0) {
        vec3 skyTop = mix(vec3(0.06, 0.08, 0.28), vec3(0.24, 0.06, 0.44), clamp(u_mid * 0.7, 0.0, 1.0));
        vec3 skyHorizon = mix(vec3(0.14, 0.48, 0.78), vec3(0.88, 0.26, 0.62), clamp(u_bass * 0.55 + u_drum * 0.35, 0.0, 1.0));
        col = mix(skyHorizon, skyTop, smoothstep(0.14, 0.95, uv.y));

        // Drifting neon pixel clouds
        vec2 cloudP = vec2(screenTile.x + scrollX * 0.18, screenTile.y);
        float cId = floor(cloudP.x / 6.5);
        vec2 cLocal = vec2(mod(cloudP.x, 6.5) - 3.25, cloudP.y - (7.4 + sin(cId * 2.3) * 0.9));
        float cloudD = min(
            length(cLocal - vec2(0.0, 0.15)) - 0.68,
            min(length(cLocal - vec2(-0.62, -0.05)) - 0.48, length(cLocal - vec2(0.62, -0.05)) - 0.48)
        );
        if (cloudD < 0.0) {
            col = mix(vec3(0.92, 0.96, 1.0), vec3(0.68, 0.80, 1.0), smoothstep(0.3, -0.4, cLocal.y));
        } else if (cloudD < 0.06) {
            col = mix(col, vec3(0.35, 0.85, 1.0), 0.75);
        }

        // Stylized parallax rounded synth-hills acting as a 24-band spectrum skyline
        for (int layer = 0; layer < 2; layer++) {
            float parallax = (layer == 0) ? 0.24 : 0.46;
            float spacing = (layer == 0) ? 3.2 : 2.6;
            float hx = screenTile.x + scrollX * parallax;
            float hillIdx = floor(hx / spacing);
            float localX = mod(hx, spacing) - spacing * 0.5;

            int sIdx = int(mod(abs(hillIdx * 3.0 + float(layer) * 7.0), 24.0));
            float eqLift = u_spectrum[sIdx] * (1.4 + u_bass * 0.85);
            float baseH = (layer == 0 ? 4.3 : 2.75) + sin(hillIdx * 1.9 + float(layer)) * 0.9 + eqLift;
            float halfW = (layer == 0) ? 1.12 : 0.90;

            float domeCenterY = baseH - halfW;
            bool inStem = abs(localX) < halfW && screenTile.y < domeCenterY && screenTile.y >= groundY;
            bool inDome = length(vec2(localX, screenTile.y - domeCenterY)) < halfW && screenTile.y >= domeCenterY;

            if (inStem || inDome) {
                vec3 hMain = (layer == 0) ? vec3(0.12, 0.46, 0.56) : vec3(0.10, 0.68, 0.54);
                vec3 hShade = (layer == 0) ? vec3(0.06, 0.26, 0.40) : vec3(0.05, 0.42, 0.40);
                vec3 hGlow = (layer == 0) ? vec3(0.28, 0.78, 0.92) : vec3(0.38, 0.96, 0.78);

                vec3 hCol = (localX > halfW * 0.35) ? hShade : hMain;
                vec2 spotUV = fract(vec2((localX + halfW) * 1.1, screenTile.y * 0.72)) - 0.5;
                if (length(spotUV * vec2(1.4, 0.85)) < 0.14 && abs(localX) < halfW * 0.68) {
                    hCol = hGlow;
                }
                float borderDist = (screenTile.y >= domeCenterY)
                    ? abs(length(vec2(localX, screenTile.y - domeCenterY)) - halfW)
                    : abs(abs(localX) - halfW);
                if (borderDist < 0.065) hCol = vec3(0.04, 0.16, 0.24);
                col = hCol;
            }
        }
    }

    float segX = mod(world.x, 16.0);
    float segId = floor(world.x / 16.0);

    // 1. Glowing Synth Crystal Pillars (at segX = 5.0 and segX = 12.8)
    for (int pIdx = 0; pIdx < 2; pIdx++) {
        float pillarCenter = (pIdx == 0) ? 5.0 : 12.8;
        float pillarH = (pIdx == 0) ? 1.85 : 2.25;
        float px = segX - pillarCenter;
        float py = world.y - groundY;

        bool inCap = abs(px) < 0.72 && py >= pillarH - 0.42 && py <= pillarH;
        bool inShaft = abs(px) < 0.56 && py >= 0.0 && py < pillarH - 0.42;

        if (inCap || inShaft) {
            float halfW = inCap ? 0.72 : 0.56;
            float nx = px / halfW;
            vec3 pDark = vec3(0.06, 0.22, 0.46);
            vec3 pMid = vec3(0.10, 0.72, 0.88);
            vec3 pSpec = vec3(0.65, 1.0, 0.98) * (1.0 + u_bass * 0.5);
            vec3 pCol = mix(pMid, pDark, smoothstep(0.05, 0.9, nx));
            pCol = mix(pCol, pSpec, smoothstep(0.28, 0.0, abs(nx + 0.34)));

            // Glowing horizontal circuit band on pillar cap
            if (inCap && abs(py - (pillarH - 0.21)) < 0.07) {
                pCol = vec3(0.95, 0.32, 0.92) * (1.0 + u_bass * 0.6);
            }
            bool onEdge = abs(abs(px) - halfW) < 0.065
                || (inCap && (abs(py - pillarH) < 0.065 || abs(py - (pillarH - 0.42)) < 0.065));
            col = onEdge ? vec3(0.04, 0.10, 0.22) : pCol;
        }
    }

    // Hero world position
    float heroScreenX = tilesX * 0.28;
    float heroWorldX = scrollX + heroScreenX;
    bool heroJumping = false;
    float heroH = runnerJumpHeight(heroWorldX, heroJumping);
    vec2 heroPos = vec2(heroWorldX, groundY + heroH);

    // 2. Floating Neon Circuit Blocks & Central '★' Beat Block (segX = 7.5, 8.5, 9.5)
    float heroSegX = mod(heroWorldX, 16.0);
    float heroSegId = floor(heroWorldX / 16.0);
    bool starBlockJustHit = (segId == heroSegId) && (heroSegX > 8.15 && heroSegX < 10.6);
    float blockBump = 0.0;
    if (starBlockJustHit) {
        float bt = clamp((heroSegX - 8.15) / 0.75, 0.0, 1.0);
        blockBump = sin(bt * 3.14159) * 0.35;
    }

    for (int bIdx = 0; bIdx < 3; bIdx++) {
        float bx = 7.5 + float(bIdx) * 1.0;
        bool isStar = (bIdx == 1);
        float by = groundY + 3.55 + (isStar ? blockBump : 0.0);
        vec2 bp = vec2(segX - bx, world.y - by);

        if (abs(bp.x) < 0.48 && abs(bp.y) < 0.48) {
            vec2 bUV = (bp + 0.48) / 0.96;
            int px = int(floor(bUV.x * 8.0));
            int py = int(floor((1.0 - bUV.y) * 8.0));
            bool border = (px == 0 || px == 7 || py == 0 || py == 7);

            if (isStar) {
                vec3 gold = mix(vec3(1.0, 0.65, 0.12), vec3(1.0, 0.96, 0.45), 0.5 + 0.5 * sin(u_time * 7.0 + u_mid * 4.0));
                if (starBlockJustHit && heroSegX > 8.6) gold = vec3(0.32, 0.28, 0.46);
                col = border ? vec3(0.18, 0.08, 0.24) : gold;
                if (!border && starGlyph(px, py)) {
                    col = vec3(1.0, 1.0, 1.0);
                }
            } else {
                vec3 tileCol = vec3(0.42, 0.22, 0.72) * (0.95 + u_mid * 0.3);
                bool seam = (py == 3 || py == 7) || (py < 3 && px == 4) || (py > 3 && px == 2);
                col = (border || seam) ? vec3(0.14, 0.06, 0.28) : tileCol;
            }
        }
    }

    // Popping energy orb when runner bonks the ★ block
    if (starBlockJustHit) {
        float ct = clamp((heroSegX - 8.15) / 2.2, 0.0, 1.0);
        if (ct < 0.92) {
            float orbY = groundY + 4.2 + sin(ct * 3.14159) * 1.9;
            vec2 op = vec2(segX - 8.5, world.y - orbY);
            float d = length(op);
            if (d < 0.28) {
                col = vec3(0.55, 1.0, 0.98) * (1.2 + u_drum * 0.6);
            }
            col += vec3(0.25, 0.92, 1.0) * exp(-d * 4.2) * (1.0 - ct) * 1.2;
        }
    }

    // 3. Arched Floating Rotating Neon Diamond Shards over Pillar #1
    for (int cIdx = 0; cIdx < 3; cIdx++) {
        float cx = 4.2 + float(cIdx) * 0.8;
        float cy = groundY + 3.45 + (cIdx == 1 ? 0.45 : 0.0) + sin(u_time * 5.0 + float(cIdx)) * 0.08;
        bool collected = (segId < heroSegId) || (segId == heroSegId && heroSegX > cx + 0.15);
        vec2 cp = vec2(segX - cx, world.y - cy);
        if (!collected) {
            float spinW = max(0.08, abs(cos(u_time * 6.5 + float(cIdx) * 0.8)) * 0.26);
            float d = abs(cp.x / spinW) + abs(cp.y / 0.34); // diamond SDF
            if (d < 1.0) {
                col = (d > 0.72) ? vec3(0.15, 0.65, 0.95) : vec3(0.55, 0.98, 1.0) * (1.0 + u_treble * 0.45);
            }
            col += vec3(0.25, 0.95, 1.0) * exp(-length(cp) * 5.5) * (0.35 + u_treble * 0.65);
        } else if (segId == heroSegId && heroSegX - cx < 1.1) {
            float age = heroSegX - cx;
            float ring = exp(-abs(length(cp) - age * 0.7) * 18.0) * (1.0 - age / 1.1);
            col += vec3(0.45, 0.98, 1.0) * ring * 1.4;
        }
    }

    // 4. Bouncing Plasma Slime Bot patrolling between pillars
    float slimeX = 10.6 + sin(u_audioTime * 1.3 + segId) * 0.85;
    vec2 ep = vec2(segX - slimeX, world.y - groundY);
    if (ep.x > -0.45 && ep.x < 0.45 && ep.y >= 0.0 && ep.y < 0.75) {
        int epx = int(floor((ep.x + 0.45) / 0.9 * 10.0));
        int epy = int(floor((1.0 - ep.y / 0.75) * 8.0));
        int eFrame = int(mod(floor(u_audioTime * 5.5), 2.0));
        int cid = slimePixel(epx, epy, eFrame);
        if (cid == 1) col = vec3(1.0, 0.22, 0.68) * (0.95 + u_bass * 0.35);
        else if (cid == 2) col = vec3(1.0);
        else if (cid == 3) col = vec3(0.12, 0.04, 0.22);
    }

    // 5. Neon-Edged Retro Platform Ground + Bass Spectrum Lip
    if (world.y < groundY) {
        float depth = groundY - world.y;
        int gSpecIdx = int(clamp(uv.x * 23.0, 0.0, 23.0));
        float gSpec = u_spectrum[gSpecIdx];

        if (depth < 0.34) {
            float scallop = sin(world.x * 10.0) * 0.04;
            bool topHighlight = depth < 0.11;
            bool darkTrim = depth > 0.28 + scallop;
            col = topHighlight
                ? vec3(0.32, 1.0, 0.82) * (1.0 + u_bass * 0.35 + gSpec * 0.35)
                : (darkTrim ? vec3(0.06, 0.32, 0.36) : vec3(0.10, 0.78, 0.64));
        } else {
            vec2 gTile = floor(vec2(world.x * 1.4, world.y * 1.4));
            vec2 gFrac = fract(vec2(world.x * 1.4, world.y * 1.4));
            float checker = mod(gTile.x + gTile.y, 2.0);
            vec3 soil = mix(vec3(0.24, 0.14, 0.42), vec3(0.17, 0.09, 0.32), checker);
            if (gFrac.x < 0.07 || gFrac.y < 0.07) soil *= 0.62;
            soil += vec3(0.22, 0.88, 1.0) * gSpec * 0.22 * smoothstep(1.3, 0.34, depth);
            col = soil;
        }
    }

    // 6. Cyber-Visor Runner + Hyper-Dash Rainbow Trail on Drum Hits
    vec2 hp = world - heroPos;
    float hyperDash = smoothstep(0.18, 0.72, u_drum);

    if (hp.x < 0.2 && hp.x > -2.2 && abs(hp.y - 0.65) < 0.95) {
        float trailD = length(vec2((hp.x + 0.7) * 0.55, (hp.y - 0.65) * 1.3));
        float trail = exp(-trailD * 3.8) * (0.28 + hyperDash * 0.95 + (heroJumping ? 0.25 : 0.0));
        col += rainbow(u_time * 1.8 - hp.x * 0.5) * trail;
    }

    if (hp.x > -0.62 && hp.x < 0.62 && hp.y >= 0.0 && hp.y < 1.42) {
        int px = int(floor((hp.x + 0.62) / 1.24 * 12.0));
        int py = int(floor((1.0 - hp.y / 1.42) * 14.0));
        int runFrame = int(mod(floor(u_audioTime * 11.0), 2.0));
        int pid = runnerPixel(px, py, heroJumping, runFrame);
        if (pid > 0) {
            vec3 cHero = vec3(1.0);
            if (pid == 1) cHero = vec3(0.52, 0.24, 0.98);       // violet synth armor
            else if (pid == 2) cHero = vec3(0.22, 0.98, 1.0);   // glowing cyan visor
            else if (pid == 3) cHero = vec3(0.14, 0.10, 0.26);  // hover-boots
            else if (pid == 4) cHero = vec3(1.0, 0.20, 0.72);   // flowing magenta scarf
            else if (pid == 5) cHero = vec3(1.0, 0.88, 0.24);   // gold energy accents

            cHero = mix(cHero, rainbow(u_time * 4.5 + hp.y * 0.9) * 1.25, hyperDash * 0.6);
            col = cHero;
        }
    }

    if (u_blendMode == 0) {
        col *= 0.94 + 0.06 * sin(fragCoord.y * 1.4);
    }

    return clamp(col, 0.0, 1.0);
}
