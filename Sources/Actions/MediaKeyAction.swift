import AppKit
import CoreGraphics

enum MediaKey: Int32, Sendable {
    case soundUp = 0
    case soundDown = 1
    case mute = 7
    case playPause = 16
    case next = 17
    case previous = 18
    case fastForward = 19
    case rewind = 20
}

enum MediaKeyAction {
    static func post(_ key: MediaKey) {
        let keyType = key.rawValue
        for isDown in [true, false] {
            let flags = isDown ? 0xA00 : 0xB00
            let data1 = (Int(keyType) << 16) | flags
            let nsEvent = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: [],
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: data1,
                data2: -1
            )
            if let cgEvent = nsEvent?.cgEvent {
                cgEvent.setIntegerValueField(.eventSourceUserData, value: EventSuppressor.syntheticEventMarker)
                cgEvent.post(tap: .cghidEventTap)
            } else {
                Log.actions.error("Failed to construct media key event for \(keyType)")
            }
        }
    }
}
