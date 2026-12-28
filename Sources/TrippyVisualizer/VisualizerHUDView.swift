import AudioDSP
import SwiftUI
import UniformTypeIdentifiers

public struct VisualizerHUDView: View {
    @ObservedObject var controller: VisualizerController
    @ObservedObject var library: PresetLibrary
    @ObservedObject var nowPlaying: NowPlayingMonitor
    @ObservedObject var setlistPlayer: SetlistAudioPlayer
    @ObservedObject var ambientPlayer: AmbientNoisePlayer
    @State private var isDropTargeted = false

    public init(controller: VisualizerController) {
        self.controller = controller
        self.library = controller.presetLibrary
        self.nowPlaying = controller.nowPlayingMonitor
        self.setlistPlayer = controller.setlistPlayer
        self.ambientPlayer = controller.ambientNoisePlayer
    }

    public var body: some View {
        Group {
            if controller.isDualScreenActive {
                dualScreenControlsLayout
            } else {
                overlayLayout
            }
        }
        .preferredColorScheme(.dark)
        .animation(.easeOut(duration: 0.18), value: controller.isControlsExpanded)
    }

    private var overlayLayout: some View {
        ZStack(alignment: .topTrailing) {
            Color.clear

            VStack(spacing: 12) {
                topBar
                HStack(alignment: .top) {
                    Spacer()
                    if controller.isControlsExpanded {
                        inspectorPanel
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
        }
    }

    // MARK: - Dedicated Dual-Screen Controls Layout (Primary Screen Only)

    private var dualScreenControlsLayout: some View {
        VStack(spacing: 0) {
            dualScreenHeader
            Divider().opacity(0.35)
            tabbedControlsBody(isDualScreen: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var dualScreenHeader: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                        .shadow(color: Color.green.opacity(0.8), radius: 3)
                    Text("EXTERNAL")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.green)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.16), in: Capsule())

                externalDisplaySelector

                Spacer(minLength: 4)

                FPSBadgeView(telemetry: controller.telemetry, fontSize: 10.5)

                Button {
                    controller.setDualScreenMode(false)
                } label: {
                    Label("Exit Dual", systemImage: "rectangle.compress.vertical")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.purple.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Return visuals and HUD to a single window (D)")
            }

            HStack(spacing: 8) {
                nowPlayingStrip(maxTitleWidth: nil)
                Spacer(minLength: 4)
                transportControls(compact: true)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.black.opacity(0.28))
    }

    // MARK: - Top Floating Pill

    private var topBar: some View {
        HStack(spacing: 9) {
            nowPlayingStrip(maxTitleWidth: 220)

            Divider().frame(height: 16)

            transportControls(compact: false)

            if let media = controller.topBarMediaInfo {
                Divider().frame(height: 16)
                topBarMediaCluster(media)
            }

            Divider().frame(height: 16)

            FPSBadgeView(telemetry: controller.telemetry, fontSize: 11)

            if controller.isDualScreenAvailable {
                Button {
                    controller.toggleDualScreenMode()
                } label: {
                    Label("Dual Screen", systemImage: "display.2")
                        .font(.system(size: 11.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.green.opacity(0.28))
                        )
                }
                .buttonStyle(.plain)
                .help("Show visuals on \(controller.activeExternalDisplayName ?? "external display") and keep controls here (D)")
            }

            Button {
                controller.toggleSettingsPanel()
            } label: {
                Label("Controls", systemImage: "slider.horizontal.3")
                    .font(.system(size: 11.5, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(controller.isControlsExpanded ? Color.accentColor.opacity(0.65) : Color.white.opacity(0.12))
                    )
            }
            .buttonStyle(.plain)
            .help("Toggle Settings Panel (C)")

            iconButton(
                controller.isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                help: controller.isFullscreen ? "Exit Fullscreen (F / Esc)" : "Enter Fullscreen (F)"
            ) {
                controller.onToggleFullscreen?()
            }

            iconButton("eye.slash", help: "Hide HUD (H)") {
                controller.toggleHUD()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.white.opacity(0.16), lineWidth: 1))
        .shadow(color: .black.opacity(0.45), radius: 12, y: 4)
    }

    private func topBarMediaCluster(_ media: TopBarMediaInfo) -> some View {
        HStack(spacing: 5) {
            Button {
                controller.selectedInspectorTab = .songs
                if !controller.isControlsExpanded {
                    controller.isControlsExpanded = true
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: media.isSetlistActive ? "music.note.list" : "music.note")
                        .font(.system(size: 10.5))
                        .foregroundStyle(media.isPlaying ? .green : .orange)
                    Text(media.title)
                        .font(.system(size: 11, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: 130, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
            .help("\(media.title) — \(media.subtitle) (click to open Songs tab)")

            compactIconButton("backward.end.fill", help: "Previous Song") {
                controller.previousMediaTrack()
            }
            compactIconButton(media.isPlaying ? "pause.fill" : "play.fill", help: media.isPlaying ? "Pause Song" : "Play Song") {
                controller.toggleMediaPlayPause()
            }
            compactIconButton("forward.end.fill", help: "Next Song") {
                controller.nextMediaTrack()
            }

            if media.canPin {
                Button {
                    controller.pinCurrentVisualToCurrentSong()
                } label: {
                    Image(systemName: media.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(media.isPinned ? .cyan : .secondary)
                        .frame(width: 20, height: 20)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(media.isPinned ? Color.cyan.opacity(0.2) : Color.white.opacity(0.08))
                        )
                }
                .buttonStyle(.plain)
                .help(media.isPinned ? "Update visual pinned to this song" : "Pin current visual to this song")
            }
        }
    }

    // MARK: - Shared Header & Display Controls

    @ViewBuilder
    private func nowPlayingStrip(maxTitleWidth: CGFloat?) -> some View {
        Circle()
            .fill(controller.hasAudioSignal ? Color.green : Color.orange)
            .frame(width: 8, height: 8)
            .shadow(color: (controller.hasAudioSignal ? Color.green : Color.orange).opacity(0.8), radius: 4)

        Text(library.currentPreset?.name ?? "No Presets Loaded")
            .font(.system(size: 12.5, weight: .semibold))
            .lineLimit(1)
            .truncationMode(.middle)
            .frame(maxWidth: maxTitleWidth, alignment: .leading)

        if let overlay = controller.activeOverlayPreset {
            Text("+ \(overlay.name)")
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.cyan)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.cyan.opacity(0.18), in: Capsule())
                .lineLimit(1)
        }

        Button {
            library.toggleFavorite()
        } label: {
            Image(systemName: library.isCurrentFavorite ? "star.fill" : "star")
                .foregroundStyle(library.isCurrentFavorite ? .yellow : .secondary)
        }
        .buttonStyle(.plain)
        .help("Favorite Preset (S)")
    }

    private func transportControls(compact: Bool) -> some View {
        HStack(spacing: compact ? 5 : 6) {
            iconButton("backward.fill", help: "Previous Preset (←)") {
                controller.previousPreset()
            }
            Button {
                controller.toggleLock()
            } label: {
                Label(
                    controller.isLocked ? "Stay" : "Cycle",
                    systemImage: controller.isLocked ? "lock.fill" : "repeat"
                )
                .font(.system(size: compact ? 11 : 11.5, weight: .semibold))
                .padding(.horizontal, compact ? 7 : 8)
                .padding(.vertical, compact ? 3.5 : 4)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(controller.isLocked ? Color.purple.opacity(0.65) : Color.white.opacity(0.12))
                )
            }
            .buttonStyle(.plain)
            .help("Toggle Stay on Current vs Auto-Cycle (Space / L)")

            iconButton("forward.fill", help: "Next Preset (→)") {
                controller.nextPreset()
            }
            iconButton("shuffle", help: "Random Preset (R)") {
                controller.randomPreset()
            }
        }
    }

    @ViewBuilder
    private var externalDisplaySelector: some View {
        if controller.externalDisplays.count > 1 {
            Picker("External Display", selection: Binding<CGDirectDisplayID>(
                get: { controller.selectedExternalDisplayID ?? controller.externalDisplays.first?.id ?? 0 },
                set: { controller.selectExternalDisplay($0) }
            )) {
                ForEach(controller.externalDisplays) { display in
                    Text(display.name).tag(display.id)
                }
            }
            .labelsHidden()
            .controlSize(.small)
        } else {
            Text(controller.activeExternalDisplayName ?? "External Display")
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }

    // MARK: - Collapsible Tabbed Inspector Drawer

    private var inspectorPanel: some View {
        tabbedControlsBody(isDualScreen: false)
            .frame(width: 344)
            .frame(maxHeight: 680)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.15), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.55), radius: 18, y: 6)
    }

    private func tabbedControlsBody(isDualScreen: Bool) -> some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $controller.selectedInspectorTab) {
                ForEach(InspectorTab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Divider().opacity(0.25)

            ScrollView(.vertical, showsIndicators: isDualScreen) {
                VStack(alignment: .leading, spacing: 12) {
                    switch controller.selectedInspectorTab {
                    case .visuals:
                        overlayLayerSection
                        Divider().opacity(0.25)
                        cycleAndPresetsSection(
                            presetListMinHeight: isDualScreen ? 260 : 210,
                            presetListMaxHeight: isDualScreen ? 420 : 320
                        )
                    case .songs:
                        songsTabContent(isDualScreen: isDualScreen)
                    case .sound:
                        analyzerSection
                        if !isDualScreen && controller.isDualScreenAvailable {
                            Divider().opacity(0.25)
                            dualScreenSection
                        }
                        Divider().opacity(0.25)
                        audioSourceSection
                        Divider().opacity(0.25)
                        ambientNoiseSection
                        Divider().opacity(0.25)
                        tuningSection
                    }
                }
                .padding(14)
            }
        }
    }

