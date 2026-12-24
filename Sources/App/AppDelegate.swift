import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var coordinator: AppCoordinator?
    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var layoutMenuItem: NSMenuItem?
    private var settingsWindowController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let coordinator = AppCoordinator()
        self.coordinator = coordinator

        setupStatusItem(coordinator: coordinator)
        Log.app.info("PadControl launched as menu-bar agent.")
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.shutdown()
    }

    private func setupStatusItem(coordinator: AppCoordinator) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(
                systemSymbolName: "rectangle.and.hand.point.up.left",
                accessibilityDescription: "PadControl"
            )
        }

        let menu = NSMenu()
        menu.delegate = self

        let statusMenuItem = NSMenuItem(title: "Pad: Off", action: nil, keyEquivalent: "")
        statusMenuItem.isEnabled = false
        menu.addItem(statusMenuItem)
        self.statusMenuItem = statusMenuItem

        let layoutMenuItem = NSMenuItem(
            title: "Layout: \(coordinator.padState.currentLayoutName)",
            action: nil,
            keyEquivalent: ""
        )
        layoutMenuItem.isEnabled = false
        menu.addItem(layoutMenuItem)
        self.layoutMenuItem = layoutMenuItem

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PadControl", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let coordinator else { return }
        if !coordinator.padState.hasAccessibilityPermission {
            statusMenuItem?.title = "Pad: Off (waiting for permission)"
        } else {
            statusMenuItem?.title = coordinator.padState.mode == .active ? "Pad: On" : "Pad: Off"
        }
        layoutMenuItem?.title = "Layout: \(coordinator.padState.currentLayoutName)"
    }

    @objc private func openSettings() {
        guard let coordinator else { return }
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(
                store: coordinator.store,
                permissionManager: coordinator.permissionManager,
                coordinator: coordinator
            )
        }
        settingsWindowController?.show()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
