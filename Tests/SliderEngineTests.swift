import XCTest
@testable import PadControl

final class SliderEngineTests: XCTestCase {
    func testContinuousRelativeMappingAndClamping() {
        var engine = SliderEngine(mode: .continuous, startY: 0.2, initialValue: 0.5)

        // Move up by half of travel span (0.35) -> +0.5 -> 1.0
        let up = engine.update(y: 0.55)
        XCTAssertEqual(up.count, 1)
        if case .continuousValue(let val) = up[0] {
            XCTAssertEqual(val, 1.0, accuracy: 0.0001)
        } else {
            XCTFail("Expected continuousValue")
        }

        // Move further up -> clamped at 1.0
        let clampedHigh = engine.update(y: 0.90)
        if case .continuousValue(let val) = clampedHigh[0] {
            XCTAssertEqual(val, 1.0, accuracy: 0.0001)
        } else {
            XCTFail("Expected continuousValue")
        }

        // Move down by full travel span (0.70) -> 0.0
        let down = engine.update(y: 0.20)
        if case .continuousValue(let val) = down[0] {
            XCTAssertEqual(val, 0.0, accuracy: 0.0001)
        } else {
            XCTFail("Expected continuousValue")
        }

        // Move further down -> clamped at 0.0
        let clampedLow = engine.update(y: 0.0)
        if case .continuousValue(let val) = clampedLow[0] {
            XCTAssertEqual(val, 0.0, accuracy: 0.0001)
        } else {
            XCTFail("Expected continuousValue")
        }
    }

    func testDiscreteDetentNoFireBelowThreshold() {
        var engine = SliderEngine(mode: .discrete, startY: 0.5, detentDistance: 0.09)
        XCTAssertTrue(engine.update(y: 0.55).isEmpty)
        XCTAssertTrue(engine.update(y: 0.58).isEmpty)
    }

    func testDiscreteDetentFiresOncePerThresholdCrossing() {
        var engine = SliderEngine(mode: .discrete, startY: 0.2, detentDistance: 0.09)

        // +0.10 crosses 0.09 once, leaving +0.01 in accumulator
        let first = engine.update(y: 0.30)
        XCTAssertEqual(first, [.detentStep(1)])

        // +0.18 more -> total +0.19 -> fires twice
        let second = engine.update(y: 0.48)
        XCTAssertEqual(second, [.detentStep(1), .detentStep(1)])
    }

    func testDiscreteDetentDirectionChangeMidTravel() {
        var engine = SliderEngine(mode: .discrete, startY: 0.5, detentDistance: 0.09)

        // Move up 0.05 (below threshold)
        XCTAssertTrue(engine.update(y: 0.55).isEmpty)

        // Reverse down by 0.15 -> net accumulator = 0.05 - 0.15 = -0.10 -> fires -1 once
        let reversed = engine.update(y: 0.40)
        XCTAssertEqual(reversed, [.detentStep(-1)])
    }
}
