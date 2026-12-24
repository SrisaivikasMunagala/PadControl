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

struct ButtonOverlayState: Equatable, Sendable {
    var buttons: [ButtonConfig]
    var highlightedIndex: Int?
    var activatedIndex: Int?
}

struct StrokeOverlayState: Equatable, Sendable {
    var points: [TouchPoint]
    var recognizedLabel: String? = nil
}

@MainActor
@Observable
final class PadState {
    var mode: PadMode = .off
    var currentLayoutName: String = "Default"
    var activeLayout: Layout = Store.defaultGlobalLayout()
    var overlayMode: OverlayMode = .minimal
    var hasAccessibilityPermission: Bool = false
    var sliderOverlay: SliderOverlayState? = nil
    var buttonOverlay: ButtonOverlayState? = nil
    var strokeOverlay: StrokeOverlayState? = nil
    var liveFingerPoint: TouchPoint? = nil
}
