import XCTest
@testable import PadControl

final class ButtonEngineTests: XCTestCase {
    private let threeButtons = [
        ButtonConfig(action: .previousTrack, label: "Prev", systemImage: "backward.fill"),
        ButtonConfig(action: .playPause, label: "Play", systemImage: "playpause.fill"),
        ButtonConfig(action: .nextTrack, label: "Next", systemImage: "forward.fill")
    ]

    func testEqualSegmentation() {
        let engine = ButtonEngine(buttons: threeButtons)
        XCTAssertEqual(engine.segmentIndex(atX: 0.10), 0)
        XCTAssertEqual(engine.segmentIndex(atX: 0.50), 1)
        XCTAssertEqual(engine.segmentIndex(atX: 0.90), 2)
    }

    func testNormalizedCustomWidthsWhenThreeOrFewer() {
        let custom = [
            ButtonConfig(action: .previousTrack, label: "A", systemImage: "1.circle", widthFraction: 1.0),
            ButtonConfig(action: .nextTrack, label: "B", systemImage: "2.circle", widthFraction: 3.0)
        ]
        let engine = ButtonEngine(buttons: custom)
        XCTAssertEqual(engine.segmentIndex(atX: 0.20), 0)
        XCTAssertEqual(engine.segmentIndex(atX: 0.30), 1)
    }

    func testTapWithinThresholdTriggers() {
        let engine = ButtonEngine(buttons: threeButtons)
        let p0 = TouchPoint(x: 0.50, y: 0.92, t: 10.0)
        let p1 = TouchPoint(x: 0.51, y: 0.92, t: 10.12)
        let session = TouchSession(
            id: 1,
            deviceID: 1,
            points: [p0, p1],
            startPoint: p0,
            currentPoint: p1,
            zone: .buttons,
            state: .buttonCandidate
        )
        XCTAssertEqual(engine.shouldTriggerTap(session: session), 1)
    }

    func testSlideAcrossTopDoesNotTriggerTap() {
        let engine = ButtonEngine(buttons: threeButtons)
        let p0 = TouchPoint(x: 0.10, y: 0.92, t: 10.0)
        let p1 = TouchPoint(x: 0.50, y: 0.92, t: 10.15)
        let session = TouchSession(
            id: 1,
            deviceID: 1,
            points: [p0, p1],
            startPoint: p0,
            currentPoint: p1,
            zone: .buttons,
            state: .buttonCandidate
        )
        XCTAssertNil(engine.shouldTriggerTap(session: session))
    }

    func testLongHoldDoesNotTriggerTap() {
        let engine = ButtonEngine(buttons: threeButtons)
        let p0 = TouchPoint(x: 0.50, y: 0.92, t: 10.0)
        let p1 = TouchPoint(x: 0.50, y: 0.92, t: 10.50)
        let session = TouchSession(
            id: 1,
            deviceID: 1,
            points: [p0, p1],
            startPoint: p0,
            currentPoint: p1,
            zone: .buttons,
            state: .buttonCandidate
        )
        XCTAssertNil(engine.shouldTriggerTap(session: session))
    }
}
