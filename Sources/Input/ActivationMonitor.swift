import CoreGraphics
import Foundation
import os

final class ActivationMonitor: @unchecked Sendable {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let configLock = OSAllocatedUnfairLock<ActivationKey>(initialState: ActivationKey())
    private var isCurrentlyActive = false
    private let onActivationChanged: @Sendable (Bool) -> Void

    init(activationKey: ActivationKey = ActivationKey(), onActivationChanged: @escaping @Sendable (Bool) -> Void) {
        self.onActivationChanged = onActivationChanged
        self.configLock.withLock { $0 = activationKey }
    }

    func updateActivationKey(_ key: ActivationKey) {
        configLock.withLock { $0 = key }
    }

    @discardableResult
    func start() -> Bool {
        guard eventTap == nil else { return true }

        let mask = CGEventMask(1 << CGEventType.flagsChanged.rawValue)
        let userInfo = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<ActivationMonitor>.fromOpaque(userInfo).takeUnretainedValue()
                monitor.handleEvent(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: userInfo
        ) else {
            Log.input.error("Failed to create ActivationMonitor CGEventTap (Accessibility permission missing?)")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        Log.input.info("ActivationMonitor started.")
        return true
    }

    func stop() {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
            runLoopSource = nil
        }
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            eventTap = nil
        }
        if isCurrentlyActive {
            isCurrentlyActive = false
            onActivationChanged(false)
        }
        Log.input.info("ActivationMonitor stopped.")
    }

    private func handleEvent(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
                Log.input.warning("ActivationMonitor tap was disabled by system; re-enabled.")
            }
            return
        }

        guard type == .flagsChanged else { return }

        let key = configLock.withLock { $0 }
        let matched = Self.matches(flags: event.flags, activationKey: key)
        if matched != isCurrentlyActive {
            isCurrentlyActive = matched
            Log.input.info("Activation state changed: active=\(matched) flags=0x\(String(event.flags.rawValue, radix: 16), privacy: .public)")
            onActivationChanged(matched)
        }
    }

    static func matches(flags: CGEventFlags, activationKey: ActivationKey) -> Bool {
        guard !activationKey.modifiers.isEmpty else { return false }
        let raw = flags.rawValue

        for spec in activationKey.modifiers {
            switch spec.modifier {
            case .command:
                guard flags.contains(.maskCommand) else { return false }
                if !matchesSide(raw: raw, side: spec.side, leftMask: 0x0000_0008, rightMask: 0x0000_0010) {
                    return false
                }
            case .shift:
                guard flags.contains(.maskShift) else { return false }
                if !matchesSide(raw: raw, side: spec.side, leftMask: 0x0000_0002, rightMask: 0x0000_0004) {
                    return false
                }
            case .option:
                guard flags.contains(.maskAlternate) else { return false }
                if !matchesSide(raw: raw, side: spec.side, leftMask: 0x0000_0020, rightMask: 0x0000_0040) {
                    return false
                }
            case .control:
                guard flags.contains(.maskControl) else { return false }
                if !matchesSide(raw: raw, side: spec.side, leftMask: 0x0000_0001, rightMask: 0x0000_2000) {
                    return false
                }
            case .fn:
                guard flags.contains(.maskSecondaryFn) else { return false }
            }
        }
        return true
    }

    private static func matchesSide(raw: UInt64, side: ModifierSpec.Side, leftMask: UInt64, rightMask: UInt64) -> Bool {
        switch side {
        case .left:
            return (raw & leftMask) != 0
        case .right:
            return (raw & rightMask) != 0
        case .either:
            return (raw & (leftMask | rightMask)) != 0
        }
    }
}
