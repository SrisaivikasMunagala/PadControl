import Foundation

enum SliderMode: Equatable, Sendable {
    case continuous
    case discrete
}

enum SliderAxis: Equatable, Sendable {
    case vertical
    case horizontal
}

extension SliderSide {
    var axis: SliderAxis {
        switch self {
        case .left, .right: return .vertical
        case .bottom: return .horizontal
        }
    }
}

enum SliderUpdate: Equatable, Sendable {
    case continuousValue(Double)
    case detentStep(Int) // +1 = up, -1 = down
}

extension SliderAction {
    var mode: SliderMode {
        switch self {
        case .volume, .brightness, .keyboardBrightness:
            return .continuous
        case .scroll, .zoom, .switchApps, .switchTabs, .switchDesktops, .undoRedo, .mediaScrub, .customPair:
            return .discrete
        }
    }
}

struct SliderEngine: Sendable {
    static let defaultContinuousTravelSpan: Double = 0.70
    static let defaultDetentDistance: Double = 0.09

    let mode: SliderMode
    let continuousTravelSpan: Double
    let detentDistance: Double

    private var initialValue: Double
    private var lastY: Double
    private var accumulator: Double = 0.0

    init(
        mode: SliderMode,
        startY: Double,
        initialValue: Double = 0.5,
        continuousTravelSpan: Double = SliderEngine.defaultContinuousTravelSpan,
        detentDistance: Double = SliderEngine.defaultDetentDistance
    ) {
        self.mode = mode
        self.lastY = startY
        self.initialValue = Self.clamp(initialValue)
        self.continuousTravelSpan = continuousTravelSpan
        self.detentDistance = detentDistance
    }

    mutating func update(y: Double) -> [SliderUpdate] {
        let dy = y - lastY
        lastY = y

        switch mode {
        case .continuous:
            let next = Self.clamp(initialValue + (dy / continuousTravelSpan))
            initialValue = next
            return [.continuousValue(next)]

        case .discrete:
            accumulator += dy
            var steps: [SliderUpdate] = []
            while accumulator >= detentDistance {
                steps.append(.detentStep(1))
                accumulator -= detentDistance
            }
            while accumulator <= -detentDistance {
                steps.append(.detentStep(-1))
                accumulator += detentDistance
            }
            return steps
        }
    }

    private static func clamp(_ value: Double) -> Double {
        min(1.0, max(0.0, value))
    }
}
