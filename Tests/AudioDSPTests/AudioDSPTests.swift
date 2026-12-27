import XCTest
@testable import AudioDSP

final class AudioDSPTests: XCTestCase {
    private func makeSineStereo(frequency: Double, sampleRate: Double = 48_000, frames: Int = 4096, amplitude: Float = 0.25) -> [Float] {
        var out = [Float](repeating: 0, count: frames * 2)
        for i in 0..<frames {
            let s = amplitude * Float(sin(2.0 * .pi * frequency * Double(i) / sampleRate))
            out[i * 2] = s
            out[i * 2 + 1] = s
        }
        return out
    }

    private func rmsOfTail(_ interleaved: [Float], tailFrames: Int = 2048) -> Float {
        let totalFrames = interleaved.count / 2
        let start = max(0, totalFrames - tailFrames)
        var sum: Float = 0
        for i in start..<totalFrames {
            let l = interleaved[i * 2]
            sum += l * l
        }
        return sqrt(sum / Float(totalFrames - start))
    }

    func testBiquadEQShapesBassAndTrebleIndependently() {
        let flat = AudioTuningParameters(bassGainDB: 0, midGainDB: 0, trebleGainDB: 0, drumPunch: 0, beatSensitivity: 1.0, inputGain: 1.0)
        let bassBoost = AudioTuningParameters(bassGainDB: 12, midGainDB: 0, trebleGainDB: -12, drumPunch: 0, beatSensitivity: 1.0, inputGain: 1.0)

        let pFlat = AudioDSPProcessor(sampleRate: 48_000, parameters: flat)
        let pBoost = AudioDSPProcessor(sampleRate: 48_000, parameters: bassBoost)

        var lowFlat = makeSineStereo(frequency: 70, amplitude: 0.15)
        var lowBoost = lowFlat
        _ = pFlat.process(interleavedStereo: &lowFlat, frameCount: lowFlat.count / 2)
        _ = pBoost.process(interleavedStereo: &lowBoost, frameCount: lowBoost.count / 2)

        XCTAssertGreaterThan(rmsOfTail(lowBoost), rmsOfTail(lowFlat) * 2.2, "12dB bass boost should substantially raise 70 Hz energy")

        pFlat.resetFilterStates()
        pBoost.resetFilterStates()

        var highFlat = makeSineStereo(frequency: 7500, amplitude: 0.15)
        var highCut = highFlat
        _ = pFlat.process(interleavedStereo: &highFlat, frameCount: highFlat.count / 2)
        _ = pBoost.process(interleavedStereo: &highCut, frameCount: highCut.count / 2)

        XCTAssertLessThan(rmsOfTail(highCut), rmsOfTail(highFlat) * 0.5, "-12dB treble cut should substantially attenuate 7.5 kHz energy")
    }

    func testSpectralFluxDetectsDrumOnsetAndStaysQuietOnSteadyTone() {
        let params = AudioTuningParameters(bassGainDB: 0, midGainDB: 0, trebleGainDB: 0, drumPunch: 1.2, beatSensitivity: 1.4, inputGain: 1.0)
        let processor = AudioDSPProcessor(sampleRate: 48_000, parameters: params)

        // Feed 0.4s of quiet steady hum so adaptive threshold stabilizes
        var steady = makeSineStereo(frequency: 110, frames: 19_200, amplitude: 0.05)
        let steadySnap = processor.process(interleavedStereo: &steady, frameCount: 19_200)
        XCTAssertFalse(steadySnap.heavyDropTriggered)

        // Inject a sharp synthetic kick drum transient (pitch-dropping punchy burst)
        let kickFrames = 2048
        var kick = [Float](repeating: 0, count: kickFrames * 2)
        for i in 0..<kickFrames {
            let t = Double(i) / 48_000.0
            let env = Float(exp(-t * 28.0))
            let freq = 55.0 + 130.0 * exp(-t * 45.0)
            let s = env * 0.85 * Float(sin(2.0 * .pi * freq * t))
            kick[i * 2] = s
            kick[i * 2 + 1] = s
        }

        let kickSnap = processor.process(interleavedStereo: &kick, frameCount: kickFrames)
        XCTAssertTrue(kickSnap.drumTriggered, "Spectral flux onset detector should trigger on synthetic kick transient")
        XCTAssertGreaterThan(kickSnap.bassLevel, 0.25)

        // Verify output stays bounded inside [-1, 1] with no NaNs even with heavy drumPunch
        for sample in kick {
            XCTAssertFalse(sample.isNaN)
            XCTAssertGreaterThanOrEqual(sample, -1.0)
            XCTAssertLessThanOrEqual(sample, 1.0)
        }
    }

    func testStereoRingBufferWrapAroundAndOverflow() {
        let ring = StereoAudioRingBuffer(capacityFrames: 512)
        let chunkA = (0..<600).flatMap { i -> [Float] in [Float(i), Float(-i)] }
        chunkA.withUnsafeBufferPointer { ptr in
            ring.writeInterleaved(ptr.baseAddress!, frameCount: 600)
        }

        // Should keep only the newest 512 frames (indices 88..<600)
        var out = [Float](repeating: 0, count: 512 * 2)
        let read = out.withUnsafeMutableBufferPointer { ptr in
            ring.readInterleaved(into: ptr.baseAddress!, maxFrames: 512)
        }
        XCTAssertEqual(read.frames, 512)
        XCTAssertEqual(out[0], 88.0)
        XCTAssertEqual(out[1], -88.0)
        XCTAssertEqual(out[511 * 2], 599.0)
        XCTAssertEqual(out[511 * 2 + 1], -599.0)
    }
}
