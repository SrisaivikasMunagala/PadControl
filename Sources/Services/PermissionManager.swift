import ApplicationServices
import AppKit
import Observation

@MainActor
@Observable
final class PermissionManager {
    private(set) var isAccessibilityGranted: Bool = false

    init() {
        refresh()
    }

    @discardableResult
    func refresh() -> Bool {
        let granted = AXIsProcessTrusted()
        isAccessibilityGranted = granted
        return granted
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
