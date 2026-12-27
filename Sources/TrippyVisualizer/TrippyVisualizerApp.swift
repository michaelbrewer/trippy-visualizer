import AppKit
import AudioDSP
import SwiftUI

/// Visual canvas window that bypasses AppKit's menu-bar frame clamping while presenting borderless DJ output
/// on an external display, while behaving identically to a normal titled window in single-screen mode.
private final class VisualCanvasWindow: NSWindow {
    var allowsBorderlessFullScreenFrame = false
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        allowsBorderlessFullScreenFrame ? frameRect : super.constrainFrameRect(frameRect, to: screen)
    }
}

/// Transparent borderless child window that hosts the SwiftUI vibrancy HUD directly over the OpenGL canvas.
/// Transparent regions automatically pass clicks through on macOS; interactive HUD controls remain clickable.
private final class HUDOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
@main
final class TrippyVisualizerApp: NSObject, NSApplicationDelegate, NSWindowDelegate, NSMenuItemValidation {
    private var mainWindow: VisualCanvasWindow!
    private var hudWindow: HUDOverlayWindow!
    private var hudHostingView: NSHostingView<VisualizerHUDView>!
    private var djConsoleWindow: NSWindow?
    private var glView: ProjectMOpenGLView!
    private let controller = VisualizerController()
    private var keyMonitor: Any?
    private var screenObserver: NSObjectProtocol?

    private var isPresentingDJMode = false
    private var pendingDJResolution: DisplayLayoutResolution?
    private var preDJWindowFrame: NSRect?
    private var savedDJConsoleFrame: NSRect?

    static func main() {
        let app = NSApplication.shared
        let delegate = TrippyVisualizerApp()
        app.delegate = delegate
        app.setActivationPolicy(.regular)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        if let iconURL = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon
        }
        setupMenus()
        setupWindows()
        setupKeyboardShortcuts()
        setupDisplayObserver()

        controller.start()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        if let observer = screenObserver {
            NotificationCenter.default.removeObserver(observer)
            screenObserver = nil
        }
        controller.stop()
        glView?.shutdown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    // MARK: - Window & Overlay Setup