    // MARK: - Songs Tab (Hybrid: Auto-Follow + Setlist Mini Player)

    private func songsTabContent(isDualScreen: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Songs Mode", selection: $controller.songsPanelMode) {
                ForEach(SongsPanelMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            if controller.songsPanelMode == .autoFollow {
                autoFollowSection
            } else {
                setlistPlayerSection(isDualScreen: isDualScreen)
            }
        }
    }

    private var autoFollowSection: some View {
        let track = nowPlaying.currentTrack
        let matchedRule = controller.currentTrackMatchingRule

        return VStack(alignment: .leading, spacing: 9) {
            // Compact Now Playing + Mini Remote Card
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 6) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let track {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(track.isPlaying ? Color.green : Color.orange)
                                    .frame(width: 6, height: 6)
                                Text(track.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Text(track.artist.isEmpty ? track.source : "\(track.artist) · \(track.source)")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        } else {
                            Text("Waiting for Apple Music or Spotify")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            Text("Browser tabs (YouTube/SoundCloud) react live via System Audio, but macOS hides browser track titles — use Setlist Player for local files or Apple Music.")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Spacer(minLength: 4)

                    if nowPlaying.hasControllablePlayer {
                        HStack(spacing: 4) {
                            compactIconButton("backward.end.fill", help: "Previous Track") {
                                nowPlaying.sendTransportCommand(.previousTrack)
                            }
                            Button {
                                nowPlaying.sendTransportCommand(.playPause)
                            } label: {
                                Image(systemName: (track?.isPlaying ?? false) ? "pause.fill" : "play.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.black)
                                    .frame(width: 24, height: 24)
                                    .background(Color.white, in: Circle())
                            }
                            .buttonStyle(.plain)
                            .help("Play / Pause")
                            compactIconButton("forward.end.fill", help: "Next Track") {
                                nowPlaying.sendTransportCommand(.nextTrack)
                            }
                        }
                    }
                }

                HStack(spacing: 6) {
                    Button {
                        controller.pinCurrentVisualToCurrentSong()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "pin.fill")
                            Text(matchedRule != nil ? "Update Song Pin" : "Pin Visual to Song")
                                .lineLimit(1)
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(track != nil ? Color.purple.opacity(0.6) : Color.white.opacity(0.08))
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(track == nil || library.currentPreset == nil)
                    .help("Always load the current base + overlay visual when this song plays")

                    Button {
                        controller.queueCurrentVisual()
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "text.badge.plus")
                            Text("Queue Visual")
                                .lineLimit(1)
                        }
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.white.opacity(0.11))
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(library.currentPreset == nil)
                    .help("Queue the current visual to activate on the next song")
                }
            }
            .padding(9)
            .background(Color.black.opacity(0.24), in: RoundedRectangle(cornerRadius: 10))

