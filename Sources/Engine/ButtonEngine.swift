import Foundation

struct ButtonSegment: Equatable, Sendable {
    let index: Int
    let minX: Double
    let maxX: Double
    let config: ButtonConfig
}

struct ButtonEngine: Sendable {
    static let maxTapDuration: TimeInterval = 0.400
    static let maxTapMovement: Double = 0.03

    let segments: [ButtonSegment]

    init(buttons: [ButtonConfig]) {
        guard !buttons.isEmpty else {
            self.segments = []
            return
        }

        let fractions: [Double]
        if buttons.count <= 3, buttons.allSatisfy({ $0.widthFraction != nil }) {
            let raw = buttons.map { max(0.0, $0.widthFraction ?? 0.0) }
            let sum = raw.reduce(0, +)
            if sum > 0 {
                fractions = raw.map { $0 / sum }
            } else {
                fractions = Array(repeating: 1.0 / Double(buttons.count), count: buttons.count)
            }
        } else {
            fractions = Array(repeating: 1.0 / Double(buttons.count), count: buttons.count)
        }

        var built: [ButtonSegment] = []
        built.reserveCapacity(buttons.count)
        var cursor = 0.0
        for (idx, button) in buttons.enumerated() {
            let width = fractions[idx]
            let end = (idx == buttons.count - 1) ? 1.0 : (cursor + width)
            built.append(ButtonSegment(index: idx, minX: cursor, maxX: end, config: button))
            cursor = end
        }
        self.segments = built
    }

    func segmentIndex(atX x: Double) -> Int? {
        guard !segments.isEmpty else { return nil }
        let clampedX = min(1.0, max(0.0, x))
        for seg in segments {
            if clampedX >= seg.minX && (clampedX < seg.maxX || seg.index == segments.count - 1) {
                return seg.index
            }
        }
        return segments.last?.index
    }

    func shouldTriggerTap(session: TouchSession) -> Int? {
        guard let startIndex = segmentIndex(atX: session.startPoint.x),
              let endIndex = segmentIndex(atX: session.currentPoint.x),
              startIndex == endIndex else {
            return nil
        }

        let duration = session.currentPoint.t - session.startPoint.t
        guard duration >= 0, duration < Self.maxTapDuration else {
            return nil
        }

        let movement = totalMovement(points: session.points)
        guard movement < Self.maxTapMovement else {
            return nil
        }

        return endIndex
    }

    private func totalMovement(points: [TouchPoint]) -> Double {
        guard let first = points.first else { return 0 }
        var maxDist = 0.0
        for pt in points {
            let dx = pt.x - first.x
            let dy = pt.y - first.y
            let dist = hypot(dx, dy)
            if dist > maxDist {
                maxDist = dist
            }
        }
        return maxDist
    }
}
