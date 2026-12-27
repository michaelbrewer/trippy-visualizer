import AudioDSP
import AVFoundation
import Foundation

/// Native local audio file player (MP3, M4A, WAV, FLAC, AIFF) backed by `AVAudioEngine`.
/// Plays directly to Mac speakers while tapping stereo PCM frames straight into `StereoAudioRingBuffer`
/// so visuals react with zero latency even while our own PID is excluded from the system audio tap.
@MainActor
public final class SetlistAudioPlayer: ObservableObject {
    @Published public private(set) var isPlaying: Bool = false
    @Published public private(set) var currentTime: Double = 0
    @Published public private(set) var duration: Double = 0
    @Published public private(set) var activeFilePath: String?
    @Published public private(set) var lastError: String?

    public var onTrackFinished: (() -> Void)?
    public var onAudioInterrupted: (() -> Void)?

    private let ringBuffer: StereoAudioRingBuffer
    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var currentFile: AVAudioFile?
    private var fileSampleRate: Double = 44_100
    private var fileLengthFrames: AVAudioFramePosition = 0
    private var seekOffsetFrames: AVAudioFramePosition = 0
    private var scheduleGeneration: UInt64 = 0
    private nonisolated(unsafe) var tapInstalled = false
    private nonisolated(unsafe) var progressTimer: Timer?
    private nonisolated(unsafe) var configChangeObserver: NSObjectProtocol?