            if let err = nowPlaying.lastAutomationError {
                Text(err)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }

            // Single clean On New Song policy picker
            HStack(spacing: 8) {
                Text("On New Song")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Picker("On New Song", selection: $controller.autoSwitchMode) {
                    ForEach(SongAutoSwitchMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.mini)
            }

            // Next Visuals Queue
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("NEXT VISUALS (\(controller.queuedVisuals.count))")
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.8)
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !controller.queuedVisuals.isEmpty {
                        Button("Clear") {
                            controller.clearQueuedVisuals()
                        }
                        .font(.system(size: 10))
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                }

                if controller.queuedVisuals.isEmpty {
                    Text("Empty — tap + on any preset in the Visuals tab to line up visuals for upcoming songs.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(controller.queuedVisuals.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 6) {
                                Text("+\(idx + 1)")
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.secondary)
                                Text(item.basePresetName)
                                    .font(.system(size: 10.5))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                if let overlay = item.overlayPresetName {
                                    Text("+ \(overlay)")
                                        .font(.system(size: 9.5))
                                        .foregroundStyle(.cyan)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button {
                                    controller.removeQueuedVisual(id: item.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }

            Divider().opacity(0.25)

            // Saved Song Pins
            VStack(alignment: .leading, spacing: 5) {
                Text("SAVED SONG PINS (\(controller.songRules.count))")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)

                if controller.songRules.isEmpty {
                    Text("No pinned songs yet — play a track in Apple Music or Spotify and click Pin Visual to Song.")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(controller.songRules) { rule in
                            HStack(spacing: 6) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(rule.matchQuery)
                                        .font(.system(size: 10.5, weight: .semibold))
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                    HStack(spacing: 4) {
                                        Text("→ \(rule.basePresetName)")
                                            .font(.system(size: 9.5))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        if let overlay = rule.overlayPresetName {
                                            Text("+ \(overlay)")
                                                .font(.system(size: 9.5))
                                                .foregroundStyle(.cyan)
                                                .lineLimit(1)
                                        }
                                    }
                                }
                                Spacer(minLength: 4)
                                Button {
                                    controller.removeSongRule(id: rule.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Delete saved song pin")
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(Color.purple.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                }
            }
        }
    }

    // MARK: - Setlist Mini Media Player

    private func setlistPlayerSection(isDualScreen: Bool) -> some View {
        let activeEntry = controller.activeSetlistEntry
        let isLocalPlaying = setlistPlayer.isPlaying
        let isActivePlaying: Bool = {
            guard let activeEntry else { return false }
            if activeEntry.source == .localFile { return isLocalPlaying }
            return controller.isAppleMusicPlaying
        }()

        return VStack(alignment: .leading, spacing: 9) {
            // Built-in Mini Player Deck
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        if let activeEntry {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(isActivePlaying ? Color.green : Color.orange)
                                    .frame(width: 6, height: 6)
                                Text(activeEntry.title)
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Text(activeEntry.artist.isEmpty ? activeEntry.source.rawValue : "\(activeEntry.artist) · \(activeEntry.source.rawValue)")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .truncationMode(.tail)
                        } else {
                            Text("Setlist Mini Player")
                                .font(.system(size: 11.5, weight: .semibold))
                            Text("Add local MP3/M4A/FLAC/WAV files or an Apple Music playlist.")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 4) {
                        compactIconButton("backward.end.fill", help: "Previous Setlist Song") {
                            controller.previousSetlistTrack()
                        }
                        .disabled(controller.setlistEntries.isEmpty)

                        Button {
                            controller.toggleSetlistPlayPause()
                        } label: {
                            Image(systemName: isActivePlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(.black)
                                .frame(width: 26, height: 26)
                                .background(
                                    controller.setlistEntries.isEmpty ? Color.white.opacity(0.3) : Color.white,
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                        .disabled(controller.setlistEntries.isEmpty)
                        .help(isActivePlaying ? "Pause" : "Play Setlist")

                        compactIconButton("forward.end.fill", help: "Next Setlist Song") {
                            controller.nextSetlistTrack()
                        }
                        .disabled(controller.setlistEntries.isEmpty)
                    }
                }

                if controller.isLocalSetlistPlaybackSelected && setlistPlayer.duration > 0 {
                    VStack(spacing: 3) {
                        Slider(
                            value: Binding(
                                get: { setlistPlayer.currentTime },
                                set: { controller.seekSetlist(to: $0) }
                            ),
                            in: 0...max(0.1, setlistPlayer.duration)
                        )
                        .controlSize(.mini)

                        HStack {
                            Text(formatDuration(setlistPlayer.currentTime))
                            Spacer()
                            if let activeEntry {
                                Text("\(activeEntry.basePresetName)\(activeEntry.overlayPresetName.map { " + \($0)" } ?? "")")
                                    .foregroundStyle(.cyan)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            Spacer()
                            Text(formatDuration(setlistPlayer.duration))
                        }
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                    }
                } else if let activeEntry {
                    Text("Visual: \(activeEntry.basePresetName)\(activeEntry.overlayPresetName.map { " + \($0)" } ?? "")")
                        .font(.system(size: 10))
                        .foregroundStyle(.cyan)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .padding(9)
            .background(Color.black.opacity(0.28), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isActivePlaying ? Color.green.opacity(0.35) : Color.white.opacity(0.1), lineWidth: 1)
            )

            // Add Songs Toolbar
            HStack(spacing: 6) {
                Button {
                    controller.addLocalAudioFiles()
                } label: {
                    Label("Audio Files", systemImage: "plus")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(Color.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Add local MP3, M4A, WAV, FLAC, or AIFF files")

                Menu {
                    if controller.isLoadingAppleMusicPlaylists {
                        Text("Loading Apple Music playlists…")
                    } else if controller.appleMusicPlaylists.isEmpty {
                        Button("Load Apple Music Playlists") {
                            controller.refreshAppleMusicPlaylists()
                        }
                    } else {
                        ForEach(controller.appleMusicPlaylists, id: \.self) { name in
                            Button(name) {
                                controller.importAppleMusicPlaylist(name)
                            }
                        }
                        Divider()
                        Button("Refresh Playlists") {
                            controller.refreshAppleMusicPlaylists()
                        }
                    }
                } label: {
                    Label("Apple Music", systemImage: "music.note.list")
                        .font(.system(size: 10.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(Color.purple.opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Spacer(minLength: 4)

                if !controller.setlistEntries.isEmpty {
                    Button("Clear") {
                        controller.clearSetlist()
                    }
                    .font(.system(size: 10))
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }

            if let status = controller.setlistStatusMessage {
                Text(status)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            // Paired Song -> Visual Queue (also supports drag-and-drop audio files)
            Group {
                if controller.setlistEntries.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 20))
                            .foregroundStyle(.secondary)
                        Text("Drop MP3 / M4A / FLAC / WAV files here")
                            .font(.system(size: 11, weight: .medium))
                        Text("Every song gets its own Base Visual + Layer 2 Overlay picker.")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                    .padding(.horizontal, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 10)
                            .fill(isDropTargeted ? Color.purple.opacity(0.22) : Color.black.opacity(0.2))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(
                                isDropTargeted ? Color.purple : Color.white.opacity(0.14),
                                style: StrokeStyle(lineWidth: 1, dash: [5, 4])
                            )
                    )
                } else {
                    let customPresets = controller.cachedCustomPresets
                    let favoritePresets = library.favorites.isEmpty
                        ? []
                        : library.presets.filter { library.favorites.contains($0.name) && $0.kind != .customShader }
                    let sampleMilkPresets = controller.cachedSampleMilkPresets
                    let overlayChoices = controller.overlayOptions

                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(Array(controller.setlistEntries.enumerated()), id: \.element.id) { idx, entry in
                                setlistEntryRow(
                                    entry: entry,
                                    index: idx,
                                    customPresets: customPresets,
                                    favoritePresets: favoritePresets,
                                    sampleMilkPresets: sampleMilkPresets,
                                    overlayChoices: overlayChoices
                                )
                            }
                        }
                    }
                    .frame(minHeight: isDualScreen ? 240 : 190, maxHeight: isDualScreen ? 420 : 320)
                }
            }
            .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
                handleAudioFileDrop(providers: providers)
            }
        }
    }

    private func setlistEntryRow(
        entry: SetlistEntry,
        index: Int,
        customPresets: [PresetItem],
        favoritePresets: [PresetItem],
        sampleMilkPresets: [PresetItem],
        overlayChoices: [PresetItem]
    ) -> some View {
        let isActive = controller.activeSetlistIndex == index

        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Button {
                    controller.playSetlistEntry(index: index)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: isActive ? "speaker.wave.2.fill" : "play.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(isActive ? .green : .secondary)
                            .frame(width: 12)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(entry.title)
                                .font(.system(size: 11, weight: isActive ? .bold : .medium))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            HStack(spacing: 4) {
                                if !entry.artist.isEmpty {
                                    Text(entry.artist)
                                        .lineLimit(1)
                                        .truncationMode(.tail)
                                }
                                Text(entry.source == .localFile ? "Local" : "Music")
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 0.5)
                                    .background(Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 3))
                            }
                            .font(.system(size: 9.5))
                            .foregroundStyle(.secondary)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer(minLength: 4)

                if let dur = entry.durationSeconds, dur > 0 {
                    Text(formatDuration(dur))
                        .font(.system(size: 9.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 2) {
                    Button {
                        controller.moveSetlistEntry(id: entry.id, by: -1)
                    } label: {
                        Image(systemName: "chevron.up")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .disabled(index == 0)

                    Button {
                        controller.moveSetlistEntry(id: entry.id, by: 1)
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .disabled(index >= controller.setlistEntries.count - 1)

                    Button {
                        controller.removeSetlistEntry(id: entry.id)
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                }
            }

            // Inline Base Visual & Layer 2 Overlay selectors (lightweight Menu per row for 60fps UI)
            HStack(spacing: 6) {
                Menu {
                    if let current = library.currentPreset {
                        Button("Use Current Base (\(current.name))") {
                            controller.updateSetlistEntryVisual(
                                id: entry.id,
                                basePresetName: current.name,
                                overlayPresetName: entry.overlayPresetName
                            )
                        }
                        if let activeOverlay = controller.activeOverlayPreset {
                            Button("Use Current Base + \(activeOverlay.name)") {
                                controller.updateSetlistEntryVisual(
                                    id: entry.id,
                                    basePresetName: current.name,
                                    overlayPresetName: activeOverlay.name
                                )
                            }
                        }
                        Divider()
                    }
                    if !customPresets.isEmpty {
                        Section("Custom Scenes") {
                            ForEach(customPresets) { preset in
                                Button(preset.name) {
                                    controller.updateSetlistEntryVisual(
                                        id: entry.id,
                                        basePresetName: preset.name,
                                        overlayPresetName: entry.overlayPresetName
                                    )
                                }
                            }
                        }
                    }
                    if !favoritePresets.isEmpty {
                        Section("Favorites") {
                            ForEach(favoritePresets) { preset in
                                Button(preset.name) {
                                    controller.updateSetlistEntryVisual(
                                        id: entry.id,
                                        basePresetName: preset.name,
                                        overlayPresetName: entry.overlayPresetName
                                    )
                                }
                            }
                        }
                    }
                    if !sampleMilkPresets.isEmpty {
                        Menu("MilkDrop Presets") {
                            ForEach(sampleMilkPresets) { preset in
                                Button(preset.name) {
                                    controller.updateSetlistEntryVisual(
                                        id: entry.id,
                                        basePresetName: preset.name,
                                        overlayPresetName: entry.overlayPresetName
                                    )
                                }
                            }
                            if library.presets.count > sampleMilkPresets.count {
                                Divider()
                                Text("Tip: Pick any preset in Visuals tab, then choose Use Current Base")
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 9))
                            .foregroundStyle(.purple)
                        Text(entry.basePresetName)
                            .font(.system(size: 10))
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3.5)
                    .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 5))
                }
                .menuStyle(.borderlessButton)

                Menu {
                    Button("None (Single Layer)") {
                        controller.updateSetlistEntryVisual(
                            id: entry.id,
                            basePresetName: entry.basePresetName,
                            overlayPresetName: nil
                        )
                    }
                    Divider()
                    ForEach(overlayChoices) { item in
                        Button(item.name) {
                            controller.updateSetlistEntryVisual(
                                id: entry.id,
                                basePresetName: entry.basePresetName,
                                overlayPresetName: item.name
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "square.stack.3d.up")
                            .font(.system(size: 9))
                            .foregroundStyle(entry.overlayPresetName != nil ? .cyan : .secondary)
                        Text(entry.overlayPresetName ?? "No Overlay")
                            .font(.system(size: 10))
                            .foregroundStyle(entry.overlayPresetName != nil ? .cyan : .secondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .frame(width: 104, alignment: .leading)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3.5)
                    .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 5))
                }
                .menuStyle(.borderlessButton)
            }
        }
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isActive ? Color.purple.opacity(0.24) : Color.white.opacity(0.05))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(isActive ? Color.purple.opacity(0.6) : Color.white.opacity(0.08), lineWidth: 1)
        )
    }

    private func handleAudioFileDrop(providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }

        Task {
            var resolvedURLs: [URL] = []
            for provider in fileProviders {
                let loaded: URL? = await withCheckedContinuation { continuation in
                    provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                        let rawURL: URL?
                        if let data = item as? Data {
                            rawURL = URL(dataRepresentation: data, relativeTo: nil)
                        } else if let directURL = item as? URL {
                            rawURL = directURL
                        } else {
                            rawURL = nil
                        }
                        let resolved = (rawURL as NSURL?)?.filePathURL ?? rawURL
                        continuation.resume(returning: resolved)
                    }
                }
                if let loaded {
                    resolvedURLs.append(loaded)
                }
            }
            guard !resolvedURLs.isEmpty else { return }
            await MainActor.run {
                _ = controller.addLocalAudioFiles(urls: resolvedURLs)
            }
        }
        return true
    }

    private func formatDuration(_ seconds: Double) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let mins = total / 60
        let secs = total % 60
        return String(format: "%d:%02d", mins, secs)
    }

    // MARK: - Dual-Screen Setup (Shown Only When 2+ Displays Connected)

    private var dualScreenSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("DUAL-SCREEN DISPLAY", systemImage: "display.2")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Send to External") {
                    controller.setDualScreenMode(true)
                }
                .font(.system(size: 10.5, weight: .semibold))
                .buttonStyle(.borderedProminent)
                .tint(.green)
                .controlSize(.mini)
                .help("Show full-bleed visuals on external display while keeping controls private here (D)")
            }

