import XCTest
@testable import AudioDSP

final class SongQueueEngineTests: XCTestCase {
    func testExactSongMatchTakesPriorityOverTitleArtistAndKeywordRules() {
        let partialKeywordRule = SongVisualRule(
            matchQuery: "Daft",
            basePresetName: "Keyword Preset"
        )
        let exactArtistRule = SongVisualRule(
            matchQuery: "Daft Punk",
            basePresetName: "Artist Preset"
        )
        let exactTitleRule = SongVisualRule(
            matchQuery: "Aerodynamic",
            basePresetName: "Title Preset"
        )
        let exactSongRule = SongVisualRule(
            matchQuery: "  daft   punk - AERODYNAMIC  ",
            basePresetName: "Exact Song Preset",
            overlayPresetName: "Star Swarm"
        )

        let track = NowPlayingTrack(
            title: "Aerodynamic",
            artist: "Daft Punk",
            album: "Discovery",
            source: "Spotify",
            isPlaying: true
        )

        // Exact song beats exact title, exact artist, and partial keyword
        let allRulesEngine = SongQueueEngine(rules: [partialKeywordRule, exactArtistRule, exactTitleRule, exactSongRule])
        XCTAssertEqual(allRulesEngine.matchingRule(for: track), exactSongRule)

        // Exact title beats exact artist and partial keyword
        let noSongRuleEngine = SongQueueEngine(rules: [partialKeywordRule, exactArtistRule, exactTitleRule])
        XCTAssertEqual(noSongRuleEngine.matchingRule(for: track), exactTitleRule)

        // Exact artist beats partial keyword
        let artistVsKeywordEngine = SongQueueEngine(rules: [partialKeywordRule, exactArtistRule])
        XCTAssertEqual(artistVsKeywordEngine.matchingRule(for: track), exactArtistRule)

        // Partial keyword matches when nothing more specific exists, and longer partial match wins
        let longerPartial = SongVisualRule(matchQuery: "Punk - Aero", basePresetName: "Longer Partial")
        let partialOnlyEngine = SongQueueEngine(rules: [partialKeywordRule, longerPartial])
        XCTAssertEqual(partialOnlyEngine.matchingRule(for: track), longerPartial)
    }

    func testPauseResumeAndDuplicateNotificationsDoNotRetrigger() {
        var engine = SongQueueEngine(advanceQueueOnTrackChange: true)
        let firstQueued = engine.enqueue(basePresetName: "First Visual")
        let secondQueued = engine.enqueue(basePresetName: "Second Visual", overlayPresetName: "Chomp Circuit")

        let trackAPaused = NowPlayingTrack(title: "Veridis Quo", artist: "Daft Punk", source: "Apple Music", isPlaying: false)
        let trackAPlaying = NowPlayingTrack(title: "Veridis Quo", artist: "Daft Punk", source: "Apple Music", isPlaying: true)
        let trackBPlaying = NowPlayingTrack(title: "Voyager", artist: "Daft Punk", source: "Apple Music", isPlaying: true)

        // Initially paused does not trigger or consume queue
        XCTAssertEqual(engine.handleTrackUpdate(trackAPaused), .none)
        XCTAssertEqual(engine.queue.count, 2)

        // Starting Track A triggers and pops first queued item
        XCTAssertEqual(
            engine.handleTrackUpdate(trackAPlaying),
            .applyVisual(basePresetName: "First Visual", overlayPresetName: nil, reason: .queuedItem(firstQueued))
        )
        XCTAssertEqual(engine.queue.count, 1)

        // Pausing, resuming, stopping, or duplicate Playing notifications for Track A must NOT retrigger
        XCTAssertEqual(engine.handleTrackUpdate(trackAPaused), .none)
        XCTAssertEqual(engine.handleTrackUpdate(trackAPlaying), .none)
        XCTAssertEqual(engine.handleTrackUpdate(nil), .none)
        XCTAssertEqual(engine.handleTrackUpdate(trackAPlaying), .none)
        XCTAssertEqual(engine.queue.count, 1, "Queue must not advance on pause/resume of the same track")

        // Moving to Track B triggers and pops second queued item
        XCTAssertEqual(
            engine.handleTrackUpdate(trackBPlaying),
            .applyVisual(basePresetName: "Second Visual", overlayPresetName: "Chomp Circuit", reason: .queuedItem(secondQueued))
        )
        XCTAssertTrue(engine.queue.isEmpty)
    }

