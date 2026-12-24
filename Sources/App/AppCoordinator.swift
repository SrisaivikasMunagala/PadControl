import Foundation

@MainActor
final class AppCoordinator {
    let store: Store
    let padState: PadState
    let permissionManager: PermissionManager

    private let padQueue = DispatchQueue(label: "com.example.padcontrol.padQueue", qos: .userInteractive)
    private var multitouchService: MultitouchService?
    private var touchSessionTracker: TouchSessionTracker?
    private var activationMonitor: ActivationMonitor?
    private var eventSuppressor: EventSuppressor?
    private var permissionTimer: Timer?
    private var inputPipelineStarted = false

    init() {
        self.store = Store()
        self.padState = PadState()
        self.permissionManager = PermissionManager()

        self.padState.hasAccessibilityPermission = permissionManager.isAccessibilityGranted
        self.padState.currentLayoutName = currentGlobalLayout().name

        setupInputPipeline()
        startPermissionPolling()
        if permissionManager.isAccessibilityGranted {
            startInputPipeline()
        }

        Log.app.info("AppCoordinator initialized. Layout: \(self.padState.currentLayoutName, privacy: .public)")
    }

    func shutdown() {
        permissionTimer?.invalidate()
        permissionTimer = nil

        if padState.mode == .active {
            exitPadMode()
        }
        eventSuppressor?.forceUnfreezeForTermination()
        eventSuppressor?.tearDown()
        activationMonitor?.stop()
        multitouchService?.stop()
        inputPipelineStarted = false
        Log.app.info("AppCoordinator shut down cleanly.")
    }

    private func setupInputPipeline() {
        let tracker = TouchSessionTracker { [weak self] event in
            Task { @MainActor [weak self] in
                self?.handleSessionEvent(event)
            }
        }
        self.touchSessionTracker = tracker

        let mtService = MultitouchService(frameQueue: padQueue) { deviceID, touches in
            tracker.processFrame(deviceID: deviceID, touches: touches)
        }
        self.multitouchService = mtService

        let suppressor = EventSuppressor(
            lastFrameTimestampProvider: { [weak mtService] in
                mtService?.lastFrameTimestamp ?? 0
            },
            onWatchdogForceExit: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.exitPadMode()
                }
            }
        )
        self.eventSuppressor = suppressor

        let monitor = ActivationMonitor(activationKey: store.settings.activationKey) { [weak self] isPressed in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if isPressed {
                    self.enterPadMode()
                } else {
                    self.exitPadMode()
                }
            }
        }
        self.activationMonitor = monitor
    }

    private func startInputPipeline() {
        guard !inputPipelineStarted else { return }
        guard permissionManager.isAccessibilityGranted else { return }

        let monitorOK = activationMonitor?.start() ?? false
        let suppressorOK = eventSuppressor?.setup() ?? false
        if monitorOK && suppressorOK {
            multitouchService?.start()
            inputPipelineStarted = true
            Log.app.info("Input pipeline started.")
        } else {
            Log.app.error("Input pipeline failed to start (monitor=\(monitorOK), suppressor=\(suppressorOK)).")
        }
    }

    private func stopInputPipeline() {
        guard inputPipelineStarted else { return }
        if padState.mode == .active {
            exitPadMode()
        }
        activationMonitor?.stop()
        eventSuppressor?.tearDown()
        multitouchService?.stop()
        inputPipelineStarted = false
        Log.app.info("Input pipeline stopped due to missing Accessibility permission.")
    }

    private func startPermissionPolling() {
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let granted = self.permissionManager.refresh()
                if granted != self.padState.hasAccessibilityPermission {
                    self.padState.hasAccessibilityPermission = granted
                    if granted {
                        self.startInputPipeline()
                    } else {
                        self.stopInputPipeline()
                    }
                }
            }
        }
    }

    private func enterPadMode() {
        guard padState.hasAccessibilityPermission else { return }
        guard padState.mode == .off else { return }

        let layout = currentGlobalLayout()
        let zoneConfig = ZoneConfiguration(layout: layout, centreEnabled: true)
        padState.currentLayoutName = layout.name
        padState.mode = .active

        eventSuppressor?.activate()
        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setPadActive(true, zoneConfig: zoneConfig)
        }
        Log.app.debug("Pad mode ON")
    }

    private func exitPadMode() {
        guard padState.mode == .active else { return }
        padState.mode = .off

        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setPadActive(false, zoneConfig: ZoneConfiguration())
        }
        eventSuppressor?.deactivate()
        Log.app.debug("Pad mode OFF")
    }

    private func handleSessionEvent(_ event: TouchSessionEvent) {
        switch event {
        case .started(let session):
            Log.input.debug("Session started id=\(session.id) zone=\(String(describing: session.zone), privacy: .public)")
        case .moved:
            break
        case .ended(let session):
            Log.input.debug("Session ended id=\(session.id) points=\(session.points.count)")
        case .cancelled(let session):
            Log.input.debug("Session cancelled id=\(session.id)")
        }
    }

    private func currentGlobalLayout() -> Layout {
        store.layouts.first(where: { $0.appBundleID == nil }) ?? Store.defaultGlobalLayout()
    }
}
