import CoreGraphics
import Foundation

// shortcut: lives in AudioDSP so `swift test` can exercise pure display routing without launching AppKit;
// move into a dedicated shared Core target when a second non-DSP engine is added.

/// Platform-independent snapshot of a connected display so dual-screen routing can be unit-tested headlessly.
public struct DisplayDescriptor: Equatable, Identifiable, Sendable {
    public let id: CGDirectDisplayID
    public let name: String
    public let isPrimary: Bool

    public init(id: CGDirectDisplayID, name: String, isPrimary: Bool) {
        self.id = id
        self.name = name
        self.isPrimary = isPrimary
    }
}

public enum DisplayRoutingPlan: Equatable, Sendable {
    case singleScreen(visualScreen: DisplayDescriptor?)
    case dualScreen(visualScreen: DisplayDescriptor, controlScreen: DisplayDescriptor)
}

public struct DisplayLayoutResolution: Equatable, Sendable {
    public let plan: DisplayRoutingPlan
    public let isDualScreenAvailable: Bool
    public let externalDisplays: [DisplayDescriptor]
    public let selectedExternalDisplayID: CGDirectDisplayID?
    public let fellBackToSingleScreen: Bool

    public var isDualScreenActive: Bool {
        if case .dualScreen = plan { return true }
        return false
    }

    public init(
        plan: DisplayRoutingPlan,
        isDualScreenAvailable: Bool,
        externalDisplays: [DisplayDescriptor],
        selectedExternalDisplayID: CGDirectDisplayID?,
        fellBackToSingleScreen: Bool
    ) {
        self.plan = plan
        self.isDualScreenAvailable = isDualScreenAvailable
        self.externalDisplays = externalDisplays
        self.selectedExternalDisplayID = selectedExternalDisplayID
        self.fellBackToSingleScreen = fellBackToSingleScreen
    }
}

/// Fullscreen system-chrome policy shared between `TrippyVisualizerApp` and tests.
/// AppKit requires `.hideMenuBar` to be paired with `.hideDock` (never `.autoHideDock`), and on notched
/// macOS displays `.autoHideMenuBar` leaves `NSToolbarFullScreenWindow` pinned at alpha 1.0 over visuals.
public struct FullScreenChromePolicy: Equatable, Sendable {
    public let fullScreen: Bool
    public let hideDock: Bool
    public let hideMenuBar: Bool
    public let autoHideMenuBar: Bool

    public var isValidAppKitCombination: Bool {
        if hideMenuBar && !hideDock { return false }
        if hideMenuBar && autoHideMenuBar { return false }
        return fullScreen
    }

    public init(fullScreen: Bool, hideDock: Bool, hideMenuBar: Bool, autoHideMenuBar: Bool) {
        self.fullScreen = fullScreen
        self.hideDock = hideDock
        self.hideMenuBar = hideMenuBar
        self.autoHideMenuBar = autoHideMenuBar
    }
}

/// Pure display-routing rules for single-screen overlay vs Dual-Screen Mode (external visuals + private controls).
public enum DisplayLayoutEngine {
    public static let singleScreenFullScreenPolicy = FullScreenChromePolicy(
        fullScreen: true,
        hideDock: true,
        hideMenuBar: true,
        autoHideMenuBar: false
    )

    public static func shouldExitFullScreenOnEscape(isFullScreen: Bool, isEditingText: Bool) -> Bool {
        isFullScreen && !isEditingText
    }
    public static func resolve(
        displays: [DisplayDescriptor],
        dualScreenRequested: Bool,
        preferredExternalDisplayID: CGDirectDisplayID?
    ) -> DisplayLayoutResolution {
        guard let controlScreen = primaryDisplay(in: displays) else {
            return DisplayLayoutResolution(
                plan: .singleScreen(visualScreen: nil),
                isDualScreenAvailable: false,
                externalDisplays: [],
                selectedExternalDisplayID: nil,
                fellBackToSingleScreen: dualScreenRequested
            )
        }

        let externals = displays.filter { $0.id != controlScreen.id }
        let available = !externals.isEmpty
        let chosenExternal: DisplayDescriptor? = {
            if let preferredID = preferredExternalDisplayID,
               let match = externals.first(where: { $0.id == preferredID }) {
                return match
            }
            return externals.first
        }()

        if dualScreenRequested, let visualScreen = chosenExternal {
            return DisplayLayoutResolution(
                plan: .dualScreen(visualScreen: visualScreen, controlScreen: controlScreen),
                isDualScreenAvailable: true,
                externalDisplays: externals,
                selectedExternalDisplayID: visualScreen.id,
                fellBackToSingleScreen: false
            )
        }

        return DisplayLayoutResolution(
            plan: .singleScreen(visualScreen: controlScreen),
            isDualScreenAvailable: available,
            externalDisplays: externals,
            selectedExternalDisplayID: chosenExternal?.id,
            fellBackToSingleScreen: dualScreenRequested && !available
        )
    }

    /// Returns a visible frame inside `visibleBounds` so unplugging an external display never strands a window off-screen.
    public static func clampedFrame(
        _ savedFrame: CGRect?,
        within visibleBounds: CGRect,
        defaultSize: CGSize = CGSize(width: 1280, height: 800)
    ) -> CGRect {
        let clampedDefault = CGSize(
            width: min(defaultSize.width, visibleBounds.width),
            height: min(defaultSize.height, visibleBounds.height)
        )

        if let saved = savedFrame, saved.width > 0, saved.height > 0 {
            let intersection = saved.intersection(visibleBounds)
            let visibleEnough = !intersection.isNull
                && intersection.width >= min(200, saved.width * 0.5)
                && intersection.height >= min(150, saved.height * 0.5)
            let width = min(saved.width, visibleBounds.width)
            let height = min(saved.height, visibleBounds.height)
            if visibleEnough {
                let x = min(max(saved.origin.x, visibleBounds.minX), visibleBounds.maxX - width)
                let y = min(max(saved.origin.y, visibleBounds.minY), visibleBounds.maxY - height)
                return CGRect(x: x, y: y, width: width, height: height)
            }
            return CGRect(
                x: visibleBounds.midX - width / 2,
                y: visibleBounds.midY - height / 2,
                width: width,
                height: height
            )
        }

        return CGRect(
            x: visibleBounds.midX - clampedDefault.width / 2,
            y: visibleBounds.midY - clampedDefault.height / 2,
            width: clampedDefault.width,
            height: clampedDefault.height
        )
    }

    private static func primaryDisplay(in displays: [DisplayDescriptor]) -> DisplayDescriptor? {
        displays.first(where: { $0.isPrimary }) ?? displays.first
    }
}