    func testUpNextFIFOAdvancementRulePriorityAndSwitchOnEveryTrack() {
        let pinnedRule = SongVisualRule(
            matchQuery: "Boards of Canada - Roygbiv",
            basePresetName: "Retro Sunset",
            overlayPresetName: "Star Swarm"
        )
        var engine = SongQueueEngine(
            rules: [pinnedRule],
            advanceQueueOnTrackChange: true,
            switchOnEveryTrack: true
        )
        let q1 = engine.enqueue(basePresetName: "Queue Item 1")
        let q2 = engine.enqueue(basePresetName: "Queue Item 2", overlayPresetName: "Chomp Circuit")

        let song1 = NowPlayingTrack(title: "Track One", artist: "Artist A", source: "Spotify", isPlaying: true)
        let pinnedSong = NowPlayingTrack(title: "Roygbiv", artist: "Boards of Canada", source: "Spotify", isPlaying: true)
        let song3 = NowPlayingTrack(title: "Track Three", artist: "Artist C", source: "Spotify", isPlaying: true)
        let song4 = NowPlayingTrack(title: "Track Four", artist: "Artist D", source: "Spotify", isPlaying: true)

        // Song 1 pops Q1
        XCTAssertEqual(
            engine.handleTrackUpdate(song1),
            .applyVisual(basePresetName: "Queue Item 1", overlayPresetName: nil, reason: .queuedItem(q1))
        )
        XCTAssertEqual(engine.queue, [q2])

        // Pinned song matches saved rule WITHOUT popping Q2
        XCTAssertEqual(
            engine.handleTrackUpdate(pinnedSong),
            .applyVisual(basePresetName: "Retro Sunset", overlayPresetName: "Star Swarm", reason: .matchedRule(pinnedRule))
        )
        XCTAssertEqual(engine.queue, [q2], "Rule match should take priority without consuming Up Next queue")

        // Song 3 pops Q2
        XCTAssertEqual(
            engine.handleTrackUpdate(song3),
            .applyVisual(basePresetName: "Queue Item 2", overlayPresetName: "Chomp Circuit", reason: .queuedItem(q2))
        )
        XCTAssertTrue(engine.queue.isEmpty)

        // Song 4 falls through to switchOnEveryTrack -> .advancePreset
        XCTAssertEqual(engine.handleTrackUpdate(song4), .advancePreset)
    }

    func testDisablingAdvanceQueueOnTrackChangePreservesQueue() {
        var engine = SongQueueEngine(advanceQueueOnTrackChange: false, switchOnEveryTrack: false)
        _ = engine.enqueue(basePresetName: "Queued Preset")

        let song = NowPlayingTrack(title: "Midnight City", artist: "M83", source: "Spotify", isPlaying: true)
        XCTAssertEqual(engine.handleTrackUpdate(song), .none)
        XCTAssertEqual(engine.queue.count, 1)
    }

    func testUpsertUpdatesExistingNormalizedRuleInsteadOfDuplicating() {
        var engine = SongQueueEngine()
        let first = engine.upsertRule(matchQuery: "Daft Punk - One More Time", basePresetName: "Preset A", overlayPresetName: nil)
        let second = engine.upsertRule(matchQuery: "  daft punk - one more time ", basePresetName: "Preset B", overlayPresetName: "Star Swarm")

        XCTAssertEqual(engine.rules.count, 1)
        XCTAssertEqual(first?.id, second?.id)
        XCTAssertEqual(engine.rules[0].basePresetName, "Preset B")
        XCTAssertEqual(engine.rules[0].overlayPresetName, "Star Swarm")

        if let id = first?.id {
            engine.removeRule(id: id)
        }
        XCTAssertTrue(engine.rules.isEmpty)
    }

