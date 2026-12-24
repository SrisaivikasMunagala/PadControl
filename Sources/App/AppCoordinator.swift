import Foundation

@MainActor
final class AppCoordinator {
    let store: Store
    let padState: PadState
    let permissionManager: PermissionManager

    init() {
        self.store = Store()
        self.padState = PadState()
        self.permissionManager = PermissionManager()

        self.padState.hasAccessibilityPermission = permissionManager.isAccessibilityGranted
        self.padState.currentLayoutName = store.layouts.first(where: { $0.appBundleID == nil })?.name ?? "Default"

        Log.app.info("AppCoordinator initialized. Layout: \(self.padState.currentLayoutName, privacy: .public)")
    }
}
