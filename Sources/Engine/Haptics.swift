import AppKit
import Foundation

@MainActor
final class Haptics {
    private var lastFeedbackTime: TimeInterval = 0
    private let minimumInterval: TimeInterval = 0.040

    func performDetent(enabled: Bool) {
        perform(.alignment, enabled: enabled)
    }

    func performAction(enabled: Bool) {
        perform(.generic, enabled: enabled)
    }

    private func perform(_ pattern: NSHapticFeedbackManager.FeedbackPattern, enabled: Bool) {
        guard enabled else { return }
        let now = CFAbsoluteTimeGetCurrent()
        guard (now - lastFeedbackTime) >= minimumInterval else { return }
        lastFeedbackTime = now
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }
}
