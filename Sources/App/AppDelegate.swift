import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var coordinator: AppCoordinator?
    private var updater: Updater?
    private var statusItem: NSStatusItem?
    private var statusMenuItem: NSMenuItem?
    private var layoutMenuItem: NSMenuItem?
    private var launchAtLoginMenuItem: NSMenuItem?
    private var settingsWindowController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let coordinator = AppCoordinator()
        self.coordinator = coordinator

        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        if !isRunningTests {
            self.updater = Updater()
        }

        setupStatusItem(coordinator: coordinator)
        updateStatusIcon(hasPermission: coordinator.padState.hasAccessibilityPermission)

        if !isRunningTests && (!coordinator.store.settings.hasCompletedOnboarding || !coordinator.padState.hasAccessibilityPermission) {
            let tab: SettingsTab = !coordinator.store.settings.hasCompletedOnboarding ? .guide : .permissions
            openSettings(tab: tab)
        }

        Log.app.info("PadControl launched as menu-bar agent.")
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.shutdown()
    }

    private func setupStatusItem(coordinator: AppCoordinator) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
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

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettingsAction), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        let guideItem = NSMenuItem(title: "How to Use…", action: #selector(openGuideAction), keyEquivalent: "")
        guideItem.target = self
        menu.addItem(guideItem)

        let launchItem = NSMenuItem(title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")
        launchItem.target = self
        menu.addItem(launchItem)
        self.launchAtLoginMenuItem = launchItem

        let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        updateItem.target = self
        menu.addItem(updateItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit PadControl", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
    }

    private func updateStatusIcon(hasPermission: Bool) {
        guard let button = statusItem?.button else { return }
        let symbol = hasPermission ? "rectangle.and.hand.point.up.left" : "exclamationmark.triangle"
        button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "PadControl")
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard let coordinator else { return }
        let hasPerm = coordinator.padState.hasAccessibilityPermission
        updateStatusIcon(hasPermission: hasPerm)

        if !hasPerm {
            statusMenuItem?.title = "Pad: Off (waiting for permission)"
        } else {
            statusMenuItem?.title = coordinator.padState.mode == .active ? "Pad: On" : "Pad: Off"
        }
        layoutMenuItem?.title = "Layout: \(coordinator.padState.currentLayoutName)"
        launchAtLoginMenuItem?.state = coordinator.store.settings.launchAtLogin ? .on : .off
    }

    @objc private func openSettingsAction() {
        openSettings(tab: nil)
    }

    @objc private func openGuideAction() {
        openSettings(tab: .guide)
    }

    private func openSettings(tab: SettingsTab?) {
        guard let coordinator else { return }
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(
                store: coordinator.store,
                permissionManager: coordinator.permissionManager,
                coordinator: coordinator
            )
        }
        settingsWindowController?.show(tab: tab)
    }

    @objc private func toggleLaunchAtLogin() {
        guard let coordinator else { return }
        let next = !coordinator.store.settings.launchAtLogin
        if LaunchAtLogin.setEnabled(next) {
            coordinator.store.settings.launchAtLogin = next
            coordinator.store.saveSettings()
        }
    }

    @objc private func checkForUpdates() {
        updater?.checkForUpdates()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