    func testRuleJSONAndUserDefaultsPersistenceRoundTrip() throws {
        let rules = [
            SongVisualRule(matchQuery: "Aphex Twin - Xtal", basePresetName: "Flexi Warp", overlayPresetName: "Star Swarm"),
            SongVisualRule(matchQuery: "Tycho", basePresetName: "Geiss Plasma", overlayPresetName: nil)
        ]

        let encoded = try SongQueueEngine.encodeRules(rules)
        let decoded = try SongQueueEngine.decodeRules(from: encoded)
        XCTAssertEqual(decoded, rules)

        let suiteName = "SongQueueEngineTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        SongQueueEngine.saveRules(rules, to: defaults)
        let loaded = SongQueueEngine.loadRules(from: defaults)
        XCTAssertEqual(loaded, rules)

        // Corrupt data recovers cleanly as empty list
        defaults.set(Data("not valid json".utf8), forKey: SongQueueEngine.rulesDefaultsKey)
        XCTAssertEqual(SongQueueEngine.loadRules(from: defaults), [])
    }

    func testNotificationAndStartupProbeParsing() {
        // Apple Music playing with Album Artist fallback
        let musicPlaying = NowPlayingTrack.fromNotification(
            name: NowPlayingTrack.appleMusicNotification,
            userInfo: [
                "Name": "Windowlicker",
                "Album Artist": "Aphex Twin",
                "Album": "Windowlicker EP",
                "Player State": "Playing"
            ]
        )
        XCTAssertEqual(
            musicPlaying,
            NowPlayingTrack(title: "Windowlicker", artist: "Aphex Twin", album: "Windowlicker EP", source: "Apple Music", isPlaying: true)
        )
        XCTAssertEqual(musicPlaying?.normalizedKey, "aphex twin - windowlicker")
        XCTAssertEqual(musicPlaying?.displayTitle, "Windowlicker — Aphex Twin")

        // Spotify paused
        let spotifyPaused = NowPlayingTrack.fromNotification(
            name: NowPlayingTrack.spotifyNotification,
            userInfo: [
                "Name": "Teardrop",
                "Artist": "Massive Attack",
                "Album": "Mezzanine",
                "Player State": "Paused"
            ]
        )
        XCTAssertEqual(spotifyPaused?.isPlaying, false)
        XCTAssertEqual(spotifyPaused?.source, "Spotify")

        // Stopped notification clears active track
        let stoppedInfo: [AnyHashable: Any] = ["Player State": "Stopped"]
        XCTAssertNil(NowPlayingTrack.fromNotification(name: NowPlayingTrack.appleMusicNotification, userInfo: stoppedInfo))
        XCTAssertTrue(NowPlayingTrack.isStoppedNotification(userInfo: stoppedInfo))

        // Startup probe delimited output
        let probed = NowPlayingTrack.fromProbeOutput("playing\u{1E}Kiara\u{1E}Bonobo\u{1E}Black Sands\n", source: "Spotify")
        XCTAssertEqual(
            probed,
            NowPlayingTrack(title: "Kiara", artist: "Bonobo", album: "Black Sands", source: "Spotify", isPlaying: true)
        )
        XCTAssertNil(NowPlayingTrack.fromProbeOutput("stopped\u{1E}Kiara\u{1E}Bonobo\u{1E}", source: "Spotify"))
    }

