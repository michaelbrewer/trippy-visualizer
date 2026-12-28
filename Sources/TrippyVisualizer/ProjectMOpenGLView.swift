import AppKit
import AudioDSP
import CoreVideo
import CProjectM
import OpenGL.GL3
import os

/// Native macOS OpenGL 4.1 Core view hosting BOTH `libprojectM` v4 (`.milk`) and custom GLSL shaders (`.glsl`)
/// driven by `CVDisplayLink`. Drains live audio from `StereoAudioRingBuffer` through `AudioDSPProcessor`.
public final class ProjectMOpenGLView: NSOpenGLView {
    private struct SharedRenderState {
        var settings = RenderSettings(
            tuning: .balanced,
            isLocked: false,
            cycleDuration: 25.0,
            blendDuration: 3.0,
            hardCutsOnDrops: true,
            overlayPath: nil,
            overlayBlendMode: .lumaKey,
            overlayOpacity: 0.85
        )
        var settingsDirty = true
        var pendingPreset: (path: String, kind: PresetKind, smooth: Bool)?
        var pendingTexturePaths: [String]?
        var pendingViewport: (width: Int, height: Int)?
        var isHUDVisible = true
        var isShuttingDown = false
    }

    private let ringBuffer: StereoAudioRingBuffer
    private weak var controller: VisualizerController?
    private let dsp = AudioDSPProcessor(sampleRate: 48_000)
    private let sharedState = OSAllocatedUnfairLock(initialState: SharedRenderState())
    private let baseShaderRenderer = GLShaderRenderer()
    private let overlayShaderRenderer = GLShaderRenderer()

    private var projectMHandle: projectm_handle?
    private var activeKind: PresetKind = .milkdrop
    private var viewportWidth: Int = 1280
    private var viewportHeight: Int = 800

    private var displayLink: CVDisplayLink?
    private var pcmScratch = [Float](repeating: 0, count: 4096 * 2)
    private var silenceDecayScratch = [Float](repeating: 0, count: 512 * 2)

    private var lastFrameTimestamp: CFTimeInterval = CACurrentMediaTime()
    private var lastTelemetryTimestamp: CFTimeInterval = 0
    private var smoothedFPS: Double = 60.0
    private var lastReportedProjectMFPS: Int32 = 60
    private var lastLoadedPresetTime: CFTimeInterval = CACurrentMediaTime()
    // Halfway between 120 Hz (8.33 ms) and 60 Hz (16.67 ms): skips odd ProMotion ticks cleanly
    // while giving 60 Hz vsync >4 ms of arrival-jitter tolerance so frames never drop to 30/40 FPS.
    private static let minFrameInterval: CFTimeInterval = 0.0125

    // Cumulative clocks for audio-reactive custom GLSL scenes
    private var elapsedTime: Double = 0
    private var audioTime: Double = 0
    private var beatCount: Float = 0

    public init(frame frameRect: NSRect, ringBuffer: StereoAudioRingBuffer, controller: VisualizerController) {
        self.ringBuffer = ringBuffer
        self.controller = controller

        let attrs: [NSOpenGLPixelFormatAttribute] = [
            UInt32(NSOpenGLPFAOpenGLProfile), UInt32(NSOpenGLProfileVersion4_1Core),
            UInt32(NSOpenGLPFAColorSize), 24,
            UInt32(NSOpenGLPFAAlphaSize), 8,
            UInt32(NSOpenGLPFADoubleBuffer),
            UInt32(NSOpenGLPFAAccelerated),
            0
        ]
        guard let pixelFormat = NSOpenGLPixelFormat(attributes: attrs) else {
            fatalError("Failed to create OpenGL 4.1 Core pixel format on macOS")
        }
        super.init(frame: frameRect, pixelFormat: pixelFormat)!
        // Render at 1x logical pixels (~1728x1117 on 16" Retina, sharper than 1080p) and let
        // macOS WindowServer hardware-upscale for 4x less GPU fragment work across all shaders & MilkDrop.
        self.wantsBestResolutionOpenGLSurface = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        shutdown()
    }

    public override var acceptsFirstResponder: Bool { true }

