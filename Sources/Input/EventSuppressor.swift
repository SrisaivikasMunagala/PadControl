import AppKit
import CoreGraphics
import Foundation
import os

final class EventSuppressor: @unchecked Sendable {
    static let syntheticEventMarker: Int64 = 0x5041_4443 // "PADC"

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var watchdogTimer: DispatchSourceTimer?
    private let isSuppressedLock = OSAllocatedUnfairLock<Bool>(initialState: false)
    private let loggedFirstSwallowLock = OSAllocatedUnfairLock<Bool>(initialState: false)
    private let frozenLocationLock = OSAllocatedUnfairLock<CGPoint>(initialState: .zero)

    private let lastFrameTimestampProvider: @Sendable () -> TimeInterval
    private let onWatchdogForceExit: @Sendable () -> Void
    private let onSuppressedLeftMouseDown: (@Sendable () -> Void)?

    var frozenPointerLocation: CGPoint {
        frozenLocationLock.withLock { $0 }
    }

    init(
        lastFrameTimestampProvider: @escaping @Sendable () -> TimeInterval,
        onWatchdogForceExit: @escaping @Sendable () -> Void,
        onSuppressedLeftMouseDown: (@Sendable () -> Void)? = nil
    ) {
        self.lastFrameTimestampProvider = lastFrameTimestampProvider
        self.onWatchdogForceExit = onWatchdogForceExit
        self.onSuppressedLeftMouseDown = onSuppressedLeftMouseDown
    }

    @discardableResult
    func setup() -> Bool {
        guard eventTap == nil else { return true }

        let types: [CGEventType] = [
            .mouseMoved,
            .leftMouseDown, .leftMouseUp, .leftMouseDragged,
            .rightMouseDown, .rightMouseUp, .rightMouseDragged,
            .otherMouseDown, .otherMouseUp, .otherMouseDragged
        ]
        let mask = types.reduce(CGEventMask(0)) { partial, type in
            partial | CGEventMask(1 << type.rawValue)
        }

        let userInfo = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let suppressor = Unmanaged<EventSuppressor>.fromOpaque(userInfo).takeUnretainedValue()
                return suppressor.handleEvent(type: type, event: event)
            },
            userInfo: userInfo
        ) else {
            Log.input.error("Failed to create EventSuppressor CGEventTap.")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: false)

        self.eventTap = tap
        self.runLoopSource = source
        Log.input.info("EventSuppressor tap created (disabled until pad mode active).")
        return true
    }

    func tearDown() {
        deactivate()
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
    }

    func activate() {
        let alreadyActive = isSuppressedLock.withLock { current -> Bool in
            if current { return true }
            current = true
            return false
        }
        guard !alreadyActive else { return }
        loggedFirstSwallowLock.withLock { $0 = false }

        if let currentLoc = CGEvent(source: nil)?.location {
            frozenLocationLock.withLock { $0 = currentLoc }
        }

        CGAssociateMouseAndMouseCursorPosition(0)
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
        }
        startWatchdog()
    }

    func deactivate() {
        let wasActive = isSuppressedLock.withLock { current -> Bool in
            if !current { return false }
            current = false
            return true
        }

        stopWatchdog()
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if wasActive {
            CGAssociateMouseAndMouseCursorPosition(1)
        }
    }

    func forceUnfreezeForTermination() {
        stopWatchdog()
        isSuppressedLock.withLock { $0 = false }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        CGAssociateMouseAndMouseCursorPosition(1)
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if isSuppressedLock.withLock({ $0 }), let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
                Log.input.warning("EventSuppressor tap was disabled by system; re-enabled.")
            }
            return Unmanaged.passUnretained(event)
        }

        guard isSuppressedLock.withLock({ $0 }) else {
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventMarker {
            return Unmanaged.passUnretained(event)
        }

        let shouldLog = loggedFirstSwallowLock.withLock { logged -> Bool in
            if logged { return false }
            logged = true
            return true
        }
        if shouldLog {
            let frontID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "unknown"
            Log.input.info("EventSuppressor swallowing type=\(type.rawValue) frontApp=\(frontID, privacy: .public)")
        }

        if type == .leftMouseDown {
            onSuppressedLeftMouseDown?()
        }

        if type == .mouseMoved || type == .leftMouseDragged || type == .rightMouseDragged || type == .otherMouseDragged {
            let loc = frozenLocationLock.withLock { $0 }
            CGWarpMouseCursorPosition(loc)
        }

        return nil
    }

    private func startWatchdog() {
        stopWatchdog()
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 10.0, repeating: 10.0)
        timer.setEventHandler { [weak self] in
            guard let self, self.isSuppressedLock.withLock({ $0 }) else { return }
            let now = CFAbsoluteTimeGetCurrent()
            let lastFrame = self.lastFrameTimestampProvider()
            if lastFrame > 0 && (now - lastFrame) > 10.0 {
                // Also verify if the system still reports any command/modifier held, or force exit if stale.
                let currentFlags = CGEventSource.flagsState(.hidSystemState)
                if !currentFlags.contains(.maskCommand)
                    && !currentFlags.contains(.maskAlternate)
                    && !currentFlags.contains(.maskControl)
                    && !currentFlags.contains(.maskShift)
                    && !currentFlags.contains(.maskSecondaryFn) {
                    Log.input.warning("Watchdog unfreezing cursor after 10s with no multitouch frames and no modifiers held.")
                    self.deactivate()
                    self.onWatchdogForceExit()
                }
            }
        }
        timer.resume()
        watchdogTimer = timer
    }

    private func stopWatchdog() {
        watchdogTimer?.cancel()
        watchdogTimer = nil
    }
}
