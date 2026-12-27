import Foundation
import os

/// Fixed-capacity interleaved stereo PCM ring buffer for real-time audio -> render thread handoff.
/// Writers (Core Audio IOProc) never allocate; readers drain available frames in FIFO order.
public final class StereoAudioRingBuffer: @unchecked Sendable {
    public let capacityFrames: Int

    private var lock = os_unfair_lock_s()
    private var buffer: [Float]
    private var writeFrame: Int = 0
    private var readFrame: Int = 0
    private var availableFrames: Int = 0
    private var _sampleRate: Double = 48_000

    public init(capacityFrames: Int = 16_384) {
        let safeCap = max(512, capacityFrames)
        self.capacityFrames = safeCap
        self.buffer = [Float](repeating: 0, count: safeCap * 2)
    }

    public func setSampleRate(_ sampleRate: Double) {
        guard sampleRate > 8_000, sampleRate < 384_000 else { return }
        os_unfair_lock_lock(&lock)
        _sampleRate = sampleRate
        os_unfair_lock_unlock(&lock)
    }

    public var sampleRate: Double {
        os_unfair_lock_lock(&lock)
        let rate = _sampleRate
        os_unfair_lock_unlock(&lock)
        return rate
    }

    /// Writes interleaved stereo float frames (L, R, L, R, ...). Drops oldest frames if full.
    public func writeInterleaved(_ samples: UnsafePointer<Float>, frameCount: Int) {
        guard frameCount > 0 else { return }
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }

        let cap = capacityFrames
        if frameCount >= cap {
            let startFrame = frameCount - cap
            buffer.withUnsafeMutableBufferPointer { dst in
                dst.baseAddress?.update(from: samples.advanced(by: startFrame * 2), count: cap * 2)
            }
            writeFrame = 0
            readFrame = 0
            availableFrames = cap
            return
        }

        let firstChunk = min(frameCount, cap - writeFrame)
        let secondChunk = frameCount - firstChunk

        buffer.withUnsafeMutableBufferPointer { dst in
            guard let base = dst.baseAddress else { return }
            base.advanced(by: writeFrame * 2).update(from: samples, count: firstChunk * 2)
            if secondChunk > 0 {
                base.update(from: samples.advanced(by: firstChunk * 2), count: secondChunk * 2)
            }
        }

        writeFrame = (writeFrame + frameCount) % cap
        let newAvailable = availableFrames + frameCount
        if newAvailable > cap {
            let overflow = newAvailable - cap
            readFrame = (readFrame + overflow) % cap
            availableFrames = cap
        } else {
            availableFrames = newAvailable
        }
    }

    /// Writes separate non-interleaved left/right channels into the stereo buffer.
    public func writePlanar(left: UnsafePointer<Float>, right: UnsafePointer<Float>, frameCount: Int) {
        guard frameCount > 0 else { return }
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }

        let cap = capacityFrames
        let framesToWrite = min(frameCount, cap)
        let startOffset = frameCount - framesToWrite

        buffer.withUnsafeMutableBufferPointer { dst in
            guard let base = dst.baseAddress else { return }
            var w = writeFrame
            for i in 0..<framesToWrite {
                let srcIdx = startOffset + i
                base[w * 2] = left[srcIdx]
                base[w * 2 + 1] = right[srcIdx]
                w += 1
                if w == cap { w = 0 }
            }
            writeFrame = w
        }

        let newAvailable = availableFrames + framesToWrite
        if newAvailable > cap {
            let overflow = newAvailable - cap
            readFrame = (readFrame + overflow) % cap
            availableFrames = cap
        } else {
            availableFrames = newAvailable
        }
    }

    /// Drains up to `maxFrames` interleaved stereo frames into `destination` (length >= maxFrames * 2).
    public func readInterleaved(into destination: UnsafeMutablePointer<Float>, maxFrames: Int) -> (frames: Int, sampleRate: Double) {
        guard maxFrames > 0 else { return (0, sampleRate) }
        os_unfair_lock_lock(&lock)
        defer { os_unfair_lock_unlock(&lock) }

        let count = min(maxFrames, availableFrames)
        guard count > 0 else { return (0, _sampleRate) }

        let cap = capacityFrames
        let firstChunk = min(count, cap - readFrame)
        let secondChunk = count - firstChunk

        buffer.withUnsafeBufferPointer { src in
            guard let base = src.baseAddress else { return }
            destination.update(from: base.advanced(by: readFrame * 2), count: firstChunk * 2)
            if secondChunk > 0 {
                destination.advanced(by: firstChunk * 2).update(from: base, count: secondChunk * 2)
            }
        }

        readFrame = (readFrame + count) % cap
        availableFrames -= count
        return (count, _sampleRate)
    }

    public func clear() {
        os_unfair_lock_lock(&lock)
        writeFrame = 0
        readFrame = 0
        availableFrames = 0
        os_unfair_lock_unlock(&lock)
    }
}
