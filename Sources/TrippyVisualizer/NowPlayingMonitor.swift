import AppKit
import AudioDSP
import Foundation

public enum MediaTransportCommand: String, Sendable {
    case playPause = "playpause"
    case nextTrack = "next track"
    case previousTrack = "previous track"
}

public enum MediaPlayerApp: String, Sendable {
    case appleMusic = "Apple Music"
    case spotify = "Spotify"

    var bundleID: String {
        switch self {
        case .appleMusic: return "com.apple.Music"
        case .spotify: return "com.spotify.client"
        }
    }
}

/// Listens for native macOS playback notifications from Apple Music and Spotify via
/// `DistributedNotificationCenter` (zero polling, no private MediaRemote APIs), and provides
/// optional AppleEvents (`osascript`) transport controls and Apple Music playlist import.
@MainActor
public final class NowPlayingMonitor: NSObject, ObservableObject {
    @Published public private(set) var currentTrack: NowPlayingTrack?
    @Published public private(set) var hasControllablePlayer: Bool = false
    @Published public private(set) var lastAutomationError: String?
    public var onTrackUpdate: ((NowPlayingTrack?) -> Void)?

    private static let observedNotifications: [Notification.Name] = [
        Notification.Name(NowPlayingTrack.appleMusicNotification),
        Notification.Name(NowPlayingTrack.spotifyNotification)
    ]

    nonisolated(unsafe) private var isObserving = false
    private nonisolated(unsafe) var workspaceLaunchObserver: NSObjectProtocol?
    private nonisolated(unsafe) var workspaceTerminateObserver: NSObjectProtocol?
    private var probeTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private var hasReceivedLiveNotification = false

    public override init() {
        super.init()
    }

