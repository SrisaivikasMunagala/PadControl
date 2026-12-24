import AppKit
import Foundation
import os

struct RawTouch: Sendable {
    let identifier: Int
    let state: Int32
    let x: Double
    let y: Double
    let size: Double
    let timestamp: TimeInterval
}

final class MultitouchService: @unchecked Sendable {
    typealias FrameCallback = @Sendable (_ deviceID: UInt64, _ touches: [RawTouch]) -> Void

    private static let sharedLock = OSAllocatedUnfairLock<MultitouchService?>(initialState: nil)

    private let frameQueue: DispatchQueue
    private let onFrame: FrameCallback
    private var startedDeviceIDs: Set<UInt64> = []
    private var startedDevices: [UInt64: MTDeviceRef] = [:]
    private var retryTimer: DispatchSourceTimer?
    private var wakeObserver: NSObjectProtocol?
    private var isStarted = false

    private let lastFrameTimeLock = OSAllocatedUnfairLock<TimeInterval>(initialState: 0)

    var lastFrameTimestamp: TimeInterval {
        lastFrameTimeLock.withLock { $0 }
    }

    init(frameQueue: DispatchQueue, onFrame: @escaping FrameCallback) {
        self.frameQueue = frameQueue
        self.onFrame = onFrame
    }

    func start() {
        guard !isStarted else { return }
        guard MTBridgeLoadFramework() else {
            Log.input.error("Failed to dlopen MultitouchSupport.framework")
            return
        }

        MultitouchService.sharedLock.withLock { $0 = self }
        MTBridgeSetFrameHandler { device, touchesPtr, numTouches, timestamp, _ in
            guard let service = MultitouchService.sharedLock.withLock({ $0 }),
                  let device,
                  let touchesPtr,
                  numTouches > 0 else {
                return
            }

            let deviceID = MTBridgeDeviceGetID(device)
            let count = Int(numTouches)
            var array: [RawTouch] = []
            array.reserveCapacity(count)

            for i in 0..<count {
                let t = touchesPtr[i]
                array.append(RawTouch(
                    identifier: Int(t.identifier),
                    state: Int32(t.state.rawValue),
                    x: Double(t.normalizedVector.position.x),
                    y: Double(t.normalizedVector.position.y),
                    size: Double(t.size),
                    timestamp: timestamp
                ))
            }

            let now = CFAbsoluteTimeGetCurrent()
            service.lastFrameTimeLock.withLock { $0 = now }

            service.frameQueue.async {
                service.onFrame(deviceID, array)
            }
        }

        isStarted = true
        enumerateAndStartDevices()
        observeWakeNotification()
        startRetryTimerIfNeeded()
    }

    func stop() {
        guard isStarted else { return }
        isStarted = false

        retryTimer?.cancel()
        retryTimer = nil

        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
            self.wakeObserver = nil
        }

        for (_, dev) in startedDevices {
            MTBridgeStopAndUnregisterDevice(dev)
        }
        startedDevices.removeAll()
        startedDeviceIDs.removeAll()

        MTBridgeSetFrameHandler(nil)
        MultitouchService.sharedLock.withLock { $0 = nil }
        Log.input.info("MultitouchService stopped.")
    }

    func enumerateAndStartDevices() {
        guard let deviceList = MTBridgeCreateDeviceList()?.takeRetainedValue() else {
            Log.input.warning("MTDeviceCreateList returned nil")
            return
        }

        let count = CFArrayGetCount(deviceList)
        for i in 0..<count {
            guard let rawPtr = CFArrayGetValueAtIndex(deviceList, i) else { continue }
            let dev = UnsafeMutableRawPointer(mutating: rawPtr)
            let devID = MTBridgeDeviceGetID(dev)
            guard !startedDeviceIDs.contains(devID) else { continue }

            if MTBridgeRegisterAndStartDevice(dev) {
                startedDeviceIDs.insert(devID)
                startedDevices[devID] = dev
                let builtIn = MTBridgeDeviceIsBuiltIn(dev)
                Log.input.info("Started multitouch device id=\(devID) builtIn=\(builtIn)")
            }
        }
    }

    private func observeWakeNotification() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            Log.input.info("System woke from sleep; re-enumerating multitouch devices.")
            self.enumerateAndStartDevices()
        }
    }

    private func startRetryTimerIfNeeded() {
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 5.0, repeating: 5.0)
        timer.setEventHandler { [weak self] in
            guard let self, self.isStarted else { return }
            if self.startedDevices.isEmpty {
                self.enumerateAndStartDevices()
            }
        }
        timer.resume()
        retryTimer = timer
    }
}
