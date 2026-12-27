import AppKit
import AudioDSP
import Foundation

public enum MediaTransportCommand: String, Sendable {
    case playPause = "playpause"
    case nextTrack = "next track"
    case previousTrack = "previous track"
}

/// Listens for native macOS playback notifications from Apple Music and Spotify via
/// `DistributedNotificationCenter` (zero polling, no private MediaRemote APIs), and provides
/// optional AppleEvents (`osascript`) transport controls and Apple Music playlist import.
@MainActor
public final class NowPlayingMonitor: NSObject, ObservableObject {
    @Published public private(set) var currentTrack: NowPlayingTrack?
    public var onTrackUpdate: ((NowPlayingTrack?) -> Void)?

    private nonisolated static let spotifyBundleID = "com.spotify.client"
    private nonisolated static let musicBundleID = "com.apple.Music"

    private static let observedNotifications: [Notification.Name] = [
        Notification.Name(NowPlayingTrack.appleMusicNotification),
        Notification.Name(NowPlayingTrack.spotifyNotification)
    ]

    nonisolated(unsafe) private var isObserving = false
    private var probeTask: Task<Void, Never>?
    private var hasReceivedLiveNotification = false

    public override init() {
        super.init()
    }

    deinit {
        if isObserving {
            DistributedNotificationCenter.default().removeObserver(self)
        }
    }

