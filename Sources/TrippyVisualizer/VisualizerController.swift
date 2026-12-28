import AppKit
import AudioDSP
import CoreAudio
import Foundation
import UniformTypeIdentifiers

public enum InspectorTab: String, CaseIterable, Sendable {
    case visuals = "Visuals"
    case songs = "Songs"
    case sound = "Sound"
}

public enum SongsPanelMode: String, CaseIterable, Sendable {
    case autoFollow = "Auto-Follow"
    case setlist = "Setlist Player"
}

public struct TopBarMediaInfo: Equatable, Sendable {
    public let title: String
    public let subtitle: String
    public let isPlaying: Bool
    public let isSetlistActive: Bool
    public let canPin: Bool
    public let isPinned: Bool
}

public struct RenderSettings: Equatable, Sendable {
    public var tuning: AudioTuningParameters
    public var isLocked: Bool
    public var cycleDuration: Double
    public var blendDuration: Double
    public var hardCutsOnDrops: Bool
    public var overlayPath: String?
    public var overlayBlendMode: OverlayBlendMode
    public var overlayOpacity: Float
}

public struct TelemetryUpdate: Sendable {
    public let analysis: AudioAnalysisSnapshot
    public let fps: Double
    public let hasAudioSignal: Bool
}

/// Isolated observable store for high-frequency HUD telemetry (FPS + 24-band spectrum)
/// so updating meters never forces the entire HUD / preset list to re-diff.
@MainActor
public final class LiveTelemetry: ObservableObject {
    @Published public var analysis = AudioAnalysisSnapshot()
    @Published public var fps: Double = 60
}

/// Central @MainActor state coordinating audio capture, DSP tuning, preset cycling, and HUD visibility.
@MainActor
public final class VisualizerController: ObservableObject {
    // Audio source
    @Published public var audioSource: AudioSourceKind = .systemAudio {
        didSet {
            guard audioSource != oldValue else { return }
            stopLocalSetlistPlayback(resumeCapture: false)
            restartAudioCapture()
        }
    }
    @Published public private(set) var inputDevices: [AudioInputDevice] = []
    @Published public private(set) var audioStatus: String = "Starting System Audio..."
    @Published public private(set) var hasAudioSignal: Bool = false
    @Published public private(set) var showSilenceHint: Bool = false

    // Fine-tuning DSP parameters (persisted)
    @Published public var tuning: AudioTuningParameters {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }

    // Preset playback behavior (persisted)
    @Published public var isLocked: Bool {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }
    @Published public var shuffle: Bool {
        didSet { savePreferences() }
    }
    @Published public var cycleDuration: Double {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }
    @Published public var blendDuration: Double {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }
    @Published public var hardCutsOnDrops: Bool {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }

    // Layer 2 overlay visualization (e.g. Chomp Circuit or Star Swarm on top of MilkDrop)
    @Published public var overlayPresetPath: String? {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }
    @Published public var overlayBlendMode: OverlayBlendMode {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }
    @Published public var overlayOpacity: Float {
        didSet {
            savePreferences()
            pushRenderSettings()
        }
    }

    // Now Playing, Song Queue & Setlist Player
    @Published public var autoSwitchMode: SongAutoSwitchMode {
        didSet {
            songQueueEngine.advanceQueueOnTrackChange = autoSwitchMode.advanceQueueOnTrackChange
            songQueueEngine.switchOnEveryTrack = autoSwitchMode.switchOnEveryTrack
            savePreferences()
        }
    }
    @Published public private(set) var songRules: [SongVisualRule] = []
    @Published public private(set) var queuedVisuals: [QueuedVisualItem] = []
    @Published public private(set) var setlistEntries: [SetlistEntry] = []
    @Published public private(set) var activeSetlistIndex: Int?
    @Published public private(set) var appleMusicPlaylists: [String] = []
    @Published public private(set) var isLoadingAppleMusicPlaylists: Bool = false
    @Published public private(set) var setlistStatusMessage: String?

    // UI state
    @Published public var isHUDVisible: Bool = true {
        didSet { rendererView?.setHUDVisible(isHUDVisible || isDualScreenActive) }
    }
    @Published public var isFullscreen: Bool = false
    @Published public var isControlsExpanded: Bool = true
    @Published public var selectedInspectorTab: InspectorTab = .visuals
    @Published public var songsPanelMode: SongsPanelMode = .autoFollow
    @Published public var searchQuery: String = ""

    // Dual-Screen Mode state (available only when 2+ displays are connected)
    @Published public private(set) var externalDisplays: [DisplayDescriptor] = []
    @Published public private(set) var isDualScreenAvailable: Bool = false
    @Published public private(set) var isDualScreenActive: Bool = false {
        didSet { rendererView?.setHUDVisible(isHUDVisible || isDualScreenActive) }
    }
    @Published public private(set) var selectedExternalDisplayID: CGDirectDisplayID?

