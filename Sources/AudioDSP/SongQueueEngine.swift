import Foundation

/// Currently playing (or paused) track metadata from native macOS media players.
public struct NowPlayingTrack: Equatable, Hashable, Codable, Sendable {
    public static let appleMusicNotification = "com.apple.Music.playerInfo"
    public static let spotifyNotification = "com.spotify.client.PlaybackStateChanged"

    public let title: String
    public let artist: String
    public let album: String
    public let source: String
    public let isPlaying: Bool

    public init(
        title: String,
        artist: String,
        album: String = "",
        source: String,
        isPlaying: Bool
    ) {
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.artist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        self.album = album.trimmingCharacters(in: .whitespacesAndNewlines)
        self.source = source
        self.isPlaying = isPlaying
    }

    /// Normalized track key (`artist - title`, or `title` if artist is unavailable) for matching and deduplication.
    public var normalizedKey: String {
        let normArtist = SongQueueEngine.normalize(artist)
        let normTitle = SongQueueEngine.normalize(title)
        if !normArtist.isEmpty && !normTitle.isEmpty {
            return "\(normArtist) - \(normTitle)"
        }
        return normTitle.isEmpty ? normArtist : normTitle
    }

    /// Human-readable display label (`Track — Artist`).
    public var displayTitle: String {
        artist.isEmpty ? title : "\(title) — \(artist)"
    }

    /// Default exact-song query stored when pinning a visual to this track.
    public var ruleMatchQuery: String {
        artist.isEmpty ? title : "\(artist) - \(title)"
    }