    public var hasControllablePlayer: Bool {
        if currentTrack != nil { return true }
        return !NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID).isEmpty
            || !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleID).isEmpty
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

        probeRunningPlayersOnce()
    }

    public func stop() {
        probeTask?.cancel()
        probeTask = nil
        guard isObserving else { return }
        isObserving = false
        DistributedNotificationCenter.default().removeObserver(self)
    }

    // MARK: - Native Media Transport & Apple Music Playlist Bridge

    /// Sends play/pause, next, or previous to the active (or running) Apple Music / Spotify app.
    public func sendTransportCommand(_ command: MediaTransportCommand) {
        let targetBundleID = preferredControllableBundleID()
        guard let targetBundleID else { return }

        // shortcut: uses AppleEvents via osascript for Apple Music/Spotify transport (browser YouTube tabs cannot be controlled without browser-specific permissions on macOS 15.4+), upgrade only if adding dedicated MusicKit/Spotify OAuth
        let script = """
        on run argv
            set targetID to item 1 of argv
            set cmd to item 2 of argv
            if application id targetID is running then
                tell application id targetID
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
        Task.detached(priority: .userInitiated) {
            _ = Self.runOsascript(script, arguments: [targetBundleID, command.rawValue])
        }
    }

    /// Lists user playlists from Apple Music (launches/queries Music only when explicitly requested).
    public func fetchAppleMusicPlaylists() async -> [String] {
        let script = """
        try
            tell application id "com.apple.Music"
                set outLines to {}
                repeat with p in user playlists
                    set end of outLines to (name of p as string)
                end repeat
                set AppleScript's text item delimiters to linefeed
                return outLines as string
            end tell
        end try
        return ""
        """
        let raw = await Task.detached(priority: .userInitiated) {
            Self.runOsascript(script, arguments: [])
        }.value

        var seen = Set<String>()
        var result: [String] = []
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, !seen.contains(trimmed) else { continue }
            seen.insert(trimmed)
            result.append(trimmed)
        }
        return result
    }

    /// Imports up to `limit` tracks from an Apple Music user playlist as Setlist entries.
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
            try
                tell application id "com.apple.Music"
                    set pl to first user playlist whose name is pName
                    set trks to tracks of pl
                    set totalCount to count of trks
                    if totalCount > maxCount then set totalCount to maxCount
                    set sep to character id 30
                    set outLines to {}
                    repeat with i from 1 to totalCount
                        set t to item i of trks
                        set pid to persistent ID of t as string
                        set tName to name of t as string
                        set tArtist to artist of t as string
                        set tDur to duration of t as string
                        set end of outLines to (pid & sep & tName & sep & tArtist & sep & tDur)
                    end repeat
                    set AppleScript's text item delimiters to linefeed
                    return outLines as string
                end tell
            end try
            return ""
        end run
        """
        let raw = await Task.detached(priority: .userInitiated) {
            Self.runOsascript(script, arguments: [playlistName, String(clampedLimit)])
        }.value

        return Self.parseAppleMusicTracksOutput(
            raw,
            defaultBasePreset: defaultBasePreset,
            defaultOverlayPreset: defaultOverlayPreset
        )
    }

    /// Plays a specific Apple Music library track by its persistent ID.
    public func playAppleMusicTrack(persistentID: String) {
        let trimmed = persistentID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let script = """
        on run argv
            set pid to item 1 of argv
            try
                tell application id "com.apple.Music"
                    play (first track whose persistent ID is pid)
                end tell
            end try
        end run
        """
        Task.detached(priority: .userInitiated) {
            _ = Self.runOsascript(script, arguments: [trimmed])
        }
    }

    public nonisolated static func parseAppleMusicTracksOutput(
        _ raw: String,
        defaultBasePreset: String,
        defaultOverlayPreset: String? = nil
    ) -> [SetlistEntry] {
        var entries: [SetlistEntry] = []
        for line in raw.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let parts = trimmed.components(separatedBy: "\u{1E}")
            guard parts.count >= 2 else { continue }
            let pid = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let title = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !pid.isEmpty, !title.isEmpty else { continue }
            let artist = parts.count > 2 ? parts[2].trimmingCharacters(in: .whitespacesAndNewlines) : ""
            let duration = parts.count > 3 ? Double(parts[3].trimmingCharacters(in: .whitespacesAndNewlines)) : nil

            entries.append(SetlistEntry(
                title: title,
                artist: artist,
                durationSeconds: duration,
                source: .appleMusic,
                appleMusicPersistentID: pid,
                basePresetName: defaultBasePreset,
                overlayPresetName: defaultOverlayPreset
            ))
        }
        return entries
    }

    // MARK: - Private

    private func preferredControllableBundleID() -> String? {
        if let source = currentTrack?.source {
            if source == "Spotify" { return Self.spotifyBundleID }
            if source == "Apple Music" { return Self.musicBundleID }
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID).isEmpty {
            return Self.musicBundleID
        }
        if !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleID).isEmpty {
            return Self.spotifyBundleID
        }
        return nil
    }

    @objc nonisolated private func handleDistributedNotification(_ notification: Notification) {
        let parsed = NowPlayingTrack.fromNotification(
            name: notification.name.rawValue,
            userInfo: notification.userInfo
        )
        let isStopped = NowPlayingTrack.isStoppedNotification(userInfo: notification.userInfo)
        Task { @MainActor [weak self] in
            self?.applyNotification(track: parsed, isStopped: isStopped)
        }
    }

    private func applyNotification(track: NowPlayingTrack?, isStopped: Bool) {
        hasReceivedLiveNotification = true
        if let track {
            currentTrack = track
            onTrackUpdate?(track)
        } else if isStopped {
            currentTrack = nil
            onTrackUpdate?(nil)
        }
    }

    private func probeRunningPlayersOnce() {
        let spotifyRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: Self.spotifyBundleID).isEmpty
        let musicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: Self.musicBundleID).isEmpty
        guard spotifyRunning || musicRunning else { return }

        probeTask?.cancel()
        probeTask = Task.detached(priority: .utility) { [weak self] in
            var candidates: [NowPlayingTrack] = []
            if spotifyRunning, !Task.isCancelled,
               let track = Self.probePlayer(bundleID: Self.spotifyBundleID, source: "Spotify") {
                candidates.append(track)
            }
            if musicRunning, !Task.isCancelled,
               let track = Self.probePlayer(bundleID: Self.musicBundleID, source: "Apple Music") {
                candidates.append(track)
            }
            guard !Task.isCancelled else { return }

            // Prefer whichever running player is actively playing over a paused one
            let chosen = candidates.first(where: { $0.isPlaying }) ?? candidates.first
            guard let chosen else { return }

            await MainActor.run { [weak self] in
                guard let self, !self.hasReceivedLiveNotification, self.currentTrack == nil else { return }
                self.currentTrack = chosen
                self.onTrackUpdate?(chosen)
            }
        }
    }

    // shortcut: uses osascript once on startup for already-running Music/Spotify (may trigger one-time macOS Automation prompt; live track changes still work without it via DistributedNotificationCenter), upgrade to MusicKit/Spotify Web API only if cross-browser or artwork support is requested
    private nonisolated static func probePlayer(bundleID: String, source: String) -> NowPlayingTrack? {
        let script = """
        on run argv
            set targetID to item 1 of argv
            try
                if application id targetID is running then
                    tell application id targetID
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
        end run
        """
        let output = runOsascript(script, arguments: [bundleID])
        return NowPlayingTrack.fromProbeOutput(output, source: source)
    }

    private nonisolated static func runOsascript(_ script: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script] + arguments

        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return ""
        }

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0,
              let output = String(data: data, encoding: .utf8) else {
            return ""
        }
        return output
    }
}
