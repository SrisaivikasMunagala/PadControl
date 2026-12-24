import AppKit
import SwiftUI

enum SettingsTab: Hashable {
    case general, pad, buttons, gestures, layouts, permissions
}

struct SettingsRootView: View {
    var store: Store
    var permissionManager: PermissionManager
    var coordinator: AppCoordinator
    @State private var selectedTab: SettingsTab = .general

    var body: some View {
        TabView(selection: $selectedTab) {
            GeneralSettingsView(store: store) { newKey in
                coordinator.updateActivationKey(newKey)
            }
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }
                .tag(SettingsTab.general)

            PadSettingsView(store: store)
                .tabItem {
                    Label("Pad", systemImage: "rectangle.and.hand.point.up.left")
                }
                .tag(SettingsTab.pad)

            ButtonsSettingsView(store: store)
                .tabItem {
                    Label("Buttons", systemImage: "rectangle.grid.3x1")
                }
                .tag(SettingsTab.buttons)

            GesturesSettingsView(store: store, coordinator: coordinator)
                .tabItem {
                    Label("Gestures", systemImage: "scribble.variable")
                }
                .tag(SettingsTab.gestures)

            LayoutsSettingsView(store: store, onEditLayout: {
                selectedTab = .pad
            })
                .tabItem {
                    Label("Layouts", systemImage: "square.stack.3d.up")
                }
                .tag(SettingsTab.layouts)

            PermissionsView(permissionManager: permissionManager)
                .tabItem {
                    Label("Permissions", systemImage: "hand.raised")
                }
                .tag(SettingsTab.permissions)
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