    private func setupWindows() {
        let initialRect = NSRect(x: 0, y: 0, width: 1280, height: 800)
        mainWindow = VisualCanvasWindow(
            contentRect: initialRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        applyStandardVisualWindowStyle(mainWindow)
        mainWindow.backgroundColor = .black
        mainWindow.appearance = NSAppearance(named: .darkAqua)
        mainWindow.minSize = NSSize(width: 640, height: 420)
        mainWindow.delegate = self
        mainWindow.center()

        glView = ProjectMOpenGLView(
            frame: mainWindow.contentView?.bounds ?? initialRect,
            ringBuffer: controller.captureManager.ringBuffer,
            controller: controller
        )
        glView.autoresizingMask = [.width, .height]
        mainWindow.contentView = glView
        controller.rendererView = glView

        // Create borderless transparent HUD window locked directly above the OpenGL surface
        let overlayFrame = mainWindow.convertToScreen(mainWindow.contentLayoutRect)
        hudWindow = HUDOverlayWindow(
            contentRect: overlayFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        hudWindow.isOpaque = false
        hudWindow.backgroundColor = .clear
        hudWindow.hasShadow = false
        hudWindow.collectionBehavior = [.fullScreenAuxiliary, .moveToActiveSpace]

        let hudView = VisualizerHUDView(controller: controller)
        hudHostingView = NSHostingView(rootView: hudView)
        hudHostingView.frame = NSRect(origin: .zero, size: overlayFrame.size)
        hudHostingView.autoresizingMask = [.width, .height]
        hudWindow.contentView = hudHostingView

        controller.onHUDVisibilityChanged = { [weak self] visible in
            self?.setHUDVisible(visible)
        }
        controller.onToggleFullscreen = { [weak self] in
            self?.toggleMainWindowFullscreen()
        }
        controller.onDisplayLayoutChanged = { [weak self] resolution in
            self?.applyDisplayLayout(resolution)
        }

        mainWindow.makeKeyAndOrderFront(nil)
        mainWindow.addChildWindow(hudWindow, ordered: .above)
        syncHUDFrame()
        glView.updateDisplayLink(for: mainWindow.screen)
    }

    private func applyStandardVisualWindowStyle(_ window: VisualCanvasWindow) {
        window.allowsBorderlessFullScreenFrame = false
        window.level = .normal
        window.collectionBehavior = [.fullScreenPrimary]
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.title = "Trippy Visualizer"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.hasShadow = true
        window.isMovable = true
    }

    private func toggleMainWindowFullscreen() {
        guard !isPresentingDJMode else { return }
        mainWindow.toggleFullScreen(nil)
    }

    private func setHUDVisible(_ visible: Bool) {
        guard !isPresentingDJMode else { return }
        if visible {
            syncHUDFrame()
            if hudWindow.parent == nil {
                mainWindow.addChildWindow(hudWindow, ordered: .above)
            }
            hudWindow.orderFront(nil)
        } else {
            mainWindow.removeChildWindow(hudWindow)
            hudWindow.orderOut(nil)
        }
    }

    private func syncHUDFrame() {
        guard !isPresentingDJMode, let mainWindow, let hudWindow else { return }
        let layoutRect = mainWindow.contentLayoutRect
        let screenRect = mainWindow.convertToScreen(layoutRect)
        hudWindow.setFrame(screenRect, display: true)
    }

    // MARK: - Multi-Display & DJ Mode Management

    private func setupDisplayObserver() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshDisplays()
            }
        }
        refreshDisplays()
    }

    private func refreshDisplays() {
        let descriptors: [DisplayDescriptor] = NSScreen.screens.enumerated().compactMap { index, screen in
            guard let id = Self.displayID(for: screen) else { return nil }
            return DisplayDescriptor(
                id: id,
                name: screen.localizedName,
                frame: screen.frame,
                isPrimary: index == 0
            )
        }
        controller.updateConnectedDisplays(descriptors)
    }

    private static func displayID(for screen: NSScreen) -> UInt32? {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }

    private func screen(for displayID: UInt32) -> NSScreen? {
        NSScreen.screens.first { Self.displayID(for: $0) == displayID }
    }

    private func applyDisplayLayout(_ resolution: DisplayLayoutResolution) {
        switch resolution.plan {
        case .dualScreenDJ(let visualDescriptor, let controlDescriptor):
            guard let visualScreen = screen(for: visualDescriptor.id),
                  let controlScreen = screen(for: controlDescriptor.id) else {
                exitDJMode(restoringTo: NSScreen.screens.first)
                return
            }

            // Changing styleMask on a native Spaces-fullscreen window corrupts AppKit state; exit native fullscreen first.
            if mainWindow.styleMask.contains(.fullScreen) {
                pendingDJResolution = resolution
                mainWindow.removeChildWindow(hudWindow)
                hudWindow.orderOut(nil)
                mainWindow.toggleFullScreen(nil)
                return
            }
            pendingDJResolution = nil

            enterOrUpdateDJMode(visualScreen: visualScreen, controlScreen: controlScreen)

        case .singleScreen(let visualDescriptor):
            let wasPending = pendingDJResolution != nil
            pendingDJResolution = nil
            if isPresentingDJMode {
                let targetScreen = visualDescriptor.flatMap { screen(for: $0.id) } ?? NSScreen.screens.first
                exitDJMode(restoringTo: targetScreen)
            } else if wasPending {
                setHUDVisible(controller.isHUDVisible)
            }
        }
    }

    private func enterOrUpdateDJMode(visualScreen: NSScreen, controlScreen: NSScreen) {
        let wasInDJMode = isPresentingDJMode
        if !wasInDJMode {
            preDJWindowFrame = mainWindow.frame
            mainWindow.removeChildWindow(hudWindow)
            hudWindow.orderOut(nil)
            hudWindow.contentView = nil
            isPresentingDJMode = true
        }

        if mainWindow.isMiniaturized {
            mainWindow.deminiaturize(nil)
        }
        // Borderless full-bleed audience window avoids Spaces blackout when "Displays have separate Spaces" is off
        // and covers the secondary menu bar cleanly without stealing the MacBook desktop or Space.
        mainWindow.allowsBorderlessFullScreenFrame = true
        mainWindow.styleMask = [.borderless]
        mainWindow.hasShadow = false
        mainWindow.isMovable = false
        mainWindow.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.mainMenuWindow)) + 1)
        mainWindow.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        mainWindow.setFrame(visualScreen.frame, display: true)
        mainWindow.orderFront(nil)
        glView.updateDisplayLink(for: visualScreen)

        let console = ensureDJConsoleWindow(on: controlScreen)
        if console.contentView !== hudHostingView {
            hudHostingView.frame = NSRect(origin: .zero, size: console.contentLayoutRect.size)
            console.contentView = hudHostingView
        }
        if !wasInDJMode {
            let consoleFrame = DisplayLayoutEngine.clampedFrame(
                savedDJConsoleFrame,
                within: controlScreen.visibleFrame,
                defaultSize: CGSize(width: 440, height: 760)
            )
            console.setFrame(consoleFrame, display: true)
        } else {
            let clamped = DisplayLayoutEngine.clampedFrame(
                console.frame,
                within: controlScreen.visibleFrame,
                defaultSize: CGSize(width: 440, height: 760)
            )
            if clamped != console.frame {
                console.setFrame(clamped, display: true)
            }
        }
        console.makeKeyAndOrderFront(nil)
    }

    private func exitDJMode(restoringTo primaryScreen: NSScreen?) {
        guard isPresentingDJMode else { return }
        isPresentingDJMode = false

        if let console = djConsoleWindow {
            savedDJConsoleFrame = console.frame
            console.contentView = nil
            console.orderOut(nil)
        }

        applyStandardVisualWindowStyle(mainWindow)
        if let visible = primaryScreen?.visibleFrame {
            let restored = DisplayLayoutEngine.clampedFrame(
                preDJWindowFrame,
                within: visible,
                defaultSize: CGSize(width: 1280, height: 800)
            )
            mainWindow.setFrame(restored, display: true)
        } else if let saved = preDJWindowFrame {
            mainWindow.setFrame(saved, display: true)
        }
        mainWindow.makeKeyAndOrderFront(nil)
        glView.updateDisplayLink(for: mainWindow.screen)

        hudHostingView.frame = NSRect(origin: .zero, size: mainWindow.contentLayoutRect.size)
        hudWindow.contentView = hudHostingView
        setHUDVisible(controller.isHUDVisible)
    }

    private func ensureDJConsoleWindow(on screen: NSScreen) -> NSWindow {
        if let existing = djConsoleWindow {
            return existing
        }
        let initialFrame = DisplayLayoutEngine.clampedFrame(
            savedDJConsoleFrame,
            within: screen.visibleFrame,
            defaultSize: CGSize(width: 440, height: 760)
        )
        let window = NSWindow(
            contentRect: initialFrame,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "Trippy Visualizer — DJ Console"
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .windowBackgroundColor
        window.minSize = NSSize(width: 390, height: 540)
        window.isReleasedWhenClosed = false
        window.delegate = self
        djConsoleWindow = window
        return window
    }

    // MARK: - NSWindowDelegate

    func windowDidResize(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        syncHUDFrame()
    }

    func windowDidMove(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        syncHUDFrame()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        syncHUDFrame()
        glView.updateDisplayLink(for: mainWindow.screen)
    }

    func windowDidEnterFullScreen(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        syncHUDFrame()
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        if let pending = pendingDJResolution {
            pendingDJResolution = nil
            applyDisplayLayout(pending)
        } else {
            syncHUDFrame()
        }
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if sender === djConsoleWindow {
            // Closing the DJ Console exits DJ Mode instead of stranding the borderless audience window.
            controller.setDJMode(false)
            return false
        }
        return true
    }

    func windowWillClose(_ notification: Notification) {
        guard (notification.object as? NSWindow) === mainWindow else { return }
        djConsoleWindow?.orderOut(nil)
        glView?.shutdown()
    }

    // MARK: - Keyboard Shortcuts

    private func setupKeyboardShortcuts() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }

            // Let search field receive text typing normally (except Escape to exit search focus)
            let activeResponder = NSApp.keyWindow?.firstResponder
            if activeResponder is NSTextView {
                if event.keyCode == 53 { // Escape
                    NSApp.keyWindow?.makeFirstResponder(nil)
                    return nil
                }
                return event
            }

            // Ignore Cmd/Ctrl-modified keys so standard menu shortcuts work
            let mods = event.modifierFlags.intersection([.command, .control, .option])
            if !mods.isEmpty { return event }

            switch event.keyCode {
            case 49: // Space
                self.controller.toggleLock()
                return nil
            case 124: // Right Arrow
                self.controller.nextPreset()
                return nil
            case 123: // Left Arrow
                self.controller.previousPreset()
                return nil
            case 48: // Tab
                self.controller.toggleHUD()
                return nil
            default:
                break
            }

            switch event.charactersIgnoringModifiers?.lowercased() {
            case "l":
                self.controller.toggleLock()
                return nil
            case "n":
                self.controller.nextPreset()
                return nil
            case "p":
                self.controller.previousPreset()
                return nil
            case "r":
                self.controller.randomPreset()
                return nil
            case "c":
                self.controller.toggleSettingsPanel()
                return nil
            case "d":
                self.controller.toggleDJMode()
                return nil
            case "o":
                self.controller.cycleOverlay()
                return nil
            case "h":
                self.controller.toggleHUD()
                return nil
            case "f":
                self.toggleMainWindowFullscreen()
                return nil
            case "s":
                self.controller.presetLibrary.toggleFavorite()
                return nil
            default:
                return event
            }
        }
    }

    // MARK: - Native macOS Menu Bar

    private func setupMenus() {
        let mainMenu = NSMenu()

        // App menu
        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Trippy Visualizer", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // Presets menu
        let presetsItem = NSMenuItem()
        let presetsMenu = NSMenu(title: "Presets")
        presetsMenu.addItem(makeItem("Open .milk / .glsl Preset Folder…", #selector(menuOpenFolder), "o"))
        presetsMenu.addItem(makeItem("Reset to Bundled MilkDrop Presets", #selector(menuResetPresets), ""))
        presetsMenu.addItem(.separator())
        presetsMenu.addItem(makeItem("Next Preset", #selector(menuNextPreset), "]"))
        presetsMenu.addItem(makeItem("Previous Preset", #selector(menuPrevPreset), "["))
        presetsMenu.addItem(makeItem("Random Preset", #selector(menuRandomPreset), "r"))
        presetsMenu.addItem(makeItem("Cycle Layer 2 Overlay", #selector(menuCycleOverlay), "k"))
        presetsMenu.addItem(makeItem("Toggle Stay / Auto-Cycle", #selector(menuToggleLock), "l"))
        presetsItem.submenu = presetsMenu
        mainMenu.addItem(presetsItem)

        // View menu
        let viewItem = NSMenuItem()
        let viewMenu = NSMenu(title: "View")
        viewMenu.addItem(makeItem("Show / Hide Settings Panel", #selector(menuToggleSettings), ","))
        viewMenu.addItem(makeItem("Show / Hide Entire HUD", #selector(menuToggleHUD), "h"))
        viewMenu.addItem(.separator())
        viewMenu.addItem(makeItem("DJ Dual-Screen Mode", #selector(menuToggleDJMode), "d"))
        let fsItem = makeItem("Toggle Fullscreen", #selector(menuToggleFullscreen), "f")
        fsItem.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fsItem)
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        NSApp.mainMenu = mainMenu
    }

    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(menuToggleDJMode):
            menuItem.state = controller.isDJModeActive ? .on : .off
            menuItem.title = controller.isDJModeAvailable
                ? "DJ Dual-Screen Mode"
                : "DJ Dual-Screen Mode (Requires 2nd Display)"
            return controller.isDJModeAvailable
        case #selector(menuToggleSettings), #selector(menuToggleHUD), #selector(menuToggleFullscreen):
            return !controller.isDJModeActive
        default:
            return true
        }
    }

    private func makeItem(_ title: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        return item
    }

    @objc private func menuOpenFolder() { controller.choosePresetFolder() }
    @objc private func menuResetPresets() { controller.resetToBundledPresets() }
    @objc private func menuNextPreset() { controller.nextPreset() }
    @objc private func menuPrevPreset() { controller.previousPreset() }
    @objc private func menuRandomPreset() { controller.randomPreset() }
    @objc private func menuCycleOverlay() { controller.cycleOverlay() }
    @objc private func menuToggleLock() { controller.toggleLock() }
    @objc private func menuToggleSettings() { controller.toggleSettingsPanel() }
    @objc private func menuToggleHUD() { controller.toggleHUD() }
    @objc private func menuToggleDJMode() { controller.toggleDJMode() }
    @objc private func menuToggleFullscreen() { toggleMainWindowFullscreen() }
}