    // Ambient sound bed (procedural AVAudioSourceNode, isolated from visual DSP)
    @Published public private(set) var ambientNoiseMode: AmbientNoiseMode = .off
    @Published public var ambientNoiseVolume: Float = 0.30 {
        didSet {
            syncAmbientNoise()
            savePreferences()
        }
    }
    @Published public private(set) var ambientMatchScene: Bool = false

    // Live DSP telemetry (isolated from root controller objectWillChange)
    public let telemetry = LiveTelemetry()

    public let presetLibrary: PresetLibrary
    public let captureManager: AudioCaptureManager
    public let nowPlayingMonitor = NowPlayingMonitor()
    public let setlistPlayer: SetlistAudioPlayer
    public let ambientNoisePlayer = AmbientNoisePlayer()
    public weak var rendererView: ProjectMOpenGLView? {
        didSet { syncRendererInitialState() }
    }
    public var onHUDVisibilityChanged: ((Bool) -> Void)?
    public var onToggleFullscreen: (() -> Void)?
    public var onDisplayLayoutChanged: ((DisplayLayoutResolution) -> Void)?

    private var songQueueEngine: SongQueueEngine
    private var setlistDeck: SetlistDeckEngine
    private var cachedBundledOverlayOptions: [PresetItem] = []
    public private(set) var cachedCustomPresets: [PresetItem] = []
    public private(set) var cachedSampleMilkPresets: [PresetItem] = []
    private var isCapturePausedForLocalSetlist = false
    private var hasStarted = false
    private var connectedDisplays: [DisplayDescriptor] = []
    private var preferredExternalDisplayID: CGDirectDisplayID?
    private var lastSignalDate = Date()
    private var lastPresetSwitchDate = Date.distantPast

    public init() {
        let defaults = UserDefaults.standard
        let savedTuning = AudioTuningParameters(
            bassGainDB: defaults.object(forKey: "tv.bassGainDB") as? Float ?? AudioTuningParameters.balanced.bassGainDB,
            midGainDB: defaults.object(forKey: "tv.midGainDB") as? Float ?? AudioTuningParameters.balanced.midGainDB,
            trebleGainDB: defaults.object(forKey: "tv.trebleGainDB") as? Float ?? AudioTuningParameters.balanced.trebleGainDB,
            drumPunch: defaults.object(forKey: "tv.drumPunch") as? Float ?? AudioTuningParameters.balanced.drumPunch,
            beatSensitivity: defaults.object(forKey: "tv.beatSensitivity") as? Float ?? AudioTuningParameters.balanced.beatSensitivity,
            inputGain: defaults.object(forKey: "tv.inputGain") as? Float ?? AudioTuningParameters.balanced.inputGain
        )
        self.tuning = savedTuning
        self.isLocked = defaults.object(forKey: "tv.isLocked") as? Bool ?? false
        self.shuffle = defaults.object(forKey: "tv.shuffle") as? Bool ?? true
        self.cycleDuration = defaults.object(forKey: "tv.cycleDuration") as? Double ?? 25.0
        self.blendDuration = defaults.object(forKey: "tv.blendDuration") as? Double ?? 3.0
        self.hardCutsOnDrops = defaults.object(forKey: "tv.hardCutsOnDrops") as? Bool ?? true
        let savedOverlayPath = defaults.string(forKey: "tv.overlayPresetPath")
        self.overlayPresetPath = (savedOverlayPath != nil && FileManager.default.fileExists(atPath: savedOverlayPath!)) ? savedOverlayPath : nil
        let savedBlendRaw = defaults.string(forKey: "tv.overlayBlendMode") ?? OverlayBlendMode.lumaKey.rawValue
        self.overlayBlendMode = OverlayBlendMode(rawValue: savedBlendRaw) ?? .lumaKey
        self.overlayOpacity = defaults.object(forKey: "tv.overlayOpacity") as? Float ?? 0.85
        if let savedDisplay = defaults.object(forKey: "tv.preferredExternalDisplayID") as? NSNumber {
            self.preferredExternalDisplayID = CGDirectDisplayID(savedDisplay.uint32Value)
        }

        let savedAutoSwitch = defaults.string(forKey: "tv.autoSwitchMode")
            .flatMap(SongAutoSwitchMode.init(rawValue:)) ?? .popVisualQueue
        let savedSongRules = SongQueueEngine.loadRules(from: defaults)
        let savedSetlist = SetlistDeckEngine.loadEntries(from: defaults)
        self.autoSwitchMode = savedAutoSwitch
        self.songRules = savedSongRules
        self.songQueueEngine = SongQueueEngine(
            rules: savedSongRules,
            advanceQueueOnTrackChange: savedAutoSwitch.advanceQueueOnTrackChange,
            switchOnEveryTrack: savedAutoSwitch.switchOnEveryTrack
        )
        self.setlistEntries = savedSetlist
        self.setlistDeck = SetlistDeckEngine(entries: savedSetlist)

        let savedAmbientMode = defaults.string(forKey: "tv.ambientNoiseMode")
            .flatMap(AmbientNoiseMode.init(rawValue:)) ?? .off
        let savedAmbientVol = defaults.object(forKey: "tv.ambientNoiseVolume") as? Float ?? 0.30
        let savedAmbientMatch = defaults.object(forKey: "tv.ambientMatchScene") as? Bool ?? false
        self.ambientNoiseMode = savedAmbientMode
        self.ambientNoiseVolume = max(0, min(1, savedAmbientVol.isFinite ? savedAmbientVol : 0.30))
        self.ambientMatchScene = savedAmbientMatch

        self.presetLibrary = PresetLibrary()
        let capture = AudioCaptureManager()
        self.captureManager = capture
        self.setlistPlayer = SetlistAudioPlayer(ringBuffer: capture.ringBuffer)

        self.captureManager.onStatusChange = { [weak self] status in
            Task { @MainActor [weak self] in
                guard let self, !self.isCapturePausedForLocalSetlist else { return }
                self.audioStatus = status
            }
        }
        self.nowPlayingMonitor.onTrackUpdate = { [weak self] track in
            self?.handleNowPlayingUpdate(track)
        }
        self.setlistPlayer.onTrackFinished = { [weak self] in
            self?.handleLocalSetlistTrackFinished()
        }
        self.setlistPlayer.onAudioInterrupted = { [weak self] in
            guard let self else { return }
            self.setlistStatusMessage = self.setlistPlayer.lastError ?? "Audio output changed — paused Setlist"
            self.resumeCaptureAfterLocalSetlist()
        }
        refreshBundledOverlayCache()
        refreshInputDevices()
    }

