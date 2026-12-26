import CoreGraphics
import Foundation

@MainActor
final class AppCoordinator {
    let store: Store
    let padState: PadState
    let permissionManager: PermissionManager

    private struct ActiveSliderSession {
        let side: SliderSide
        let config: SliderConfig
        var engine: SliderEngine
        var cumulativeSteps: Int = 0
    }

    private struct ActiveButtonSession {
        let engine: ButtonEngine
        var currentSegmentIndex: Int?
        var alreadyFiredByPress: Bool = false
    }

    private let padQueue = DispatchQueue(label: "com.example.padcontrol.padQueue", qos: .userInteractive)
    private let haptics = Haptics()
    private let actionExecutor = ActionExecutor()
    private var layoutManager: LayoutManager?
    private var overlayPanel: OverlayPanel?
    private var multitouchService: MultitouchService?
    private var touchSessionTracker: TouchSessionTracker?
    private var activationMonitor: ActivationMonitor?
    private var eventSuppressor: EventSuppressor?
    private var permissionTimer: Timer?
    private var inputPipelineStarted = false
    private var activeSliders: [Int: ActiveSliderSession] = [:]
    private var activeButtonSessions: [Int: ActiveButtonSession] = [:]
    private var activeCentreSessions: Set<Int> = []
    private var pendingClickPassThrough = false
    private var isTrainingGesture = false
    private var onTrainingLivePoints: (([TouchPoint]) -> Void)?
    private var onTrainingStrokeCompleted: (([StrokePoint]) -> Void)?

    init() {
        self.store = Store()
        self.padState = PadState()
        self.permissionManager = PermissionManager()
        self.overlayPanel = OverlayPanel(padState: padState)

        self.padState.hasAccessibilityPermission = permissionManager.isAccessibilityGranted
        let lm = LayoutManager(store: store) { [weak self] newLayout in
            self?.handleActiveLayoutChanged(newLayout)
        }
        self.layoutManager = lm
        self.padState.currentLayoutName = lm.activeLayout.name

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
        KeyboardAction.releaseAllHeldModifiers()
        eventSuppressor?.tearDown()
        activationMonitor?.stop()
        multitouchService?.stop()
        layoutManager?.stop()
        inputPipelineStarted = false
        Log.app.info("AppCoordinator shut down cleanly.")
    }

    func updateActivationKey(_ key: ActivationKey) {
        activationMonitor?.updateActivationKey(key)
    }

