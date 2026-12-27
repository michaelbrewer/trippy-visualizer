import Accelerate
import Foundation

/// User-tunable audio reactivity & Sonic Visualiser-style DSP parameters.
public struct AudioTuningParameters: Equatable, Sendable {
    /// Low-shelf bass gain in dB (-18...+18), centered around 150 Hz.
    public var bassGainDB: Float
    /// Peaking mid gain in dB (-18...+18), centered around 1000 Hz.
    public var midGainDB: Float
    /// High-shelf treble gain in dB (-18...+18), centered around 3800 Hz.
    public var trebleGainDB: Float
    /// Transient drum punch boost applied to visualizer PCM on detected onsets (0.0...2.0).
    public var drumPunch: Float
    /// Global sensitivity for onset detection and MilkDrop beat reactivity (0.2...3.0).
    public var beatSensitivity: Float
    /// Overall pre-visualizer PCM gain multiplier (0.2...4.0).
    public var inputGain: Float

    public init(
        bassGainDB: Float = 2.0,
        midGainDB: Float = 0.0,
        trebleGainDB: Float = 1.5,
        drumPunch: Float = 0.75,
        beatSensitivity: Float = 1.2,
        inputGain: Float = 1.25
    ) {
        self.bassGainDB = bassGainDB
        self.midGainDB = midGainDB
        self.trebleGainDB = trebleGainDB
        self.drumPunch = drumPunch
        self.beatSensitivity = beatSensitivity
        self.inputGain = inputGain
    }

    public static let balanced = AudioTuningParameters()
    public static let bassHeavy = AudioTuningParameters(
        bassGainDB: 10.0, midGainDB: -2.0, trebleGainDB: 1.0,
        drumPunch: 1.1, beatSensitivity: 1.5, inputGain: 1.4
    )
    public static let drumStrobe = AudioTuningParameters(
        bassGainDB: 6.0, midGainDB: 2.0, trebleGainDB: 4.0,
        drumPunch: 1.8, beatSensitivity: 1.8, inputGain: 1.5
    )
    public static let trebleShimmer = AudioTuningParameters(
        bassGainDB: -2.0, midGainDB: 3.0, trebleGainDB: 11.0,
        drumPunch: 0.5, beatSensitivity: 1.1, inputGain: 1.35
    )
}

/// Real-time spectral & onset telemetry derived from the live audio stream.
public struct AudioAnalysisSnapshot: Equatable, Sendable {
    public var bassLevel: Float = 0
    public var midLevel: Float = 0
    public var trebleLevel: Float = 0
    public var drumOnsetLevel: Float = 0
    public var peakRMS: Float = 0
    public var spectrum24: [Float] = [Float](repeating: 0, count: 24)
    public var drumTriggered: Bool = false
    public var heavyDropTriggered: Bool = false

    public init() {}
}

/// Real-time Sonic Visualiser-inspired audio processor powered by Apple Accelerate (vDSP):
/// 1. 3-band biquad EQ (Bass / Mid / Treble) shapes the PCM fed to projectM without altering system output.
/// 2. 1024-point Hann-windowed FFT + log-magnitude half-wave rectified Spectral Flux detects drum/percussion onsets.
/// 3. Detected drum hits drive a transient punch envelope into projectM and publish live band/spectrum meters.
public final class AudioDSPProcessor {
    public static let fftSize = 1024
    public static let fftHalfSize = fftSize / 2
    public static let hopSize = 256
    private static let log2N: vDSP_Length = 10
    private static let biquadSections: vDSP_Length = 3
    private static let spectrumBarCount = 24

    private var sampleRate: Double
    private var params: AudioTuningParameters

    // 3-section cascaded biquad state (Left & Right)
    private var biquadSetup: vDSP_biquad_Setup?
    private var biquadDelayL = [Float](repeating: 0, count: Int(biquadSections) * 2 + 2)
    private var biquadDelayR = [Float](repeating: 0, count: Int(biquadSections) * 2 + 2)

