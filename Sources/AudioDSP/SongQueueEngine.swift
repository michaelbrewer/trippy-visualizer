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
        SongQueueEngine.trackKey(title: title, artist: artist)
    }

    /// Human-readable display label (`Track — Artist`).
    public var displayTitle: String {
        SongQueueEngine.displayTitle(title: title, artist: artist)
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

    public static func trackKey(title: String, artist: String) -> String {
        let normArtist = normalize(artist)
        let normTitle = normalize(title)
        if !normArtist.isEmpty && !normTitle.isEmpty {
            return "\(normArtist) - \(normTitle)"
        }
        return normTitle.isEmpty ? normArtist : normTitle
    }

    public static func displayTitle(title: String, artist: String) -> String {
        artist.isEmpty ? title : "\(title) — \(artist)"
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

    /// Marks `track` as already handled (e.g. by Setlist mode) so switching back to Auto-Follow does not retrigger.
    public mutating func markTrackKeyHandled(_ track: NowPlayingTrack?) {
        guard let track, track.isPlaying else { return }
        let key = track.normalizedKey
        guard !key.isEmpty else { return }
        lastTriggeredTrackKey = key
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

/// High-level policy for what happens when a new external song starts in Auto-Follow mode.
public enum SongAutoSwitchMode: String, CaseIterable, Codable, Sendable {
    case pinsOnly = "Pins Only"
    case popVisualQueue = "Pop Queue"
    case everySong = "Every Song"

    public var advanceQueueOnTrackChange: Bool {
        self != .pinsOnly
    }

    public var switchOnEveryTrack: Bool {
        self == .everySong
    }
}

public enum SetlistTrackSource: String, Codable, Equatable, Hashable, Sendable {
    case localFile = "Local File"
    case appleMusic = "Apple Music"
}

/// A single song paired 1-to-1 with a base visual and optional Layer 2 overlay inside the Setlist Player.
public struct SetlistEntry: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var artist: String
    public var durationSeconds: Double?
    public var source: SetlistTrackSource
    public var filePath: String?
    public var appleMusicPersistentID: String?
    public var appleMusicPlaylistName: String?
    public var basePresetName: String
    public var overlayPresetName: String?

    public init(
        id: UUID = UUID(),
        title: String,
        artist: String = "",
        durationSeconds: Double? = nil,
        source: SetlistTrackSource,
        filePath: String? = nil,
        appleMusicPersistentID: String? = nil,
        appleMusicPlaylistName: String? = nil,
        basePresetName: String,
        overlayPresetName: String? = nil
    ) {
        self.id = id
        self.title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        self.artist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        self.durationSeconds = durationSeconds
        self.source = source
        self.filePath = filePath
        self.appleMusicPersistentID = appleMusicPersistentID
        self.appleMusicPlaylistName = appleMusicPlaylistName
        self.basePresetName = basePresetName
        self.overlayPresetName = overlayPresetName
    }

    public var displayTitle: String {
        SongQueueEngine.displayTitle(title: title, artist: artist)
    }

    public var normalizedKey: String {
        SongQueueEngine.trackKey(title: title, artist: artist)
    }

    /// Parses `"Artist - Title"` from a filename stem cleanly, falling back to `(stem, "")`.
    public static func parseFilenameMetadata(stem: String) -> (title: String, artist: String) {
        let trimmedStem = stem.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmedStem.components(separatedBy: " - ")
        if parts.count >= 2 {
            let artist = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let title = parts.dropFirst().joined(separator: " - ").trimmingCharacters(in: .whitespacesAndNewlines)
            if !artist.isEmpty && !title.isEmpty {
                return (title, artist)
            }
        }
        return (trimmedStem, "")
    }

    /// Parses `\u{1E}`-delimited Apple Music playlist script lines (`persistentID␞title␞artist␞duration`).
    public static func parseAppleMusicTracksOutput(
        _ raw: String,
        playlistName: String? = nil,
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
            let parsedDuration: Double?
            if parts.count > 3,
               let rawDuration = Double(parts[3].trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")),
               rawDuration.isFinite, rawDuration > 0 {
                parsedDuration = rawDuration
            } else {
                parsedDuration = nil
            }

            entries.append(SetlistEntry(
                title: title,
                artist: artist,
                durationSeconds: parsedDuration,
                source: .appleMusic,
                appleMusicPersistentID: pid,
                appleMusicPlaylistName: playlistName,
                basePresetName: defaultBasePreset,
                overlayPresetName: defaultOverlayPreset
            ))
        }
        return entries
    }
}

/// Pure, testable state machine for the ordered Setlist Player queue (`[Song] -> [Base + Overlay]`).
public struct SetlistDeckEngine: Equatable, Sendable {
    public static let entriesDefaultsKey = "tv.setlistEntries"

    public var entries: [SetlistEntry]
    public private(set) var activeIndex: Int?

    public init(entries: [SetlistEntry] = [], activeIndex: Int? = nil) {
        self.entries = entries
        if let activeIndex, entries.indices.contains(activeIndex) {
            self.activeIndex = activeIndex
        } else {
            self.activeIndex = nil
        }
    }

    public var activeEntry: SetlistEntry? {
        guard let activeIndex, entries.indices.contains(activeIndex) else { return nil }
        return entries[activeIndex]
    }

    public mutating func append(_ newEntries: [SetlistEntry]) {
        entries.append(contentsOf: newEntries)
    }

    @discardableResult
    public mutating func select(index: Int) -> SetlistEntry? {
        guard entries.indices.contains(index) else { return nil }
        activeIndex = index
        return entries[index]
    }

    @discardableResult
    public mutating func select(id: UUID) -> SetlistEntry? {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return nil }
        return select(index: idx)
    }

    @discardableResult
    public mutating func next() -> SetlistEntry? {
        guard !entries.isEmpty else {
            activeIndex = nil
            return nil
        }
        let nextIdx = activeIndex.map { ($0 + 1) % entries.count } ?? 0
        activeIndex = nextIdx
        return entries[nextIdx]
    }

    @discardableResult
    public mutating func previous() -> SetlistEntry? {
        guard !entries.isEmpty else {
            activeIndex = nil
            return nil
        }
        let prevIdx = activeIndex.map { ($0 - 1 + entries.count) % entries.count } ?? 0
        activeIndex = prevIdx
        return entries[prevIdx]
    }

    public mutating func remove(id: UUID) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries.remove(at: idx)
        guard let current = activeIndex else { return }
        if entries.isEmpty {
            activeIndex = nil
        } else if idx == current {
            activeIndex = nil
        } else if idx < current {
            activeIndex = current - 1
        }
    }

    public mutating func move(id: UUID, by offset: Int) {
        guard offset != 0,
              let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        let target = idx + offset
        guard entries.indices.contains(target) else { return }
        let item = entries.remove(at: idx)
        entries.insert(item, at: target)

        if let current = activeIndex {
            if current == idx {
                activeIndex = target
            } else if idx < current && target >= current {
                activeIndex = current - 1
            } else if idx > current && target <= current {
                activeIndex = current + 1
            }
        }
    }

    public mutating func updateVisual(id: UUID, basePresetName: String, overlayPresetName: String?) {
        guard let idx = entries.firstIndex(where: { $0.id == id }) else { return }
        entries[idx].basePresetName = basePresetName
        entries[idx].overlayPresetName = overlayPresetName
    }

    public mutating func clear() {
        entries.removeAll()
        activeIndex = nil
    }

    /// Returns the index of an Apple Music entry matching `track`.
    /// Checks `activeIndex` first (preserving duplicate tracks), then `activeIndex + 1`, then any entry.
    /// When both track and entry include an artist, requires full `artist - title` match to avoid cross-artist collisions.
    public func matchingAppleMusicIndex(for track: NowPlayingTrack) -> Int? {
        guard track.source == "Apple Music" else { return nil }
        let key = track.normalizedKey
        let normTitle = SongQueueEngine.normalize(track.title)
        let normArtist = SongQueueEngine.normalize(track.artist)
        guard !key.isEmpty || !normTitle.isEmpty else { return nil }

        let matches: (SetlistEntry) -> Bool = { entry in
            guard entry.source == .appleMusic else { return false }
            let entryArtist = SongQueueEngine.normalize(entry.artist)
            if !normArtist.isEmpty && !entryArtist.isEmpty {
                return entry.normalizedKey == key
            }
            if !key.isEmpty && entry.normalizedKey == key { return true }
            return !normTitle.isEmpty && SongQueueEngine.normalize(entry.title) == normTitle
        }

        if let current = activeIndex {
            if entries.indices.contains(current), matches(entries[current]) {
                return current
            }
            let nextIdx = current + 1
            if entries.indices.contains(nextIdx), matches(entries[nextIdx]) {
                return nextIdx
            }
        }
        return entries.firstIndex(where: matches)
    }

    // MARK: - Persistence

    public static func encodeEntries(_ entries: [SetlistEntry]) throws -> Data {
        try JSONEncoder().encode(entries)
    }

    public static func decodeEntries(from data: Data) throws -> [SetlistEntry] {
        try JSONDecoder().decode([SetlistEntry].self, from: data)
    }

    public static func loadEntries(
        from defaults: UserDefaults = .standard,
        key: String = entriesDefaultsKey
    ) -> [SetlistEntry] {
        guard let data = defaults.data(forKey: key) else { return [] }
        return (try? decodeEntries(from: data)) ?? []
    }

    public static func saveEntries(
        _ entries: [SetlistEntry],
        to defaults: UserDefaults = .standard,
        key: String = entriesDefaultsKey
    ) {
        guard let data = try? encodeEntries(entries) else { return }
        defaults.set(data, forKey: key)
    }
}
