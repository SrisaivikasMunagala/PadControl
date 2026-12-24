import Foundation
import Observation

enum PadMode: Equatable, Sendable {
    case off
    case active
}

struct SliderOverlayState: Equatable, Sendable {
    var symbolName: String
    var label: String
    var progress: Double? // 0...1 for continuous sliders
    var detentDelta: Int? // cumulative steps for discrete sliders
}

@MainActor
@Observable
final class PadState {
    var mode: PadMode = .off
    var currentLayoutName: String = "Default"
    var hasAccessibilityPermission: Bool = false
    var sliderOverlay: SliderOverlayState? = nil
}