    // Scratch buffers for deinterleaved EQ processing
    private var leftIn: [Float] = []
    private var rightIn: [Float] = []
    private var leftOut: [Float] = []
    private var rightOut: [Float] = []

    // FFT + Spectral Flux state
    private let fftSetup: FFTSetup
    private let hannWindow: [Float]
    private var fftReal = [Float](repeating: 0, count: fftHalfSize)
    private var fftImag = [Float](repeating: 0, count: fftHalfSize)
    private var windowed = [Float](repeating: 0, count: fftSize)
    private var magnitudes = [Float](repeating: 0, count: fftHalfSize)
    private var logMagnitudes = [Float](repeating: 0, count: fftHalfSize)
    private var prevLogMagnitudes = [Float](repeating: 0, count: fftHalfSize)
    private var hasPrevSpectrum = false

    // Sliding mono ring for overlapped FFT hops
    private var monoHistory = [Float](repeating: 0, count: fftSize)
    private var monoWriteIndex = 0
    private var samplesUntilNextHop = hopSize

    // Adaptive onset threshold ring (rolling window of recent spectral flux frames)
    private var fluxHistory = [Float](repeating: 0, count: 32)
    private var fluxHistoryIndex = 0
    private var fluxHistoryCount = 0
    private var framesSinceLastOnset = 1_000_000

    // Transient punch envelope & smoothed UI meters
    private var drumEnvelope: Float = 0
    private var smoothedBass: Float = 0
    private var smoothedMid: Float = 0
    private var smoothedTreble: Float = 0
    private var smoothedSpectrum = [Float](repeating: 0, count: spectrumBarCount)
    private var spectrumBinEdges: [(Int, Int)] = []

    public init(sampleRate: Double = 48_000, parameters: AudioTuningParameters = .balanced) {
        self.sampleRate = max(8_000, sampleRate)
        self.params = parameters
        guard let setup = vDSP_create_fftsetup(Self.log2N, FFTRadix(kFFTRadix2)) else {
            fatalError("Failed to initialize vDSP FFT setup")
        }
        self.fftSetup = setup

        var window = [Float](repeating: 0, count: Self.fftSize)
        vDSP_hann_window(&window, vDSP_Length(Self.fftSize), Int32(vDSP_HANN_NORM))
        self.hannWindow = window

        rebuildBiquad()
        rebuildSpectrumBins()
    }

    deinit {
        vDSP_destroy_fftsetup(fftSetup)
        if let setup = biquadSetup {
            vDSP_biquad_DestroySetup(setup)
        }
    }

    public func updateParameters(_ newParams: AudioTuningParameters) {
        let eqChanged = newParams.bassGainDB != params.bassGainDB
            || newParams.midGainDB != params.midGainDB
            || newParams.trebleGainDB != params.trebleGainDB
        params = newParams
        if eqChanged {
            rebuildBiquad()
        }
    }

    public func updateSampleRate(_ newSampleRate: Double) {
        let clamped = max(8_000, min(384_000, newSampleRate))
        guard abs(clamped - sampleRate) > 1.0 else { return }
        sampleRate = clamped
        resetFilterStates()
        rebuildBiquad()
        rebuildSpectrumBins()
    }

    public func resetFilterStates() {
        biquadDelayL = [Float](repeating: 0, count: Int(Self.biquadSections) * 2 + 2)
        biquadDelayR = [Float](repeating: 0, count: Int(Self.biquadSections) * 2 + 2)
        hasPrevSpectrum = false
        fluxHistoryCount = 0
        fluxHistoryIndex = 0
        drumEnvelope = 0
    }

