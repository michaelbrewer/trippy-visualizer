import AppKit
import AudioDSP
import Foundation

/// Listens for native macOS playback notifications from Apple Music and Spotify via
/// `DistributedNotificationCenter` (zero polling, no private MediaRemote APIs).
/// Performs a single non-blocking startup probe via `osascript` only when Music or Spotify is already running.
@MainActor
public final class NowPlayingMonitor: NSObject, ObservableObject {
    @Published public private(set) var currentTrack: NowPlayingTrack?
    public var onTrackUpdate: ((NowPlayingTrack?) -> Void)?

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
        let spotifyRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.spotify.client").isEmpty
        let musicRunning = !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Music").isEmpty
        guard spotifyRunning || musicRunning else { return }

        probeTask?.cancel()
        probeTask = Task.detached(priority: .utility) { [weak self] in
            var candidates: [NowPlayingTrack] = []
            if spotifyRunning, !Task.isCancelled,
               let track = Self.probePlayer(bundleID: "com.spotify.client", source: "Spotify") {
                candidates.append(track)
            }
            if musicRunning, !Task.isCancelled,
               let track = Self.probePlayer(bundleID: "com.apple.Music", source: "Apple Music") {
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
        try
            if application id "\(bundleID)" is running then
                tell application id "\(bundleID)"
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

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]

        let stdout = Pipe()
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return nil
        }

        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else { return nil }
        guard let output = String(data: data, encoding: .utf8) else { return nil }
        return NowPlayingTrack.fromProbeOutput(output, source: source)
    }
}
