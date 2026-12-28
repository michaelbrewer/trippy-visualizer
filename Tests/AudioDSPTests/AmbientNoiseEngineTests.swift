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

    func testAllActiveModesRenderBoundedDecorrelatedFiniteAudioAt48kAnd96k() {
        for sampleRate in [48_000.0, 96_000.0] {
            let blockFrames = 4_096
            let totalBlocks = 12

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
                        XCTAssertTrue(l.isFinite && r.isFinite, "Mode \(mode) @ \(sampleRate) emitted non-finite sample")
                        XCTAssertLessThanOrEqual(abs(l), 0.96, "Mode \(mode) exceeded safety limit")
                        XCTAssertLessThanOrEqual(abs(r), 0.96, "Mode \(mode) exceeded safety limit")
                        sumSqL += Double(l * l)
                        sumSqR += Double(r * r)
                        diffSum += Double(abs(l - r))
                        peak = max(peak, max(abs(l), abs(r)))
                    }
                }

                let totalSamples = Double(blockFrames * totalBlocks)
                let rmsL = sqrt(sumSqL / totalSamples)
                let rmsR = sqrt(sumSqR / totalSamples)
                XCTAssertGreaterThan(rmsL, 0.002, "Mode \(mode) left channel was nearly silent at \(sampleRate) Hz")
                XCTAssertGreaterThan(rmsR, 0.002, "Mode \(mode) right channel was nearly silent at \(sampleRate) Hz")
                XCTAssertGreaterThan(diffSum / totalSamples, 0.001, "Mode \(mode) should be stereo-decorrelated")
                XCTAssertGreaterThan(Double(peak), rmsL, "Mode \(mode) peak should exceed RMS")
            }
        }
    }

    func testSmoothFadeOutAndModeSwitchingAndClamping() {
        let synth = AmbientNoiseSynthesizer(mode: .pink, volume: 0.7)
        let block = 4_800 // 100 ms at 48 kHz
        var left = [Float](repeating: 0, count: block)
        var right = [Float](repeating: 0, count: block)

        // Warm up to steady-state gain
        left.withUnsafeMutableBufferPointer { lBuf in
            right.withUnsafeMutableBufferPointer { rBuf in
                synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: block, sampleRate: 48_000)
            }
        }

        // Transition to .off: first 128 samples must NOT hard-cut to exact 0, and end of 200 ms must settle near silence
        synth.update(mode: .off, volume: 0)
        left.withUnsafeMutableBufferPointer { lBuf in
            right.withUnsafeMutableBufferPointer { rBuf in
                synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: block, sampleRate: 48_000)
            }
        }
        let earlyEnergy = left.prefix(128).reduce(0.0) { $0 + Double($1 * $1) }
        let lateEnergy = left.suffix(256).reduce(0.0) { $0 + Double($1 * $1) }
        XCTAssertGreaterThan(earlyEnergy, 0.0001, "Fade-out should ramp smoothly instead of hard-cutting on sample 0")
        XCTAssertLessThan(lateEnergy, earlyEnergy * 0.05, "Fade-out should decay toward silence within 100 ms")

        // Non-finite / out-of-range volume clamps safely without NaN
        synth.update(mode: .ocean, volume: .nan)
        left.withUnsafeMutableBufferPointer { lBuf in
            right.withUnsafeMutableBufferPointer { rBuf in
                synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: 1_024, sampleRate: 48_000)
            }
        }
        XCTAssertTrue(left.prefix(1_024).allSatisfy { $0.isFinite && abs($0) <= 0.96 })

        // Reset zeroes subsequent .off block immediately
        synth.reset()
        left.withUnsafeMutableBufferPointer { lBuf in
            right.withUnsafeMutableBufferPointer { rBuf in
                synth.renderStereo(left: lBuf.baseAddress!, right: rBuf.baseAddress!, frameCount: 512, sampleRate: 48_000)
            }
        }
        XCTAssertTrue(left.prefix(512).allSatisfy { $0 == 0 })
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

    func testRecommendedModeMatchesSceneMoodsWithoutSubstringCollisions() {
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Lo-Fi Vinyl Hamster"), .vinyl)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Lo-Fi Fireside Cat"), .fire)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Tropical Parrot"), .ocean)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Bioluminescent Abyss"), .ocean)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Northern Lights"), .rain)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Black Hole"), .brown)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Geiss - Spiral Artifact"), .pink)
        // Word-boundary check: "scatter" and "cathedral" must NOT false-match "cat" -> .fire
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Rovastar - Cathedral of Light"), .pink)
        XCTAssertEqual(AmbientNoiseMode.recommendedMode(forPresetName: "Flexi - Scatter Storm"), .pink)
    }
}