    func testSongAutoSwitchModeMapping() {
        XCTAssertFalse(SongAutoSwitchMode.pinsOnly.advanceQueueOnTrackChange)
        XCTAssertFalse(SongAutoSwitchMode.pinsOnly.switchOnEveryTrack)
        XCTAssertTrue(SongAutoSwitchMode.popVisualQueue.advanceQueueOnTrackChange)
        XCTAssertFalse(SongAutoSwitchMode.popVisualQueue.switchOnEveryTrack)
        XCTAssertTrue(SongAutoSwitchMode.everySong.advanceQueueOnTrackChange)
        XCTAssertTrue(SongAutoSwitchMode.everySong.switchOnEveryTrack)

        // Marking a track key handled prevents retriggering when returning to Auto-Follow
        var engine = SongQueueEngine(advanceQueueOnTrackChange: true)
        _ = engine.enqueue(basePresetName: "Queued Visual")
        let track = NowPlayingTrack(title: "Spiralling", artist: "Mefjus", source: "Apple Music", isPlaying: true)
        engine.markTrackKeyHandled(track)
        XCTAssertEqual(engine.handleTrackUpdate(track), .none)
        XCTAssertEqual(engine.queue.count, 1)
    }

    func testSetlistDeckNavigationReorderRemoveAndPersistence() throws {
        let a = SetlistEntry(title: "Midnight City", artist: "M83", durationSeconds: 243, source: .localFile, filePath: "/tmp/a.mp3", basePresetName: "Flying Between Mountains", overlayPresetName: "Star Swarm")
        let b = SetlistEntry(title: "Resonance", artist: "HOME", durationSeconds: 212, source: .appleMusic, appleMusicPersistentID: "PID-B", basePresetName: "Milky Way")
        let c = SetlistEntry(title: "Sunset", artist: "The Midnight", durationSeconds: 276, source: .appleMusic, appleMusicPersistentID: "PID-C", basePresetName: "Black Hole")

        var deck = SetlistDeckEngine()
        deck.append([a, b, c])

        // Next/previous navigation wraps cleanly
        XCTAssertEqual(deck.next()?.id, a.id)
        XCTAssertEqual(deck.activeIndex, 0)
        XCTAssertEqual(deck.next()?.id, b.id)
        XCTAssertEqual(deck.activeIndex, 1)
        XCTAssertEqual(deck.previous()?.id, a.id)
        XCTAssertEqual(deck.previous()?.id, c.id)
        XCTAssertEqual(deck.activeIndex, 2)

        // Reordering keeps activeIndex attached to the currently playing track
        deck.move(id: c.id, by: -1)
        XCTAssertEqual(deck.entries.map(\.id), [a.id, c.id, b.id])
        XCTAssertEqual(deck.activeIndex, 1)
        XCTAssertEqual(deck.activeEntry?.id, c.id)

        // Moving an item above active track shifts activeIndex properly
        deck.move(id: a.id, by: 1)
        XCTAssertEqual(deck.entries.map(\.id), [c.id, a.id, b.id])
        XCTAssertEqual(deck.activeIndex, 0)
        XCTAssertEqual(deck.activeEntry?.id, c.id)

        // Updating visual pairing mutates only target entry
        deck.updateVisual(id: b.id, basePresetName: "Synth Runner", overlayPresetName: "Chomp Circuit")
        XCTAssertEqual(deck.entries[2].basePresetName, "Synth Runner")
        XCTAssertEqual(deck.entries[2].overlayPresetName, "Chomp Circuit")

        // Apple Music matching prefers next entry after activeIndex
        let bTrack = NowPlayingTrack(title: "Resonance", artist: "HOME", source: "Apple Music", isPlaying: true)
        XCTAssertEqual(deck.matchingAppleMusicIndex(for: bTrack), 2)

        // Removing an entry before active shifts activeIndex; removing active clears activeIndex
        _ = deck.select(index: 2)
        deck.remove(id: a.id)
        XCTAssertEqual(deck.activeIndex, 1)
        XCTAssertEqual(deck.activeEntry?.id, b.id)
        deck.remove(id: b.id)
        XCTAssertNil(deck.activeIndex)

        // Persistence round-trip
        let suiteName = "SetlistDeckEngineTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        SetlistDeckEngine.saveEntries(deck.entries, to: defaults)
        XCTAssertEqual(SetlistDeckEngine.loadEntries(from: defaults), deck.entries)
    }

