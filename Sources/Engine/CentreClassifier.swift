import Foundation

enum CentreOutcome: Equatable, Sendable {
    case tap
    case stroke
    case none
}

enum CentreClassifier {
    static let maxTapDuration: TimeInterval = 0.400
    static let maxTapPathLength: Double = 0.03

    static let minStrokeDuration: TimeInterval = 0.100
    static let minStrokePathLength: Double = 0.15
    static let minStrokePointCount: Int = 8

    static func pathLength(of points: [TouchPoint]) -> Double {
        guard points.count >= 2 else { return 0 }
        var total = 0.0
        for i in 1..<points.count {
            let dx = points[i].x - points[i - 1].x
            let dy = points[i].y - points[i - 1].y
            total += hypot(dx, dy)
        }
        return total
    }

    static func classify(points: [TouchPoint]) -> CentreOutcome {
        guard let first = points.first, let last = points.last else {
            return .none
        }
        let duration = max(0, last.t - first.t)
        let length = pathLength(of: points)

        if points.count >= minStrokePointCount,
           duration >= minStrokeDuration,
           length >= minStrokePathLength {
            return .stroke
        }

        if duration < maxTapDuration && length < maxTapPathLength {
            return .tap
        }

        return .none
    }
}