    /// Processes interleaved stereo PCM in-place for projectM reactivity and returns updated DSP telemetry.
    /// `interleavedStereo` must hold `frameCount * 2` floats (LRLR...).
    public func process(interleavedStereo: inout [Float], frameCount: Int) -> AudioAnalysisSnapshot {
        guard frameCount > 0, interleavedStereo.count >= frameCount * 2 else {
            return makeSnapshot(rms: 0, drumTriggered: false, heavyDrop: false)
        }

        ensureScratchCapacity(frameCount)

        // 1. Deinterleave stereo input
        for i in 0..<frameCount {
            leftIn[i] = interleavedStereo[i * 2]
            rightIn[i] = interleavedStereo[i * 2 + 1]
        }

        // 2. Apply 3-band Bass / Mid / Treble biquad EQ via Accelerate
        if let setup = biquadSetup {
            vDSP_biquad(setup, &biquadDelayL, leftIn, 1, &leftOut, 1, vDSP_Length(frameCount))
            vDSP_biquad(setup, &biquadDelayR, rightIn, 1, &rightOut, 1, vDSP_Length(frameCount))
        } else {
            leftOut[0..<frameCount] = leftIn[0..<frameCount]
            rightOut[0..<frameCount] = rightIn[0..<frameCount]
        }

        // 3. Feed mono mix through overlapped Hann FFT + Spectral Flux drum detector,
        //    then apply master gain + transient Drum Punch envelope + soft limiting.
        var sumSquares: Float = 0
        var drumTriggered = false
        var heavyDrop = false

        // Exponential decay per sample (~120 ms time constant)
        let decayPerSample = exp(-1.0 / Float(max(1.0, sampleRate * 0.12)))
        let gain = max(0.05, params.inputGain)
        let punch = max(0, params.drumPunch)

        for i in 0..<frameCount {
            let l = leftOut[i]
            let r = rightOut[i]
            let mono = 0.5 * (l + r)
            sumSquares += mono * mono

            monoHistory[monoWriteIndex] = mono
            monoWriteIndex += 1
            if monoWriteIndex == Self.fftSize { monoWriteIndex = 0 }

            framesSinceLastOnset += 1
            samplesUntilNextHop -= 1
            if samplesUntilNextHop <= 0 {
                samplesUntilNextHop = Self.hopSize
                let onset = analyzeFFTFrame()
                if onset.triggered {
                    drumTriggered = true
                    drumEnvelope = max(drumEnvelope, onset.strength)
                }
                if onset.heavyDrop {
                    heavyDrop = true
                }
            }

            let dynamicScale = gain * (1.0 + punch * drumEnvelope)
            // Soft-clip with tanh so projectM always receives clean [-1, 1] waveforms
            interleavedStereo[i * 2] = tanh(l * dynamicScale)
            interleavedStereo[i * 2 + 1] = tanh(r * dynamicScale)

            drumEnvelope *= decayPerSample
            if drumEnvelope < 0.0005 { drumEnvelope = 0 }
        }

        let rms = sqrt(sumSquares / Float(frameCount))
        return makeSnapshot(rms: rms, drumTriggered: drumTriggered, heavyDrop: heavyDrop)
    }

    // MARK: - Sonic Visualiser-Inspired Spectral Flux Onset & Band Analysis