    public override func prepareOpenGL() {
        super.prepareOpenGL()
        guard let ctx = openGLContext, let cglCtx = ctx.cglContextObj else { return }

        CGLLockContext(cglCtx)
        ctx.makeCurrentContext()

        var swapInterval: GLint = 1
        ctx.setValues(&swapInterval, for: .swapInterval)

        let backing = convertToBacking(bounds)
        viewportWidth = max(64, Int(backing.width))
        viewportHeight = max(64, Int(backing.height))

        if projectMHandle == nil {
            let handle = projectm_create()
            projectMHandle = handle
            if let handle {
                projectm_set_window_size(handle, viewportWidth, viewportHeight)
                projectm_set_mesh_size(handle, 64, 48)
                projectm_set_fps(handle, 60)
                projectm_set_aspect_correction(handle, true)

                let maxSamples = max(512, Int(projectm_pcm_get_max_samples()))
                if pcmScratch.count < maxSamples * 2 {
                    pcmScratch = [Float](repeating: 0, count: maxSamples * 2)
                }

                let userData = Unmanaged.passUnretained(self).toOpaque()
                projectm_set_preset_switch_requested_event_callback(handle, { isHardCut, ptr in
                    guard let ptr else { return }
                    let view = Unmanaged<ProjectMOpenGLView>.fromOpaque(ptr).takeUnretainedValue()
                    Task { @MainActor [weak view] in
                        view?.controller?.handlePresetSwitchRequested(isHardCut: isHardCut)
                    }
                }, userData)

                projectm_set_preset_switch_failed_event_callback(handle, { filenamePtr, _, ptr in
                    guard let ptr else { return }
                    let path = filenamePtr.map { String(cString: $0) } ?? ""
                    let view = Unmanaged<ProjectMOpenGLView>.fromOpaque(ptr).takeUnretainedValue()
                    Task { @MainActor [weak view] in
                        view?.controller?.handlePresetLoadFailed(path: path)
                    }
                }, userData)
            }
        }

        CGLUnlockContext(cglCtx)
        startDisplayLink()
        updateDisplayLink(for: window?.screen)
    }

    public override func reshape() {
        super.reshape()
        syncBackingViewport()
    }

