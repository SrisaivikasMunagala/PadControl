import Foundation
import Observation

enum PadMode: Equatable, Sendable {
    case off
    case active
}

@MainActor
@Observable
final class PadState {
    var mode: PadMode = .off
    var currentLayoutName: String = "Default"
    var hasAccessibilityPermission: Bool = false
}