    func testSetlistAppleMusicMatchingPreservesDuplicatesAndRejectsCrossArtistTitleCollisions() {
        let u2One = SetlistEntry(title: "One", artist: "U2", source: .appleMusic, appleMusicPersistentID: "P1", basePresetName: "Black Hole")
        let metallicaOne = SetlistEntry(title: "One", artist: "Metallica", source: .appleMusic, appleMusicPersistentID: "P2", basePresetName: "Synth Runner")
        let u2OneAgain = SetlistEntry(title: "One", artist: "U2", source: .appleMusic, appleMusicPersistentID: "P1", basePresetName: "Milky Way")

        var deck = SetlistDeckEngine(entries: [u2One, metallicaOne, u2OneAgain])

        // Starting on index 0 ("U2 - One") and receiving "Metallica - One" matches index 1 (never index 0)
        _ = deck.select(index: 0)
        let metallicaTrack = NowPlayingTrack(title: "One", artist: "Metallica", source: "Apple Music", isPlaying: true)
        XCTAssertEqual(deck.matchingAppleMusicIndex(for: metallicaTrack), 1)

        // When on duplicate index 2 ("U2 - One"), receiving "U2 - One" stays on index 2 instead of jumping to index 0
        _ = deck.select(index: 2)
        let u2Track = NowPlayingTrack(title: "One", artist: "U2", source: "Apple Music", isPlaying: true)
        XCTAssertEqual(deck.matchingAppleMusicIndex(for: u2Track), 2)

        // Different artist with same title does NOT match
        let johnnyCashTrack = NowPlayingTrack(title: "One", artist: "Johnny Cash", source: "Apple Music", isPlaying: true)
        XCTAssertNil(deck.matchingAppleMusicIndex(for: johnnyCashTrack))
    }

    func testFilenameAndAppleMusicTrackOutputParsers() {
        let parsedSplit = SetlistEntry.parseFilenameMetadata(stem: "Daft Punk - Digital Love - Live")
        XCTAssertEqual(parsedSplit.artist, "Daft Punk")
        XCTAssertEqual(parsedSplit.title, "Digital Love - Live")

        let parsedPlain = SetlistEntry.parseFilenameMetadata(stem: "  AmbientTrack01  ")
        XCTAssertEqual(parsedPlain.artist, "")
        XCTAssertEqual(parsedPlain.title, "AmbientTrack01")

        let rawOutput = """
        PID1\u{1E}Midnight City\u{1E}M83\u{1E}243,5
        malformed_line_without_separator
        \u{1E}MissingPID\u{1E}Artist\u{1E}100
        PID2\u{1E}Resonance\u{1E}HOME\u{1E}NaN
        PID3\u{1E}Genesis\u{1E}Justice\u{1E}inf
        """
        let entries = SetlistEntry.parseAppleMusicTracksOutput(
            rawOutput,
            playlistName: "Liquid DNB",
            defaultBasePreset: "Flying Between Mountains",
            defaultOverlayPreset: "Star Swarm"
        )
        XCTAssertEqual(entries.count, 3)
        XCTAssertEqual(entries[0].appleMusicPersistentID, "PID1")
        XCTAssertEqual(entries[0].appleMusicPlaylistName, "Liquid DNB")
        XCTAssertEqual(entries[0].title, "Midnight City")
        XCTAssertEqual(entries[0].artist, "M83")
        XCTAssertEqual(entries[0].durationSeconds, 243.5)
        XCTAssertEqual(entries[0].basePresetName, "Flying Between Mountains")
        XCTAssertEqual(entries[0].overlayPresetName, "Star Swarm")
        XCTAssertEqual(entries[1].appleMusicPersistentID, "PID2")
        XCTAssertNil(entries[1].durationSeconds)
        XCTAssertEqual(entries[2].appleMusicPersistentID, "PID3")
        XCTAssertNil(entries[2].durationSeconds)
    }
}
