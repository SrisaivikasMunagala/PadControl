import XCTest
@testable import PadControl

final class CentreClassifierTests: XCTestCase {
    func testStationaryQuickTouchIsTap() {
        let points = [
            TouchPoint(x: 0.50, y: 0.50, t: 1.0),
            TouchPoint(x: 0.505, y: 0.502, t: 1.08)
        ]
        XCTAssertEqual(CentreClassifier.classify(points: points), .tap)
    }

    func testLongPathWithEnoughPointsIsStroke() {
        var points: [TouchPoint] = []
        for i in 0..<12 {
            let frac = Double(i) / 11.0
            points.append(TouchPoint(x: 0.30 + frac * 0.40, y: 0.50, t: 1.0 + frac * 0.25))
        }
        XCTAssertEqual(CentreClassifier.classify(points: points), .stroke)
    }

    func testShortSlowMovementIsNeitherTapNorStroke() {
        var points: [TouchPoint] = []
        for i in 0..<6 {
            let frac = Double(i) / 5.0
            points.append(TouchPoint(x: 0.50 + frac * 0.06, y: 0.50, t: 1.0 + frac * 0.50))
        }
        XCTAssertEqual(CentreClassifier.classify(points: points), .none)
    }
}
