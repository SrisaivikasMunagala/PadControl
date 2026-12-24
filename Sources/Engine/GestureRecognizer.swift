import Foundation

struct GestureMatch: Equatable, Sendable {
    let binding: GestureBinding
    let score: Double
}

struct GestureRecognizer: Sendable {
    static let numPoints: Int = 64
    static let squareSize: Double = 250.0
    static let defaultAcceptanceScore: Double = 0.80
    static let defaultMinMargin: Double = 0.05
    static let angleRange: Double = 45.0 * .pi / 180.0
    static let anglePrecision: Double = 2.0 * .pi / 180.0
    static let phi: Double = 0.5 * (-1.0 + sqrt(5.0))

    struct Point2D: Equatable, Sendable {
        var x: Double
        var y: Double
    }

    static func recognize(
        candidate: [StrokePoint],
        templates: [GestureBinding],
        acceptanceScore: Double = defaultAcceptanceScore,
        minMargin: Double = defaultMinMargin
    ) -> GestureMatch? {
        guard candidate.count >= 4, !templates.isEmpty else { return nil }

        let candidatePts = normalize(candidate.map { Point2D(x: $0.x, y: $0.y) })
        let halfDiagonal = 0.5 * sqrt(squareSize * squareSize + squareSize * squareSize)

        var bestPerBinding: [(binding: GestureBinding, score: Double)] = []
        bestPerBinding.reserveCapacity(templates.count)

        for binding in templates {
            var bestScoreForBinding = 0.0
            for sample in binding.samples where sample.count >= 4 {
                let templatePts = normalize(sample.map { Point2D(x: $0.x, y: $0.y) })
                let dist = distanceAtBestAngle(
                    points: candidatePts,
                    template: templatePts,
                    thetaA: -angleRange,
                    thetaB: angleRange,
                    threshold: anglePrecision
                )
                let score = max(0.0, 1.0 - (dist / halfDiagonal))
                if score > bestScoreForBinding {
                    bestScoreForBinding = score
                }
            }
            bestPerBinding.append((binding: binding, score: bestScoreForBinding))
        }

        bestPerBinding.sort { $0.score > $1.score }
        guard let best = bestPerBinding.first else { return nil }
        guard best.score >= acceptanceScore else { return nil }

        if bestPerBinding.count >= 2 {
            let second = bestPerBinding[1]
            if (best.score - second.score) < minMargin {
                return nil
            }
        }

        return GestureMatch(binding: best.binding, score: best.score)
    }

    static func bestScore(candidate: [StrokePoint], against bindings: [GestureBinding]) -> (binding: GestureBinding, score: Double)? {
        guard candidate.count >= 4, !bindings.isEmpty else { return nil }
        let candidatePts = normalize(candidate.map { Point2D(x: $0.x, y: $0.y) })
        let halfDiagonal = 0.5 * sqrt(squareSize * squareSize + squareSize * squareSize)

        var best: (binding: GestureBinding, score: Double)?
        for binding in bindings {
            for sample in binding.samples where sample.count >= 4 {
                let templatePts = normalize(sample.map { Point2D(x: $0.x, y: $0.y) })
                let dist = distanceAtBestAngle(
                    points: candidatePts,
                    template: templatePts,
                    thetaA: -angleRange,
                    thetaB: angleRange,
                    threshold: anglePrecision
                )
                let score = max(0.0, 1.0 - (dist / halfDiagonal))
                if best == nil || score > best!.score {
                    best = (binding, score)
                }
            }
        }
        return best
    }

    // MARK: - $1 Normalization Pipeline

    static func normalize(_ rawPoints: [Point2D]) -> [Point2D] {
        var pts = resample(rawPoints, n: numPoints)
        let angle = indicativeAngle(pts)
        pts = rotateBy(pts, radians: -angle)
        pts = scaleToSquare(pts, size: squareSize)
        pts = translateToOrigin(pts)
        return pts
    }

