import AudioDSP
import AVFoundation
import Foundation

/// Plays procedural ambient soundscapes on a dedicated `AVAudioEngine` (`AVAudioSourceNode`).
/// Never writes to `StereoAudioRingBuffer`, and Trippy Visualizer's own PID is excluded from the
/// Core Audio System Tap — so ambient sound plays to speakers/headphones without muddying visuals.
@MainActor
public final class AmbientNoisePlayer: ObservableObject {
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var lastError: String?

    private let synthesizer = AmbientNoiseSynthesizer()
    private let engine = AVAudioEngine()
    private var sourceNode: AVAudioSourceNode?
    private var activeMode: AmbientNoiseMode = .off
    private var activeVolume: Float = 0.30
    private var fadeOutStopTask: Task<Void, Never>?
    private nonisolated(unsafe) var configChangeObserver: NSObjectProtocol?

    public init() {
        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleConfigurationChange()
            }
        }
    }

    deinit {
        if let observer = configChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Updates ambient mode & volume. Fades out smoothly (~100 ms) before halting `AVAudioEngine` when turning off.
    /// Returns `true` when the engine transitioned from stopped to running.
    @discardableResult
    public func configure(mode: AmbientNoiseMode, volume: Float) -> Bool {
        activeMode = mode
        activeVolume = volume
        fadeOutStopTask?.cancel()
        fadeOutStopTask = nil

        if mode == .off || volume <= 0.001 {
            synthesizer.update(mode: .off, volume: 0)
            if isRunning {
                // Allow ~100 ms for the synthesizer's 25 ms exponential fade-out to reach silence before stopping engine
                fadeOutStopTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 110_000_000)
                    guard !Task.isCancelled, let self else { return }
                    guard self.activeMode == .off || self.activeVolume <= 0.001 else { return }
                    self.haltEngineNow()
                }
            }
            return false
        }

        synthesizer.update(mode: mode, volume: volume)
        if !isRunning {
            return start()
        }
        return false
    }

    public func stop() {
        fadeOutStopTask?.cancel()
        fadeOutStopTask = nil
        activeMode = .off
        activeVolume = 0
        haltEngineNow()
    }

    // MARK: - Private

    private func haltEngineNow() {
        synthesizer.reset()
        if engine.isRunning {
            engine.stop()
        }
        isRunning = false
    }

    @discardableResult
    private func start() -> Bool {
        lastError = nil
        let outputFormat = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = (outputFormat.sampleRate.isFinite && outputFormat.sampleRate >= 8_000)
            ? outputFormat.sampleRate
            : 48_000
        guard let renderFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            lastError = "Unable to create stereo format for ambient audio"
            return false
        }

        if let existing = sourceNode {
            engine.disconnectNodeOutput(existing)
            engine.detach(existing)
            sourceNode = nil
        }

        let node = Self.makeSourceNode(format: renderFormat, sampleRate: sampleRate, synthesizer: synthesizer)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
        sourceNode = node

        do {
            engine.prepare()
            try engine.start()
            isRunning = true
            return true
        } catch {
            lastError = "Ambient audio failed: \(error.localizedDescription)"
            isRunning = false
            return false
        }
    }

    /// Created in a `nonisolated` context so `AVAudioSourceNodeRenderBlock` does NOT inherit `@MainActor`
    /// isolation and trap under Swift 6 dynamic actor checks on Core Audio's real-time thread.
    private nonisolated static func makeSourceNode(
        format: AVAudioFormat,
        sampleRate: Double,
        synthesizer: AmbientNoiseSynthesizer
    ) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { isSilence, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            let requiredBytes = frames * MemoryLayout<Float>.size
            guard frames > 0, abl.count >= 2,
                  Int(abl[0].mDataByteSize) >= requiredBytes,
                  Int(abl[1].mDataByteSize) >= requiredBytes,
                  let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self),
                  let rightPtr = abl[1].mData?.assumingMemoryBound(to: Float.self) else {
                isSilence.pointee = true
                for i in 0..<abl.count {
                    if let ptr = abl[i].mData {
                        memset(ptr, 0, Int(abl[i].mDataByteSize))
                    }
                }
                return noErr
            }
            synthesizer.renderStereo(left: leftPtr, right: rightPtr, frameCount: frames, sampleRate: sampleRate)
            return noErr
        }
    }

    private func handleConfigurationChange() {
        guard activeMode != .off, activeVolume > 0.001, isRunning else { return }
        if engine.isRunning {
            engine.stop()
        }
        isRunning = false
        _ = start()
    }
}
