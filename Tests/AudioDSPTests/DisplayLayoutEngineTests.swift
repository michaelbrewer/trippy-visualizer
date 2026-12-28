import AppKit
import CoreGraphics
import XCTest
@testable import AudioDSP

final class DisplayLayoutEngineTests: XCTestCase {
    private let laptop = DisplayDescriptor(
        id: 1,
        name: "Built-in Retina Display",
        isPrimary: true
    )
    private let projector = DisplayDescriptor(
        id: 2,
        name: "Epson Projector",
        isPrimary: false
    )
    private let sideTV = DisplayDescriptor(
        id: 3,
        name: "LG OLED TV",
        isPrimary: false
    )

    func testSingleScreenDisablesDualScreenMode() {
        let resolution = DisplayLayoutEngine.resolve(
            displays: [laptop],
            dualScreenRequested: false,
            preferredExternalDisplayID: nil
        )

        XCTAssertFalse(resolution.isDualScreenAvailable)
        XCTAssertFalse(resolution.isDualScreenActive)
        XCTAssertFalse(resolution.fellBackToSingleScreen)
        XCTAssertTrue(resolution.externalDisplays.isEmpty)
        XCTAssertNil(resolution.selectedExternalDisplayID)
        XCTAssertEqual(resolution.plan, .singleScreen(visualScreen: laptop))
    }

    func testTwoScreensRoutesVisualsToExternalAndControlsToPrimary() {
        let idle = DisplayLayoutEngine.resolve(
            displays: [laptop, projector],
            dualScreenRequested: false,
            preferredExternalDisplayID: nil
        )
        XCTAssertTrue(idle.isDualScreenAvailable)
        XCTAssertFalse(idle.isDualScreenActive)
        XCTAssertEqual(idle.selectedExternalDisplayID, projector.id)
        XCTAssertEqual(idle.plan, .singleScreen(visualScreen: laptop))

        let active = DisplayLayoutEngine.resolve(
            displays: [laptop, projector],
            dualScreenRequested: true,
            preferredExternalDisplayID: nil
        )
        XCTAssertTrue(active.isDualScreenAvailable)
        XCTAssertTrue(active.isDualScreenActive)
        XCTAssertFalse(active.fellBackToSingleScreen)
        XCTAssertEqual(active.externalDisplays, [projector])
        XCTAssertEqual(active.plan, .dualScreen(visualScreen: projector, controlScreen: laptop))
    }

    func testThreeScreensHonorsPreferredExternalAndFallsBackIfPreferredUnplugs() {
        let chosenTV = DisplayLayoutEngine.resolve(
            displays: [laptop, projector, sideTV],
            dualScreenRequested: true,
            preferredExternalDisplayID: sideTV.id
        )
        XCTAssertTrue(chosenTV.isDualScreenActive)
        XCTAssertEqual(chosenTV.externalDisplays, [projector, sideTV])
        XCTAssertEqual(chosenTV.selectedExternalDisplayID, sideTV.id)
        XCTAssertEqual(chosenTV.plan, .dualScreen(visualScreen: sideTV, controlScreen: laptop))

        // If preferred TV disconnects while projector remains attached, stay in Dual-Screen Mode on projector
        let switchedToProjector = DisplayLayoutEngine.resolve(
            displays: [laptop, projector],
            dualScreenRequested: true,
            preferredExternalDisplayID: sideTV.id
        )
        XCTAssertTrue(switchedToProjector.isDualScreenActive)
        XCTAssertFalse(switchedToProjector.fellBackToSingleScreen)
        XCTAssertEqual(switchedToProjector.selectedExternalDisplayID, projector.id)
        XCTAssertEqual(switchedToProjector.plan, .dualScreen(visualScreen: projector, controlScreen: laptop))
    }

    func testUnpluggingLastExternalDisplayFallsBackToSingleScreenSafely() {
        let fallback = DisplayLayoutEngine.resolve(
            displays: [laptop],
            dualScreenRequested: true,
            preferredExternalDisplayID: projector.id
        )
        XCTAssertFalse(fallback.isDualScreenAvailable)
        XCTAssertFalse(fallback.isDualScreenActive)
        XCTAssertTrue(fallback.fellBackToSingleScreen)
        XCTAssertNil(fallback.selectedExternalDisplayID)
        XCTAssertEqual(fallback.plan, .singleScreen(visualScreen: laptop))

        // A frame previously parked on the unplugged external projector is recentered onto the laptop screen
        let visibleLaptop = CGRect(x: 0, y: 40, width: 1512, height: 910)
        let strandedFrame = CGRect(x: 1600, y: 100, width: 1280, height: 800)
        let restored = DisplayLayoutEngine.clampedFrame(strandedFrame, within: visibleLaptop)

        XCTAssertTrue(visibleLaptop.contains(restored), "Restored frame must stay fully inside the visible primary display")
        XCTAssertEqual(restored.size, CGSize(width: 1280, height: 800))

        // A frame already on the primary display keeps its exact position
        let onScreen = CGRect(x: 80, y: 80, width: 1000, height: 700)
        XCTAssertEqual(DisplayLayoutEngine.clampedFrame(onScreen, within: visibleLaptop), onScreen)
    }

