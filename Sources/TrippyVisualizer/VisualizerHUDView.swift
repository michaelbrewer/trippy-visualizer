import AudioDSP
import SwiftUI

public struct VisualizerHUDView: View {
    @ObservedObject var controller: VisualizerController
    @ObservedObject var library: PresetLibrary

    public init(controller: VisualizerController) {
        self.controller = controller
        self.library = controller.presetLibrary
    }

    public var body: some View {
        Group {
            if controller.isDJModeActive {
                djConsoleLayout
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

    // MARK: - Dedicated DJ Console Layout (Primary Screen Only)

    private var djConsoleLayout: some View {
        VStack(spacing: 0) {
            djConsoleHeader
            Divider().opacity(0.35)
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 12) {
                    analyzerSection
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

    private var djConsoleHeader: some View {
        VStack(alignment: .leading, spacing: 9) {
            // Live external display banner + Exit DJ button
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(Color.green)
                        .frame(width: 7, height: 7)
                        .shadow(color: Color.green.opacity(0.8), radius: 3)
                    Text("LIVE ON")
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.green)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(Color.green.opacity(0.16), in: Capsule())

                if controller.externalDisplays.count > 1 {
                    Picker("Audience Display", selection: Binding<UInt32>(
                        get: { controller.selectedExternalDisplayID ?? controller.externalDisplays[0].id },
                        set: { controller.selectExternalDisplay($0) }
                    )) {
                        ForEach(controller.externalDisplays) { display in
                            Text(display.name).tag(display.id)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                } else {
                    Text(controller.activeAudienceDisplayName ?? "External Display")
                        .font(.system(size: 11.5, weight: .semibold))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Spacer(minLength: 4)

                Text("\(Int(controller.fps.rounded())) FPS")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)

                Button {
                    controller.setDJMode(false)
                } label: {
                    Label("Exit DJ", systemImage: "rectangle.compress.vertical")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.purple.opacity(0.65), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .help("Return visuals & HUD to single window (D)")
            }

            // Now playing preset + transport controls
            HStack(spacing: 8) {
                Circle()
                    .fill(controller.hasAudioSignal ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                    .shadow(color: (controller.hasAudioSignal ? Color.green : Color.orange).opacity(0.8), radius: 4)

                Text(library.currentPreset?.name ?? "No Presets Loaded")
                    .font(.system(size: 12.5, weight: .semibold))
                    .lineLimit(1)
                    .truncationMode(.middle)

                if let overlay = controller.activeOverlayPreset {
                    Text("+ \(overlay.name)")
                        .font(.system(size: 10, weight: .semibold))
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

                Spacer(minLength: 4)

                HStack(spacing: 5) {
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
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3.5)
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
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.black.opacity(0.28))
    }

    // MARK: - Top Floating Pill

    private var topBar: some View {
        HStack(spacing: 10) {
            // Audio live dot + Preset title
            Circle()
                .fill(controller.hasAudioSignal ? Color.green : Color.orange)
                .frame(width: 8, height: 8)
                .shadow(color: (controller.hasAudioSignal ? Color.green : Color.orange).opacity(0.8), radius: 4)

            Text(library.currentPreset?.name ?? "No Presets Loaded")
                .font(.system(size: 12.5, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 280, alignment: .leading)

            if let overlay = controller.activeOverlayPreset {
                Text("+ \(overlay.name)")
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(.cyan)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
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

            Divider().frame(height: 16)

            // Quick transport
            HStack(spacing: 6) {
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
                    .font(.system(size: 11.5, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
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

            Divider().frame(height: 16)

            Text("\(Int(controller.fps.rounded())) FPS")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)

            if controller.isDJModeAvailable {
                Button {
                    controller.toggleDJMode()
                } label: {
                    Label("DJ Mode", systemImage: "display.2")
                        .font(.system(size: 11.5, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(Color.green.opacity(0.28))
                        )
                }
                .buttonStyle(.plain)
                .help("Send visuals to \(controller.activeAudienceDisplayName ?? "external screen") and keep controls here (D)")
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

    // MARK: - Collapsible Fine-Tuning & Preset Drawer

    private var inspectorPanel: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 11) {
                analyzerSection
                Divider().opacity(0.25)
                djDisplaySection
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

    // MARK: - DJ Dual-Screen Setup

    private var djDisplaySection: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label("DJ DUAL-SCREEN", systemImage: "display.2")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.secondary)
                Spacer()
                if controller.isDJModeAvailable {
                    Button("Enter DJ Mode") {
                        controller.setDJMode(true)
                    }
                    .font(.system(size: 10.5, weight: .semibold))
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .controlSize(.mini)
                    .help("Visuals full-bleed on external display, controls private here (D)")
                } else {
                    Text("Connect 2nd display")
                        .font(.system(size: 10))
                        .foregroundStyle(.tertiary)
                }
            }

            if controller.isDJModeAvailable {
                HStack(spacing: 8) {
                    Text("Audience")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    if controller.externalDisplays.count > 1 {
                        Picker("Audience Display", selection: Binding<UInt32>(
                            get: { controller.selectedExternalDisplayID ?? controller.externalDisplays[0].id },
                            set: { controller.selectExternalDisplay($0) }
                        )) {
                            ForEach(controller.externalDisplays) { display in
                                Text(display.name).tag(display.id)
                            }
                        }
                        .labelsHidden()
                        .controlSize(.small)
                    } else {
                        Text(controller.activeAudienceDisplayName ?? "External Display")
                            .font(.system(size: 11, weight: .medium))
                            .lineLimit(1)
                            .truncationMode(.tail)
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

            Text(controller.isDJModeActive
                 ? "Keys: D Exit DJ · O Overlay · Space Stay/Cycle · ←/→ · R Random · S Star"
                 : "Keys: C Controls · D DJ · O Overlay · H HUD · Space Stay/Cycle · ←/→ · F Full")
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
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