            HStack(spacing: 8) {
                Text("External")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                externalDisplaySelector
            }
        }
    }

    // MARK: - Layer 2 Overlay Blending

    private var overlayLayerSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("LAYER 2 OVERLAY")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                if controller.overlayPresetPath != nil {
                    Button("Off") {
                        controller.overlayPresetPath = nil
                    }
                    .font(.system(size: 10.5))
                    .buttonStyle(.plain)
                    .foregroundStyle(.cyan)
                }
            }

            Picker("Overlay", selection: Binding<String>(
                get: { controller.overlayPresetPath ?? "" },
                set: { controller.overlayPresetPath = $0.isEmpty ? nil : $0 }
            )) {
                Text("None (Single Layer)").tag("")
                ForEach(controller.overlayOptions) { item in
                    Text(item.name).tag(item.url.path)
                }
            }
            .labelsHidden()
            .controlSize(.small)

            if controller.overlayPresetPath != nil {
                HStack(spacing: 8) {
                    Text("Blend")
                        .font(.system(size: 11))
                        .frame(width: 44, alignment: .leading)
                    Picker("Blend", selection: $controller.overlayBlendMode) {
                        ForEach(OverlayBlendMode.allCases, id: \.self) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.mini)
                }

                HStack(spacing: 8) {
                    Text("Opacity")
                        .font(.system(size: 11))
                        .frame(width: 44, alignment: .leading)
                    Slider(value: $controller.overlayOpacity, in: 0.1...1.0)
                        .controlSize(.mini)
                    Text("\(Int((controller.overlayOpacity * 100).rounded()))%")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, alignment: .trailing)
                }
            }
        }
    }

    // MARK: - Sonic Visualiser Live Analyzer

    private var analyzerSection: some View {
        LiveAnalyzerSectionView(telemetry: controller.telemetry)
    }

    // MARK: - Procedural Ambient Sound Bed

    private var ambientNoiseSection: some View {
        let activeMode = controller.ambientNoiseMode
        let topRow: [AmbientNoiseMode] = [.off, .vinyl, .rain, .fire]
        let bottomRow: [AmbientNoiseMode] = [.ocean, .pink, .brown]

        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("AMBIENT SOUND BED")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Toggle("Match Scene", isOn: Binding(
                    get: { controller.ambientMatchScene },
                    set: { controller.setAmbientMatchScene($0) }
                ))
                .toggleStyle(.checkbox)
                .controlSize(.mini)
                .font(.system(size: 10))
                .help("Automatically pick a matching ambient texture when switching visualizations")
            }

            VStack(spacing: 5) {
                HStack(spacing: 5) {
                    ForEach(topRow, id: \.self) { mode in
                        ambientModeChip(mode, isSelected: activeMode == mode)
                    }
                }
                HStack(spacing: 5) {
                    ForEach(bottomRow, id: \.self) { mode in
                        ambientModeChip(mode, isSelected: activeMode == mode)
                    }
                }
            }

            if activeMode != .off {
                HStack(spacing: 8) {
                    Text("Volume")
                        .font(.system(size: 11))
                        .frame(width: 44, alignment: .leading)
                    Slider(value: $controller.ambientNoiseVolume, in: 0.0...1.0)
                        .controlSize(.mini)
                    Text("\(Int((controller.ambientNoiseVolume * 100).rounded()))%")
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .frame(width: 36, alignment: .trailing)
                }
            }

            if let err = ambientPlayer.lastError {
                Text(err)
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func ambientModeChip(_ mode: AmbientNoiseMode, isSelected: Bool) -> some View {
        Button {
            controller.selectAmbientNoiseMode(mode)
        } label: {
            Text(mode.rawValue)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(isSelected ? (mode == .off ? Color.white.opacity(0.2) : Color.mint.opacity(0.45)) : Color.white.opacity(0.08))
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Audio Source

    private var audioSourceSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("AUDIO INPUT")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(controller.audioStatus)
                    .font(.system(size: 10))
                    .foregroundStyle(setlistPlayer.isPlaying ? .green : .secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 6) {
                sourcePill(
                    title: "Mac System Audio",
                    systemImage: "speaker.wave.2.fill",
                    selected: !setlistPlayer.isPlaying && controller.audioSource == .systemAudio
                ) {
                    controller.selectAudioSource(.systemAudio)
                }

                sourcePill(
                    title: "Mic / Line-In",
                    systemImage: "mic.fill",
                    selected: !setlistPlayer.isPlaying && controller.audioSource != .systemAudio
                ) {
                    controller.switchToDefaultMic()
                }
            }

            if case .inputDevice(let selectedID) = controller.audioSource {
                HStack(spacing: 6) {
                    Picker("Input", selection: Binding(
                        get: { selectedID },
                        set: { controller.audioSource = .inputDevice($0) }
                    )) {
                        ForEach(controller.inputDevices) { dev in
                            Text(dev.name).tag(dev.id)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)

                    Button {
                        controller.refreshInputDevices()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }

            if !setlistPlayer.isPlaying && controller.audioSource == .systemAudio && !controller.hasAudioSignal && controller.showSilenceHint {
                HStack(spacing: 6) {
                    Image(systemName: "waveform.badge.exclamationmark")
                        .foregroundStyle(.orange)
                    Text("No audio yet — play music or allow System Audio Recording.")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 2)
                    Button("Settings") {
                        controller.openSystemAudioPrivacySettings()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                    Button("Retry") {
                        controller.restartAudioCapture()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.mini)
                }
                .padding(7)
                .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 8))
            }
        }
    }

    private func sourcePill(title: String, systemImage: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                Text(title)
            }
            .font(.system(size: 11, weight: .semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 7)
                    .fill(selected ? Color.accentColor.opacity(0.85) : Color.white.opacity(0.1))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Reactivity Fine-Tuning

    private var tuningSection: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("FINE-TUNE REACTIVITY")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Reset") {
                    controller.applyMood(.balanced)
                }
                .font(.system(size: 10.5))
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }

            HStack(spacing: 5) {
                moodChip("Balanced", mood: .balanced)
                moodChip("Bass", mood: .bassHeavy)
                moodChip("Drums", mood: .drumStrobe)
                moodChip("Treble", mood: .trebleShimmer)
            }

            tuningSlider(
                title: "Bass",
                value: $controller.tuning.bassGainDB,
                range: -18...18,
                formatted: String(format: "%+.0f dB", controller.tuning.bassGainDB)
            )
            tuningSlider(
                title: "Mid",
                value: $controller.tuning.midGainDB,
                range: -18...18,
                formatted: String(format: "%+.0f dB", controller.tuning.midGainDB)
            )
            tuningSlider(
                title: "Treble",
                value: $controller.tuning.trebleGainDB,
                range: -18...18,
                formatted: String(format: "%+.0f dB", controller.tuning.trebleGainDB)
            )
            tuningSlider(
                title: "Drum Punch",
                value: $controller.tuning.drumPunch,
                range: 0...2.0,
                formatted: String(format: "%.0f%%", controller.tuning.drumPunch * 100)
            )
            tuningSlider(
                title: "Beat Sens",
                value: $controller.tuning.beatSensitivity,
                range: 0.2...3.0,
                formatted: String(format: "%.2fx", controller.tuning.beatSensitivity)
            )
            tuningSlider(
                title: "Gain",
                value: $controller.tuning.inputGain,
                range: 0.2...4.0,
                formatted: String(format: "%.2fx", controller.tuning.inputGain)
            )
        }
    }

    private func moodChip(_ label: String, mood: AudioTuningParameters) -> some View {
        let isMatch = controller.tuning == mood
        return Button(label) {
            controller.applyMood(mood)
        }
        .font(.system(size: 10.5, weight: .medium))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isMatch ? Color.purple.opacity(0.6) : Color.white.opacity(0.09))
        )
        .buttonStyle(.plain)
    }

    private func tuningSlider(title: String, value: Binding<Float>, range: ClosedRange<Float>, formatted: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 11))
                .frame(width: 68, alignment: .leading)
            Slider(value: value, in: range)
                .controlSize(.mini)
            Text(formatted)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 48, alignment: .trailing)
        }
    }

    // MARK: - Cycling & Preset Browser

    private func cycleAndPresetsSection(presetListMinHeight: CGFloat, presetListMaxHeight: CGFloat) -> some View {
        let filtered = library.filteredPresets(query: controller.searchQuery)
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("VISUALIZATIONS (\(filtered.count))")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Folder…") {
                    controller.choosePresetFolder()
                }
                .font(.system(size: 10.5))
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            Picker("Filter", selection: $library.filterMode) {
                ForEach(PresetFilterMode.allCases, id: \.self) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            HStack(spacing: 12) {
                Toggle("Shuffle", isOn: $controller.shuffle)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                Toggle("Drop Cuts", isOn: $controller.hardCutsOnDrops)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                Spacer()
            }
            .font(.system(size: 11))

            HStack(spacing: 8) {
                Text("Cycle")
                    .font(.system(size: 11))
                    .frame(width: 40, alignment: .leading)
                Slider(value: $controller.cycleDuration, in: 5...120, step: 5)
                    .controlSize(.mini)
                    .disabled(controller.isLocked)
                Text(controller.isLocked ? "Locked" : "\(Int(controller.cycleDuration))s")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .trailing)
            }

            HStack(spacing: 8) {
                Text("Blend")
                    .font(.system(size: 11))
                    .frame(width: 40, alignment: .leading)
                Slider(value: $controller.blendDuration, in: 0...8, step: 0.5)
                    .controlSize(.mini)
                Text(String(format: "%.1fs", controller.blendDuration))
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, alignment: .trailing)
            }

            TextField("Search \(library.presets.count) MilkDrop + custom scenes…", text: $controller.searchQuery)
                .textFieldStyle(.roundedBorder)
                .controlSize(.small)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(filtered) { preset in
                        let isCurrent = preset == library.currentPreset
                        HStack(spacing: 6) {
                            if preset.kind == .customShader {
                                Text("GLSL")
                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                    .padding(.horizontal, 4)
                                    .padding(.vertical, 1.5)
                                    .background(Color.cyan.opacity(0.28), in: RoundedRectangle(cornerRadius: 3))
                                    .foregroundStyle(.cyan)
                            }
                            Text(preset.name)
                                .font(.system(size: 11, weight: isCurrent ? .semibold : .regular))
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 4)
                            Button {
                                controller.queuePreset(preset)
                            } label: {
                                Image(systemName: "text.badge.plus")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary.opacity(0.75))
                            }
                            .buttonStyle(.plain)
                            .help("Add to Next Visuals queue (activates on next song)")
                            Button {
                                library.toggleFavorite(preset)
                            } label: {
                                Image(systemName: library.favorites.contains(preset.name) ? "star.fill" : "star")
                                    .font(.system(size: 10))
                                    .foregroundStyle(library.favorites.contains(preset.name) ? .yellow : .secondary.opacity(0.5))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(isCurrent ? Color.purple.opacity(0.45) : Color.clear)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            controller.selectPreset(preset)
                        }
                    }
                }
            }
            .frame(minHeight: presetListMinHeight, maxHeight: presetListMaxHeight)
            .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 8))

            Text(keyHintsText)
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var keyHintsText: String {
        if controller.isDualScreenActive {
            return "Keys: D Exit Dual · O Overlay · Space Stay/Cycle · ←/→ · R Random · S Star"
        }
        if controller.isDualScreenAvailable {
            return "Keys: C Controls · D Dual · O Overlay · H HUD · Space Stay/Cycle · ←/→ · F Full"
        }
        return "Keys: C Controls · O Overlay · H HUD · Space Stay/Cycle · ←/→ · F Full"
    }

    private func iconButton(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 24, height: 22)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func compactIconButton(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 10.5, weight: .semibold))
                .frame(width: 20, height: 20)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

