import CoreGraphics
import Foundation
import os

enum KeyboardAction {
    private static let heldModifiersLock = OSAllocatedUnfairLock<Set<UInt16>>(initialState: [])

    static func post(keyCode: UInt16, flags: CGEventFlags = []) {
        guard let src = CGEventSource(stateID: .hidSystemState),
              let down = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(keyCode), keyDown: true),
              let up = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(keyCode), keyDown: false) else {
            Log.actions.error("Failed to create CGEvent for keyCode=\(keyCode)")
            return
        }

        down.flags = flags
        up.flags = flags
        down.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
        up.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)

        down.post(tap: .cghidEventTap)
        up.post(tap: .cghidEventTap)
    }

    static func post(shortcut: KeyShortcut) {
        post(keyCode: shortcut.keyCode, flags: CGEventFlags(rawValue: UInt64(shortcut.modifiers)))
    }

    static func holdModifier(keyCode: UInt16, flags: CGEventFlags) {
        guard let src = CGEventSource(stateID: .hidSystemState),
              let down = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(keyCode), keyDown: true) else {
            return
        }
        down.flags = flags
        down.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
        down.post(tap: .cghidEventTap)
        heldModifiersLock.withLock { _ = $0.insert(keyCode) }
    }

    static func releaseModifier(keyCode: UInt16) {
        let wasHeld = heldModifiersLock.withLock { $0.remove(keyCode) != nil }
        guard wasHeld else { return }
        guard let src = CGEventSource(stateID: .hidSystemState),
              let up = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(keyCode), keyDown: false) else {
            return
        }
        up.flags = []
        up.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
        up.post(tap: .cghidEventTap)
    }

    static func releaseAllHeldModifiers() {
        let keys = heldModifiersLock.withLock { set -> [UInt16] in
            let all = Array(set)
            set.removeAll()
            return all
        }
        for keyCode in keys {
            guard let src = CGEventSource(stateID: .hidSystemState),
                  let up = CGEvent(keyboardEventSource: src, virtualKey: CGKeyCode(keyCode), keyDown: false) else {
                continue
            }
            up.flags = []
            up.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
            up.post(tap: .cghidEventTap)
        }
    }

    static func typeText(_ text: String) {
        guard !text.isEmpty else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            guard let src = CGEventSource(stateID: .hidSystemState) else { return }
            for scalar in text.unicodeScalars {
                var utf16 = Array(String(scalar).utf16)
                if let down = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: true),
                   let up = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: false) {
                    down.flags = []
                    up.flags = []
                    down.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
                    up.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
                    down.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
                    up.keyboardSetUnicodeString(stringLength: utf16.count, unicodeString: &utf16)
                    down.post(tap: .cghidEventTap)
                    up.post(tap: .cghidEventTap)
                }
                Thread.sleep(forTimeInterval: 0.005) // ~200 chars/sec
            }
        }
    }
}
