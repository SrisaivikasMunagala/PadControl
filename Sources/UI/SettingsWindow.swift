import AppKit
import SwiftUI

struct SettingsRootView: View {
    var store: Store
    var permissionManager: PermissionManager
    var coordinator: AppCoordinator

    var body: some View {
        TabView {
            GeneralSettingsView(store: store)
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            PadSettingsView(store: store)
                .tabItem {
                    Label("Pad", systemImage: "rectangle.and.hand.point.up.left")
                }

            ButtonsSettingsView(store: store)
                .tabItem {
                    Label("Buttons", systemImage: "rectangle.grid.3x1")
                }

            GesturesSettingsView(store: store, coordinator: coordinator)
                .tabItem {
                    Label("Gestures", systemImage: "scribble.variable")
                }

            LayoutsSettingsView(store: store)
                .tabItem {
                    Label("Layouts", systemImage: "square.stack.3d.up")
                }

            PermissionsView(permissionManager: permissionManager)
                .tabItem {
                    Label("Permissions", systemImage: "hand.raised")
                }
        }
        .frame(minWidth: 720, minHeight: 520)
    }
}

@MainActor
final class SettingsWindowController: NSWindowController {
    init(store: Store, permissionManager: PermissionManager, coordinator: AppCoordinator) {
        let rootView = SettingsRootView(store: store, permissionManager: permissionManager, coordinator: coordinator)
        let hostingController = NSHostingController(rootView: rootView)
        let window = NSWindow(contentViewController: hostingController)
        window.title = "PadControl Settings"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 720, height: 520))
        window.center()
        window.isReleasedWhenClosed = false
        super.init(window: window)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}
