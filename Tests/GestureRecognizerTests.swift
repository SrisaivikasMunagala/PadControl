import XCTest
@testable import PadControl

final class GestureRecognizerTests: XCTestCase {
    private func circleStroke(radius: Double = 0.25, centerX: Double = 0.5, centerY: Double = 0.5, startAngle: Double = 0, sweep: Double = 2 * .pi, count: Int = 36) -> [StrokePoint] {
        (0..<count).map { i in
            let frac = Double(i) / Double(count - 1)
            let angle = startAngle + frac * sweep
            return StrokePoint(
                x: centerX + radius * cos(angle),
                y: centerY + radius * sin(angle),
                t: frac * 0.4
            )
        }
    }

    private func zStroke(scale: Double = 1.0, rotation: Double = 0.0) -> [StrokePoint] {
        let base: [(Double, Double)] = [
            (0.25, 0.75), (0.50, 0.75), (0.75, 0.75),
            (0.58, 0.58), (0.42, 0.42), (0.25, 0.25),
            (0.50, 0.25), (0.75, 0.25)
        ]
        var dense: [StrokePoint] = []
        for i in 0..<(base.count - 1) {
            for s in 0..<4 {
                let f = Double(s) / 4.0
                let x = (base[i].0 + f * (base[i + 1].0 - base[i].0) - 0.5) * scale
                let y = (base[i].1 + f * (base[i + 1].1 - base[i].1) - 0.5) * scale
                let rx = x * cos(rotation) - y * sin(rotation) + 0.5
                let ry = x * sin(rotation) + y * cos(rotation) + 0.5
                dense.append(StrokePoint(x: rx, y: ry, t: Double(dense.count) * 0.015))
            }
        }
        return dense
    }

    private func tickStroke(scale: Double = 1.0, rotation: Double = 0.0) -> [StrokePoint] {
        let base: [(Double, Double)] = [
            (0.25, 0.45), (0.33, 0.35), (0.42, 0.25),
            (0.55, 0.45), (0.68, 0.65), (0.80, 0.82)
        ]
        var dense: [StrokePoint] = []
        for i in 0..<(base.count - 1) {
            for s in 0..<5 {
                let f = Double(s) / 5.0
                let x = (base[i].0 + f * (base[i + 1].0 - base[i].0) - 0.5) * scale
                let y = (base[i].1 + f * (base[i + 1].1 - base[i].1) - 0.5) * scale
                let rx = x * cos(rotation) - y * sin(rotation) + 0.5
                let ry = x * sin(rotation) + y * cos(rotation) + 0.5
                dense.append(StrokePoint(x: rx, y: ry, t: Double(dense.count) * 0.015))
            }
        }
        return dense
    }

    private func lineStroke(reversed: Bool = false) -> [StrokePoint] {
        (0..<20).map { i in
            let f = Double(i) / 19.0
            let x = reversed ? (0.8 - f * 0.6) : (0.2 + f * 0.6)
            return StrokePoint(x: x, y: 0.5, t: f * 0.2)
        }
    }

    private func templates() -> [GestureBinding] {
        [
            GestureBinding(name: "Circle", samples: [circleStroke()], action: .missionControl),
            GestureBinding(name: "Z", samples: [zStroke()], action: .undo),
            GestureBinding(name: "Tick", samples: [tickStroke()], action: .spotlight),
            GestureBinding(name: "Line", samples: [lineStroke()], action: .nextTrack)
        ]
    }

    func testRecognizesShapesAtVaryingScaleAndRotation() {
        let bindings = templates()

        let smallCircle = circleStroke(radius: 0.14, startAngle: 0.2)
        XCTAssertEqual(GestureRecognizer.recognize(candidate: smallCircle, templates: bindings)?.binding.name, "Circle")

        let largeCircle = circleStroke(radius: 0.35, startAngle: -0.25)
        XCTAssertEqual(GestureRecognizer.recognize(candidate: largeCircle, templates: bindings)?.binding.name, "Circle")

        let scaledZ = zStroke(scale: 1.4, rotation: 20.0 * .pi / 180.0)
        XCTAssertEqual(GestureRecognizer.recognize(candidate: scaledZ, templates: bindings)?.binding.name, "Z")

        let smallTick = tickStroke(scale: 0.7, rotation: -18.0 * .pi / 180.0)
        XCTAssertEqual(GestureRecognizer.recognize(candidate: smallTick, templates: bindings)?.binding.name, "Tick")
    }

    func testRejectsNearMissAndEmptyStrokes() {
        let bindings = templates()

        // Open 250-degree circle should not match Circle (or Z/Line)
        let openCircle = circleStroke(radius: 0.25, sweep: .pi * 1.4)
        let circleOnly = [bindings[0], bindings[1], bindings[3]]
        XCTAssertNil(GestureRecognizer.recognize(candidate: openCircle, templates: circleOnly))

        // Multi-peak scribble should not match any trained shape
        let scribble = (0..<24).map { i in
            let f = Double(i) / 23.0
            let y = 0.5 + 0.25 * sin(f * 5.0 * .pi)
            return StrokePoint(x: 0.15 + f * 0.70, y: y, t: f * 0.4)
        }
        XCTAssertNil(GestureRecognizer.recognize(candidate: scribble, templates: bindings))

        // Empty and 2-point strokes rejected
        XCTAssertNil(GestureRecognizer.recognize(candidate: [], templates: bindings))
        XCTAssertNil(GestureRecognizer.recognize(candidate: [
            StrokePoint(x: 0.1, y: 0.1, t: 0),
            StrokePoint(x: 0.2, y: 0.2, t: 0.1)
        ], templates: bindings))
    }
}