    deinit {
        if isObserving {
            DistributedNotificationCenter.default().removeObserver(self)
        }
        if let obs = workspaceLaunchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
        }
        if let obs = workspaceTerminateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
        }
    }

    public func start() {
        guard !isObserving else { return }
        isObserving = true

        let center = DistributedNotificationCenter.default()
        for name in Self.observedNotifications {
            center.addObserver(
                self,
                selector: #selector(handleDistributedNotification(_:)),
                name: name,
                object: nil,
                suspensionBehavior: .deliverImmediately
            )
        }

        let wsCenter = NSWorkspace.shared.notificationCenter
        workspaceLaunchObserver = wsCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshControllablePlayerState() }
        }
        workspaceTerminateObserver = wsCenter.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.refreshControllablePlayerState() }
        }

        refreshControllablePlayerState()
        probeRunningPlayersOnce()
    }

    public func stop() {
        probeTask?.cancel()
        probeTask = nil
        refreshTask?.cancel()
        refreshTask = nil
        if let obs = workspaceLaunchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            workspaceLaunchObserver = nil
        }
        if let obs = workspaceTerminateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(obs)
            workspaceTerminateObserver = nil
        }
        guard isObserving else { return }
        isObserving = false
        DistributedNotificationCenter.default().removeObserver(self)
    }

    // MARK: - Native Media Transport & Apple Music Playlist Bridge

    /// Sends play/pause, next, or previous to `preferredPlayer`, or the active/running Apple Music or Spotify app.
    public func sendTransportCommand(_ command: MediaTransportCommand, preferredPlayer: MediaPlayerApp? = nil) {
        guard let player = preferredPlayer ?? preferredControllablePlayer() else { return }

        // Bundle ID MUST be a compile-time literal so AppleScript loads the app's scripting dictionary (-2741 if passed via argv).
        // shortcut: uses AppleEvents via osascript for Apple Music/Spotify transport (browser YouTube tabs cannot be controlled without browser-specific permissions on macOS 15.4+), upgrade only if adding dedicated MusicKit/Spotify OAuth
        let script = """
        on run argv
            set cmd to item 1 of argv
            if application id "\(player.bundleID)" is running then
                tell application id "\(player.bundleID)"
                    if cmd is "playpause" then
                        playpause
                    else if cmd is "next track" then
                        next track
                    else if cmd is "previous track" then
                        previous track
                    end if
                end tell
            end if
        end run
        """
        Task { [weak self] in
            let result = await Self.runOsascriptAsync(script, arguments: [command.rawValue])
            guard let self else { return }
            self.recordAutomationResult(result, appName: player.rawValue)
            if result.exitCode == 0 {
                self.scheduleTrackRefresh(for: player, delaySeconds: 0.35)
            }
        }
    }

    /// Lists user and Apple Music subscription playlists (excludes master Library/Music system playlists).
    public func fetchAppleMusicPlaylists() async -> [String] {
        let script = """
        tell application id "com.apple.Music"
            set outLines to {}
            repeat with p in playlists
                set pClass to class of p as string
                if pClass is not "library playlist" then
                    set sk to "none"
                    try
                        set sk to special kind of p as string
                    end try
                    if sk is "none" then
                        set end of outLines to (name of p as string)
                    end if
                end if
            end repeat
            set AppleScript's text item delimiters to linefeed
            return outLines as string
        end tell
        """
        let result = await Self.runOsascriptAsync(script, arguments: [], timeoutSeconds: 6.0)
        recordAutomationResult(result, appName: MediaPlayerApp.appleMusic.rawValue)
        guard result.exitCode == 0 else { return [] }

        var seen = Set<String>()
        var names: [String] = []
        for line in result.stdout.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { continue }
            seen.insert(trimmed)
            names.append(trimmed)
        }
        return names
    }

    /// Imports up to `limit` tracks from any Apple Music user or subscription playlist as Setlist entries.
    public func fetchAppleMusicTracks(
        playlistName: String,
        limit: Int = 50,
        defaultBasePreset: String,
        defaultOverlayPreset: String? = nil
    ) async -> [SetlistEntry] {
        let clampedLimit = max(1, min(limit, 200))
        let script = """
        on run argv
            set pName to item 1 of argv
            set maxCount to (item 2 of argv) as integer
            tell application id "com.apple.Music"
                set pl to first playlist whose name is pName
                set trks to tracks of pl
                set totalCount to count of trks
                if totalCount > maxCount then set totalCount to maxCount
                set sep to character id 30
                set outLines to {}
                repeat with i from 1 to totalCount
                    set t to item i of trks
                    set pid to persistent ID of t as string
                    set tName to name of t as string
                    set tArtist to ""
                    try
                        set tArtist to artist of t as string
                    end try
                    set tDur to ""
                    try
                        set dVal to duration of t
                        if dVal is not missing value then set tDur to ((round dVal) as integer as string)
                    end try
                    set end of outLines to (pid & sep & tName & sep & tArtist & sep & tDur)
                end repeat
                set AppleScript's text item delimiters to linefeed
                return outLines as string
            end tell
        end run
        """
        let result = await Self.runOsascriptAsync(script, arguments: [playlistName, String(clampedLimit)], timeoutSeconds: 8.0)
        recordAutomationResult(result, appName: MediaPlayerApp.appleMusic.rawValue)
        guard result.exitCode == 0 else { return [] }

        return SetlistEntry.parseAppleMusicTracksOutput(
            result.stdout,
            playlistName: playlistName,
            defaultBasePreset: defaultBasePreset,
            defaultOverlayPreset: defaultOverlayPreset
        )
    }

    /// Plays a specific Apple Music track by its persistent ID, searching its originating playlist first
    /// (required for Apple Music user & subscription playlists whose tracks aren't in `library playlist 1`).
    public func playAppleMusicTrack(
        persistentID: String,
        playlistName: String? = nil,
        onError: (@MainActor (String) -> Void)? = nil
    ) {
        let trimmed = persistentID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let safePlaylist = playlistName ?? ""
        let script = """
        on run argv
            set pid to item 1 of argv
            set pName to item 2 of argv
            tell application id "com.apple.Music"
                if pName is not "" then
                    try
                        play (first track of playlist pName whose persistent ID is pid)
                        return "ok"
                    end try
                end if
                try
                    play (first track whose persistent ID is pid)
                    return "ok"
                end try
                repeat with pl in playlists
                    if (class of pl as string) is not "library playlist" then
                        try
                            play (first track of pl whose persistent ID is pid)
                            return "ok"
                        end try
                    end if
                end repeat
                return "not_found"
            end tell
        end run
        """
        Task { [weak self] in
            let result = await Self.runOsascriptAsync(script, arguments: [trimmed, safePlaylist], timeoutSeconds: 6.0)
            guard let self else { return }
            self.recordAutomationResult(result, appName: MediaPlayerApp.appleMusic.rawValue)
            let status = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if result.exitCode != 0 {
                onError?(self.lastAutomationError ?? "Apple Music playback failed")
            } else if status == "not_found" {
                onError?("Track not found in Apple Music playlists")
            } else {
                self.scheduleTrackRefresh(for: .appleMusic, delaySeconds: 0.4)
            }
        }
    }

    // MARK: - Private

    private func refreshControllablePlayerState() {
        let running = !NSRunningApplication.runningApplications(withBundleIdentifier: MediaPlayerApp.appleMusic.bundleID).isEmpty
            || !NSRunningApplication.runningApplications(withBundleIdentifier: MediaPlayerApp.spotify.bundleID).isEmpty
        hasControllablePlayer = (currentTrack != nil) || running
    }

    private func preferredControllablePlayer() -> MediaPlayerApp? {
        if let source = currentTrack?.source {
            if source == MediaPlayerApp.spotify.rawValue { return .spotify }
            if source == MediaPlayerApp.appleMusic.rawValue { return .appleMusic }
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: MediaPlayerApp.appleMusic.bundleID).isEmpty {
            return .appleMusic
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: MediaPlayerApp.spotify.bundleID).isEmpty {
            return .spotify
        }
        return nil
    }

    private func recordAutomationResult(_ result: ScriptResult, appName: String) {
        if result.exitCode == 0 {
            lastAutomationError = nil
            return
        }
        if result.stderr.contains("-1743") || result.stderr.localizedCaseInsensitiveContains("Not authorized to send Apple events") {
            lastAutomationError = "Allow \(appName) control in System Settings → Privacy & Security → Automation"
        } else if result.timedOut {
            lastAutomationError = "\(appName) did not respond in time"
        } else {
            let trimmed = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
            lastAutomationError = trimmed.isEmpty ? "\(appName) command failed" : "\(appName) error: \(trimmed)"
        }
    }

    private func scheduleTrackRefresh(for player: MediaPlayerApp, delaySeconds: Double) {
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            guard let probed = await Self.probePlayer(player) else { return }
            guard let self, !Task.isCancelled else { return }
            if self.currentTrack != probed {
                self.currentTrack = probed
                self.onTrackUpdate?(probed)
            }
        }
    }

    @objc nonisolated private func handleDistributedNotification(_ notification: Notification) {
        let sourceName: String? = switch notification.name.rawValue {
        case NowPlayingTrack.appleMusicNotification: MediaPlayerApp.appleMusic.rawValue
        case NowPlayingTrack.spotifyNotification: MediaPlayerApp.spotify.rawValue
        default: nil
        }
        let parsed = NowPlayingTrack.fromNotification(
            name: notification.name.rawValue,
            userInfo: notification.userInfo
        )
        let isStopped = NowPlayingTrack.isStoppedNotification(userInfo: notification.userInfo)
        Task { @MainActor [weak self] in
            self?.applyNotification(track: parsed, isStopped: isStopped, sourceName: sourceName)
        }
    }

    private func applyNotification(track: NowPlayingTrack?, isStopped: Bool, sourceName: String?) {
        hasReceivedLiveNotification = true
        if let track {
            currentTrack = track
            refreshControllablePlayerState()
            onTrackUpdate?(track)
        } else if isStopped, currentTrack?.source == sourceName {
            currentTrack = nil
            refreshControllablePlayerState()
            onTrackUpdate?(nil)
        }
    }

    private func probeRunningPlayersOnce() {
        let spotifyRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: MediaPlayerApp.spotify.bundleID).isEmpty
        let musicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: MediaPlayerApp.appleMusic.bundleID).isEmpty
        guard spotifyRunning || musicRunning else { return }

        probeTask?.cancel()
        probeTask = Task { [weak self] in
            var candidates: [NowPlayingTrack] = []
            if spotifyRunning, !Task.isCancelled,
               let track = await Self.probePlayer(.spotify) {
                candidates.append(track)
            }
            if musicRunning, !Task.isCancelled,
               let track = await Self.probePlayer(.appleMusic) {
                candidates.append(track)
            }
            guard !Task.isCancelled else { return }

            // Prefer whichever running player is actively playing over a paused one
            let chosen = candidates.first(where: { $0.isPlaying }) ?? candidates.first
            guard let chosen, let self, !self.hasReceivedLiveNotification, self.currentTrack == nil else { return }
            self.currentTrack = chosen
            self.refreshControllablePlayerState()
            self.onTrackUpdate?(chosen)
        }
    }

    // Bundle ID MUST be a compile-time literal so AppleScript loads the player's scripting dictionary (-2741 otherwise).
    // shortcut: uses osascript once on startup for already-running Music/Spotify (may trigger one-time macOS Automation prompt; live track changes still work without it via DistributedNotificationCenter), upgrade to MusicKit/Spotify Web API only if cross-browser or artwork support is requested
    private nonisolated static func probePlayer(_ player: MediaPlayerApp) async -> NowPlayingTrack? {
        let script = """
        try
            if application id "\(player.bundleID)" is running then
                tell application id "\(player.bundleID)"
                    set ps to player state as string
                    if ps is "stopped" then return ""
                    set sep to character id 30
                    set tName to name of current track
                    set tArtist to artist of current track
                    set tAlbum to album of current track
                    return ps & sep & tName & sep & tArtist & sep & tAlbum
                end tell
            end if
        end try
        return ""
        """
        let result = await runOsascriptAsync(script, arguments: [], timeoutSeconds: 4.0)
        guard result.exitCode == 0 else { return nil }
        return NowPlayingTrack.fromProbeOutput(result.stdout, source: player.rawValue)
    }

    private struct ScriptResult: Sendable {
        let exitCode: Int32
        let stdout: String
        let stderr: String
        let timedOut: Bool
    }

    /// Runs `osascript` on a non-cooperative GCD queue with lock-guarded cancellation, concurrent pipe draining
    /// (prevents >64 KB stderr deadlock), and a safety timeout so stalled dialogs never wedge Swift Concurrency.
    private nonisolated static func runOsascriptAsync(
        _ script: String,
        arguments: [String],
        timeoutSeconds: Double = 4.0
    ) async -> ScriptResult {
        final class ProcessBox: @unchecked Sendable {
            let lock = NSLock()
            var process: Process?
            var cancelled = false
            var timedOut = false
            var didStart = false
            var didExit = false
            var didResume = false

            func terminateIfRunning() {
                lock.lock()
                let proc = (didStart && !didExit) ? process : nil
                lock.unlock()
                proc?.terminate()
            }
        }
        let box = ProcessBox()

        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let finish: @Sendable (ScriptResult) -> Void = { value in
                    box.lock.lock()
                    let already = box.didResume
                    box.didResume = true
                    box.lock.unlock()
                    if !already {
                        continuation.resume(returning: value)
                    }
                }

                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
                    process.arguments = ["-e", script] + arguments

                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    process.standardOutput = stdoutPipe
                    process.standardError = stderrPipe

                    box.lock.lock()
                    if box.cancelled {
                        box.lock.unlock()
                        finish(ScriptResult(exitCode: -1, stdout: "", stderr: "", timedOut: false))
                        return
                    }
                    box.process = process
                    do {
                        try process.run()
                        box.didStart = true
                    } catch {
                        box.lock.unlock()
                        finish(ScriptResult(exitCode: -1, stdout: "", stderr: error.localizedDescription, timedOut: false))
                        return
                    }
                    box.lock.unlock()

                    let timeoutItem = DispatchWorkItem {
                        box.lock.lock()
                        box.timedOut = true
                        box.lock.unlock()
                        box.terminateIfRunning()
                    }
                    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeoutSeconds, execute: timeoutItem)

                    // Drain stdout & stderr concurrently to prevent pipe-buffer deadlock
                    final class DataBox: @unchecked Sendable { var data = Data() }
                    let outBox = DataBox()
                    let errBox = DataBox()
                    let readGroup = DispatchGroup()

                    readGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        outBox.data = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                        readGroup.leave()
                    }
                    readGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        errBox.data = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                        readGroup.leave()
                    }

                    readGroup.wait()
                    process.waitUntilExit()
                    timeoutItem.cancel()

                    box.lock.lock()
                    box.didExit = true
                    let wasTimedOut = box.timedOut
                    box.lock.unlock()

                    let stdout = String(data: outBox.data, encoding: .utf8) ?? ""
                    let stderr = String(data: errBox.data, encoding: .utf8) ?? ""
                    finish(ScriptResult(
                        exitCode: wasTimedOut ? -2 : process.terminationStatus,
                        stdout: stdout,
                        stderr: stderr,
                        timedOut: wasTimedOut
                    ))
                }
            }
        } onCancel: {
            box.lock.lock()
            box.cancelled = true
            box.lock.unlock()
            box.terminateIfRunning()
        }
    }
}
