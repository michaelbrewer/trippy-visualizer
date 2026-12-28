import Foundation
import os

/// Procedural ambient background soundscapes synthesized in real time with zero audio files.
/// Designed to run on Trippy Visualizer's own audio output (excluded from the system audio tap)
/// so users hear cozy ambience underneath their music without polluting beat/drum detection.
public enum AmbientNoiseMode: String, CaseIterable, Codable, Equatable, Hashable, Sendable {
    case off = "Off"
    case vinyl = "Vinyl"
    case rain = "Rain"
    case fire = "Fire"
    case ocean = "Ocean"
    case pink = "Pink"
    case brown = "Brown"

    /// Suggests a complementary ambient layer for a visualization name.
    public static func recommendedMode(forPresetName name: String) -> AmbientNoiseMode {
        let lower = name.lowercased()
        if lower.contains("hamster") || lower.contains("vinyl") {
            return .vinyl
        }
        if lower.contains("cat") || lower.contains("fire") || lower.contains("hearth") {
            return .fire
        }
        if lower.contains("parrot") || lower.contains("abyss") || lower.contains("ocean") || lower.contains("tropical") {
            return .ocean
        }
        if lower.contains("northern") || lower.contains("mountain") || lower.contains("metropolis") || lower.contains("cyber") {
            return .rain
        }
        if lower.contains("black hole") || lower.contains("milky") || lower.contains("prism") || lower.contains("mandala") {
            return .brown
        }
        return .pink
    }
}

/// Lock-free / zero-allocation stereo procedural ambient synthesizer for `AVAudioSourceNode`.
/// Only acquires a brief `os_unfair_lock` once per audio render block to snapshot `(mode, volume)`.
public final class AmbientNoiseSynthesizer: @unchecked Sendable {
    private struct ChannelState {
        var rngState: UInt64
        // Paul Kellet 7-state pink noise filter
        var b0: Float = 0
        var b1: Float = 0
        var b2: Float = 0
        var b3: Float = 0
        var b4: Float = 0
        var b5: Float = 0
        var b6: Float = 0
        // Leaky brown integrator + shaping filters
        var brown: Float = 0
        var lp1: Float = 0
        var lp2: Float = 0
        // Sparse impulse state (vinyl dust pops, fire sap crackles, soft rain droplets)
        var impulseCountdown: Int = 600
        var impulseEnv: Float = 0
        var impulseAmp: Float = 0
        var impulseLP: Float = 0
        var dropletPhase: Float = 0
        var dropletFreq: Float = 900
        var dropletEnv: Float = 0
        var dropletCountdown: Int = 2_400

        mutating func nextUniform() -> Float {
            // xorshift64* (fast, deterministic, zero-allocation)
            var x = rngState
            x ^= x >> 12
            x ^= x << 25
            x ^= x >> 27
            rngState = x
            let top24 = UInt32((x &* 2_685_821_657_736_338_717) >> 40)
            return Float(top24) * (1.0 / 16_777_216.0)
        }

        mutating func nextWhite() -> Float {
            nextUniform() * 2.0 - 1.0
        }

        mutating func nextPink() -> Float {
            let white = nextWhite()
            b0 = 0.99886 * b0 + white * 0.0555179
            b1 = 0.99332 * b1 + white * 0.0750759
            b2 = 0.96900 * b2 + white * 0.1538520
            b3 = 0.86650 * b3 + white * 0.3104856
            b4 = 0.55000 * b4 + white * 0.5329522
            b5 = -0.7616 * b5 - white * 0.0168980
            let pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11
            b6 = white * 0.115926
            return pink
        }

        mutating func nextBrown() -> Float {
            let white = nextWhite()
            brown = (brown + white * 0.032) * 0.994
            if brown > 1.0 { brown = 1.0 }
            else if brown < -1.0 { brown = -1.0 }
            return brown * 1.45
        }
    }

    private var paramLock = os_unfair_lock_s()
    private var _mode: AmbientNoiseMode = .off
    private var _volume: Float = 0.30

    // Audio-thread-only synthesis state
    private var leftState = ChannelState(rngState: 0x9E37_79B9_7F4A_7C15)
    private var rightState = ChannelState(rngState: 0xD1B5_4A32_D192_ED03)
    private var smoothedGain: Float = 0
    private var lfoPhase: Double = 0
    private var fireFlickerPhase: Double = 0

    public init(mode: AmbientNoiseMode = .off, volume: Float = 0.30) {
        self._mode = mode
        self._volume = Self.clampVolume(volume)
    }