    private func analyzeFFTFrame() -> (triggered: Bool, strength: Float, heavyDrop: Bool) {
        // Linearize circular mono history into windowed buffer
        let tailCount = Self.fftSize - monoWriteIndex
        for i in 0..<tailCount {
            windowed[i] = monoHistory[monoWriteIndex + i] * hannWindow[i]
        }
        for i in 0..<monoWriteIndex {
            windowed[tailCount + i] = monoHistory[i] * hannWindow[tailCount + i]
        }

        // Real-to-complex FFT via Accelerate
        fftReal.withUnsafeMutableBufferPointer { realBuf in
            fftImag.withUnsafeMutableBufferPointer { imagBuf in
                var split = DSPSplitComplex(realp: realBuf.baseAddress!, imagp: imagBuf.baseAddress!)
                windowed.withUnsafeBufferPointer { srcBuf in
                    srcBuf.baseAddress!.withMemoryRebound(to: DSPComplex.self, capacity: Self.fftHalfSize) { complexPtr in
                        vDSP_ctoz(complexPtr, 2, &split, 1, vDSP_Length(Self.fftHalfSize))
                    }
                }
                vDSP_fft_zrip(fftSetup, &split, 1, Self.log2N, FFTDirection(kFFTDirection_Forward))

                // Squared magnitudes scaled for 1024-pt real FFT
                vDSP_zvmags(&split, 1, &magnitudes, 1, vDSP_Length(Self.fftHalfSize))
            }
        }

        let normScale = 1.0 / Float(Self.fftSize * Self.fftSize)
        let binHz = Float(sampleRate) / Float(Self.fftSize)

        var bassEnergy: Float = 0
        var bassBins: Float = 0
        var midEnergy: Float = 0
        var midBins: Float = 0
        var trebleEnergy: Float = 0
        var trebleBins: Float = 0

        var kickFlux: Float = 0
        var kickBins: Float = 0
        var percFlux: Float = 0
        var percBins: Float = 0

        for k in 1..<Self.fftHalfSize {
            let mag = sqrt(max(0, magnitudes[k] * normScale))
            magnitudes[k] = mag
            // Log-compressed magnitude (SuperFlux / Queen Mary onset technique)
            let logMag = log1p(mag * 25.0)
            logMagnitudes[k] = logMag

            let freq = Float(k) * binHz
            if freq >= 20 && freq < 220 {
                bassEnergy += mag
                bassBins += 1
            } else if freq >= 220 && freq < 2400 {
                midEnergy += mag
                midBins += 1
            } else if freq >= 2400 && freq < 14_000 {
                trebleEnergy += mag
                trebleBins += 1
            }

            if hasPrevSpectrum {
                let diff = max(0, logMag - prevLogMagnitudes[k])
                if freq >= 35 && freq < 175 {
                    kickFlux += diff
                    kickBins += 1
                } else if freq >= 175 && freq < 6000 {
                    percFlux += diff
                    percBins += 1
                }
            }
            prevLogMagnitudes[k] = logMag
        }
        hasPrevSpectrum = true

        // Update smoothed Bass / Mid / Treble meters (fast attack, smooth release)
        let rawBass = min(1.0, (bassBins > 0 ? bassEnergy / bassBins : 0) * 14.0)
        let rawMid = min(1.0, (midBins > 0 ? midEnergy / midBins : 0) * 26.0)
        let rawTreble = min(1.0, (trebleBins > 0 ? trebleEnergy / trebleBins : 0) * 42.0)

        smoothedBass = smoothMeter(current: smoothedBass, target: rawBass)
        smoothedMid = smoothMeter(current: smoothedMid, target: rawMid)
        smoothedTreble = smoothMeter(current: smoothedTreble, target: rawTreble)

        // Update 24-bar log-spaced spectrum
        for bar in 0..<Self.spectrumBarCount {
            let (lo, hi) = spectrumBinEdges[bar]
            var peak: Float = 0
            for k in lo...hi {
                if magnitudes[k] > peak { peak = magnitudes[k] }
            }
            let boosted = min(1.0, log1p(peak * 35.0) / 2.2)
            smoothedSpectrum[bar] = smoothMeter(current: smoothedSpectrum[bar], target: boosted)
        }

        // Weighted dual-band percussive spectral flux
        let normKick = kickBins > 0 ? kickFlux / kickBins : 0
        let normPerc = percBins > 0 ? percFlux / percBins : 0
        let combinedFlux = 0.65 * normKick + 0.35 * normPerc

        // Adaptive threshold over rolling history BEFORE inserting current frame so peaks stand out
        var triggered = false
        var heavyDrop = false
        var strength: Float = 0

        if fluxHistoryCount >= 6 {
            let count = fluxHistoryCount
            var mean: Float = 0
            for i in 0..<count { mean += fluxHistory[i] }
            mean /= Float(count)

            var variance: Float = 0
            for i in 0..<count {
                let d = fluxHistory[i] - mean
                variance += d * d
            }
            let stdDev = sqrt(variance / Float(count))

            // Higher beatSensitivity lowers the threshold multiplier for easier triggering
            let sens = max(0.2, min(3.0, params.beatSensitivity))
            let sigmaMultiplier: Float = max(0.9, 2.5 - 0.55 * sens)
            let noiseFloor: Float = max(0.018, 0.065 / sens)
            let threshold = mean + max(noiseFloor, sigmaMultiplier * stdDev)

            // Refractory period (~95 ms) prevents double-triggers on a single drum hit
            let minCooldownSamples = Int(sampleRate * 0.095)
            if combinedFlux > threshold && framesSinceLastOnset >= minCooldownSamples {
                triggered = true
                framesSinceLastOnset = 0
                let ratio = (combinedFlux - threshold) / max(0.03, threshold)
                strength = min(1.0, max(0.3, 0.45 + ratio * 0.65))
                if combinedFlux > threshold * 2.1 && normKick > 0.06 {
                    heavyDrop = true
                }
            }
        }

        fluxHistory[fluxHistoryIndex] = combinedFlux
        fluxHistoryIndex = (fluxHistoryIndex + 1) % fluxHistory.count
        if fluxHistoryCount < fluxHistory.count { fluxHistoryCount += 1 }

        return (triggered, strength, heavyDrop)
    }

