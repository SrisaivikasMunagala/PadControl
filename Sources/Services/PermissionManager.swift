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
        let options = ["AXTrustedCheckOptionPrompt": false] as CFDictionary
        let granted = AXIsProcessTrustedWithOptions(options)
        isAccessibilityGranted = granted
        return granted
    }

    func requestPermissionAndOpenSettings() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        let granted = AXIsProcessTrustedWithOptions(options)
        isAccessibilityGranted = granted
        if !granted {
            openAccessibilitySettings()
        }
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
