import Foundation

private let logQueue = DispatchQueue(label: "com.example.padcontrol.spike.log")

private func handleFrame(
    device: MTDeviceRef?,
    touches: UnsafePointer<MTTouch>?,
    numTouches: Int32,
    timestamp: Double,
    frame: Int32
) {
    guard let device, let touches, numTouches > 0 else { return }

    let deviceID = MTBridgeDeviceGetID(device)
    let isBuiltIn = MTBridgeDeviceIsBuiltIn(device)
    let count = Int(numTouches)

    var snapshot: [(id: Int32, state: Int32, x: Float, y: Float, size: Float, major: Float, minor: Float, density: Float)] = []
    snapshot.reserveCapacity(count)

    for i in 0..<count {
        let t = touches[i]
        snapshot.append((
            id: t.identifier,
            state: Int32(t.state.rawValue),
            x: t.normalizedVector.position.x,
            y: t.normalizedVector.position.y,
            size: t.size,
            major: t.majorAxis,
            minor: t.minorAxis,
            density: t.density
        ))
    }

    logQueue.async {
        let kind = isBuiltIn ? "BuiltIn" : "External"
        let parts = snapshot.map { t in
            String(
                format: "[id=%d st=%d pos=(%.3f,%.3f) size=%.3f maj=%.2f min=%.2f dens=%.2f]",
                t.id, t.state, t.x, t.y, t.size, t.major, t.minor, t.density
            )
        }.joined(separator: " ")
        print(String(format: "dev=%llu(%@) frame=%d n=%d %@", deviceID, kind, frame, count, parts))
        fflush(stdout)
    }
}

guard MTBridgeLoadFramework() else {
    fputs("ERROR: Failed to dlopen MultitouchSupport.framework\n", stderr)
    exit(1)
}

guard let deviceList = MTBridgeCreateDeviceList()?.takeRetainedValue() else {
    fputs("ERROR: MTDeviceCreateList returned nil\n", stderr)
    exit(1)
}

let deviceCount = CFArrayGetCount(deviceList)
print("Discovered \(deviceCount) multitouch device(s). sizeof(MTTouch) = \(MemoryLayout<MTTouch>.size)")
fflush(stdout)

if deviceCount == 0 {
    fputs("No multitouch devices found.\n", stderr)
    exit(1)
}

MTBridgeSetFrameHandler(handleFrame)

var startedDevices: [MTDeviceRef] = []
for i in 0..<deviceCount {
    guard let rawPtr = CFArrayGetValueAtIndex(deviceList, i) else { continue }
    let dev = UnsafeMutableRawPointer(mutating: rawPtr)
    let devID = MTBridgeDeviceGetID(dev)
    let builtIn = MTBridgeDeviceIsBuiltIn(dev)
    let ok = MTBridgeRegisterAndStartDevice(dev)
    print("  Device[\(i)]: id=\(devID) builtIn=\(builtIn) started=\(ok) running=\(MTBridgeDeviceIsRunning(dev))")
    if ok {
        startedDevices.append(dev)
    }
}
fflush(stdout)

print("Listening for touches... (Ctrl+C to quit)")
fflush(stdout)

if let idx = CommandLine.arguments.firstIndex(of: "--duration"),
   idx + 1 < CommandLine.arguments.count,
   let seconds = Double(CommandLine.arguments[idx + 1]) {
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
        for dev in startedDevices {
            MTBridgeStopAndUnregisterDevice(dev)
        }
        print("Done after \(seconds)s.")
        exit(0)
    }
}

RunLoop.main.run()