    private func smoothMeter(current: Float, target: Float) -> Float {
        let alpha: Float = target > current ? 0.55 : 0.16
        return current + alpha * (target - current)
    }

    private func makeSnapshot(rms: Float, drumTriggered: Bool, heavyDrop: Bool) -> AudioAnalysisSnapshot {
        var snap = AudioAnalysisSnapshot()
        snap.bassLevel = smoothedBass
        snap.midLevel = smoothedMid
        snap.trebleLevel = smoothedTreble
        snap.drumOnsetLevel = drumEnvelope
        snap.peakRMS = rms
        snap.spectrum24 = smoothedSpectrum
        snap.drumTriggered = drumTriggered
        snap.heavyDropTriggered = heavyDrop
        return snap
    }

    private func ensureScratchCapacity(_ count: Int) {
        if leftIn.count < count {
            leftIn = [Float](repeating: 0, count: count)
            rightIn = [Float](repeating: 0, count: count)
            leftOut = [Float](repeating: 0, count: count)
            rightOut = [Float](repeating: 0, count: count)
        }
    }

    // MARK: - RBJ Audio EQ Cookbook Biquad Design

    private func rebuildBiquad() {
        if let existing = biquadSetup {
            vDSP_biquad_DestroySetup(existing)
            biquadSetup = nil
        }

        let fs = sampleRate
        let low = Self.lowShelfCoefficients(freq: 150.0, sampleRate: fs, gainDB: Double(params.bassGainDB), slope: 1.0)
        let mid = Self.peakingCoefficients(freq: 1000.0, sampleRate: fs, gainDB: Double(params.midGainDB), q: 0.85)
        let high = Self.highShelfCoefficients(freq: 3800.0, sampleRate: fs, gainDB: Double(params.trebleGainDB), slope: 1.0)

        let coeffs: [Double] = low + mid + high
        biquadSetup = vDSP_biquad_CreateSetup(coeffs, Self.biquadSections)
    }

