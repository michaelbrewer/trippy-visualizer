import CoreGraphics
import Foundation

/// Platform-independent snapshot of a connected display so dual-screen DJ routing can be unit-tested headlessly.
public struct DisplayDescriptor: Equatable, Identifiable, Sendable {
    public let id: UInt32
    public let name: String
    public let frame: CGRect
    public let isPrimary: Bool

    public init(id: UInt32, name: String, frame: CGRect, isPrimary: Bool) {
        self.id = id
        self.name = name
        self.frame = frame
        self.isPrimary = isPrimary
    }
}

public enum DisplayRoutingPlan: Equatable, Sendable {
    case singleScreen(visualScreen: DisplayDescriptor?)
    case dualScreenDJ(visualScreen: DisplayDescriptor, controlScreen: DisplayDescriptor)
}

public struct DisplayLayoutResolution: Equatable, Sendable {
    public let plan: DisplayRoutingPlan
    public let isDJModeAvailable: Bool
    public let externalDisplays: [DisplayDescriptor]
    public let selectedExternalDisplayID: UInt32?
    public let fellBackToSingleScreen: Bool

    public var isDJModeActive: Bool {
        if case .dualScreenDJ = plan { return true }
        return false
    }

    public init(
        plan: DisplayRoutingPlan,
        isDJModeAvailable: Bool,
        externalDisplays: [DisplayDescriptor],
        selectedExternalDisplayID: UInt32?,
        fellBackToSingleScreen: Bool
    ) {
        self.plan = plan
        self.isDJModeAvailable = isDJModeAvailable
        self.externalDisplays = externalDisplays
        self.selectedExternalDisplayID = selectedExternalDisplayID
        self.fellBackToSingleScreen = fellBackToSingleScreen
    }
}

/// Pure display-routing rules for single-screen overlay vs dual-screen DJ mode.
public enum DisplayLayoutEngine {
    public static func isDJModeAvailable(displays: [DisplayDescriptor]) -> Bool {
        guard let control = primaryDisplay(in: displays) else { return false }
        return displays.contains { $0.id != control.id }
    }

    public static func resolve(
        displays: [DisplayDescriptor],
        djModeRequested: Bool,
        preferredExternalDisplayID: UInt32?
    ) -> DisplayLayoutResolution {
        guard let controlScreen = primaryDisplay(in: displays) else {
            return DisplayLayoutResolution(
                plan: .singleScreen(visualScreen: nil),
                isDJModeAvailable: false,
                externalDisplays: [],
                selectedExternalDisplayID: nil,
                fellBackToSingleScreen: djModeRequested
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

        if djModeRequested, let visualScreen = chosenExternal {
            return DisplayLayoutResolution(
                plan: .dualScreenDJ(visualScreen: visualScreen, controlScreen: controlScreen),
                isDJModeAvailable: true,
                externalDisplays: externals,
                selectedExternalDisplayID: visualScreen.id,
                fellBackToSingleScreen: false
            )
        }

        return DisplayLayoutResolution(
            plan: .singleScreen(visualScreen: controlScreen),
            isDJModeAvailable: available,
            externalDisplays: externals,
            selectedExternalDisplayID: chosenExternal?.id,
            fellBackToSingleScreen: djModeRequested && !available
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
            if visibleEnough {
                let width = min(saved.width, visibleBounds.width)
                let height = min(saved.height, visibleBounds.height)
                let x = min(max(saved.origin.x, visibleBounds.minX), visibleBounds.maxX - width)
                let y = min(max(saved.origin.y, visibleBounds.minY), visibleBounds.maxY - height)
                return CGRect(x: x, y: y, width: width, height: height)
            }

            let width = min(saved.width, visibleBounds.width)
            let height = min(saved.height, visibleBounds.height)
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