    public override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        if let ctx = openGLContext, let cglCtx = ctx.cglContextObj {
            CGLLockContext(cglCtx)
            ctx.update()
            CGLUnlockContext(cglCtx)
        }
        syncBackingViewport()
    }

    /// Re-locks CVDisplayLink pacing to the display currently hosting this OpenGL view (e.g. 60Hz projector vs 120Hz MacBook).
    public func updateDisplayLink(for screen: NSScreen?) {
        guard let link = displayLink, let displayID = screen?.displayID else {
            return
        }
        CVDisplayLinkSetCurrentCGDisplay(link, displayID)
    }

    private func syncBackingViewport() {
        let backing = convertToBacking(bounds)
        let w = max(64, Int(backing.width))
        let h = max(64, Int(backing.height))
        sharedState.withLock { $0.pendingViewport = (w, h) }
    }

    public func updateSettings(_ settings: RenderSettings) {
        sharedState.withLock { state in
            state.settings = settings
            state.settingsDirty = true
        }
    }

    public func enqueuePreset(path: String, kind: PresetKind, smooth: Bool) {
        sharedState.withLock { state in
            state.pendingPreset = (path, kind, smooth)
        }
    }

    public func updateTextureSearchPaths(_ paths: [String]) {
        sharedState.withLock { state in
            state.pendingTexturePaths = paths
        }
    }

    public func setHUDVisible(_ visible: Bool) {
        sharedState.withLock { state in
            state.isHUDVisible = visible
        }
    }

    public func shutdown() {
        let alreadyShuttingDown = sharedState.withLock { state -> Bool in
            if state.isShuttingDown { return true }
            state.isShuttingDown = true
            return false
        }
        guard !alreadyShuttingDown else { return }

        if let link = displayLink {
            CVDisplayLinkStop(link)
            displayLink = nil
        }

        if let ctx = openGLContext, let cglCtx = ctx.cglContextObj {
            CGLLockContext(cglCtx)
            CGLSetCurrentContext(cglCtx)
            baseShaderRenderer.destroy()
            overlayShaderRenderer.destroy()
            if let handle = projectMHandle {
                projectm_set_preset_switch_requested_event_callback(handle, nil, nil)
                projectm_set_preset_switch_failed_event_callback(handle, nil, nil)
                projectm_destroy(handle)
                projectMHandle = nil
            }
            CGLUnlockContext(cglCtx)
        }
    }

    // MARK: - CVDisplayLink Loop

    private func startDisplayLink() {
        guard displayLink == nil else { return }
        var link: CVDisplayLink?
        CVDisplayLinkCreateWithActiveCGDisplays(&link)
        guard let link else { return }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        CVDisplayLinkSetOutputCallback(link, { _, _, _, _, _, userInfo -> CVReturn in
            guard let userInfo else { return kCVReturnSuccess }
            let view = Unmanaged<ProjectMOpenGLView>.fromOpaque(userInfo).takeUnretainedValue()
            view.renderDisplayLinkFrame()
            return kCVReturnSuccess
        }, userInfo)

        CVDisplayLinkStart(link)
        displayLink = link
    }

    private func renderDisplayLinkFrame() {
        guard let ctx = openGLContext, let cglCtx = ctx.cglContextObj else { return }

        let now = CACurrentMediaTime()
        if (now - lastFrameTimestamp) < Self.minFrameInterval {
            return
        }

        let snapshotState = sharedState.withLock { state -> (
            shuttingDown: Bool,
            settings: RenderSettings,
            settingsDirty: Bool,
            preset: (String, PresetKind, Bool)?,
            texturePaths: [String]?,
            viewport: (Int, Int)?,
            isHUDVisible: Bool
        ) in
            let out = (
                state.isShuttingDown,
                state.settings,
                state.settingsDirty,
                state.pendingPreset,
                state.pendingTexturePaths,
                state.pendingViewport,
                state.isHUDVisible
            )
            state.settingsDirty = false
            state.pendingPreset = nil
            state.pendingTexturePaths = nil
            state.pendingViewport = nil
            return out
        }

        guard !snapshotState.shuttingDown else { return }

        CGLLockContext(cglCtx)
        defer { CGLUnlockContext(cglCtx) }

        CGLSetCurrentContext(cglCtx)
        guard let handle = projectMHandle else { return }

        let dt = max(0.001, min(0.25, now - lastFrameTimestamp))
        lastFrameTimestamp = now
        elapsedTime += dt

        let instantFPS = 1.0 / dt
        smoothedFPS = smoothedFPS * 0.9 + instantFPS * 0.1
        let targetPMFPS = Int32(max(15, min(120, Int(smoothedFPS.rounded()))))
        if targetPMFPS != lastReportedProjectMFPS {
            lastReportedProjectMFPS = targetPMFPS
            projectm_set_fps(handle, targetPMFPS)
        }

        // 1. Apply pending resize
        if let vp = snapshotState.viewport {
            viewportWidth = vp.0
            viewportHeight = vp.1
            projectm_set_window_size(handle, vp.0, vp.1)
        }

        // 2. Sync MilkDrop / DSP settings
        let settings = snapshotState.settings
        if snapshotState.settingsDirty {
            dsp.updateParameters(settings.tuning)
            projectm_set_beat_sensitivity(handle, settings.tuning.beatSensitivity)
            projectm_set_preset_locked(handle, settings.isLocked)
            projectm_set_preset_duration(handle, settings.cycleDuration)
            projectm_set_soft_cut_duration(handle, settings.blendDuration)
            projectm_set_hard_cut_enabled(handle, settings.hardCutsOnDrops)
            projectm_set_hard_cut_duration(handle, max(6.0, settings.cycleDuration * 0.45))
            projectm_set_hard_cut_sensitivity(handle, max(0.5, 2.6 - settings.tuning.beatSensitivity * 0.6))
        }

        // 2b. Apply MilkDrop texture search paths when preset folder changes
        if let texturePaths = snapshotState.texturePaths, !texturePaths.isEmpty {
            let cStrings = texturePaths.map { strdup($0) }
            var constPtrs: [UnsafePointer<CChar>?] = cStrings.map { $0.map { UnsafePointer($0) } }
            constPtrs.withUnsafeMutableBufferPointer { buf in
                projectm_set_texture_search_paths(handle, buf.baseAddress, buf.count)
            }
            cStrings.forEach { free($0) }
        }

        // 3. Apply pending preset load (.milk or .glsl)
        if let preset = snapshotState.preset {
            lastLoadedPresetTime = now
            switch preset.1 {
            case .milkdrop:
                activeKind = .milkdrop
                preset.0.withCString { cPath in
                    projectm_load_preset_file(handle, cPath, preset.2)
                }
            case .customShader:
                switch baseShaderRenderer.loadShader(atPath: preset.0) {
                case .success:
                    activeKind = .customShader
                case .failure(let error):
                    NSLog("[TrippyVisualizer] Custom GLSL error (%@): %@", preset.0, error.description)
                    Task { @MainActor [weak self] in
                        self?.controller?.handlePresetLoadFailed(path: preset.0)
                    }
                }
            }
        }

        // 3b. Sync optional Layer 2 overlay shader
        if settings.overlayPath != overlayShaderRenderer.loadedPath {
            if let path = settings.overlayPath {
                if case .failure(let error) = overlayShaderRenderer.loadShader(atPath: path) {
                    NSLog("[TrippyVisualizer] Overlay GLSL error (%@): %@", path, error.description)
                    overlayShaderRenderer.clear()
                }
            } else {
                overlayShaderRenderer.clear()
            }
        }

        // 4. Drain live audio -> Sonic Visualiser Accelerate DSP
        let maxFrames = min(pcmScratch.count / 2, Int(projectm_pcm_get_max_samples()))
        let drained = pcmScratch.withUnsafeMutableBufferPointer { buf in
            ringBuffer.readInterleaved(into: buf.baseAddress!, maxFrames: maxFrames)
        }

        let analysis: AudioAnalysisSnapshot
        let hasSignal: Bool

        if drained.frames > 0 {
            dsp.updateSampleRate(drained.sampleRate)
            analysis = dsp.process(interleavedStereo: &pcmScratch, frameCount: drained.frames)
            hasSignal = analysis.peakRMS > 0.0004

            if activeKind == .milkdrop {
                pcmScratch.withUnsafeBufferPointer { buf in
                    projectm_pcm_add_float(handle, buf.baseAddress, UInt32(drained.frames), PROJECTM_STEREO)
                }
            }

            if analysis.drumTriggered {
                beatCount += 1.0
            }

            // Sonic Visualiser drop-triggered hard cut when auto-cycling
            if !settings.isLocked
                && settings.hardCutsOnDrops
                && analysis.heavyDropTriggered
                && (now - lastLoadedPresetTime) >= max(8.0, settings.cycleDuration * 0.5) {
                lastLoadedPresetTime = now
                Task { @MainActor [weak self] in
                    self?.controller?.handlePresetSwitchRequested(isHardCut: true)
                }
            }
        } else {
            for i in 0..<silenceDecayScratch.count { silenceDecayScratch[i] = 0 }
            analysis = dsp.process(interleavedStereo: &silenceDecayScratch, frameCount: 256)
            hasSignal = false
        }

        // Audio-modulated time accelerates smoothly on bass & drum surges
        let energyBoost = Double(analysis.bassLevel * 0.9 + analysis.drumOnsetLevel * 0.85 * settings.tuning.drumPunch)
        audioTime += dt * (1.0 + min(2.2, energyBoost))

        // Timed auto-cycle for custom .glsl shaders (projectM handles its own timer for .milk)
        if activeKind == .customShader && !settings.isLocked && (now - lastLoadedPresetTime) >= settings.cycleDuration {
            lastLoadedPresetTime = now
            Task { @MainActor [weak self] in
                self?.controller?.handlePresetSwitchRequested(isHardCut: false)
            }
        }

        // 5. Render Base layer (.milk via projectM OR custom .glsl shader) + optional Layer 2 Overlay
        let gainScale = max(0.2, min(2.5, settings.tuning.inputGain))
        let drumScaled = min(1.5, analysis.drumOnsetLevel * (0.4 + settings.tuning.drumPunch))
        let uniforms = ShaderUniforms(
            resolution: (Float(viewportWidth), Float(viewportHeight)),
            time: Float(elapsedTime),
            audioTime: Float(audioTime),
            bass: min(1.5, analysis.bassLevel * gainScale),
            mid: min(1.5, analysis.midLevel * gainScale),
            treble: min(1.5, analysis.trebleLevel * gainScale),
            drum: drumScaled,
            beatCount: beatCount,
            spectrum: analysis.spectrum24
        )

        switch activeKind {
        case .milkdrop:
            projectm_opengl_render_frame(handle)
        case .customShader:
            baseShaderRenderer.render(uniforms: uniforms, viewportWidth: viewportWidth, viewportHeight: viewportHeight)
        }

        if overlayShaderRenderer.isLoaded && settings.overlayOpacity > 0.01 {
            overlayShaderRenderer.render(
                uniforms: uniforms,
                viewportWidth: viewportWidth,
                viewportHeight: viewportHeight,
                overlayBlend: settings.overlayBlendMode,
                opacity: settings.overlayOpacity
            )
        }
        CGLFlushDrawable(cglCtx)

        // 6. Throttled telemetry update (20 Hz when HUD visible, 2 Hz when HUD hidden)
        let telemetryInterval = snapshotState.isHUDVisible ? 0.05 : 0.50
        if now - lastTelemetryTimestamp >= telemetryInterval {
            lastTelemetryTimestamp = now
            let update = TelemetryUpdate(analysis: analysis, fps: smoothedFPS, hasAudioSignal: hasSignal)
            Task { @MainActor [weak self] in
                self?.controller?.receiveTelemetry(update)
            }
        }
    }
}