    public func start() {
        hasStarted = true
        restartAudioCapture()
        syncRendererInitialState()
        syncAmbientNoise()
        nowPlayingMonitor.start()
    }

    public func stop() {
        hasStarted = false
        nowPlayingMonitor.stop()
        ambientNoisePlayer.stop()
        setlistPlayer.stop()
        isCapturePausedForLocalSetlist = false
        captureManager.stop()
    }

    // MARK: - Ambient Sound Bed

    public func selectAmbientNoiseMode(_ mode: AmbientNoiseMode) {
        ambientMatchScene = false
        ambientNoiseMode = mode
        syncAmbientNoise()
        savePreferences()
    }

    public func setAmbientMatchScene(_ enabled: Bool) {
        ambientMatchScene = enabled
        if enabled {
            ambientNoiseMode = AmbientNoiseMode.recommendedMode(forPresetName: presetLibrary.currentPreset?.name ?? "")
        }
        syncAmbientNoise()
        savePreferences()
    }

    private func syncAmbientNoise() {
        guard hasStarted else { return }
        let didStartEngine = ambientNoisePlayer.configure(mode: ambientNoiseMode, volume: ambientNoiseVolume)
        // If system audio tap started before our process had a Core Audio process object, recreate it once so ambient audio stays excluded.
        if didStartEngine && audioSource == .systemAudio && !isCapturePausedForLocalSetlist && !captureManager.didExcludeSelfProcess {
            restartAudioCapture()
        }
    }

    public func refreshInputDevices() {
        inputDevices = AudioCaptureManager.listInputDevices()
    }

    public func restartAudioCapture() {
        captureManager.ringBuffer.clear()
        lastSignalDate = Date()
        if showSilenceHint { showSilenceHint = false }
        if hasAudioSignal { hasAudioSignal = false }
        captureManager.start(source: audioSource)
    }

    public func selectAudioSource(_ source: AudioSourceKind) {
        let wasLocalSetlist = setlistPlayer.isPlaying || isCapturePausedForLocalSetlist
        if audioSource != source {
            audioSource = source
        } else if wasLocalSetlist {
            stopLocalSetlistPlayback(resumeCapture: false)
            restartAudioCapture()
        }
    }

    public func switchToDefaultMic() {
        refreshInputDevices()
        if let defaultID = AudioCaptureManager.defaultInputDeviceID() {
            selectAudioSource(.inputDevice(defaultID))
        } else if let first = inputDevices.first {
            selectAudioSource(.inputDevice(first.id))
        }
    }

    public func openSystemAudioPrivacySettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture",
            "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
        ]
        for raw in urls {
            if let url = URL(string: raw), NSWorkspace.shared.open(url) {
                return
            }
        }
    }

    // MARK: - Preset Controls

    public func toggleLock() {
        isLocked.toggle()
    }

    public func toggleHUD() {
        guard !isDualScreenActive else { return }
        isHUDVisible.toggle()
        onHUDVisibilityChanged?(isHUDVisible)
    }

    public func toggleSettingsPanel() {
        guard !isDualScreenActive else { return }
        if !isHUDVisible {
            isHUDVisible = true
            isControlsExpanded = true
            onHUDVisibilityChanged?(true)
        } else {
            isControlsExpanded.toggle()
        }
    }

    public func showHUD() {
        guard !isHUDVisible else { return }
        isHUDVisible = true
        onHUDVisibilityChanged?(true)
    }

    // MARK: - Dual-Screen Routing

    public var activeExternalDisplayName: String? {
        guard let id = selectedExternalDisplayID else { return externalDisplays.first?.name }
        return externalDisplays.first(where: { $0.id == id })?.name ?? externalDisplays.first?.name
    }

    public func updateConnectedDisplays(_ displays: [DisplayDescriptor]) {
        connectedDisplays = displays
        applyDisplayLayout(dualScreenRequested: isDualScreenActive)
    }

    public func toggleDualScreenMode() {
        setDualScreenMode(!isDualScreenActive)
    }

    public func setDualScreenMode(_ enabled: Bool) {
        let target = enabled && isDualScreenAvailable
        guard target != isDualScreenActive else { return }
        applyDisplayLayout(dualScreenRequested: target)
    }

    public func selectExternalDisplay(_ displayID: CGDirectDisplayID) {
        guard preferredExternalDisplayID != displayID || selectedExternalDisplayID != displayID else { return }
        preferredExternalDisplayID = displayID
        UserDefaults.standard.set(NSNumber(value: displayID), forKey: "tv.preferredExternalDisplayID")
        applyDisplayLayout(dualScreenRequested: isDualScreenActive)
    }

    private func applyDisplayLayout(dualScreenRequested: Bool) {
        let resolution = DisplayLayoutEngine.resolve(
            displays: connectedDisplays,
            dualScreenRequested: dualScreenRequested,
            preferredExternalDisplayID: preferredExternalDisplayID
        )
        externalDisplays = resolution.externalDisplays
        isDualScreenAvailable = resolution.isDualScreenAvailable
        isDualScreenActive = resolution.isDualScreenActive
        selectedExternalDisplayID = resolution.selectedExternalDisplayID
        onDisplayLayoutChanged?(resolution)
    }

    public func nextPreset(hardCut: Bool = false) {
        guard let preset = presetLibrary.next(shuffle: shuffle) else { return }
        loadPreset(preset, smooth: !hardCut)
    }

    public func previousPreset() {
        guard let preset = presetLibrary.previous() else { return }
        loadPreset(preset, smooth: true)
    }

    public func randomPreset() {
        guard let preset = presetLibrary.randomPreset() else { return }
        loadPreset(preset, smooth: true)
    }

    public func selectPreset(_ preset: PresetItem) {
        guard let selected = presetLibrary.select(preset: preset) else { return }
        loadPreset(selected, smooth: true)
    }

    public func choosePresetFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.message = "Choose a folder containing MilkDrop (.milk) or custom GLSL (.glsl) presets"
        panel.prompt = "Load Presets"
        if panel.runModal() == .OK, let url = panel.url {
            presetLibrary.loadFolder(url, persist: true)
            refreshBundledOverlayCache()
            syncTextureSearchPaths()
            if let first = presetLibrary.currentPreset {
                loadPreset(first, smooth: false)
            }
        }
    }

    public func resetToBundledPresets() {
        presetLibrary.resetToBundledPresets()
        refreshBundledOverlayCache()
        syncTextureSearchPaths()
        if let first = presetLibrary.currentPreset {
            loadPreset(first, smooth: false)
        }
    }

    public func applyMood(_ mood: AudioTuningParameters) {
        tuning = mood
    }

    public var overlayOptions: [PresetItem] {
        var result = presetLibrary.presets.filter { $0.kind == .customShader }
        var seenNames = Set(result.map { $0.name })
        for item in cachedBundledOverlayOptions where !seenNames.contains(item.name) {
            result.append(item)
            seenNames.insert(item.name)
        }
        return result
    }

    private func refreshBundledOverlayCache() {
        // Keep bundled Custom/*.glsl (and optional local-only Local/*.glsl) cached without hitting disk on HUD redraws
        var items: [PresetItem] = []
        var seen = Set<String>()
        if let bundledDir = PresetLibrary.locateBundledPresetsDirectory() {
            for subdir in ["Custom", "Local"] {
                let dir = bundledDir.appendingPathComponent(subdir)
                if let urls = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                    let bundled = urls
                        .filter { $0.pathExtension.lowercased() == "glsl" }
                        .map { PresetItem(url: $0) }
                        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                    for item in bundled where !seen.contains(item.name) {
                        items.append(item)
                        seen.insert(item.name)
                    }
                }
            }
        }
        cachedBundledOverlayOptions = items
        cachedCustomPresets = presetLibrary.presets.filter { $0.kind == .customShader }
        cachedSampleMilkPresets = Array(presetLibrary.presets.filter { $0.kind == .milkdrop }.prefix(40))
    }

    public var activeOverlayPreset: PresetItem? {
        guard let path = overlayPresetPath else { return nil }
        return overlayOptions.first { $0.url.path == path }
    }

    public func cycleOverlay() {
        let options = overlayOptions
        guard !options.isEmpty else {
            overlayPresetPath = nil
            return
        }
        guard let currentPath = overlayPresetPath,
              let idx = options.firstIndex(where: { $0.url.path == currentPath }) else {
            overlayPresetPath = options[0].url.path
            return
        }
        let nextIdx = idx + 1
        overlayPresetPath = nextIdx < options.count ? options[nextIdx].url.path : nil
    }

    // MARK: - Song Queue & Track Matching

    public var currentTrackMatchingRule: SongVisualRule? {
        guard let track = nowPlayingMonitor.currentTrack else { return nil }
        return songQueueEngine.matchingRule(for: track)
    }

    public func pinCurrentVisualToCurrentSong() {
        guard let track = nowPlayingMonitor.currentTrack,
              let base = presetLibrary.currentPreset else { return }
        songQueueEngine.upsertRule(
            matchQuery: track.ruleMatchQuery,
            basePresetName: base.name,
            overlayPresetName: activeOverlayPreset?.name
        )
        syncSongRules()
    }

    public func removeSongRule(id: UUID) {
        songQueueEngine.removeRule(id: id)
        syncSongRules()
    }

    public func queueCurrentVisual() {
        guard let base = presetLibrary.currentPreset else { return }
        queuePreset(base, overlayName: activeOverlayPreset?.name)
    }

    public func queuePreset(_ preset: PresetItem, overlayName: String? = nil) {
        songQueueEngine.enqueue(basePresetName: preset.name, overlayPresetName: overlayName)
        queuedVisuals = songQueueEngine.queue
    }

    public func removeQueuedVisual(id: UUID) {
        songQueueEngine.removeQueuedItem(id: id)
        queuedVisuals = songQueueEngine.queue
    }

    public func clearQueuedVisuals() {
        songQueueEngine.clearQueue()
        queuedVisuals = songQueueEngine.queue
    }

    // MARK: - Unified Media Transport & Setlist Player

    public var activeSetlistEntry: SetlistEntry? {
        setlistDeck.activeEntry
    }

    public var isLocalSetlistPlaybackSelected: Bool {
        if setlistPlayer.isPlaying { return true }
        return songsPanelMode == .setlist
            && activeSetlistEntry?.source == .localFile
            && setlistPlayer.activeFilePath != nil
    }

    public var isAppleMusicPlaying: Bool {
        nowPlayingMonitor.currentTrack?.source == MediaPlayerApp.appleMusic.rawValue
            && (nowPlayingMonitor.currentTrack?.isPlaying ?? false)
    }

    public var topBarMediaInfo: TopBarMediaInfo? {
        if setlistPlayer.isPlaying || (songsPanelMode == .setlist && activeSetlistEntry != nil),
           let entry = activeSetlistEntry {
            let playing = (entry.source == .localFile) ? setlistPlayer.isPlaying : isAppleMusicPlaying
            return TopBarMediaInfo(
                title: entry.title,
                subtitle: entry.artist.isEmpty ? "Setlist" : entry.artist,
                isPlaying: playing,
                isSetlistActive: true,
                canPin: false,
                isPinned: false
            )
        }
        if let track = nowPlayingMonitor.currentTrack {
            return TopBarMediaInfo(
                title: track.title,
                subtitle: track.artist.isEmpty ? track.source : track.artist,
                isPlaying: track.isPlaying,
                isSetlistActive: false,
                canPin: presetLibrary.currentPreset != nil,
                isPinned: currentTrackMatchingRule != nil
            )
        }
        return nil
    }

    public func toggleMediaPlayPause() {
        if topBarMediaInfo?.isSetlistActive == true {
            toggleSetlistPlayPause()
        } else {
            nowPlayingMonitor.sendTransportCommand(.playPause)
        }
    }

    public func nextMediaTrack() {
        if topBarMediaInfo?.isSetlistActive == true {
            nextSetlistTrack()
        } else {
            nowPlayingMonitor.sendTransportCommand(.nextTrack)
        }
    }

    public func previousMediaTrack() {
        if topBarMediaInfo?.isSetlistActive == true {
            previousSetlistTrack()
        } else {
            nowPlayingMonitor.sendTransportCommand(.previousTrack)
        }
    }

    public func playSetlistEntry(index: Int) {
        guard let entry = setlistDeck.select(index: index) else { return }
        activeSetlistIndex = setlistDeck.activeIndex
        setlistStatusMessage = nil
        applyNamedVisual(basePresetName: entry.basePresetName, overlayPresetName: entry.overlayPresetName)

        switch entry.source {
        case .localFile:
            guard let path = entry.filePath else {
                stopLocalSetlistPlayback(resumeCapture: true)
                setlistStatusMessage = "Missing file path for \(entry.title)"
                return
            }
            pauseCaptureForLocalSetlist()
            if !setlistPlayer.play(filePath: path) {
                setlistStatusMessage = setlistPlayer.lastError ?? "Could not play \(entry.title)"
                resumeCaptureAfterLocalSetlist()
            }
        case .appleMusic:
            stopLocalSetlistPlayback(resumeCapture: true)
            guard let pid = entry.appleMusicPersistentID else {
                setlistStatusMessage = "Missing Apple Music track ID for \(entry.title)"
                return
            }
            nowPlayingMonitor.playAppleMusicTrack(
                persistentID: pid,
                playlistName: entry.appleMusicPlaylistName
            ) { [weak self] errorMessage in
                self?.setlistStatusMessage = errorMessage
            }
        }
    }

    public func playSetlistEntry(id: UUID) {
        guard let idx = setlistEntries.firstIndex(where: { $0.id == id }) else { return }
        playSetlistEntry(index: idx)
    }

    public func toggleSetlistPlayPause() {
        if setlistPlayer.isPlaying {
            setlistPlayer.pause()
            resumeCaptureAfterLocalSetlist()
            return
        }
        if let entry = activeSetlistEntry {
            switch entry.source {
            case .localFile:
                if let path = entry.filePath, setlistPlayer.activeFilePath == path {
                    pauseCaptureForLocalSetlist()
                    if !setlistPlayer.resume() {
                        setlistStatusMessage = setlistPlayer.lastError ?? "Could not resume \(entry.title)"
                        resumeCaptureAfterLocalSetlist()
                    }
                } else if let idx = activeSetlistIndex {
                    playSetlistEntry(index: idx)
                }
            case .appleMusic:
                nowPlayingMonitor.sendTransportCommand(.playPause, preferredPlayer: .appleMusic)
            }
        } else if !setlistEntries.isEmpty {
            playSetlistEntry(index: 0)
        }
    }

    public func nextSetlistTrack() {
        guard let entry = setlistDeck.next(), let idx = setlistDeck.activeIndex else { return }
        _ = entry
        playSetlistEntry(index: idx)
    }

    public func previousSetlistTrack() {
        guard let entry = setlistDeck.previous(), let idx = setlistDeck.activeIndex else { return }
        _ = entry
        playSetlistEntry(index: idx)
    }

    public func seekSetlist(to seconds: Double) {
        guard isLocalSetlistPlaybackSelected else { return }
        setlistPlayer.seek(to: seconds)
    }

    public func addLocalAudioFiles() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.audio]
        panel.message = "Choose local audio files (MP3, M4A, WAV, FLAC, AIFF) to add to your Setlist"
        panel.prompt = "Add to Setlist"
        if panel.runModal() == .OK {
            addLocalAudioFiles(urls: panel.urls)
        }
    }

    @discardableResult
    public func addLocalAudioFiles(urls: [URL]) -> Int {
        let supportedExts: Set<String> = ["mp3", "m4a", "aac", "wav", "flac", "aiff", "aif", "caf"]
        let defaultBase = presetLibrary.currentPreset?.name ?? presetLibrary.presets.first?.name ?? "Flying Between Mountains"
        let defaultOverlay = activeOverlayPreset?.name

        var newEntries: [SetlistEntry] = []
        for url in urls where url.isFileURL {
            guard supportedExts.contains(url.pathExtension.lowercased()),
                  FileManager.default.fileExists(atPath: url.path) else { continue }
            let meta = SetlistAudioPlayer.readMetadata(for: url)
            newEntries.append(SetlistEntry(
                title: meta.title,
                artist: meta.artist,
                durationSeconds: meta.duration,
                source: .localFile,
                filePath: url.path,
                basePresetName: defaultBase,
                overlayPresetName: defaultOverlay
            ))
        }

        guard !newEntries.isEmpty else { return 0 }
        setlistDeck.append(newEntries)
        syncSetlistEntries()
        songsPanelMode = .setlist
        setlistStatusMessage = "Added \(newEntries.count) audio \(newEntries.count == 1 ? "file" : "files")"
        return newEntries.count
    }

    public func refreshAppleMusicPlaylists() {
        guard !isLoadingAppleMusicPlaylists else { return }
        isLoadingAppleMusicPlaylists = true
        setlistStatusMessage = nil
        Task { [weak self] in
            guard let self else { return }
            let names = await self.nowPlayingMonitor.fetchAppleMusicPlaylists()
            self.appleMusicPlaylists = names
            self.isLoadingAppleMusicPlaylists = false
            if names.isEmpty {
                self.setlistStatusMessage = self.nowPlayingMonitor.lastAutomationError
                    ?? "No Apple Music playlists found (allow Automation if prompted)"
            }
        }
    }

    public func importAppleMusicPlaylist(_ playlistName: String) {
        let defaultBase = presetLibrary.currentPreset?.name ?? presetLibrary.presets.first?.name ?? "Flying Between Mountains"
        let defaultOverlay = activeOverlayPreset?.name
        setlistStatusMessage = "Importing \"\(playlistName)\"..."
        Task { [weak self] in
            guard let self else { return }
            let imported = await self.nowPlayingMonitor.fetchAppleMusicTracks(
                playlistName: playlistName,
                limit: 50,
                defaultBasePreset: defaultBase,
                defaultOverlayPreset: defaultOverlay
            )
            if imported.isEmpty {
                self.setlistStatusMessage = self.nowPlayingMonitor.lastAutomationError
                    ?? "No tracks imported from \"\(playlistName)\""
                return
            }
            self.setlistDeck.append(imported)
            self.syncSetlistEntries()
            self.songsPanelMode = .setlist
            self.setlistStatusMessage = "Imported \(imported.count) tracks from \"\(playlistName)\""
        }
    }

    public func moveSetlistEntry(id: UUID, by offset: Int) {
        setlistDeck.move(id: id, by: offset)
        syncSetlistEntries()
    }

    public func removeSetlistEntry(id: UUID) {
        let wasActiveLocal = activeSetlistEntry?.id == id && activeSetlistEntry?.source == .localFile
        setlistDeck.remove(id: id)
        syncSetlistEntries()
        if wasActiveLocal {
            stopLocalSetlistPlayback(resumeCapture: true)
        }
    }

    public func updateSetlistEntryVisual(id: UUID, basePresetName: String, overlayPresetName: String?) {
        setlistDeck.updateVisual(id: id, basePresetName: basePresetName, overlayPresetName: overlayPresetName)
        syncSetlistEntries()
        if activeSetlistEntry?.id == id {
            applyNamedVisual(basePresetName: basePresetName, overlayPresetName: overlayPresetName)
        }
    }

    public func clearSetlist() {
        stopLocalSetlistPlayback(resumeCapture: true)
        setlistDeck.clear()
        syncSetlistEntries()
        setlistStatusMessage = nil
    }

    // MARK: - Callbacks from Renderer

    public func handlePresetSwitchRequested(isHardCut: Bool) {
        guard !isLocked else { return }
        // Guard against rapid-fire switches on consecutive beats
        let now = Date()
        if isHardCut && now.timeIntervalSince(lastPresetSwitchDate) < max(6.0, cycleDuration * 0.4) {
            return
        }
        nextPreset(hardCut: isHardCut)
    }

    public func handlePresetLoadFailed(path: String) {
        // Silently advance past any broken legacy .milk preset so visuals never stall
        if presetLibrary.presets.count > 1 {
            nextPreset(hardCut: false)
        }
    }

    public func receiveTelemetry(_ update: TelemetryUpdate) {
        if isHUDVisible || isDualScreenActive {
            telemetry.analysis = update.analysis
            telemetry.fps = update.fps
        }
        if update.hasAudioSignal {
            lastSignalDate = Date()
            if !hasAudioSignal { hasAudioSignal = true }
            if showSilenceHint { showSilenceHint = false }
        } else {
            let silentFor = Date().timeIntervalSince(lastSignalDate)
            if silentFor > 2.0 && hasAudioSignal {
                hasAudioSignal = false
            }
            if silentFor > 3.5 && !showSilenceHint {
                showSilenceHint = true
            }
        }
    }

    // MARK: - Private

    private func handleNowPlayingUpdate(_ track: NowPlayingTrack?) {
        // Don't let background external players hijack visuals while local Setlist playback is active
        if setlistPlayer.isPlaying {
            songQueueEngine.markTrackKeyHandled(track)
            return
        }

        if songsPanelMode == .setlist {
            songQueueEngine.markTrackKeyHandled(track)
            if let track, track.isPlaying,
               let matchedIdx = setlistDeck.matchingAppleMusicIndex(for: track),
               matchedIdx != setlistDeck.activeIndex,
               let entry = setlistDeck.select(index: matchedIdx) {
                activeSetlistIndex = setlistDeck.activeIndex
                applyNamedVisual(basePresetName: entry.basePresetName, overlayPresetName: entry.overlayPresetName)
            }
            return
        }

        let action = songQueueEngine.handleTrackUpdate(track)
        queuedVisuals = songQueueEngine.queue

        switch action {
        case .none:
            break
        case .applyVisual(let basePresetName, let overlayPresetName, _):
            applyNamedVisual(basePresetName: basePresetName, overlayPresetName: overlayPresetName)
        case .advancePreset:
            nextPreset(hardCut: false)
        }
    }

    private func handleLocalSetlistTrackFinished() {
        guard let currentIdx = setlistDeck.activeIndex else {
            resumeCaptureAfterLocalSetlist()
            return
        }
        let nextIdx = currentIdx + 1
        if setlistDeck.entries.indices.contains(nextIdx) {
            playSetlistEntry(index: nextIdx)
        } else {
            resumeCaptureAfterLocalSetlist()
        }
    }

    private func pauseCaptureForLocalSetlist() {
        if !isCapturePausedForLocalSetlist {
            captureManager.stop()
            captureManager.ringBuffer.clear()
            isCapturePausedForLocalSetlist = true
        }
        audioStatus = "Setlist Player"
    }

    private func resumeCaptureAfterLocalSetlist() {
        guard isCapturePausedForLocalSetlist else { return }
        isCapturePausedForLocalSetlist = false
        restartAudioCapture()
    }

    private func stopLocalSetlistPlayback(resumeCapture: Bool) {
        setlistPlayer.stop()
        if resumeCapture {
            resumeCaptureAfterLocalSetlist()
        } else {
            isCapturePausedForLocalSetlist = false
        }
    }

    private func syncSetlistEntries() {
        setlistEntries = setlistDeck.entries
        activeSetlistIndex = setlistDeck.activeIndex
        SetlistDeckEngine.saveEntries(setlistEntries)
    }

    private func applyNamedVisual(basePresetName: String, overlayPresetName: String?) {
        if let baseMatch = presetLibrary.presets.first(where: { $0.name == basePresetName })
            ?? presetLibrary.presets.first(where: { $0.name.caseInsensitiveCompare(basePresetName) == .orderedSame }) {
            selectPreset(baseMatch)
        }

        if let overlayPresetName {
            let overlayMatch = overlayOptions.first(where: { $0.name == overlayPresetName })
                ?? overlayOptions.first(where: { $0.name.caseInsensitiveCompare(overlayPresetName) == .orderedSame })
            overlayPresetPath = overlayMatch?.url.path
        } else {
            overlayPresetPath = nil
        }
    }

    private func syncSongRules() {
        songRules = songQueueEngine.rules
        SongQueueEngine.saveRules(songRules)
    }

    private func loadPreset(_ preset: PresetItem, smooth: Bool) {
        lastPresetSwitchDate = Date()
        rendererView?.enqueuePreset(path: preset.url.path, kind: preset.kind, smooth: smooth)
        if ambientMatchScene {
            let matched = AmbientNoiseMode.recommendedMode(forPresetName: preset.name)
            if ambientNoiseMode != matched {
                ambientNoiseMode = matched
            }
            syncAmbientNoise()
        }
    }

    private func syncRendererInitialState() {
        rendererView?.setHUDVisible(isHUDVisible || isDualScreenActive)
        pushRenderSettings()
        syncTextureSearchPaths()
        if let initial = presetLibrary.currentPreset {
            loadPreset(initial, smooth: false)
        }
    }

    private func syncTextureSearchPaths() {
        var candidates: [URL] = []
        if let folder = presetLibrary.folderURL {
            candidates.append(folder)
            candidates.append(folder.appendingPathComponent("textures"))
            candidates.append(folder.appendingPathComponent("Textures"))
            candidates.append(folder.appendingPathComponent("Milkdrop-Textures"))
            candidates.append(folder.deletingLastPathComponent().appendingPathComponent("Milkdrop-Textures"))
        }
        if let bundled = PresetLibrary.locateBundledPresetsDirectory() {
            candidates.append(bundled.appendingPathComponent("Milkdrop-Textures"))
            candidates.append(bundled.appendingPathComponent("textures"))
        }
        let fm = FileManager.default
        var seen = Set<String>()
        let validPaths = candidates.compactMap { url -> String? in
            let path = url.standardizedFileURL.path
            guard !seen.contains(path) else { return nil }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue else { return nil }
            seen.insert(path)
            return path
        }
        if !validPaths.isEmpty {
            rendererView?.updateTextureSearchPaths(validPaths)
        }
    }

    private func pushRenderSettings() {
        let settings = RenderSettings(
            tuning: tuning,
            isLocked: isLocked,
            cycleDuration: cycleDuration,
            blendDuration: blendDuration,
            hardCutsOnDrops: hardCutsOnDrops,
            overlayPath: overlayPresetPath,
            overlayBlendMode: overlayBlendMode,
            overlayOpacity: overlayOpacity
        )
        rendererView?.updateSettings(settings)
    }

    private func savePreferences() {
        let defaults = UserDefaults.standard
        defaults.set(tuning.bassGainDB, forKey: "tv.bassGainDB")
        defaults.set(tuning.midGainDB, forKey: "tv.midGainDB")
        defaults.set(tuning.trebleGainDB, forKey: "tv.trebleGainDB")
        defaults.set(tuning.drumPunch, forKey: "tv.drumPunch")
        defaults.set(tuning.beatSensitivity, forKey: "tv.beatSensitivity")
        defaults.set(tuning.inputGain, forKey: "tv.inputGain")
        defaults.set(isLocked, forKey: "tv.isLocked")
        defaults.set(shuffle, forKey: "tv.shuffle")
        defaults.set(cycleDuration, forKey: "tv.cycleDuration")
        defaults.set(blendDuration, forKey: "tv.blendDuration")
        defaults.set(hardCutsOnDrops, forKey: "tv.hardCutsOnDrops")
        if let overlayPresetPath {
            defaults.set(overlayPresetPath, forKey: "tv.overlayPresetPath")
        } else {
            defaults.removeObject(forKey: "tv.overlayPresetPath")
        }
        defaults.set(overlayBlendMode.rawValue, forKey: "tv.overlayBlendMode")
        defaults.set(overlayOpacity, forKey: "tv.overlayOpacity")
        defaults.set(autoSwitchMode.rawValue, forKey: "tv.autoSwitchMode")
        defaults.set(ambientNoiseMode.rawValue, forKey: "tv.ambientNoiseMode")
        defaults.set(ambientNoiseVolume, forKey: "tv.ambientNoiseVolume")
        defaults.set(ambientMatchScene, forKey: "tv.ambientMatchScene")
    }
}