    public init(ringBuffer: StereoAudioRingBuffer) {
        self.ringBuffer = ringBuffer
        engine.attach(playerNode)
        configChangeObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleEngineConfigurationChange()
            }
        }
    }

    deinit {
        progressTimer?.invalidate()
        if let observer = configChangeObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Reads basic title/artist/duration metadata from a local audio file synchronously.
    public static func readMetadata(for url: URL) -> (title: String, artist: String, duration: Double?) {
        var duration: Double?
        if let file = try? AVAudioFile(forReading: url) {
            let sr = file.processingFormat.sampleRate
            if sr > 0 {
                duration = Double(file.length) / sr
            }
        }

        let parsed = SetlistEntry.parseFilenameMetadata(stem: url.deletingPathExtension().lastPathComponent)
        return (parsed.title, parsed.artist, duration)
    }

    @discardableResult
    public func play(filePath: String) -> Bool {
        // Always stop any prior playback and remove mixer tap BEFORE validation so a failed switch never leaves a dual ring-buffer writer.
        stopPlaybackInternal(clearTrack: true)

        let url = URL(fileURLWithPath: filePath)
        guard FileManager.default.fileExists(atPath: filePath) else {
            lastError = "File not found: \(url.lastPathComponent)"
            return false
        }

        do {
            let file = try AVAudioFile(forReading: url)
            guard file.length > 0, file.processingFormat.sampleRate > 0 else {
                lastError = "Audio file is empty: \(url.lastPathComponent)"
                return false
            }

            currentFile = file
            activeFilePath = filePath
            fileSampleRate = file.processingFormat.sampleRate
            fileLengthFrames = file.length
            duration = fileSampleRate > 0 ? Double(fileLengthFrames) / fileSampleRate : 0
            seekOffsetFrames = 0
            currentTime = 0
            lastError = nil

            engine.disconnectNodeOutput(playerNode)
            engine.connect(playerNode, to: engine.mainMixerNode, format: file.processingFormat)
            installTapIfNeeded()

            if !engine.isRunning {
                engine.prepare()
                try engine.start()
            }

            scheduleSegment(from: 0)
            playerNode.play()
            isPlaying = true
            startProgressTimer()
            return true
        } catch {
            lastError = "Unable to play \(url.lastPathComponent): \(error.localizedDescription)"
            stop()
            return false
        }
    }

    public func togglePlayPause() {
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    public func pause() {
        guard isPlaying else { return }
        let pos = computeCurrentTime()
        if duration > 0 && pos >= duration - 0.05 {
            currentTime = 0
            seekOffsetFrames = 0
        } else {
            currentTime = pos
            let maxStart = max(0, fileLengthFrames - 1)
            seekOffsetFrames = min(maxStart, max(0, AVAudioFramePosition(pos * fileSampleRate)))
        }
        stopPlaybackInternal(clearTrack: false)
    }

    @discardableResult
    public func resume() -> Bool {
        guard !isPlaying, currentFile != nil, fileLengthFrames > 0 else { return false }
        if seekOffsetFrames >= fileLengthFrames {
            seekOffsetFrames = 0
            currentTime = 0
        }
        do {
            installTapIfNeeded()
            if !engine.isRunning {
                engine.prepare()
                try engine.start()
            }
            scheduleSegment(from: seekOffsetFrames)
            playerNode.play()
            isPlaying = true
            startProgressTimer()
            return true
        } catch {
            lastError = "Resume failed: \(error.localizedDescription)"
            stopPlaybackInternal(clearTrack: false)
            return false
        }
    }

    public func seek(to seconds: Double) {
        guard currentFile != nil, fileSampleRate > 0, fileLengthFrames > 0 else { return }
        let clamped = max(0, min(seconds, max(0, duration - 0.1)))
        let targetFrame = min(fileLengthFrames - 1, max(0, AVAudioFramePosition(clamped * fileSampleRate)))
        let wasPlaying = isPlaying

        scheduleGeneration &+= 1
        playerNode.stop()
        seekOffsetFrames = targetFrame
        currentTime = clamped

        if wasPlaying {
            scheduleSegment(from: targetFrame)
            playerNode.play()
            isPlaying = true
            startProgressTimer()
        }
    }

    public func stop() {
        stopPlaybackInternal(clearTrack: true)
    }

    // MARK: - Private

    private func stopPlaybackInternal(clearTrack: Bool) {
        scheduleGeneration &+= 1
        playerNode.stop()
        isPlaying = false
        stopProgressTimer()
        if tapInstalled {
            engine.mainMixerNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if engine.isRunning {
            engine.stop()
        }
        if clearTrack {
            currentFile = nil
            activeFilePath = nil
            fileLengthFrames = 0
            seekOffsetFrames = 0
            currentTime = 0
            duration = 0
        }
    }

    private func installTapIfNeeded() {
        guard !tapInstalled else { return }
        let ring = ringBuffer
        let mixer = engine.mainMixerNode
        let format = mixer.outputFormat(forBus: 0)
        guard format.channelCount > 0, format.sampleRate > 0 else { return }

        // Feed stereo PCM frames directly into the lock-free visualizer ring buffer
        mixer.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            guard let channels = buffer.floatChannelData else { return }
            let frameCount = Int(buffer.frameLength)
            guard frameCount > 0 else { return }
            ring.setSampleRate(buffer.format.sampleRate)
            let left = channels[0]
            let right = buffer.format.channelCount > 1 ? channels[1] : channels[0]
            ring.writePlanar(left: left, right: right, frameCount: frameCount)
        }
        tapInstalled = true
    }

    private func scheduleSegment(from startFrame: AVAudioFramePosition) {
        guard let file = currentFile else { return }
        let remaining = max(0, fileLengthFrames - startFrame)
        guard remaining > 0 else { return }

        scheduleGeneration &+= 1
        let gen = scheduleGeneration
        seekOffsetFrames = startFrame

        let frameCount = AVAudioFrameCount(min(remaining, AVAudioFramePosition(UInt32.max)))
        playerNode.scheduleSegment(
            file,
            startingFrame: startFrame,
            frameCount: frameCount,
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.scheduleGeneration == gen, self.isPlaying else { return }
                // Tear down mixer tap and stop engine BEFORE notifying controller so system capture never shares the ring buffer
                self.stopPlaybackInternal(clearTrack: false)
                self.seekOffsetFrames = 0
                self.currentTime = 0
                self.onTrackFinished?()
            }
        }
    }

    private func handleEngineConfigurationChange() {
        guard isPlaying, let file = currentFile else { return }
        let savedPos = computeCurrentTime()
        let maxStart = max(0, fileLengthFrames - 1)
        seekOffsetFrames = min(maxStart, max(0, AVAudioFramePosition(savedPos * fileSampleRate)))
        currentTime = savedPos
        stopPlaybackInternal(clearTrack: false)
        engine.disconnectNodeOutput(playerNode)
        engine.connect(playerNode, to: engine.mainMixerNode, format: file.processingFormat)
        if !resume() {
            onAudioInterrupted?()
        }
    }

    private func computeCurrentTime() -> Double {
        guard fileSampleRate > 0 else { return 0 }
        if let nodeTime = playerNode.lastRenderTime,
           let playerTime = playerNode.playerTime(forNodeTime: nodeTime),
           playerTime.sampleRate > 0 {
            let playedSeconds = Double(playerTime.sampleTime) / playerTime.sampleRate
            let total = Double(seekOffsetFrames) / fileSampleRate + playedSeconds
            return max(0, min(duration, total))
        }
        return Double(seekOffsetFrames) / fileSampleRate
    }

    private func startProgressTimer() {
        stopProgressTimer()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self, self.isPlaying else { return }
                self.currentTime = self.computeCurrentTime()
            }
        }
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }
}