/// Micro-views observing `LiveTelemetry` directly so 20 Hz spectrum/FPS updates never re-diff the rest of the HUD.
private struct FPSBadgeView: View {
    @ObservedObject var telemetry: LiveTelemetry
    let fontSize: CGFloat

    var body: some View {
        Text("\(Int(telemetry.fps.rounded())) FPS")
            .font(.system(size: fontSize, design: .monospaced))
            .foregroundStyle(.secondary)
    }
}

private struct LiveAnalyzerSectionView: View {
    @ObservedObject var telemetry: LiveTelemetry

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("SPECTRUM & ONSET")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.pink)
                        .opacity(Double(max(0.15, telemetry.analysis.drumOnsetLevel)))
                        .frame(width: 8, height: 8)
                        .scaleEffect(1.0 + CGFloat(telemetry.analysis.drumOnsetLevel) * 0.45)
                    Text("DRUM")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(telemetry.analysis.drumOnsetLevel > 0.25 ? .pink : .secondary)
                }
            }

            GeometryReader { geo in
                let bars = telemetry.analysis.spectrum24
                let count = max(1, bars.count)
                let spacing: CGFloat = 2
                let barWidth = max(2, (geo.size.width - spacing * CGFloat(count - 1)) / CGFloat(count))
                HStack(alignment: .bottom, spacing: spacing) {
                    ForEach(0..<count, id: \.self) { idx in
                        let level = CGFloat(max(0.04, min(1.0, bars[idx])))
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(barGradient(index: idx, total: count))
                            .frame(width: barWidth, height: max(2, geo.size.height * level))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
            .frame(height: 36)

            HStack(spacing: 8) {
                bandMeter(label: "BASS", value: telemetry.analysis.bassLevel, color: .purple)
                bandMeter(label: "MID", value: telemetry.analysis.midLevel, color: .cyan)
                bandMeter(label: "TREB", value: telemetry.analysis.trebleLevel, color: .mint)
            }
        }
    }

    private func bandMeter(label: String, value: Float, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(.secondary)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.1))
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * CGFloat(max(0, min(1, value))))
                }
            }
            .frame(height: 5)
        }
    }

    private func barGradient(index: Int, total: Int) -> LinearGradient {
        let ratio = Double(index) / Double(max(1, total - 1))
        let topColor: Color = ratio < 0.33 ? .purple : (ratio < 0.66 ? .cyan : .mint)
        return LinearGradient(colors: [topColor, topColor.opacity(0.45)], startPoint: .top, endPoint: .bottom)
    }
}