    public func update(mode: AmbientNoiseMode, volume: Float) {
        let clamped = Self.clampVolume(volume)
        os_unfair_lock_lock(&paramLock)
        _mode = mode
        _volume = clamped
        os_unfair_lock_unlock(&paramLock)
    }

    /// Renders `frameCount` non-interleaved stereo frames into `left` and `right` with zero allocations.
    public func renderStereo(
        left: UnsafeMutablePointer<Float>,
        right: UnsafeMutablePointer<Float>,
        frameCount: Int,
        sampleRate: Double
    ) {
        guard frameCount > 0 else { return }
        let sr = (sampleRate.isFinite && sampleRate >= 8_000) ? sampleRate : 48_000

        os_unfair_lock_lock(&paramLock)
        let mode = _mode
        let targetVolume = (mode == .off) ? Float(0) : _volume
        os_unfair_lock_unlock(&paramLock)

        // ~25 ms exponential gain smoothing prevents clicks when toggling or dragging volume
        let gainAlpha = Float(1.0 - exp(-1.0 / (0.025 * sr)))

        if mode == .off && smoothedGain < 0.0001 {
            smoothedGain = 0
            for i in 0..<frameCount {
                left[i] = 0
                right[i] = 0
            }
            return
        }

        let invSR = 1.0 / sr
        let rainAlpha = Float(1.0 - exp(-2.0 * Double.pi * 1_150.0 * invSR))
        let vinylAlpha = Float(1.0 - exp(-2.0 * Double.pi * 2_400.0 * invSR))
        let fireRumbleAlpha = Float(1.0 - exp(-2.0 * Double.pi * 240.0 * invSR))
        let firePopAlpha = Float(1.0 - exp(-2.0 * Double.pi * 1_600.0 * invSR))
        let oceanMinAlpha = Float(1.0 - exp(-2.0 * Double.pi * 260.0 * invSR))
        let oceanMaxAlpha = Float(1.0 - exp(-2.0 * Double.pi * 1_450.0 * invSR))

        let twoPi = 2.0 * Double.pi

        for i in 0..<frameCount {
            smoothedGain += (targetVolume - smoothedGain) * gainAlpha

            let outL: Float
            let outR: Float

            switch mode {
            case .off:
                outL = 0
                outR = 0

            case .pink:
                outL = leftState.nextPink() * 0.42
                outR = rightState.nextPink() * 0.42

            case .brown:
                outL = leftState.nextBrown() * 0.55
                outR = rightState.nextBrown() * 0.55

            case .vinyl:
                outL = renderVinylSample(state: &leftState, lpAlpha: vinylAlpha, sampleRate: sr)
                outR = renderVinylSample(state: &rightState, lpAlpha: vinylAlpha, sampleRate: sr)

            case .rain:
                outL = renderRainSample(state: &leftState, lpAlpha: rainAlpha, sampleRate: sr)
                outR = renderRainSample(state: &rightState, lpAlpha: rainAlpha, sampleRate: sr)

            case .fire:
                fireFlickerPhase += 0.65 * invSR
                if fireFlickerPhase >= 1.0 { fireFlickerPhase -= 1.0 }
                let sway = Float(0.82 + 0.18 * sin(fireFlickerPhase * twoPi) + 0.08 * sin(fireFlickerPhase * twoPi * 2.7))
                outL = renderFireSample(state: &leftState, rumbleAlpha: fireRumbleAlpha, popAlpha: firePopAlpha, sway: sway, sampleRate: sr)
                outR = renderFireSample(state: &rightState, rumbleAlpha: fireRumbleAlpha, popAlpha: firePopAlpha, sway: sway, sampleRate: sr)

            case .ocean:
                lfoPhase += 0.11 * invSR
                if lfoPhase >= 1.0 { lfoPhase -= 1.0 }
                let waveL = Float(0.5 - 0.5 * cos(lfoPhase * twoPi))
                let waveR = Float(0.5 - 0.5 * cos((lfoPhase + 0.07) * twoPi))
                let shapedL = waveL * waveL * (3.0 - 2.0 * waveL)
                let shapedR = waveR * waveR * (3.0 - 2.0 * waveR)
                let alphaL = oceanMinAlpha + (oceanMaxAlpha - oceanMinAlpha) * shapedL
                let alphaR = oceanMinAlpha + (oceanMaxAlpha - oceanMinAlpha) * shapedR
                let rawL = leftState.nextPink() * 0.65 + leftState.nextBrown() * 0.45
                let rawR = rightState.nextPink() * 0.65 + rightState.nextBrown() * 0.45
                leftState.lp1 += (rawL - leftState.lp1) * alphaL
                rightState.lp1 += (rawR - rightState.lp1) * alphaR
                outL = leftState.lp1 * (0.22 + 0.52 * shapedL)
                outR = rightState.lp1 * (0.22 + 0.52 * shapedR)
            }

            left[i] = softLimit(outL * smoothedGain)
            right[i] = softLimit(outR * smoothedGain)
        }
    }