    private static func lowShelfCoefficients(freq: Double, sampleRate: Double, gainDB: Double, slope: Double) -> [Double] {
        guard abs(gainDB) > 0.05 else { return [1, 0, 0, 0, 0] }
        let clampedFreq = min(freq, sampleRate * 0.45)
        let a = pow(10.0, gainDB / 40.0)
        let w0 = 2.0 * .pi * clampedFreq / sampleRate
        let cosW = cos(w0)
        let sinW = sin(w0)
        let alpha = sinW / 2.0 * sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
        let twoSqrtAAlpha = 2.0 * sqrt(a) * alpha

        let b0 = a * ((a + 1.0) - (a - 1.0) * cosW + twoSqrtAAlpha)
        let b1 = 2.0 * a * ((a - 1.0) - (a + 1.0) * cosW)
        let b2 = a * ((a + 1.0) - (a - 1.0) * cosW - twoSqrtAAlpha)
        let a0 = (a + 1.0) + (a - 1.0) * cosW + twoSqrtAAlpha
        let a1 = -2.0 * ((a - 1.0) + (a + 1.0) * cosW)
        let a2 = (a + 1.0) + (a - 1.0) * cosW - twoSqrtAAlpha
        return [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0]
    }

    private static func peakingCoefficients(freq: Double, sampleRate: Double, gainDB: Double, q: Double) -> [Double] {
        guard abs(gainDB) > 0.05 else { return [1, 0, 0, 0, 0] }
        let clampedFreq = min(freq, sampleRate * 0.45)
        let a = pow(10.0, gainDB / 40.0)
        let w0 = 2.0 * .pi * clampedFreq / sampleRate
        let cosW = cos(w0)
        let alpha = sin(w0) / (2.0 * q)

        let b0 = 1.0 + alpha * a
        let b1 = -2.0 * cosW
        let b2 = 1.0 - alpha * a
        let a0 = 1.0 + alpha / a
        let a1 = -2.0 * cosW
        let a2 = 1.0 - alpha / a
        return [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0]
    }

    private static func highShelfCoefficients(freq: Double, sampleRate: Double, gainDB: Double, slope: Double) -> [Double] {
        guard abs(gainDB) > 0.05 else { return [1, 0, 0, 0, 0] }
        let clampedFreq = min(freq, sampleRate * 0.45)
        let a = pow(10.0, gainDB / 40.0)
        let w0 = 2.0 * .pi * clampedFreq / sampleRate
        let cosW = cos(w0)
        let sinW = sin(w0)
        let alpha = sinW / 2.0 * sqrt((a + 1.0 / a) * (1.0 / slope - 1.0) + 2.0)
        let twoSqrtAAlpha = 2.0 * sqrt(a) * alpha

        let b0 = a * ((a + 1.0) + (a - 1.0) * cosW + twoSqrtAAlpha)
        let b1 = -2.0 * a * ((a - 1.0) + (a + 1.0) * cosW)
        let b2 = a * ((a + 1.0) + (a - 1.0) * cosW - twoSqrtAAlpha)
        let a0 = (a + 1.0) - (a - 1.0) * cosW + twoSqrtAAlpha
        let a1 = 2.0 * ((a - 1.0) - (a + 1.0) * cosW)
        let a2 = (a + 1.0) - (a - 1.0) * cosW - twoSqrtAAlpha
        return [b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0]
    }

    private func rebuildSpectrumBins() {
        let minFreq = 35.0
        let maxFreq = min(14_000.0, sampleRate * 0.45)
        let binHz = sampleRate / Double(Self.fftSize)
        var edges: [(Int, Int)] = []
        edges.reserveCapacity(Self.spectrumBarCount)
        for i in 0..<Self.spectrumBarCount {
            let t0 = Double(i) / Double(Self.spectrumBarCount)
            let t1 = Double(i + 1) / Double(Self.spectrumBarCount)
            let f0 = minFreq * pow(maxFreq / minFreq, t0)
            let f1 = minFreq * pow(maxFreq / minFreq, t1)
            let lo = max(1, min(Self.fftHalfSize - 1, Int(floor(f0 / binHz))))
            let hi = max(lo, min(Self.fftHalfSize - 1, Int(ceil(f1 / binHz))))
            edges.append((lo, hi))
        }
        spectrumBinEdges = edges
    }
}
