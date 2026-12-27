import AudioDSP
import SwiftUI

public struct VisualizerHUDView: View {
    @ObservedObject var controller: VisualizerController
    @ObservedObject var library: PresetLibrary
    @ObservedObject var nowPlaying: NowPlayingMonitor

    public init(controller: VisualizerController) {
        self.controller = controller
        self.library = controller.presetLibrary
        self.nowPlaying = controller.nowPlayingMonitor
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
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 12) {
                    analyzerSection
                    Divider().opacity(0.25)
                    nowPlayingAndQueueSection
                    Divider().opacity(0.25)
                    audioSourceSection
                    Divider().opacity(0.25)
                    overlayLayerSection
                    Divider().opacity(0.25)
                    tuningSection
                    Divider().opacity(0.25)
                    cycleAndPresetsSection(presetListMinHeight: 160, presetListMaxHeight: 280)
                }
                .padding(14)
            }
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

                Text("\(Int(controller.fps.rounded())) FPS")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)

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
        HStack(spacing: 10) {
            nowPlayingStrip(maxTitleWidth: 280)

            Divider().frame(height: 16)

            transportControls(compact: false)

            Divider().frame(height: 16)

            Text("\(Int(controller.fps.rounded())) FPS")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)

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

            iconButton("arrow.up.left.and.arrow.down.right", help: "Toggle Fullscreen (F)") {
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

    // MARK: - Collapsible Fine-Tuning & Preset Drawer

    private var inspectorPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 11) {
                analyzerSection
                if controller.isDualScreenAvailable {
                    Divider().opacity(0.25)
                    dualScreenSection
                }
                Divider().opacity(0.25)
                nowPlayingAndQueueSection
                Divider().opacity(0.25)
                audioSourceSection
                Divider().opacity(0.25)
                overlayLayerSection
                Divider().opacity(0.25)
                tuningSection
                Divider().opacity(0.25)
                cycleAndPresetsSection(presetListMinHeight: 110, presetListMaxHeight: 155)
            }
            .padding(14)
        }
        .frame(width: 322)
        .frame(maxHeight: 710)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.15), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.55), radius: 18, y: 6)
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

    // MARK: - Now Playing & Song Queue

    private var nowPlayingAndQueueSection: some View {
        let track = nowPlaying.currentTrack
        let matchedRule = controller.currentTrackMatchingRule

        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Text("NOW PLAYING & SONG QUEUE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                if let track {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(track.isPlaying ? Color.green : Color.orange)
                            .frame(width: 6, height: 6)
                        Text(track.source)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            HStack(spacing: 6) {
                if let track {
                    Text("♪ \(track.displayTitle)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Spacer(minLength: 4)
                    if !track.isPlaying {
                        Text("Paused")
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.orange)
                    } else if matchedRule != nil {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9.5))
                            .foregroundStyle(.cyan)
                            .help("Matched rule: \(matchedRule?.matchQuery ?? "")")
                    }
                } else {
                    Text("Play music in Apple Music or Spotify")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 7))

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
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(track != nil ? Color.purple.opacity(0.55) : Color.white.opacity(0.08))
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
                        Text("Queue Current")
                            .lineLimit(1)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4.5)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.white.opacity(0.11))
                    )
                }
                .buttonStyle(.plain)
                .disabled(library.currentPreset == nil)
                .help("Add the current base + overlay visual to the Up Next queue")
            }

            HStack(spacing: 10) {
                Toggle("Switch on Track Change", isOn: $controller.advanceQueueOnTrackChange)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                    .help("Pop the next visual from Up Next whenever a new song starts")
                Toggle("Every Song", isOn: $controller.switchOnEveryTrack)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                    .help("Advance to the next preset on every new song when Up Next is empty")
                Spacer(minLength: 0)
            }
            .font(.system(size: 10.5))

            if !controller.queuedVisuals.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Up Next (\(controller.queuedVisuals.count))")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Clear") {
                            controller.clearQueuedVisuals()
                        }
                        .font(.system(size: 9.5))
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }

                    let queueList = VStack(alignment: .leading, spacing: 3) {
                        ForEach(Array(controller.queuedVisuals.enumerated()), id: \.element.id) { idx, item in
                            HStack(spacing: 5) {
                                Text("\(idx + 1).")
                                    .font(.system(size: 9.5, design: .monospaced))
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
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 5))
                        }
                    }

                    if controller.queuedVisuals.count > 3 {
                        ScrollView { queueList }
                            .frame(height: 82)
                    } else {
                        queueList
                    }
                }
            } else {
                Text("Up Next empty — tap + on any preset below to queue for next song")
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
            }

            if !controller.songRules.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Pinned Songs (\(controller.songRules.count))")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(.secondary)

                    let rulesList = VStack(alignment: .leading, spacing: 3) {
                        ForEach(controller.songRules) { rule in
                            HStack(spacing: 5) {
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(rule.matchQuery)
                                        .font(.system(size: 10, weight: .semibold))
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
                                .help("Delete saved song rule")
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.purple.opacity(0.14), in: RoundedRectangle(cornerRadius: 5))
                        }
                    }

                    if controller.songRules.count > 3 {
                        ScrollView { rulesList }
                            .frame(height: 108)
                    } else {
                        rulesList
                    }
                }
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
                        .opacity(Double(max(0.15, controller.analysis.drumOnsetLevel)))
                        .frame(width: 8, height: 8)
                        .scaleEffect(1.0 + CGFloat(controller.analysis.drumOnsetLevel) * 0.45)
                    Text("DRUM")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(controller.analysis.drumOnsetLevel > 0.25 ? .pink : .secondary)
                }
            }

            // 24-band log-spaced spectrum
            GeometryReader { geo in
                let bars = controller.analysis.spectrum24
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

            // Bass / Mid / Treble meters
            HStack(spacing: 8) {
                bandMeter(label: "BASS", value: controller.analysis.bassLevel, color: .purple)
                bandMeter(label: "MID", value: controller.analysis.midLevel, color: .cyan)
                bandMeter(label: "TREB", value: controller.analysis.trebleLevel, color: .mint)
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
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            HStack(spacing: 6) {
                sourcePill(
                    title: "Mac System Audio",
                    systemImage: "speaker.wave.2.fill",
                    selected: controller.audioSource == .systemAudio
                ) {
                    controller.audioSource = .systemAudio
                }

                sourcePill(
                    title: "Mic / Line-In",
                    systemImage: "mic.fill",
                    selected: controller.audioSource != .systemAudio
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

            if controller.audioSource == .systemAudio && !controller.hasAudioSignal && controller.secondsSinceAudioSignal > 3.5 {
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

            // Quick mood presets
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
                            .help("Add to Up Next queue (activates on next song)")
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
}
