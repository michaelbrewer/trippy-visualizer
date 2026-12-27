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
}
