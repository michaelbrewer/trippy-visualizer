import XCTest
@testable import AudioDSP

final class AmbientNoiseEngineTests: XCTestCase {
    func testOffModeRendersExactSilence() {
        let synth = AmbientNoiseSynthesizer(mode: .off, volume: 0.8)
        let count = 2_048
        var left = [Float](repeating: 1.0, count: count)
        var right = [Float](repeating: 1.0, count: count)

        left.withUnsafeMutableBufferPointer { lBuf in
            right.withUnsafeMutableBufferPointer { rBuf in
                synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: count, sampleRate: 48_000)
            }
        }

        XCTAssertTrue(left.allSatisfy { $0 == 0 })
        XCTAssertTrue(right.allSatisfy { $0 == 0 })
    }

    func testAllActiveModesRenderBoundedDecorrelatedFiniteAudio() {
        let sampleRate = 48_000.0
        let blockFrames = 4_096
        let totalBlocks = 12 // ~1 second per mode

        for mode in AmbientNoiseMode.allCases where mode != .off {
            let synth = AmbientNoiseSynthesizer(mode: mode, volume: 0.65)
            var left = [Float](repeating: 0, count: blockFrames)
            var right = [Float](repeating: 0, count: blockFrames)

            var sumSqL: Double = 0
            var sumSqR: Double = 0
            var diffSum: Double = 0
            var peak: Float = 0

            for _ in 0..<totalBlocks {
                left.withUnsafeMutableBufferPointer { lBuf in
                    right.withUnsafeMutableBufferPointer { rBuf in
                        synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: blockFrames, sampleRate: sampleRate)
                    }
                }
                for i in 0..<blockFrames {
                    let l = left[i]
                    let r = right[i]
                    XCTAssertTrue(l.isFinite && r.isFinite, "Mode \(mode) emitted non-finite sample")
                    XCTAssertLessThanOrEqual(abs(l), 0.96, "Mode \(mode) exceeded safety clamp")
                    XCTAssertLessThanOrEqual(abs(r), 0.96, "Mode \(mode) exceeded safety clamp")
                    sumSqL += Double(l * l)
                    sumSqR += Double(r * r)
                    diffSum += Double(abs(l - r))
                    peak = max(peak, max(abs(l), abs(r)))
                }
            }

            let totalSamples = Double(blockFrames * totalBlocks)
            let rmsL = sqrt(sumSqL / totalSamples)
            let rmsR = sqrt(sumSqR / totalSamples)
            XCTAssertGreaterThan(rmsL, 0.002, "Mode \(mode) left channel was nearly silent")
            XCTAssertGreaterThan(rmsR, 0.002, "Mode \(mode) right channel was nearly silent")
            XCTAssertGreaterThan(diffSum / totalSamples, 0.001, "Mode \(mode) should be stereo-decorrelated")
            XCTAssertGreaterThan(Double(peak), rmsL, "Mode \(mode) peak should exceed RMS")
        }
    }

    func testBrownNoiseIsWarmerThanPinkNoise() {
        let count = 32_768
        func highFreqRatio(for mode: AmbientNoiseMode) -> Double {
            let synth = AmbientNoiseSynthesizer(mode: mode, volume: 0.7)
            var left = [Float](repeating: 0, count: count)
            var right = [Float](repeating: 0, count: count)
            left.withUnsafeMutableBufferPointer { lBuf in
                right.withUnsafeMutableBufferPointer { rBuf in
                    synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: count, sampleRate: 48_000)
                }
            }
            // First-difference energy relative to total energy measures high-frequency brightness
            var energy: Double = 0
            var diffEnergy: Double = 0
            for i in 2_048..<count {
                let s = Double(left[i])
                let d = s - Double(left[i - 1])
                energy += s * s
                diffEnergy += d * d
            }
            return diffEnergy / max(1e-12, energy)
        }

        let brownRatio = highFreqRatio(for: .brown)
        let pinkRatio = highFreqRatio(for: .pink)
        XCTAssertLessThan(brownRatio, pinkRatio, "Brown noise must roll off high frequencies more steeply than pink noise")
    }

    func testRecommendedModeMatchesSceneMoods() {
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Lo-Fi Vinyl Hamster"), .vinyl)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Lo-Fi Fireside Cat"), .fire)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Tropical Parrot"), .ocean)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Bioluminescent Abyss"), .ocean)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Northern Lights"), .rain)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Black Hole"), .brown)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Geiss - Spiral Artifact"), .pink)
    }
}
