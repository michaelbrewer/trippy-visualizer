# Trippy Visualizer (macOS Native)

A lightweight native macOS music visualizer built in **Swift + AppKit + SwiftUI + Core Audio + Accelerate (`vDSP`)**, dynamically linked against **[libprojectM v4](https://github.com/projectM-visualizer/projectm)** (MilkDrop engine) with **[Sonic Visualiser](https://www.sonicvisualiser.org/)**-inspired real-time DSP shaping and drum/transient onset detection.

![Trippy Visualizer hero banner showing Flying Between Mountains and layered Black Hole + Star Swarm](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@42bbba3/docs/screenshots/social-preview.jpg)

## Built-In Original Scenes & Layer 2 Blending

All screenshots below are rendered directly from the original MIT-licensed OpenGL 4.1 `.glsl` shaders bundled in `Resources/Presets/Custom/`:

| **Ukiyo-e Woodblock Coast** | **Desert Caravan Dunes** |
| :---: | :---: |
| ![Ukiyo-e Woodblock Coast](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@8a6e82b/docs/screenshots/ukiyo-e-woodblock-coast.png) | ![Desert Caravan Dunes](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@8a6e82b/docs/screenshots/desert-caravan-dunes.png) |
| **Alpine Viaduct Train** | **Rainy Night Train** |
| ![Alpine Viaduct Train](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@8a6e82b/docs/screenshots/alpine-viaduct-train.png) | ![Rainy Night Train](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@8a6e82b/docs/screenshots/rainy-night-train.png) |
| **Abyssal Trench Scroll** | **Papercut Enchanted Forest** |
| ![Abyssal Trench Scroll](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@8a6e82b/docs/screenshots/abyssal-trench-scroll.png) | ![Papercut Enchanted Forest](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@8a6e82b/docs/screenshots/papercut-enchanted-forest.png) |
| **Shan Shui Ink Scroll** | **Exotic Bloom Cycle** |
| ![Shan Shui Ink Scroll](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@c817f6c/docs/screenshots/shan-shui-ink-scroll.png) | ![Exotic Bloom Cycle](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@c817f6c/docs/screenshots/exotic-bloom-cycle.png) |
| **Midnight Bloom Vortex** | **Spiral Particle Basin** |
| ![Midnight Bloom Vortex](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@c817f6c/docs/screenshots/midnight-bloom-vortex.png) | ![Spiral Particle Basin](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@c817f6c/docs/screenshots/spiral-particle-basin.png) |
| **Singularity Wireframe Funnel** | **Polygonal Wireframe Tunnel** |
| ![Singularity Wireframe Funnel](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@c817f6c/docs/screenshots/singularity-wireframe-funnel.png) | ![Polygonal Wireframe Tunnel](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@c817f6c/docs/screenshots/polygonal-wireframe-tunnel.png) |
| **Sacred Floral Vortex** | **Nocturnal Bloom Cycle** |
| ![Sacred Floral Vortex](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@ed8eb97/docs/screenshots/sacred-floral-vortex.png) | ![Nocturnal Bloom Cycle](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@ed8eb97/docs/screenshots/nocturnal-bloom-cycle.png) |
| **Flying Between Mountains** | **Black Hole** |
| ![Flying Between Mountains](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@5b746a0/docs/screenshots/flying-mountains.png) | ![Black Hole](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@5b746a0/docs/screenshots/black-hole.png) |
| **Kaleidoscope Mandala** | **Cyber Warp Tunnel** |
| ![Kaleidoscope Mandala](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@acc4546/docs/screenshots/kaleidoscope-mandala.png) | ![Cyber Warp Tunnel](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@acc4546/docs/screenshots/cyber-warp-tunnel.png) |
| **Northern Lights** | **Bioluminescent Abyss** |
| ![Northern Lights](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@acc4546/docs/screenshots/northern-lights.png) | ![Bioluminescent Abyss](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@acc4546/docs/screenshots/bioluminescent-abyss.png) |
| **Neon Metropolis** | **Liquid Prism** |
| ![Neon Metropolis](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@acc4546/docs/screenshots/neon-metropolis.png) | ![Liquid Prism](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@acc4546/docs/screenshots/liquid-prism.png) |
| **Lo-Fi Vinyl Hamster** | **Lo-Fi Fireside Cat** |
| ![Lo-Fi Vinyl Hamster](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@ce8ed1b/docs/screenshots/lofi-vinyl-hamster.png) | ![Lo-Fi Fireside Cat](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@ce8ed1b/docs/screenshots/lofi-fireside-cat.png) |
| **Tropical Parrot** | **Layer 2: Milky Way + Tropical Parrot** |
| ![Tropical Parrot](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@ce8ed1b/docs/screenshots/tropical-parrot.png) | ![Layered Milky Way + Tropical Parrot](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@ce8ed1b/docs/screenshots/layered-milky-way-parrot.png) |
| **Layer 2: Black Hole + Star Swarm** | **Layer 2: Milky Way + Chomp Circuit** |
| ![Layered Black Hole + Star Swarm](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@5b746a0/docs/screenshots/layered-black-hole-star-swarm.png) | ![Layered Milky Way + Chomp Circuit](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@5b746a0/docs/screenshots/layered-milky-way-chomp.png) |
| **Milky Way** | **Synth Runner** |
| ![Milky Way](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@5b746a0/docs/screenshots/milky-way.png) | ![Synth Runner](https://cdn.jsdelivr.net/gh/michaelbrewer/trippy-visualizer@5b746a0/docs/screenshots/synth-runner.png) |

## Highlights

- **100% Native macOS App (`TrippyVisualizer.app`)**: No Electron, no browser, no BlackHole virtual driver required (macOS 14.2+, Apple Silicon).
- **Zero-Driver System Audio Capture**: Uses Apple's Core Audio Process Tap (`AudioHardwareCreateProcessTap`) to react directly to Spotify, Apple Music, Tidal, YouTube, or any Mac app—with instant fallback to any microphone or audio interface.
- **MilkDrop Engine (`libprojectM` v4.1.8) + Custom OpenGL 4.1 `.glsl` Shaders**: Ships with 2 original starter `.milk` presets plus 34 original audio-reactive `.glsl` scenes (`Ukiyo-e Woodblock Coast`, `Desert Caravan Dunes`, `Alpine Viaduct Train`, `Rainy Night Train`, `Abyssal Trench Scroll`, `Papercut Enchanted Forest`, `Shan Shui Ink Scroll`, `Exotic Bloom Cycle`, `Midnight Bloom Vortex`, `Stained-Glass Bloom Bouquet`, `Moonlight Bloom Conservatory`, `Sacred Floral Vortex`, `Nocturnal Bloom Cycle`, `Spiral Particle Basin`, `Singularity Wireframe Funnel`, `Spiky Resonance Orb`, `Polygonal Wireframe Tunnel`, `Radial Pulse EQ Tunnel`, `Fiber-Optic Cascade`, `Black Hole`, `Flying Between Mountains`, `Milky Way`, `Cyber Warp Tunnel`, `Kaleidoscope Mandala`, `Bioluminescent Abyss`, `Northern Lights`, `Neon Metropolis`, `Liquid Prism`, `Lo-Fi Vinyl Hamster`, `Lo-Fi Fireside Cat`, `Tropical Parrot`, `Synth Runner`, `Chomp Circuit`, `Star Swarm`). Load thousands of community `.milk` presets or your own `.glsl` shaders anytime via `⌘O`.
- **Layer 2 GPU Blending**: Layer any `.glsl` scene (like `Chomp Circuit`, `Star Swarm`, or `Synth Runner`) directly on top of MilkDrop or another custom scene with **Crisp** (luma-key), **Screen**, or **Glow** (additive) blending and an Opacity slider.
- **Sonic Visualiser-Inspired Reactivity Tuning**:
  - Real-time Accelerate (`vDSP`) 3-band biquad EQ (**Bass / Mid / Treble**) shapes the signal fed into the visualizer *without* altering your speakers.
  - 1024-pt Hann-windowed FFT + log-magnitude half-wave rectified **Spectral Flux drum/transient onset detector** drives tunable **Drum Punch**, optional drop-synced hard cuts, and live 24-band spectrum + band/drum meters.
- **Dual-Screen Mode (`D` / `⌘D`):** When 2+ displays are connected, send full-bleed visuals to an external monitor, TV, or projector while keeping a private **Controls** window on your MacBook—with automatic hot-unplug recovery.
- **Song-Matched Visuals, Media Remote & Setlist Player (`Songs` tab):**
  - **Auto-Follow:** Detects live tracks from Apple Music & Spotify, adds a slim top-bar `⏮ ⏯ ⏭` remote + 1-click **Pin Visual to Song**, and queues visuals to switch on track changes.
  - **Setlist Mini Player:** Drag-and-drop local audio files (MP3/M4A/FLAC/WAV played natively with zero-latency DSP tapping) or import Apple Music user/subscription playlists, and pair each song row 1-to-1 with its own Base Visual + Layer 2 Overlay.
- **Procedural Ambient Sound Bed (`Sound` tab):** Layer zero-asset real-time **Vinyl**, **Rain**, **Fire**, **Ocean**, **Pink**, or **Brown** noise underneath your music (with optional **Match Scene** auto-pairing) on a dedicated `AVAudioEngine` strictly isolated from the visualizer's beat/drum detection.
- **Cycle or Stay**: Lock onto one visualization (`Space` / `L`) or auto-cycle with smooth MilkDrop blends, shuffle, favorites, and search.

## Install

### Option 1 — Build from Source (Recommended)

Requires **macOS 14.2+** (Apple Silicon), **Xcode / Swift**, and **CMake** (`brew install cmake`).

```bash
git clone https://github.com/michaelbrewer/trippy-visualizer.git
cd trippy-visualizer
./scripts/build-app.sh
open TrippyVisualizer.app
```

`build-app.sh` downloads and SHA-256-verifies `libprojectM` v4.1.8, builds `libprojectM-4.dylib` dynamically into `Contents/Frameworks/`, bundles the original `.glsl` scenes and starter `.milk` presets, and signs `TrippyVisualizer.app`.

### Option 2 — Homebrew Cask

Install via this repository's Homebrew Cask ([Casks/trippy-visualizer.rb](Casks/trippy-visualizer.rb)):

```bash
brew tap michaelbrewer/trippy-visualizer https://github.com/michaelbrewer/trippy-visualizer
brew install --cask trippy-visualizer
xattr -dr com.apple.quarantine /Applications/TrippyVisualizer.app
```

### Option 3 — GitHub Releases DMG

Download `TrippyVisualizer-<version>.dmg` from [Releases](https://github.com/michaelbrewer/trippy-visualizer/releases), drag **TrippyVisualizer.app** into `/Applications`, and clear the Gatekeeper quarantine attribute (needed while release DMGs are ad-hoc signed rather than notarized with a paid Apple Developer ID):

```bash
xattr -dr com.apple.quarantine /Applications/TrippyVisualizer.app
```

> [!NOTE]
> **First Launch Permission**: macOS prompts for **System Audio Recording** so the Core Audio Process Tap can hear your music. If visuals stay still while music plays, click **Settings** in the HUD banner (*System Settings → Privacy & Security → Screen & System Audio Recording*), enable **Trippy Visualizer**, and click **Retry**.

### Running Tests

```bash
swift test
```

## Adding Community MilkDrop Presets (`.milk`)

Third-party MilkDrop packs are kept out of this git repository so licensing stays clean, but adding hundreds or thousands of classic `.milk` presets takes one step:

### Option A: One-command local fetch script
```bash
# Fetch ~550 classic MilkDrop Original presets locally
./scripts/fetch-milkdrop-presets.sh original

# Optional: fetch the ~9,800 curated Cream of the Crop pack
./scripts/fetch-milkdrop-presets.sh cream

# Optional: fetch MilkDrop texture pack for texture-based presets
./scripts/fetch-milkdrop-presets.sh textures

# Rebuild your local app bundle so they're included automatically
./scripts/build-app.sh
```

### Option B: Load any existing MilkDrop 2 / 3 / projectM folder in-app
1. Download or unzip any preset collection (e.g. [MilkDrop Original](https://github.com/projectM-visualizer/presets-milkdrop-original), [Cream of the Crop](https://github.com/projectM-visualizer/presets-cream-of-the-crop), or an existing MilkDrop 3 `presets` directory).
2. In **Trippy Visualizer**, press **`⌘O`** (or click **Folder…** in Controls) and pick that folder.
3. If a `textures/` (or `Milkdrop-Textures/`) folder exists alongside the presets, Trippy Visualizer automatically registers it as a texture search path.

## Writing Your Own Custom `.glsl` Visualizations

Drop any `.glsl` file into `Resources/Presets/Custom` (or gitignored `Resources/Presets/Local` for personal local-only builds, or any folder opened with `⌘O`) implementing:

```glsl
vec3 renderScene(vec2 fragCoord) {
    // Injected uniforms:
    // u_resolution (vec2), u_time (float), u_audioTime (float)
    // u_bass, u_mid, u_treble, u_drum, u_beatCount (float)
    // u_spectrum[24] (float[24]), u_blendMode (int: 0=base, 1..3=overlay), u_opacity (float)
    vec2 uv = fragCoord / u_resolution;
    return vec3(uv, 0.5 + 0.5 * u_bass);
}
```

## Packaging a `.dmg` Release

```bash
# Build a clean open-source DMG (omits local third-party .milk packs)
./scripts/package-dmg.sh

# Signed + Apple notarized release (requires Apple Developer ID & notarytool profile)
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="your-notary-profile" \
./scripts/package-dmg.sh
```

> If distributing unsigned/ad-hoc `.dmg` builds, recipients may need `xattr -dr com.apple.quarantine /Applications/TrippyVisualizer.app` to bypass macOS Gatekeeper.

## Keyboard Shortcuts

| Key | Action |
| --- | --- |
| `Space` or `L` | Toggle **Stay (Lock)** vs **Auto-Cycle** |
| `→` or `N` | Next visualization |
| `←` or `P` | Previous visualization |
| `R` | Random visualization |
| `S` | Favorite / unfavorite current visualization |
| `C` or `⌘,` | Show / hide right settings panel (keeps top bar) |
| `D` or `⌘D` | Toggle **Dual-Screen Mode** (visuals on external display, controls on main screen; requires 2+ displays) |
| `O` | Cycle Layer 2 Overlay (`Off` → custom scenes) |
| `H` or `Tab` | Show / hide entire translucent HUD |
| `F` / `Esc` | Toggle native macOS Fullscreen (`Esc` exits fullscreen cleanly) |
| `⌘O` | Load a custom folder of `.milk` / `.glsl` presets |

## Architecture

| Path | Role |
| --- | --- |
| `Sources/AudioDSP/` | Accelerate (`vDSP`) 3-band biquad EQ, spectral-flux drum onset detector & stereo ring buffer |
| `Sources/CProjectM/` | C module shim dynamically linking `libprojectM-4.dylib` (LGPL-2.1) |
| `Sources/TrippyVisualizer/` | Native AppKit/SwiftUI app, Core Audio Process Tap capture, OpenGL 4.1 renderer & Layer 2 GLSL blender |
| `Resources/Presets/Custom/` | 34 original MIT-licensed `.glsl` scenes |
| `Resources/Presets/Starter/` | 2 original MIT-licensed `.milk` starter presets |
| `Tests/AudioDSPTests/` | DSP EQ/onset/ring-buffer tests + headless OpenGL 4.1 GLSL compile tests |
| `scripts/` | `setup-projectm.sh` (SHA-256 verified), `build-app.sh`, `package-dmg.sh`, `fetch-milkdrop-presets.sh` |

## License

Trippy Visualizer's source code and original `.glsl` / starter `.milk` presets are MIT licensed ([LICENSE](LICENSE)). It dynamically links **libprojectM** under **LGPL-2.1-or-later** ([THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)).
