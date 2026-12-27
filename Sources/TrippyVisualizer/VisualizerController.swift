import AppKit
import AudioDSP
import CoreAudio
import Foundation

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

/// Central @MainActor state coordinating audio capture, DSP tuning, preset cycling, and HUD visibility.
@MainActor
public final class VisualizerController: ObservableObject {
    // Audio source
    @Published public var audioSource: AudioSourceKind = .systemAudio {
        didSet {
            guard audioSource != oldValue else { return }
            restartAudioCapture()
        }
    }
    @Published public private(set) var inputDevices: [AudioInputDevice] = []
    @Published public private(set) var audioStatus: String = "Starting System Audio..."
    @Published public private(set) var hasAudioSignal: Bool = false
    @Published public private(set) var secondsSinceAudioSignal: Double = 0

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

    // Now Playing & Song Queue
    @Published public var advanceQueueOnTrackChange: Bool {
        didSet {
            songQueueEngine.advanceQueueOnTrackChange = advanceQueueOnTrackChange
            savePreferences()
        }
    }
    @Published public var switchOnEveryTrack: Bool {
        didSet {
            songQueueEngine.switchOnEveryTrack = switchOnEveryTrack
            savePreferences()
        }
    }
    @Published public private(set) var songRules: [SongVisualRule] = []
    @Published public private(set) var queuedVisuals: [QueuedVisualItem] = []

    // UI state
    @Published public var isHUDVisible: Bool = true
    @Published public var isControlsExpanded: Bool = true
    @Published public var searchQuery: String = ""

    // Dual-Screen Mode state (available only when 2+ displays are connected)
    @Published public private(set) var externalDisplays: [DisplayDescriptor] = []
    @Published public private(set) var isDualScreenAvailable: Bool = false
    @Published public private(set) var isDualScreenActive: Bool = false
    @Published public private(set) var selectedExternalDisplayID: CGDirectDisplayID?

    // Live DSP telemetry
    @Published public private(set) var analysis = AudioAnalysisSnapshot()
    @Published public private(set) var fps: Double = 60

    public let presetLibrary: PresetLibrary
    public let captureManager: AudioCaptureManager
    public let nowPlayingMonitor = NowPlayingMonitor()
    public weak var rendererView: ProjectMOpenGLView? {
        didSet { syncRendererInitialState() }
    }
    public var onHUDVisibilityChanged: ((Bool) -> Void)?
    public var onToggleFullscreen: (() -> Void)?
    public var onDisplayLayoutChanged: ((DisplayLayoutResolution) -> Void)?

    private var songQueueEngine: SongQueueEngine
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

        let savedAdvanceQueue = defaults.object(forKey: "tv.advanceQueueOnTrackChange") as? Bool ?? true
        let savedSwitchEveryTrack = defaults.object(forKey: "tv.switchOnEveryTrack") as? Bool ?? false
        let savedSongRules = SongQueueEngine.loadRules(from: defaults)
        self.advanceQueueOnTrackChange = savedAdvanceQueue
        self.switchOnEveryTrack = savedSwitchEveryTrack
        self.songRules = savedSongRules
        self.songQueueEngine = SongQueueEngine(
            rules: savedSongRules,
            advanceQueueOnTrackChange: savedAdvanceQueue,
            switchOnEveryTrack: savedSwitchEveryTrack
        )

        self.presetLibrary = PresetLibrary()
        self.captureManager = AudioCaptureManager()

        self.captureManager.onStatusChange = { [weak self] status in
            Task { @MainActor [weak self] in
                self?.audioStatus = status
            }
        }
        self.nowPlayingMonitor.onTrackUpdate = { [weak self] track in
            self?.handleNowPlayingUpdate(track)
        }
        refreshInputDevices()
    }

    public func start() {
        restartAudioCapture()
        syncRendererInitialState()
        nowPlayingMonitor.start()
    }

    public func stop() {
        nowPlayingMonitor.stop()
        captureManager.stop()
    }

    public func refreshInputDevices() {
        inputDevices = AudioCaptureManager.listInputDevices()
    }

    public func restartAudioCapture() {
        captureManager.ringBuffer.clear()
        lastSignalDate = Date()
        secondsSinceAudioSignal = 0
        hasAudioSignal = false
        captureManager.start(source: audioSource)
    }

    public func switchToDefaultMic() {
        refreshInputDevices()
        if let defaultID = AudioCaptureManager.defaultInputDeviceID() {
            audioSource = .inputDevice(defaultID)
        } else if let first = inputDevices.first {
            audioSource = .inputDevice(first.id)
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
            syncTextureSearchPaths()
            if let first = presetLibrary.currentPreset {
                loadPreset(first, smooth: false)
            }
        }
    }

    public func resetToBundledPresets() {
        presetLibrary.resetToBundledPresets()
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

        // Keep bundled Custom/*.glsl (and optional local-only Local/*.glsl) available for Layer 2
        if let bundledDir = PresetLibrary.locateBundledPresetsDirectory() {
            for subdir in ["Custom", "Local"] {
                let dir = bundledDir.appendingPathComponent(subdir)
                if let urls = try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) {
                    let bundled = urls
                        .filter { $0.pathExtension.lowercased() == "glsl" }
                        .map { PresetItem(url: $0) }
                        .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
                    for item in bundled where !seenNames.contains(item.name) {
                        result.append(item)
                        seenNames.insert(item.name)
                    }
                }
            }
        }
        return result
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
        analysis = update.analysis
        fps = update.fps
        if update.hasAudioSignal {
            hasAudioSignal = true
            lastSignalDate = Date()
            secondsSinceAudioSignal = 0
        } else {
            secondsSinceAudioSignal = Date().timeIntervalSince(lastSignalDate)
            if secondsSinceAudioSignal > 2.0 {
                hasAudioSignal = false
            }
        }
    }

    // MARK: - Private

    private func handleNowPlayingUpdate(_ track: NowPlayingTrack?) {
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
    }

    private func syncRendererInitialState() {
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
        defaults.set(advanceQueueOnTrackChange, forKey: "tv.advanceQueueOnTrackChange")
        defaults.set(switchOnEveryTrack, forKey: "tv.switchOnEveryTrack")
    }
}
