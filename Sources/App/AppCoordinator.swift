import CoreGraphics
import Foundation

@MainActor
final class AppCoordinator {
    let store: Store
    let padState: PadState
    let permissionManager: PermissionManager

    private struct ActiveSliderSession {
        let action: SliderAction
        var engine: SliderEngine
        var cumulativeSteps: Int = 0
    }

    private let padQueue = DispatchQueue(label: "com.example.padcontrol.padQueue", qos: .userInteractive)
    private let haptics = Haptics()
    private var overlayPanel: OverlayPanel?
    private var multitouchService: MultitouchService?
    private var touchSessionTracker: TouchSessionTracker?
    private var activationMonitor: ActivationMonitor?
    private var eventSuppressor: EventSuppressor?
    private var permissionTimer: Timer?
    private var inputPipelineStarted = false
    private var activeSliders: [Int: ActiveSliderSession] = [:]

    init() {
        self.store = Store()
        self.padState = PadState()
        self.permissionManager = PermissionManager()
        self.overlayPanel = OverlayPanel(padState: padState)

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
        padState.sliderOverlay = nil
        padState.mode = .active

        eventSuppressor?.activate()
        overlayPanel?.show(
            mode: store.settings.overlayMode,
            position: store.settings.overlayPosition,
            pointerLocation: eventSuppressor?.frozenPointerLocation ?? .zero
        )

        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setPadActive(true, zoneConfig: zoneConfig)
        }
        Log.app.info("Pad mode ON")
    }

    private func exitPadMode() {
        guard padState.mode == .active else { return }
        padState.mode = .off
        padState.sliderOverlay = nil
        activeSliders.removeAll()

        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setPadActive(false, zoneConfig: ZoneConfiguration())
        }
        eventSuppressor?.deactivate()
        overlayPanel?.hide()
        Log.app.info("Pad mode OFF")
    }

    private func handleSessionEvent(_ event: TouchSessionEvent) {
        guard padState.mode == .active else { return }

        switch event {
        case .started(let session):
            if case .slider(let side) = session.zone {
                startSliderSession(session, side: side)
            }

        case .moved(let session):
            if activeSliders[session.id] != nil {
                updateSliderSession(session)
            }

        case .ended(let session), .cancelled(let session):
            if activeSliders.removeValue(forKey: session.id) != nil, activeSliders.isEmpty {
                padState.sliderOverlay = nil
            }
        }
    }

    private func startSliderSession(_ session: TouchSession, side: SliderSide) {
        let layout = currentGlobalLayout()
        let config: SliderConfig?
        switch side {
        case .left: config = layout.leftSlider
        case .right: config = layout.rightSlider
        case .bottom: config = layout.bottomSlider
        }
        guard let config else { return }

        let initialValue: Double
        switch config.action {
        case .volume:
            initialValue = SystemAction.getVolume() ?? 0.5
        case .brightness:
            initialValue = SystemAction.getBrightness() ?? 0.5
        default:
            initialValue = 0.5
        }

        let engine = SliderEngine(
            mode: config.action.mode,
            startY: session.startPoint.y,
            initialValue: initialValue
        )
        activeSliders[session.id] = ActiveSliderSession(action: config.action, engine: engine)

        padState.sliderOverlay = SliderOverlayState(
            symbolName: symbolName(for: config.action),
            label: label(for: config.action),
            progress: config.action.mode == .continuous ? initialValue : nil,
            detentDelta: nil
        )
    }

    private func updateSliderSession(_ session: TouchSession) {
        guard var active = activeSliders[session.id] else { return }
        let updates = active.engine.update(y: session.currentPoint.y)

        for update in updates {
            switch update {
            case .continuousValue(let value):
                applyContinuousSlider(action: active.action, value: value)
                padState.sliderOverlay = SliderOverlayState(
                    symbolName: symbolName(for: active.action),
                    label: label(for: active.action),
                    progress: value,
                    detentDelta: nil
                )
            case .detentStep(let step):
                active.cumulativeSteps += step
                haptics.performDetent(enabled: store.settings.hapticsEnabled)
                applyDiscreteSlider(action: active.action, step: step)
                padState.sliderOverlay = SliderOverlayState(
                    symbolName: symbolName(for: active.action),
                    label: "\(label(for: active.action)) \(step > 0 ? "↑" : "↓")",
                    progress: nil,
                    detentDelta: active.cumulativeSteps
                )
            }
        }

        activeSliders[session.id] = active
    }

    private func applyContinuousSlider(action: SliderAction, value: Double) {
        switch action {
        case .volume:
            SystemAction.setVolume(value)
        case .brightness:
            SystemAction.setBrightness(value)
        default:
            break
        }
    }

    private func applyDiscreteSlider(action: SliderAction, step: Int) {
        switch action {
        case .scroll:
            let pixels = Int32(step * -120)
            if let ev = CGEvent(
                scrollWheelEvent2Source: nil,
                units: .pixel,
                wheelCount: 1,
                wheel1: pixels,
                wheel2: 0,
                wheel3: 0
            ) {
                ev.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
                ev.post(tap: .cghidEventTap)
            }
        default:
            break
        }
    }

    private func symbolName(for action: SliderAction) -> String {
        switch action {
        case .volume: return "speaker.wave.2.fill"
        case .brightness: return "sun.max.fill"
        case .keyboardBrightness: return "light.max"
        case .scroll: return "arrow.up.arrow.down"
        case .zoom: return "magnifyingglass"
        case .switchApps: return "square.on.square"
        case .switchTabs: return "rectangle.stack"
        case .switchDesktops: return "macwindow.on.rectangle"
        case .undoRedo: return "arrow.uturn.backward"
        case .mediaScrub: return "timeline.selection"
        case .customPair: return "keyboard"
        }
    }

    private func label(for action: SliderAction) -> String {
        switch action {
        case .volume: return "Volume"
        case .brightness: return "Brightness"
        case .keyboardBrightness: return "Keyboard"
        case .scroll: return "Scroll"
        case .zoom: return "Zoom"
        case .switchApps: return "Switch Apps"
        case .switchTabs: return "Switch Tabs"
        case .switchDesktops: return "Desktops"
        case .undoRedo: return "Undo / Redo"
        case .mediaScrub: return "Scrub"
        case .customPair: return "Custom"
        }
    }

    private func currentGlobalLayout() -> Layout {
        store.layouts.first(where: { $0.appBundleID == nil }) ?? Store.defaultGlobalLayout()
    }
}
