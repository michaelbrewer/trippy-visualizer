import AppKit
import SwiftUI

/// Transparent borderless child window that hosts the SwiftUI vibrancy HUD directly over the OpenGL canvas.
/// Transparent regions automatically pass clicks through on macOS; interactive HUD controls remain clickable.
private final class HUDOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
@main
final class TrippyVisualizerApp: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private var mainWindow: NSWindow!
    private var hudWindow: HUDOverlayWindow!
    private var glView: ProjectMOpenGLView!
    private let controller = VisualizerController()
    private var keyMonitor: Any?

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

        controller.start()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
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
        mainWindow = NSWindow(
            contentRect: initialRect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        mainWindow.title = "Trippy Visualizer"
        mainWindow.titleVisibility = .hidden
        mainWindow.titlebarAppearsTransparent = true
        mainWindow.backgroundColor = .black
        mainWindow.appearance = NSAppearance(named: .darkAqua)
        mainWindow.collectionBehavior = [.fullScreenPrimary]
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
        let hostingView = NSHostingView(rootView: hudView)
        hostingView.frame = NSRect(origin: .zero, size: overlayFrame.size)
        hostingView.autoresizingMask = [.width, .height]
        hudWindow.contentView = hostingView

        controller.onHUDVisibilityChanged = { [weak self] visible in
            self?.setHUDVisible(visible)
        }
        controller.onToggleFullscreen = { [weak self] in
            self?.mainWindow.toggleFullScreen(nil)
        }

        mainWindow.makeKeyAndOrderFront(nil)
        mainWindow.addChildWindow(hudWindow, ordered: .above)
        syncHUDFrame()
    }

    private func setHUDVisible(_ visible: Bool) {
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
        guard let mainWindow, let hudWindow else { return }
        let layoutRect = mainWindow.contentLayoutRect
        let screenRect = mainWindow.convertToScreen(layoutRect)
        hudWindow.setFrame(screenRect, display: true)
    }

    // MARK: - NSWindowDelegate

    func windowDidResize(_ notification: Notification) {
        syncHUDFrame()
    }

    func windowDidMove(_ notification: Notification) {
        syncHUDFrame()
    }

    func windowDidChangeScreen(_ notification: Notification) {
        syncHUDFrame()
    }

    func windowDidEnterFullScreen(_ notification: Notification) {
        syncHUDFrame()
    }

    func windowDidExitFullScreen(_ notification: Notification) {
        syncHUDFrame()
    }

    func windowWillClose(_ notification: Notification) {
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
            case "o":
                self.controller.cycleOverlay()
                return nil
            case "h":
                self.controller.toggleHUD()
                return nil
            case "f":
                self.mainWindow.toggleFullScreen(nil)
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
        let fsItem = makeItem("Toggle Fullscreen", #selector(menuToggleFullscreen), "f")
        fsItem.keyEquivalentModifierMask = [.command, .control]
        viewMenu.addItem(fsItem)
        viewItem.submenu = viewMenu
        mainMenu.addItem(viewItem)

        NSApp.mainMenu = mainMenu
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
    @objc private func menuToggleFullscreen() { mainWindow.toggleFullScreen(nil) }
}