    /// Parses Apple Music (`com.apple.Music.playerInfo`) or Spotify (`com.spotify.client.PlaybackStateChanged`) payloads.
    public static func fromNotification(name: String, userInfo: [AnyHashable: Any]?) -> NowPlayingTrack? {
        let source: String
        switch name {
        case appleMusicNotification:
            source = "Apple Music"
        case spotifyNotification:
            source = "Spotify"
        default:
            return nil
        }

        guard let userInfo else { return nil }
        let state = (userInfo["Player State"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        if state == "stopped" {
            return nil
        }

        let title = (userInfo["Name"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }

        let primaryArtist = (userInfo["Artist"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fallbackArtist = (userInfo["Album Artist"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let artist = primaryArtist.isEmpty ? fallbackArtist : primaryArtist
        let album = (userInfo["Album"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        return NowPlayingTrack(
            title: title,
            artist: artist,
            album: album,
            source: source,
            isPlaying: state == "playing"
        )
    }

    /// Returns true when a notification explicitly indicates playback stopped.
    public static func isStoppedNotification(userInfo: [AnyHashable: Any]?) -> Bool {
        let state = (userInfo?["Player State"] as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        return state == "stopped"
    }

    /// Parses `\u{1E}`-delimited startup probe output (`state␞title␞artist␞album`).
    public static func fromProbeOutput(_ raw: String, source: String) -> NowPlayingTrack? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let parts = trimmed.components(separatedBy: "\u{1E}")
        guard parts.count >= 2 else { return nil }

        let state = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if state == "stopped" { return nil }

        let title = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return nil }

        let artist = parts.count > 2 ? parts[2].trimmingCharacters(in: .whitespacesAndNewlines) : ""
        let album = parts.count > 3 ? parts[3].trimmingCharacters(in: .whitespacesAndNewlines) : ""

        return NowPlayingTrack(
            title: title,
            artist: artist,
            album: album,
            source: source,
            isPlaying: state == "playing"
        )
    }
}

/// Persisted pairing between a song/artist/keyword query and a base + optional overlay visualization.
public struct SongVisualRule: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public var matchQuery: String
    public var basePresetName: String
    public var overlayPresetName: String?

    public init(
        id: UUID = UUID(),
        matchQuery: String,
        basePresetName: String,
        overlayPresetName: String? = nil
    ) {
        self.id = id
        self.matchQuery = matchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        self.basePresetName = basePresetName
        self.overlayPresetName = overlayPresetName
    }
}

/// Ordered entry in the "Up Next" queue that activates when a new song starts playing.
public struct QueuedVisualItem: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let id: UUID
    public var basePresetName: String
    public var overlayPresetName: String?

    public init(
        id: UUID = UUID(),
        basePresetName: String,
        overlayPresetName: String? = nil
    ) {
        self.id = id
        self.basePresetName = basePresetName
        self.overlayPresetName = overlayPresetName
    }
}

public enum SongSwitchReason: Equatable, Sendable {
    case matchedRule(SongVisualRule)
    case queuedItem(QueuedVisualItem)
}

public enum SongTrackAction: Equatable, Sendable {
    case none
    case applyVisual(basePresetName: String, overlayPresetName: String?, reason: SongSwitchReason)
    case advancePreset
}

/// Pure, testable engine resolving song-matched visual rules, Up Next queue advancement,
/// and duplicate pause/resume suppression on track changes.
public struct SongQueueEngine: Equatable, Sendable {
    public static let rulesDefaultsKey = "tv.songVisualRules"

    public var rules: [SongVisualRule]
    public var queue: [QueuedVisualItem]
    public var advanceQueueOnTrackChange: Bool
    public var switchOnEveryTrack: Bool
    public private(set) var lastTriggeredTrackKey: String?

    public init(
        rules: [SongVisualRule] = [],
        queue: [QueuedVisualItem] = [],
        advanceQueueOnTrackChange: Bool = true,
        switchOnEveryTrack: Bool = false
    ) {
        self.rules = rules
        self.queue = queue
        self.advanceQueueOnTrackChange = advanceQueueOnTrackChange
        self.switchOnEveryTrack = switchOnEveryTrack
        self.lastTriggeredTrackKey = nil
    }

    public static func normalize(_ text: String) -> String {
        text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    /// Finds the highest-priority saved rule matching `track`:
    /// exact `"artist - title"` > exact title > exact artist > partial substring (longest query wins ties).
    public func matchingRule(for track: NowPlayingTrack) -> SongVisualRule? {
        let normKey = track.normalizedKey
        guard !normKey.isEmpty else { return nil }

        let normTitle = Self.normalize(track.title)
        let normArtist = Self.normalize(track.artist)
        let normTitleArtist = (!normTitle.isEmpty && !normArtist.isEmpty) ? "\(normTitle) - \(normArtist)" : ""

        var bestRule: SongVisualRule?
        var bestTier = 0
        var bestLength = 0

        for rule in rules {
            let query = Self.normalize(rule.matchQuery)
            guard !query.isEmpty else { continue }

            let tier: Int
            if query == normKey || (!normTitleArtist.isEmpty && query == normTitleArtist) {
                tier = 4
            } else if !normTitle.isEmpty && query == normTitle {
                tier = 3
            } else if !normArtist.isEmpty && query == normArtist {
                tier = 2
            } else if normKey.contains(query) || normTitle.contains(query) || normArtist.contains(query) {
                tier = 1
            } else {
                continue
            }

            if tier > bestTier || (tier == bestTier && query.count > bestLength) {
                bestRule = rule
                bestTier = tier
                bestLength = query.count
            }
        }

        return bestRule
    }

    /// Evaluates a track update and returns the visual switch action (if any).
    /// Paused/stopped events and repeated notifications for the same active track return `.none`.
    @discardableResult
    public mutating func handleTrackUpdate(_ track: NowPlayingTrack?) -> SongTrackAction {
        guard let track, track.isPlaying else {
            return .none
        }

        let key = track.normalizedKey
        guard !key.isEmpty else { return .none }
        guard key != lastTriggeredTrackKey else { return .none }

        lastTriggeredTrackKey = key

        if let rule = matchingRule(for: track) {
            return .applyVisual(
                basePresetName: rule.basePresetName,
                overlayPresetName: rule.overlayPresetName,
                reason: .matchedRule(rule)
            )
        }

        if advanceQueueOnTrackChange, !queue.isEmpty {
            let item = queue.removeFirst()
            return .applyVisual(
                basePresetName: item.basePresetName,
                overlayPresetName: item.overlayPresetName,
                reason: .queuedItem(item)
            )
        }

        if switchOnEveryTrack {
            return .advancePreset
        }

        return .none
    }

    /// Inserts or replaces an existing rule with the same normalized `matchQuery`.
    @discardableResult
    public mutating func upsertRule(
        matchQuery: String,
        basePresetName: String,
        overlayPresetName: String? = nil
    ) -> SongVisualRule? {
        let normalized = Self.normalize(matchQuery)
        guard !normalized.isEmpty else { return nil }

        if let idx = rules.firstIndex(where: { Self.normalize($0.matchQuery) == normalized }) {
            let updated = SongVisualRule(
                id: rules[idx].id,
                matchQuery: matchQuery,
                basePresetName: basePresetName,
                overlayPresetName: overlayPresetName
            )
            rules[idx] = updated
            return updated
        } else {
            let created = SongVisualRule(
                matchQuery: matchQuery,
                basePresetName: basePresetName,
                overlayPresetName: overlayPresetName
            )
            rules.insert(created, at: 0)
            return created
        }
    }

    public mutating func removeRule(id: UUID) {
        rules.removeAll { $0.id == id }
    }

    @discardableResult
    public mutating func enqueue(basePresetName: String, overlayPresetName: String? = nil) -> QueuedVisualItem {
        let item = QueuedVisualItem(basePresetName: basePresetName, overlayPresetName: overlayPresetName)
        queue.append(item)
        return item
    }

    public mutating func removeQueuedItem(id: UUID) {
        queue.removeAll { $0.id == id }
    }

    public mutating func clearQueue() {
        queue.removeAll()
    }

    // MARK: - Persistence

    public static func encodeRules(_ rules: [SongVisualRule]) throws -> Data {
        try JSONEncoder().encode(rules)
    }

    public static func decodeRules(from data: Data) throws -> [SongVisualRule] {
        try JSONDecoder().decode([SongVisualRule].self, from: data)
    }

    public static func loadRules(
        from defaults: UserDefaults = .standard,
        key: String = rulesDefaultsKey
    ) -> [SongVisualRule] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? decodeRules(from: data)) ?? []
    }

    public static func saveRules(
        _ rules: [SongVisualRule],
        to defaults: UserDefaults = .standard,
        key: String = rulesDefaultsKey
    ) {
        guard let data = try? encodeRules(rules) else { return }
        defaults.set(data, forKey: key)
    }
}