    func beginGestureTraining(
        onLivePoints: @escaping ([TouchPoint]) -> Void,
        onStrokeCompleted: @escaping ([StrokePoint]) -> Void
    ) {
        isTrainingGesture = true
        onTrainingLivePoints = onLivePoints
        onTrainingStrokeCompleted = onStrokeCompleted
        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setTrainingMode(true)
        }
    }

    func endGestureTraining() {
        isTrainingGesture = false
        onTrainingLivePoints = nil
        onTrainingStrokeCompleted = nil
        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setTrainingMode(false)
        }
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
            },
            onSuppressedLeftMouseDown: { [weak self] in
                Task { @MainActor [weak self] in
                    self?.handleSuppressedMouseDown()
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
                        if !self.store.settings.hasCompletedOnboarding {
                            self.store.settings.hasCompletedOnboarding = true
                            self.store.saveSettings()
                        }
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

        let layout = activeLayout
        let zoneConfig = ZoneConfiguration(layout: layout, centreEnabled: true)
        padState.currentLayoutName = layout.name
        padState.activeLayout = layout
        padState.overlayMode = store.settings.overlayMode
        padState.sliderOverlay = nil
        padState.buttonOverlay = nil
        padState.strokeOverlay = nil
        padState.liveFingerPoint = nil
        pendingClickPassThrough = false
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
        let shouldEmitClick = pendingClickPassThrough
        let clickLocation = eventSuppressor?.frozenPointerLocation ?? .zero

        padState.mode = .off
        padState.sliderOverlay = nil
        padState.buttonOverlay = nil
        padState.strokeOverlay = nil
        padState.liveFingerPoint = nil
        pendingClickPassThrough = false
        activeSliders.removeAll()
        activeButtonSessions.removeAll()
        activeCentreSessions.removeAll()

        let tracker = self.touchSessionTracker
        padQueue.async {
            tracker?.setPadActive(false, zoneConfig: ZoneConfiguration())
        }
        eventSuppressor?.deactivate()
        KeyboardAction.releaseAllHeldModifiers()
        overlayPanel?.hide()

        if shouldEmitClick {
            postSyntheticClick(at: clickLocation)
        }
        Log.app.info("Pad mode OFF")
    }

    private func handleSessionEvent(_ event: TouchSessionEvent) {
        if isTrainingGesture && padState.mode == .off {
            handleTrainingEvent(event)
            return
        }
        guard padState.mode == .active else { return }

        switch event {
        case .started(let session):
            padState.liveFingerPoint = session.currentPoint
            switch session.zone {
            case .slider(let side):
                padState.buttonOverlay = nil
                padState.strokeOverlay = nil
                startSliderSession(session, side: side)
            case .buttons:
                padState.sliderOverlay = nil
                padState.strokeOverlay = nil
                startButtonSession(session, buttons: activeLayout.buttons)
            case .bottomButtons:
                padState.sliderOverlay = nil
                padState.strokeOverlay = nil
                startButtonSession(session, buttons: activeLayout.bottomButtons)
            case .centre:
                activeCentreSessions.insert(session.id)
            case .ignored:
                break
            }

        case .moved(let session):
            padState.liveFingerPoint = session.currentPoint
            if activeSliders[session.id] != nil {
                updateSliderSession(session)
            } else if activeButtonSessions[session.id] != nil {
                updateButtonSession(session)
            } else if activeCentreSessions.contains(session.id) {
                updateCentreSession(session)
            }

        case .ended(let session):
            padState.liveFingerPoint = nil
            if let endedSlider = activeSliders.removeValue(forKey: session.id) {
                endSliderSession(endedSlider)
                if activeSliders.isEmpty {
                    padState.sliderOverlay = nil
                }
            } else if let btnSession = activeButtonSessions.removeValue(forKey: session.id) {
                endButtonSession(session, active: btnSession)
            } else if activeCentreSessions.remove(session.id) != nil {
                endCentreSession(session)
            }

        case .cancelled(let session):
            padState.liveFingerPoint = nil
            if let cancelledSlider = activeSliders.removeValue(forKey: session.id) {
                endSliderSession(cancelledSlider)
                if activeSliders.isEmpty {
                    padState.sliderOverlay = nil
                }
            }
            if activeButtonSessions.removeValue(forKey: session.id) != nil, activeButtonSessions.isEmpty {
                padState.buttonOverlay = nil
            }
            if activeCentreSessions.remove(session.id) != nil, activeCentreSessions.isEmpty {
                padState.strokeOverlay = nil
            }
        }
    }

    private func startSliderSession(_ session: TouchSession, side: SliderSide) {
        let layout = activeLayout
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
        case .keyboardBrightness:
            initialValue = KeyboardBrightnessController.shared.getBrightness() ?? 0.5
        default:
            initialValue = 0.5
        }

        let startCoord = (side.axis == .horizontal) ? session.startPoint.x : session.startPoint.y
        let engine = SliderEngine(
            mode: config.action.mode,
            startY: startCoord,
            initialValue: initialValue
        )
        activeSliders[session.id] = ActiveSliderSession(side: side, config: config, engine: engine)

        padState.sliderOverlay = SliderOverlayState(
            symbolName: symbolName(for: config.action),
            label: label(for: config.action),
            progress: config.action.mode == .continuous ? initialValue : nil,
            detentDelta: nil
        )
    }

    private func updateSliderSession(_ session: TouchSession) {
        guard var active = activeSliders[session.id] else { return }
        let coord = (active.side.axis == .horizontal) ? session.currentPoint.x : session.currentPoint.y
        let updates = active.engine.update(y: coord)

        for update in updates {
            switch update {
            case .continuousValue(let value):
                applyContinuousSlider(action: active.config.action, value: value)
                padState.sliderOverlay = SliderOverlayState(
                    symbolName: symbolName(for: active.config.action),
                    label: label(for: active.config.action),
                    progress: value,
                    detentDelta: nil
                )
            case .detentStep(let step):
                active.cumulativeSteps += step
                haptics.performDetent(enabled: store.settings.hapticsEnabled)
                applyDiscreteSlider(config: active.config, step: step)
                let arrow = active.side.axis == .horizontal ? (step > 0 ? "→" : "←") : (step > 0 ? "↑" : "↓")
                padState.sliderOverlay = SliderOverlayState(
                    symbolName: symbolName(for: active.config.action),
                    label: "\(label(for: active.config.action)) \(arrow)",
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
        case .keyboardBrightness:
            KeyboardBrightnessController.shared.setBrightness(value)
        default:
            break
        }
    }

    private func endSliderSession(_ active: ActiveSliderSession) {
        if active.config.action == .switchApps {
            KeyboardAction.releaseModifier(keyCode: 55)
        }
    }

    private func applyDiscreteSlider(config: SliderConfig, step: Int) {
        switch config.action {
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
        case .zoom:
            let keyCode: UInt16 = step > 0 ? 24 : 27 // = (+) or -
            KeyboardAction.post(keyCode: keyCode, flags: .maskCommand)
        case .switchApps:
            KeyboardAction.holdModifier(keyCode: 55, flags: .maskCommand)
            let flags: CGEventFlags = step > 0 ? .maskCommand : [.maskCommand, .maskShift]
            KeyboardAction.post(keyCode: 48, flags: flags) // Tab / ⇧Tab
        case .switchTabs:
            let flags: CGEventFlags = step > 0 ? .maskControl : [.maskControl, .maskShift]
            KeyboardAction.post(keyCode: 48, flags: flags) // ⌃Tab / ⌃⇧Tab
        case .switchDesktops:
            let keyCode: UInt16 = step > 0 ? 124 : 123 // → or ←
            KeyboardAction.post(keyCode: keyCode, flags: [.maskControl, .maskSecondaryFn])
        case .undoRedo:
            let flags: CGEventFlags = step > 0 ? [.maskCommand, .maskShift] : .maskCommand
            KeyboardAction.post(keyCode: 6, flags: flags) // ⌘⇧Z / ⌘Z
        case .mediaScrub:
            let keyCode: UInt16 = step > 0 ? 124 : 123 // → or ←
            for _ in 0..<5 {
                KeyboardAction.post(keyCode: keyCode, flags: .maskSecondaryFn)
            }
        case .customPair:
            if step > 0, let shortcut = config.customShortcutPositive {
                KeyboardAction.post(shortcut: shortcut)
            } else if step < 0, let shortcut = config.customShortcutNegative {
                KeyboardAction.post(shortcut: shortcut)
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

    private func startButtonSession(_ session: TouchSession, buttons: [ButtonConfig]) {
        guard !buttons.isEmpty else { return }

        let engine = ButtonEngine(buttons: buttons)
        let segIndex = engine.segmentIndex(atX: session.startPoint.x)
        activeButtonSessions[session.id] = ActiveButtonSession(
            engine: engine,
            currentSegmentIndex: segIndex,
            alreadyFiredByPress: false
        )
        padState.buttonOverlay = ButtonOverlayState(
            buttons: buttons,
            highlightedIndex: segIndex,
            activatedIndex: nil
        )
    }

    private func updateButtonSession(_ session: TouchSession) {
        guard var active = activeButtonSessions[session.id] else { return }
        let segIndex = active.engine.segmentIndex(atX: session.currentPoint.x)
        active.currentSegmentIndex = segIndex
        activeButtonSessions[session.id] = active

        if padState.buttonOverlay != nil {
            padState.buttonOverlay?.highlightedIndex = segIndex
        }
    }

    private func endButtonSession(_ session: TouchSession, active: ActiveButtonSession) {
        if !active.alreadyFiredByPress,
           let idx = active.engine.shouldTriggerTap(session: session),
           idx < active.engine.segments.count {
            let button = active.engine.segments[idx].config
            triggerButton(button, segmentIndex: idx)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { [weak self] in
                guard let self, self.activeButtonSessions.isEmpty else { return }
                self.padState.buttonOverlay = nil
            }
        } else if activeButtonSessions.isEmpty {
            padState.buttonOverlay = nil
        }
    }

    private func handleSuppressedMouseDown() {
        guard padState.mode == .active else { return }
        for (id, var active) in activeButtonSessions {
            guard !active.alreadyFiredByPress,
                  let idx = active.currentSegmentIndex,
                  idx < active.engine.segments.count else {
                continue
            }
            active.alreadyFiredByPress = true
            activeButtonSessions[id] = active
            triggerButton(active.engine.segments[idx].config, segmentIndex: idx)
        }
    }

    private func triggerButton(_ button: ButtonConfig, segmentIndex: Int) {
        haptics.performAction(enabled: store.settings.hapticsEnabled)
        padState.buttonOverlay?.activatedIndex = segmentIndex
        actionExecutor.execute(button.action)
    }

    private func updateCentreSession(_ session: TouchSession) {
        let length = CentreClassifier.pathLength(of: session.points)
        guard length >= CentreClassifier.maxTapPathLength else { return }

        pendingClickPassThrough = false
        padState.sliderOverlay = nil
        padState.buttonOverlay = nil
        padState.strokeOverlay = StrokeOverlayState(points: session.points)
    }

    private func endCentreSession(_ session: TouchSession) {
        switch CentreClassifier.classify(points: session.points) {
        case .tap:
            padState.strokeOverlay = nil
            pendingClickPassThrough = true
        case .stroke:
            pendingClickPassThrough = false
            let t0 = session.startPoint.t
            let stroke = session.points.map { StrokePoint(x: $0.x, y: $0.y, t: $0.t - t0) }
            let templates = activeLayout.gestures
            if let match = GestureRecognizer.recognize(candidate: stroke, templates: templates) {
                haptics.performAction(enabled: store.settings.hapticsEnabled)
                padState.strokeOverlay = StrokeOverlayState(
                    points: session.points,
                    recognizedLabel: match.binding.name
                )
                actionExecutor.execute(match.binding.action)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self] in
                    guard let self, self.activeCentreSessions.isEmpty else { return }
                    self.padState.strokeOverlay = nil
                }
            } else {
                padState.strokeOverlay = nil
            }
        case .none:
            padState.strokeOverlay = nil
        }
    }

    private func handleTrainingEvent(_ event: TouchSessionEvent) {
        switch event {
        case .started(let session), .moved(let session):
            onTrainingLivePoints?(session.points)
        case .ended(let session):
            onTrainingLivePoints?([])
            if CentreClassifier.classify(points: session.points) == .stroke {
                let t0 = session.startPoint.t
                let stroke = session.points.map { StrokePoint(x: $0.x, y: $0.y, t: $0.t - t0) }
                onTrainingStrokeCompleted?(stroke)
            }
        case .cancelled:
            onTrainingLivePoints?([])
        }
    }

    private func postSyntheticClick(at location: CGPoint) {
        let src = CGEventSource(stateID: .hidSystemState)
        guard let down = CGEvent(
            mouseEventSource: src,
            mouseType: .leftMouseDown,
            mouseCursorPosition: location,
            mouseButton: .left
        ),
        let up = CGEvent(
            mouseEventSource: src,
            mouseType: .leftMouseUp,
            mouseCursorPosition: location,
            mouseButton: .left
        ) else {
            return
        }
        down.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
        up.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    private var activeLayout: Layout {
        layoutManager?.activeLayout ?? store.layouts.first(where: { $0.appBundleID == nil }) ?? Store.defaultGlobalLayout()
    }

    private func handleActiveLayoutChanged(_ newLayout: Layout) {
        padState.currentLayoutName = newLayout.name
        padState.activeLayout = newLayout
        if padState.mode == .active {
            let zoneConfig = ZoneConfiguration(layout: newLayout, centreEnabled: true)
            let tracker = self.touchSessionTracker
            padQueue.async {
                tracker?.updateZoneConfig(zoneConfig)
            }
        }
    }
}
