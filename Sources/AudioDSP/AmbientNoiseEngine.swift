import Foundation
import os

/// Procedural ambient background soundscapes synthesized in real time with zero audio files.
/// Designed to run on Trippy Visualizer's own audio output (excluded from the system audio tap)
/// so users hear cozy ambience underneath their music without polluting beat/drum detection.
public enum AmbientNoiseMode: String, CaseIterable, Equatable, Hashable, Sendable {
    case off = "Off"
    case vinyl = "Vinyl"
    case rain = "Rain"
    case fire = "Fire"
    case ocean = "Ocean"
    case pink = "Pink"
    case brown = "Brown"

    /// Suggests a complementary ambient layer for a visualization name using word-level matching
    /// to avoid false positives (e.g. "scatter" or "cathedral" must not match "cat").
    public static func recommendedMode(forPresetName name: String) -> AmbientNoiseMode {
        let lower = name.lowercased()
        let words = Set(lower.split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init))

        if words.contains("hamster") || words.contains("vinyl") {
            return .vinyl
        }
        if words.contains("cat") || words.contains("fire") || words.contains("fireside") || words.contains("hearth") {
            return .fire
        }
        if words.contains("parrot") || words.contains("abyss") || words.contains("ocean") || words.contains("tropical") {
            return .ocean
        }
        if words.contains("northern") || words.contains("mountains") || words.contains("metropolis") || words.contains("cyber") {
            return .rain
        }
        if lower.contains("black hole") || words.contains("milky") || words.contains("prism") || words.contains("mandala") {
            return .brown
        }
        return .pink
    }
}

/// Non-blocking / zero-allocation stereo procedural ambient synthesizer for `AVAudioSourceNode`.
/// Uses `OSAllocatedUnfairLock.withLockIfAvailable` on the audio thread so the real-time callback
/// never blocks or allocates; smoothly ramps gain across enable, disable, and mode switches.
public final class AmbientNoiseSynthesizer: @unchecked Sendable {
    private struct Parameters: Sendable {
        var mode: AmbientNoiseMode
        var volume: Float
        var resetPending: Bool
    }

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

        mutating func resetFilters() {
            b0 = 0; b1 = 0; b2 = 0; b3 = 0; b4 = 0; b5 = 0; b6 = 0
            brown = 0; lp1 = 0; lp2 = 0
            impulseEnv = 0; impulseAmp = 0; impulseLP = 0
            dropletEnv = 0; dropletPhase = 0
        }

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

