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

    public func configure(mode: AmbientNoiseMode, volume: Float) {
        activeMode = mode
        activeVolume = volume
        synthesizer.update(mode: mode, volume: volume)

        if mode == .off || volume <= 0.001 {
            stop()
        } else if !isRunning {
            start()
        }
    }

    public func stop() {
        synthesizer.update(mode: .off, volume: 0)
        if engine.isRunning {
            engine.stop()
        }
        isRunning = false
    }

    // MARK: - Private

    private func start() {
        lastError = nil
        let outputFormat = engine.outputNode.outputFormat(forBus: 0)
        let sampleRate = (outputFormat.sampleRate.isFinite && outputFormat.sampleRate >= 8_000)
            ? outputFormat.sampleRate
            : 48_000
        guard let renderFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 2) else {
            lastError = "Unable to create stereo format for ambient audio"
            return
        }

        if let existing = sourceNode {
            engine.disconnectNodeOutput(existing)
            engine.detach(existing)
            sourceNode = nil
        }

        let synth = synthesizer
        let node = AVAudioSourceNode(format: renderFormat) { _, _, frameCount, audioBufferList -> OSStatus in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let frames = Int(frameCount)
            guard frames > 0, abl.count >= 2,
                  let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self),
                  let rightPtr = abl[1].mData?.assumingMemoryBound(to: Float.self) else {
                return noErr
            }
            synth.renderStereo(left: leftPtr, right: rightPtr, frameCount: frames, sampleRate: sampleRate)
            return noErr
        }

        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: renderFormat)
        sourceNode = node

        do {
            engine.prepare()
            try engine.start()
            isRunning = true
        } catch {
            lastError = "Ambient audio failed: \(error.localizedDescription)"
            isRunning = false
        }
    }

    private func handleConfigurationChange() {
        guard activeMode != .off, activeVolume > 0.001 else { return }
        if engine.isRunning {
            engine.stop()
        }
        isRunning = false
        start()
    }
}