    func testFullScreenChromePolicyHidesMenuBarAndTitlebarWithoutInvalidAppKitFlags() throws {
        let policy = DisplayLayoutEngine.singleScreenFullScreenPolicy
        XCTAssertTrue(policy.isValidAppKitCombination)
        XCTAssertTrue(policy.fullScreen)
        XCTAssertTrue(policy.hideDock)
        XCTAssertTrue(policy.hideMenuBar, "Must hide menu bar so macOS does not pin NSToolbarFullScreenWindow over visuals")
        XCTAssertFalse(policy.autoHideMenuBar)

        XCTAssertTrue(DisplayLayoutEngine.shouldExitFullScreenOnEscape(isFullScreen: true, isEditingText: false))
        XCTAssertFalse(DisplayLayoutEngine.shouldExitFullScreenOnEscape(isFullScreen: true, isEditingText: true))
        XCTAssertFalse(DisplayLayoutEngine.shouldExitFullScreenOnEscape(isFullScreen: false, isEditingText: false))

        // Verify TrippyVisualizerApp.swift wires the delegate hook, separator suppression, and Escape exit
        let repoRoot = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        let appSource = try String(
            contentsOf: repoRoot.appendingPathComponent("Sources/TrippyVisualizer/TrippyVisualizerApp.swift"),
            encoding: .utf8
        )
        XCTAssertTrue(
            appSource.contains("willUseFullScreenPresentationOptions") && appSource.contains("singleScreenFullScreenPolicy"),
            "TrippyVisualizerApp must implement willUseFullScreenPresentationOptions using DisplayLayoutEngine.singleScreenFullScreenPolicy"
        )
        XCTAssertTrue(
            appSource.contains("titlebarSeparatorStyle = .none"),
            "TrippyVisualizerApp must suppress the titlebar separator hairline"
        )
        XCTAssertTrue(
            appSource.contains("shouldExitFullScreenOnEscape"),
            "TrippyVisualizerApp must allow exiting hidden-menubar fullscreen with Escape"
        )
    }

    @MainActor
    func testLiveFullScreenHidesToolbarWindow() throws {
        guard ProcessInfo.processInfo.environment["RUN_LIVE_FULLSCREEN_TEST"] == "1" else {
            throw XCTSkip("Set RUN_LIVE_FULLSCREEN_TEST=1 to run interactive macOS Spaces fullscreen verification")
        }

        let policy = DisplayLayoutEngine.singleScreenFullScreenPolicy
        var opts: NSApplication.PresentationOptions = []
        if policy.fullScreen { opts.insert(.fullScreen) }
        if policy.hideDock { opts.insert(.hideDock) }
        if policy.hideMenuBar { opts.insert(.hideMenuBar) }
        if policy.autoHideMenuBar { opts.insert(.autoHideMenuBar) }

        final class ProbeDelegate: NSObject, NSWindowDelegate {
            let options: NSApplication.PresentationOptions
            var entered = false
            var exited = false
            var toolbarAlpha: CGFloat = -1

            init(options: NSApplication.PresentationOptions) { self.options = options }

            func window(
                _ window: NSWindow,
                willUseFullScreenPresentationOptions proposedOptions: NSApplication.PresentationOptions
            ) -> NSApplication.PresentationOptions {
                options
            }

            func windowDidEnterFullScreen(_ notification: Notification) {
                entered = true
            }

            func windowDidExitFullScreen(_ notification: Notification) {
                exited = true
            }
        }

        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        app.finishLaunching()

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.collectionBehavior = [.fullScreenPrimary]
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = .black

        func pumpAppKitEvents(until deadline: Date, stopWhen condition: () -> Bool = { false }) {
            while !condition() && Date() < deadline {
                if let event = app.nextEvent(matching: .any, until: Date().addingTimeInterval(0.05), inMode: .default, dequeue: true) {
                    app.sendEvent(event)
                }
                app.updateWindows()
            }
        }

        let delegate = ProbeDelegate(options: opts)
        window.delegate = delegate
        window.center()
        window.makeKeyAndOrderFront(nil)
        app.activate(ignoringOtherApps: true)
        pumpAppKitEvents(until: Date().addingTimeInterval(0.3))

        window.toggleFullScreen(nil)
        pumpAppKitEvents(until: Date().addingTimeInterval(5.0)) { delegate.entered }
        XCTAssertTrue(delegate.entered, "Window failed to enter native fullscreen")

        pumpAppKitEvents(until: Date().addingTimeInterval(0.8))
        let tbWindow = app.windows.first { String(describing: type(of: $0)).contains("ToolbarFullScreen") }
        let tbAlpha = tbWindow?.alphaValue ?? 0.0

        window.toggleFullScreen(nil)
        pumpAppKitEvents(until: Date().addingTimeInterval(5.0)) { delegate.exited }
        window.orderOut(nil)

        XCTAssertTrue(delegate.exited, "Window failed to exit native fullscreen")
        XCTAssertEqual(tbAlpha, 0.0, accuracy: 0.01, "NSToolbarFullScreenWindow stayed visible (alpha=\(tbAlpha)) in fullscreen")
    }
}