    static func resample(_ input: [Point2D], n: Int) -> [Point2D] {
        guard !input.isEmpty else { return [] }
        if input.count == 1 { return Array(repeating: input[0], count: n) }

        var pts = input
        let totalLen = pathLength(pts)
        guard totalLen > 1e-9 else {
            return Array(repeating: pts[0], count: n)
        }

        let interval = totalLen / Double(n - 1)
        var D = 0.0
        var newPoints: [Point2D] = [pts[0]]
        var i = 1

        while i < pts.count {
            let d = distance(pts[i - 1], pts[i])
            if (D + d) >= interval {
                let t = (interval - D) / d
                let q = Point2D(
                    x: pts[i - 1].x + t * (pts[i].x - pts[i - 1].x),
                    y: pts[i - 1].y + t * (pts[i].y - pts[i - 1].y)
                )
                newPoints.append(q)
                pts.insert(q, at: i)
                D = 0.0
            } else {
                D += d
            }
            i += 1
        }

        while newPoints.count < n {
            newPoints.append(pts.last!)
        }
        if newPoints.count > n {
            newPoints = Array(newPoints.prefix(n))
        }
        return newPoints
    }

    private static func indicativeAngle(_ pts: [Point2D]) -> Double {
        let c = centroid(pts)
        return atan2(c.y - pts[0].y, c.x - pts[0].x)
    }

    private static func rotateBy(_ pts: [Point2D], radians: Double) -> [Point2D] {
        let c = centroid(pts)
        let cosA = cos(radians)
        let sinA = sin(radians)
        return pts.map { p in
            let dx = p.x - c.x
            let dy = p.y - c.y
            return Point2D(
                x: dx * cosA - dy * sinA + c.x,
                y: dx * sinA + dy * cosA + c.y
            )
        }
    }

    private static func scaleToSquare(_ pts: [Point2D], size: Double) -> [Point2D] {
        var minX = Double.greatestFiniteMagnitude
        var maxX = -Double.greatestFiniteMagnitude
        var minY = Double.greatestFiniteMagnitude
        var maxY = -Double.greatestFiniteMagnitude
        for p in pts {
            minX = min(minX, p.x)
            maxX = max(maxX, p.x)
            minY = min(minY, p.y)
            maxY = max(maxY, p.y)
        }
        let width = max(1e-6, maxX - minX)
        let height = max(1e-6, maxY - minY)
        return pts.map { p in
            Point2D(x: p.x * (size / width), y: p.y * (size / height))
        }
    }

    private static func translateToOrigin(_ pts: [Point2D]) -> [Point2D] {
        let c = centroid(pts)
        return pts.map { Point2D(x: $0.x - c.x, y: $0.y - c.y) }
    }

    private static func distanceAtBestAngle(
        points: [Point2D],
        template: [Point2D],
        thetaA: Double,
        thetaB: Double,
        threshold: Double
    ) -> Double {
        var a = thetaA
        var b = thetaB
        var x1 = phi * a + (1.0 - phi) * b
        var f1 = distanceAtAngle(points: points, template: template, theta: x1)
        var x2 = (1.0 - phi) * a + phi * b
        var f2 = distanceAtAngle(points: points, template: template, theta: x2)

        while abs(b - a) > threshold {
            if f1 < f2 {
                b = x2
                x2 = x1
                f2 = f1
                x1 = phi * a + (1.0 - phi) * b
                f1 = distanceAtAngle(points: points, template: template, theta: x1)
            } else {
                a = x1
                x1 = x2
                f1 = f2
                x2 = (1.0 - phi) * a + phi * b
                f2 = distanceAtAngle(points: points, template: template, theta: x2)
            }
        }
        return min(f1, f2)
    }

    private static func distanceAtAngle(points: [Point2D], template: [Point2D], theta: Double) -> Double {
        let rotated = rotateBy(points, radians: theta)
        return pathDistance(rotated, template)
    }

    private static func pathDistance(_ a: [Point2D], _ b: [Point2D]) -> Double {
        let count = min(a.count, b.count)
        guard count > 0 else { return .greatestFiniteMagnitude }
        var sum = 0.0
        for i in 0..<count {
            sum += distance(a[i], b[i])
        }
        return sum / Double(count)
    }

    private static func pathLength(_ pts: [Point2D]) -> Double {
        guard pts.count >= 2 else { return 0 }
        var len = 0.0
        for i in 1..<pts.count {
            len += distance(pts[i - 1], pts[i])
        }
        return len
    }

    private static func centroid(_ pts: [Point2D]) -> Point2D {
        guard !pts.isEmpty else { return Point2D(x: 0, y: 0) }
        var sx = 0.0
        var sy = 0.0
        for p in pts {
            sx += p.x
            sy += p.y
        }
        return Point2D(x: sx / Double(pts.count), y: sy / Double(pts.count))
    }

    private static func distance(_ a: Point2D, _ b: Point2D) -> Double {
        hypot(a.x - b.x, a.y - b.y)
    }
}
