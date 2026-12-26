import AppKit
import SwiftUI

enum SettingsTab: Hashable {
    case general, pad, buttons, gestures, layouts, permissions, guide
}

struct SettingsRootView: View {
    var store: Store
    var permissionManager: PermissionManager
    var coordinator: AppCoordinator
    @Binding var selectedTab: SettingsTab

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

            GuideView(
                store: store,
                padState: coordinator.padState,
                permissionManager: permissionManager,
                onNavigate: { target in
                    selectedTab = target
                }
            )
                .tabItem {
                    Label("Guide", systemImage: "book")
                }
                .tag(SettingsTab.guide)
        }
        .frame(minWidth: 720, minHeight: 520)
    }
}

@MainActor
@Observable
private final class SettingsTabBox {
    var tab: SettingsTab = .general
}

@MainActor
final class SettingsWindowController: NSWindowController {
    private let selectedTabBox: SettingsTabBox

    init(store: Store, permissionManager: PermissionManager, coordinator: AppCoordinator) {
        let box = SettingsTabBox()
        self.selectedTabBox = box
        let rootView = SettingsRootView(
            store: store,
            permissionManager: permissionManager,
            coordinator: coordinator,
            selectedTab: Binding(get: { box.tab }, set: { box.tab = $0 })
        )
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

    func show(tab: SettingsTab? = nil) {
        if let tab {
            selectedTabBox.tab = tab
        }
        NSApp.activate(ignoringOtherApps: true)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}
