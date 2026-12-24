import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class LayoutManager {
    private(set) var frontAppBundleID: String?
    private let store: Store
    private var observer: NSObjectProtocol?
    private let onActiveLayoutChanged: (Layout) -> Void

    init(store: Store, onActiveLayoutChanged: @escaping (Layout) -> Void) {
        self.store = store
        self.onActiveLayoutChanged = onActiveLayoutChanged
        self.frontAppBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier

        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else {
                return
            }
            Task { @MainActor [weak self] in
                self?.handleAppActivated(bundleID: app.bundleIdentifier)
            }
        }
    }

    func stop() {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
            self.observer = nil
        }
    }

    var activeLayout: Layout {
        layout(for: frontAppBundleID)
    }

    func layout(for bundleID: String?) -> Layout {
        if let bundleID,
           let appLayout = store.layouts.first(where: { $0.appBundleID == bundleID }) {
            return appLayout
        }
        return store.layouts.first(where: { $0.appBundleID == nil }) ?? Store.defaultGlobalLayout()
    }

    func refreshActiveLayout() {
        onActiveLayoutChanged(activeLayout)
    }

    private func handleAppActivated(bundleID: String?) {
        frontAppBundleID = bundleID
        let resolved = activeLayout
        Log.layouts.info("Front app changed to \(bundleID ?? "nil", privacy: .public); layout=\(resolved.name, privacy: .public)")
        onActiveLayoutChanged(resolved)
    }
}
