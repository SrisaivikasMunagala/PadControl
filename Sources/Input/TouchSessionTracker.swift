import Foundation
import os

struct TouchPoint: Equatable, Sendable {
    let x: Double
    let y: Double
    let t: TimeInterval
}

enum SessionState: Equatable, Sendable {
    case possible
    case sliding
    case drawing
    case buttonCandidate
    case cancelled
}

struct TouchSession: Sendable {
    let id: Int
    let deviceID: UInt64
    var points: [TouchPoint]
    var startPoint: TouchPoint
    var currentPoint: TouchPoint
    var zone: PadZone
    var state: SessionState
}

enum TouchSessionEvent: Sendable {
    case started(TouchSession)
    case moved(TouchSession)
    case ended(TouchSession)
    case cancelled(TouchSession)
}

final class TouchSessionTracker: @unchecked Sendable {
    static let defaultPalmSizeThreshold: Double = 2.5

    private struct DeviceState {
        var sessions: [Int: TouchSession] = [:]
        var rejectedPalmIDs: Set<Int> = []
        var isMultiFingerPassthrough: Bool = false
    }

    private var deviceStates: [UInt64: DeviceState] = [:]
    private var isPadActive: Bool = false
    private var isTrainingMode: Bool = false
    private var zoneConfig: ZoneConfiguration = ZoneConfiguration()
    private let palmSizeThreshold: Double
    private let onEvent: @Sendable (TouchSessionEvent) -> Void

    private let fingerCountLock = OSAllocatedUnfairLock<Int>(initialState: 0)

    var activeFingerCount: Int {
        fingerCountLock.withLock { $0 }
    }

    init(
        palmSizeThreshold: Double = TouchSessionTracker.defaultPalmSizeThreshold,
        onEvent: @escaping @Sendable (TouchSessionEvent) -> Void
    ) {
        self.palmSizeThreshold = palmSizeThreshold
        self.onEvent = onEvent
    }

    func setPadActive(_ active: Bool, zoneConfig: ZoneConfiguration) {
        self.isPadActive = active
        self.zoneConfig = zoneConfig
        if !active {
            cancelAllSessions()
            deviceStates.removeAll()
            fingerCountLock.withLock { $0 = 0 }
        }
    }

    func setTrainingMode(_ training: Bool) {
        self.isTrainingMode = training
        if !training && !isPadActive {
            cancelAllSessions()
            deviceStates.removeAll()
            fingerCountLock.withLock { $0 = 0 }
        }
    }

    func updateZoneConfig(_ config: ZoneConfiguration) {
        self.zoneConfig = config
    }

    func processFrame(deviceID: UInt64, touches: [RawTouch]) {
        var state = deviceStates[deviceID] ?? DeviceState()

        // Filter to active, non-palm touches for finger counting.
        var activeFingerTouches: [RawTouch] = []
        var endedIDs: [Int] = []

        for touch in touches {
            let isEndedState = (touch.state == Int32(MTStateOutOfRange.rawValue) || touch.state == Int32(MTStateNotTouching.rawValue))
            if isEndedState {
                endedIDs.append(touch.identifier)
                state.rejectedPalmIDs.remove(touch.identifier)
                continue
            }

            if state.rejectedPalmIDs.contains(touch.identifier) {
                continue
            }

            if touch.size >= palmSizeThreshold {
                state.rejectedPalmIDs.insert(touch.identifier)
                if let existing = state.sessions.removeValue(forKey: touch.identifier) {
                    var cancelled = existing
                    cancelled.state = .cancelled
                    onEvent(.cancelled(cancelled))
                }
                continue
            }

            activeFingerTouches.append(touch)
        }

        // Also treat any existing session ID missing from `touches` as ended.
        let presentIDs = Set(touches.map(\.identifier))
        for existingID in state.sessions.keys where !presentIDs.contains(existingID) {
            endedIDs.append(existingID)
        }

        let fingerCount = activeFingerTouches.count
        fingerCountLock.withLock { $0 = fingerCount }

        guard isPadActive || isTrainingMode else {
            deviceStates[deviceID] = state
            return
        }

        // Handle ended touches first.
        for endedID in endedIDs {
            if let finished = state.sessions.removeValue(forKey: endedID) {
                if state.isMultiFingerPassthrough {
                    // Already cancelled when multi-finger started.
                } else {
                    onEvent(.ended(finished))
                }
            }
        }

        // Check 2+ finger pass-through rule (§5 / §6.2).
        if activeFingerTouches.count >= 2 {
            if !state.isMultiFingerPassthrough {
                state.isMultiFingerPassthrough = true
                for (_, session) in state.sessions {
                    var cancelled = session
                    cancelled.state = .cancelled
                    onEvent(.cancelled(cancelled))
                }
                state.sessions.removeAll()
            }
            deviceStates[deviceID] = state
            return
        }

        if activeFingerTouches.isEmpty {
            state.isMultiFingerPassthrough = false
            deviceStates[deviceID] = state
            return
        }

        // Exactly 1 finger touch active.
        if state.isMultiFingerPassthrough {
            // Wait until finger count returns to 0 before starting a fresh session.
            deviceStates[deviceID] = state
            return
        }

        let touch = activeFingerTouches[0]
        let point = TouchPoint(x: touch.x, y: touch.y, t: touch.timestamp)

        if var existing = state.sessions[touch.identifier] {
            existing.currentPoint = point
            existing.points.append(point)
            state.sessions[touch.identifier] = existing
            onEvent(.moved(existing))
        } else {
            let zone: PadZone = isTrainingMode ? .centre : ZoneRouter.route(x: touch.x, y: touch.y, config: zoneConfig)
            guard zone != .ignored else {
                deviceStates[deviceID] = state
                return
            }
            let session = TouchSession(
                id: touch.identifier,
                deviceID: deviceID,
                points: [point],
                startPoint: point,
                currentPoint: point,
                zone: zone,
                state: .possible
            )
            state.sessions[touch.identifier] = session
            onEvent(.started(session))
        }

        deviceStates[deviceID] = state
    }

    private func cancelAllSessions() {
        for (_, state) in deviceStates {
            for (_, session) in state.sessions {
                var cancelled = session
                cancelled.state = .cancelled
                onEvent(.cancelled(cancelled))
            }
        }
    }
}