        mutating func nextBrown(leak: Float, stepScale: Float) -> Float {
            let white = nextWhite()
            brown = (brown + white * stepScale) * leak
            if brown > 1.0 { brown = 1.0 }
            else if brown < -1.0 { brown = -1.0 }
            return brown * 1.45
        }
    }

    private let params: OSAllocatedUnfairLock<Parameters>

    // Audio-thread-only synthesis state
    private var cachedTargetMode: AmbientNoiseMode
    private var cachedTargetVolume: Float
    private var renderedMode: AmbientNoiseMode = .off
    private var leftState = ChannelState(rngState: 0x9E37_79B9_7F4A_7C15)
    private var rightState = ChannelState(rngState: 0xD1B5_4A32_D192_ED03)
    private var smoothedGain: Float = 0
    private var lfoPhase: Double = 0
    private var fireFlickerPhase: Double = 0

    public init(mode: AmbientNoiseMode = .off, volume: Float = 0.30) {
        let clamped = Self.clampVolume(volume)
        self.params = OSAllocatedUnfairLock(initialState: Parameters(mode: mode, volume: clamped, resetPending: false))
        self.cachedTargetMode = mode
        self.cachedTargetVolume = clamped
        self.renderedMode = mode
    }

    public func update(mode: AmbientNoiseMode, volume: Float) {
        let clamped = Self.clampVolume(volume)
        params.withLock { state in
            state.mode = mode
            state.volume = clamped
        }
    }

    /// Requests a clean silence/filter reset on the next render block (used after hard engine stop).
    public func reset() {
        params.withLock { state in
            state.mode = .off
            state.volume = 0
            state.resetPending = true
        }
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

        // Non-blocking try-lock: if UI thread momentarily holds lock, keep previous target for this block.
        let snapshot: (mode: AmbientNoiseMode, volume: Float, reset: Bool)? = params.withLockIfAvailable { state in
            let reset = state.resetPending
            if reset { state.resetPending = false }
            return (state.mode, state.volume, reset)
        }
        var shouldReset = false
        if let snapshot {
            cachedTargetMode = snapshot.mode
            cachedTargetVolume = snapshot.volume
            shouldReset = snapshot.reset
        }

        if shouldReset {
            smoothedGain = 0
            renderedMode = cachedTargetMode
            leftState.resetFilters()
            rightState.resetFilters()
        }

        let targetMode = cachedTargetMode
        let targetVolume = (targetMode == .off) ? Float(0) : cachedTargetVolume

        // Fully silent fast path once fade-out completes
        if targetMode == .off && smoothedGain < 0.0001 {
            smoothedGain = 0
            renderedMode = .off
            for i in 0..<frameCount {
                left[i] = 0
                right[i] = 0
            }
            return
        }

        if renderedMode == .off && targetMode != .off {
            renderedMode = targetMode
        }

        let invSR = 1.0 / sr
        let twoPi = 2.0 * Double.pi
        // ~25 ms smooth ramp prevents clicks on enable, disable, mode switches, and slider drags
        let gainAlpha = Float(1.0 - exp(-1.0 / (0.025 * sr)))

        // Sample-rate-normalized decay constants so 44.1 / 48 / 96 / 192 kHz sound identical
        let brownLeak = Float(exp(-1.0 / (0.0035 * sr)))
        let brownStep = Float(0.032 * sqrt(48_000.0 * invSR))
        let vinylDecay = Float(exp(-1.0 / (0.00014 * sr)))
        let dropletDecay = Float(exp(-1.0 / (0.0026 * sr)))
        let firePopDecay = Float(exp(-1.0 / (0.00059 * sr)))
        let fireIdleDecay = Float(exp(-1.0 / (0.0002 * sr)))

        // Compute only the filter alphas needed for the active rendered mode (or both if mid-switch)
        let rainAlpha = Float(1.0 - exp(-twoPi * 1_150.0 * invSR))
        let vinylAlpha = Float(1.0 - exp(-twoPi * 2_400.0 * invSR))
        let fireRumbleAlpha = Float(1.0 - exp(-twoPi * 240.0 * invSR))
        let firePopAlpha = Float(1.0 - exp(-twoPi * 1_600.0 * invSR))
        let oceanMinAlpha = Float(1.0 - exp(-twoPi * 260.0 * invSR))
        let oceanMaxAlpha = Float(1.0 - exp(-twoPi * 1_450.0 * invSR))

        for i in 0..<frameCount {
            // When switching active mode A -> B, ramp smoothly to 0 first, flip mode cleanly, then ramp up.
            let isSwitching = (targetMode != .off && renderedMode != targetMode)
            let desiredGain: Float = (targetMode == .off || isSwitching) ? 0 : targetVolume
            smoothedGain += (desiredGain - smoothedGain) * gainAlpha

            if isSwitching && smoothedGain < 0.001 {
                renderedMode = targetMode
                leftState.resetFilters()
                rightState.resetFilters()
            }

            let outL: Float
            let outR: Float

            switch renderedMode {
            case .off:
                outL = 0
                outR = 0

            case .pink:
                outL = leftState.nextPink() * 0.42
                outR = rightState.nextPink() * 0.42

            case .brown:
                outL = leftState.nextBrown(leak: brownLeak, stepScale: brownStep) * 0.55
                outR = rightState.nextBrown(leak: brownLeak, stepScale: brownStep) * 0.55

            case .vinyl:
                outL = renderVinylSample(state: &leftState, lpAlpha: vinylAlpha, brownLeak: brownLeak, brownStep: brownStep, decay: vinylDecay, sampleRate: sr)
                outR = renderVinylSample(state: &rightState, lpAlpha: vinylAlpha, brownLeak: brownLeak, brownStep: brownStep, decay: vinylDecay, sampleRate: sr)

            case .rain:
                outL = renderRainSample(state: &leftState, lpAlpha: rainAlpha, dropletDecay: dropletDecay, sampleRate: sr)
                outR = renderRainSample(state: &rightState, lpAlpha: rainAlpha, dropletDecay: dropletDecay, sampleRate: sr)

            case .fire:
                fireFlickerPhase += 0.65 * invSR
                if fireFlickerPhase >= 1.0 { fireFlickerPhase -= 1.0 }
                // Integer harmonic (3.0) keeps phase wrap at 1.0 C-infinity continuous with zero click
                let sway = Float(0.82 + 0.14 * sin(fireFlickerPhase * twoPi) + 0.06 * sin(fireFlickerPhase * twoPi * 3.0))
                outL = renderFireSample(state: &leftState, rumbleAlpha: fireRumbleAlpha, popAlpha: firePopAlpha, brownLeak: brownLeak, brownStep: brownStep, popDecay: firePopDecay, idleDecay: fireIdleDecay, sway: sway, sampleRate: sr)
                outR = renderFireSample(state: &rightState, rumbleAlpha: fireRumbleAlpha, popAlpha: firePopAlpha, brownLeak: brownLeak, brownStep: brownStep, popDecay: firePopDecay, idleDecay: fireIdleDecay, sway: sway, sampleRate: sr)

            case .ocean:
                lfoPhase += 0.11 * invSR
                if lfoPhase >= 1.0 { lfoPhase -= 1.0 }
                let waveL = Float(0.5 - 0.5 * cos(lfoPhase * twoPi))
                let waveR = Float(0.5 - 0.5 * cos((lfoPhase + 0.07) * twoPi))
                let shapedL = waveL * waveL * (3.0 - 2.0 * waveL)
                let shapedR = waveR * waveR * (3.0 - 2.0 * waveR)
                let alphaL = oceanMinAlpha + (oceanMaxAlpha - oceanMinAlpha) * shapedL
                let alphaR = oceanMinAlpha + (oceanMaxAlpha - oceanMinAlpha) * shapedR
                let rawL = leftState.nextPink() * 0.65 + leftState.nextBrown(leak: brownLeak, stepScale: brownStep) * 0.45
                let rawR = rightState.nextPink() * 0.65 + rightState.nextBrown(leak: brownLeak, stepScale: brownStep) * 0.45
                leftState.lp1 += (rawL - leftState.lp1) * alphaL
                rightState.lp1 += (rawR - rightState.lp1) * alphaR
                outL = leftState.lp1 * (0.22 + 0.52 * shapedL)
                outR = rightState.lp1 * (0.22 + 0.52 * shapedR)
            }

            left[i] = softSaturate(outL * smoothedGain)
            right[i] = softSaturate(outR * smoothedGain)
        }
    }

    // MARK: - Mode Render Helpers (Zero Allocation)

    private func renderVinylSample(
        state: inout ChannelState,
        lpAlpha: Float,
        brownLeak: Float,
        brownStep: Float,
        decay: Float,
        sampleRate: Double
    ) -> Float {
        let hiss = state.nextPink() * 0.13 + state.nextBrown(leak: brownLeak, stepScale: brownStep) * 0.06
        state.lp1 += (hiss - state.lp1) * lpAlpha

        state.impulseCountdown -= 1
        if state.impulseCountdown <= 0 {
            let u = max(0.0001, state.nextUniform())
            let minSamples = max(60, Int(sampleRate * 0.0025))
            state.impulseCountdown = max(minSamples, Int(-log(Double(u)) * sampleRate * 0.085))
            state.impulseAmp = (state.nextUniform() * 0.75 + 0.25) * (state.nextUniform() < 0.5 ? -1.0 : 1.0)
            state.impulseEnv = 1.0
        }

        let pop: Float
        if state.impulseEnv > 0.001 {
            pop = state.impulseAmp * state.impulseEnv * 0.65
            state.impulseEnv *= decay
        } else {
            pop = 0
        }

        return state.lp1 + pop
    }

    private func renderRainSample(
        state: inout ChannelState,
        lpAlpha: Float,
        dropletDecay: Float,
        sampleRate: Double
    ) -> Float {
        let pink = state.nextPink() * 0.52
        state.lp1 += (pink - state.lp1) * lpAlpha
        state.lp2 += (state.lp1 - state.lp2) * lpAlpha

        state.dropletCountdown -= 1
        if state.dropletCountdown <= 0 {
            let u = max(0.0001, state.nextUniform())
            let minSamples = max(200, Int(sampleRate * 0.008))
            state.dropletCountdown = max(minSamples, Int(-log(Double(u)) * sampleRate * 0.14))
            state.dropletFreq = 650.0 + state.nextUniform() * 1_100.0
            state.dropletEnv = 0.05 + state.nextUniform() * 0.09
            state.dropletPhase = 0
        }

        let drop: Float
        if state.dropletEnv > 0.0005 {
            state.dropletPhase += Float(2.0 * Double.pi / sampleRate) * state.dropletFreq
            drop = sin(state.dropletPhase) * state.dropletEnv
            state.dropletEnv *= dropletDecay
        } else {
            drop = 0
        }

        return state.lp2 * 0.92 + drop
    }

    private func renderFireSample(
        state: inout ChannelState,
        rumbleAlpha: Float,
        popAlpha: Float,
        brownLeak: Float,
        brownStep: Float,
        popDecay: Float,
        idleDecay: Float,
        sway: Float,
        sampleRate: Double
    ) -> Float {
        let rumbleIn = state.nextBrown(leak: brownLeak, stepScale: brownStep) * 0.72 * sway
        state.lp1 += (rumbleIn - state.lp1) * rumbleAlpha

        state.impulseCountdown -= 1
        if state.impulseCountdown <= 0 {
            let u = max(0.0001, state.nextUniform())
            let minSamples = max(120, Int(sampleRate * 0.005))
            state.impulseCountdown = max(minSamples, Int(-log(Double(u)) * sampleRate * 0.18))
            state.impulseAmp = 0.35 + state.nextUniform() * 0.65
            state.impulseEnv = 1.0
        }

        let crackle: Float
        if state.impulseEnv > 0.002 {
            let burst = state.nextWhite() * state.impulseAmp * state.impulseEnv
            state.impulseLP += (burst - state.impulseLP) * popAlpha
            crackle = state.impulseLP * 0.75
            state.impulseEnv *= popDecay
        } else {
            state.impulseLP *= idleDecay
            crackle = 0
        }

        return state.lp1 + crackle
    }

    private func softSaturate(_ sample: Float) -> Float {
        guard sample.isFinite else { return 0 }
        return tanhf(sample) * 0.95
    }

    private static func clampVolume(_ value: Float) -> Float {
        guard value.isFinite else { return 0.30 }
        return max(0, min(1, value))
    }
}