    // MARK: - Mode Render Helpers (Zero Allocation)

    private func renderVinylSample(state: inout ChannelState, lpAlpha: Float, sampleRate: Double) -> Float {
        // Warm subtle turntable surface hiss
        let hiss = state.nextPink() * 0.13 + state.nextBrown() * 0.06
        state.lp1 += (hiss - state.lp1) * lpAlpha

        // Sparse randomized dust crackle impulses
        state.impulseCountdown -= 1
        if state.impulseCountdown <= 0 {
            let u = max(0.0001, state.nextUniform())
            // Exponential inter-arrival spacing (~6–16 pops/sec)
            let meanInterval = sampleRate * 0.085
            state.impulseCountdown = max(120, Int(-log(Double(u)) * meanInterval))
            state.impulseAmp = (state.nextUniform() * 0.75 + 0.25) * (state.nextUniform() < 0.5 ? -1.0 : 1.0)
            state.impulseEnv = 1.0
        }

        let pop: Float
        if state.impulseEnv > 0.001 {
            pop = state.impulseAmp * state.impulseEnv * 0.65
            state.impulseEnv *= 0.86
        } else {
            pop = 0
        }

        return state.lp1 + pop
    }

    private func renderRainSample(state: inout ChannelState, lpAlpha: Float, sampleRate: Double) -> Float {
        // Double-pole muffled indoor rain curtain
        let pink = state.nextPink() * 0.52
        state.lp1 += (pink - state.lp1) * lpAlpha
        state.lp2 += (state.lp1 - state.lp2) * lpAlpha

        // Occasional soft damped raindrop pings
        state.dropletCountdown -= 1
        if state.dropletCountdown <= 0 {
            let u = max(0.0001, state.nextUniform())
            state.dropletCountdown = max(400, Int(-log(Double(u)) * sampleRate * 0.14))
            state.dropletFreq = 650.0 + state.nextUniform() * 1_100.0
            state.dropletEnv = 0.05 + state.nextUniform() * 0.09
            state.dropletPhase = 0
        }

        let drop: Float
        if state.dropletEnv > 0.0005 {
            state.dropletPhase += Float(2.0 * Double.pi / sampleRate) * state.dropletFreq
            drop = sin(state.dropletPhase) * state.dropletEnv
            state.dropletEnv *= 0.992
        } else {
            drop = 0
        }

        return state.lp2 * 0.92 + drop
    }

    private func renderFireSample(
        state: inout ChannelState,
        rumbleAlpha: Float,
        popAlpha: Float,
        sway: Float,
        sampleRate: Double
    ) -> Float {
        // Warm low-frequency flame rumble
        let rumbleIn = state.nextBrown() * 0.72 * sway
        state.lp1 += (rumbleIn - state.lp1) * rumbleAlpha

        // Sparse woody sap pops (low-passed noise burst with rapid decay)
        state.impulseCountdown -= 1
        if state.impulseCountdown <= 0 {
            let u = max(0.0001, state.nextUniform())
            state.impulseCountdown = max(250, Int(-log(Double(u)) * sampleRate * 0.18))
            state.impulseAmp = 0.35 + state.nextUniform() * 0.65
            state.impulseEnv = 1.0
        }

        let crackle: Float
        if state.impulseEnv > 0.002 {
            let burst = state.nextWhite() * state.impulseAmp * state.impulseEnv
            state.impulseLP += (burst - state.impulseLP) * popAlpha
            crackle = state.impulseLP * 0.75
            state.impulseEnv *= 0.965
        } else {
            state.impulseLP *= 0.9
            crackle = 0
        }

        return state.lp1 + crackle
    }

    private func softLimit(_ sample: Float) -> Float {
        if !sample.isFinite { return 0 }
        return max(-0.95, min(0.95, sample))
    }

    private static func clampVolume(_ value: Float) -> Float {
        guard value.isFinite else { return 0.30 }
        return max(0, min(1, value))
    }
}
