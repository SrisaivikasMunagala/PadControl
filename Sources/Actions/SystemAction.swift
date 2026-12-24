import AudioToolbox
import CoreAudio
import CoreGraphics
import Foundation
import IOKit
import IOKit.graphics

enum SystemAction {
    // MARK: - Volume (CoreAudio)

    static func getVolume() -> Double? {
        guard let deviceID = defaultOutputDeviceID() else { return nil }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return nil }

        var volume: Float32 = 0
        var size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(deviceID, &address, 0, nil, &size, &volume)
        guard status == noErr else {
            Log.actions.error("CoreAudio getVolume failed: \(status)")
            return nil
        }
        return Double(min(1.0, max(0.0, volume)))
    }

    static func setVolume(_ value: Double) {
        guard let deviceID = defaultOutputDeviceID() else { return }
        let clamped = Float32(min(1.0, max(0.0, value)))

        // Unmute if currently muted
        var muteAddress = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyMute,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectHasProperty(deviceID, &muteAddress) {
            var isMuted: UInt32 = 0
            var muteSize = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(deviceID, &muteAddress, 0, nil, &muteSize, &isMuted) == noErr,
               isMuted != 0 {
                var unmute: UInt32 = 0
                AudioObjectSetPropertyData(deviceID, &muteAddress, 0, nil, muteSize, &unmute)
            }
        }

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(deviceID, &address) else { return }

        var vol = clamped
        let size = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectSetPropertyData(deviceID, &address, 0, nil, size, &vol)
        if status != noErr {
            Log.actions.error("CoreAudio setVolume failed: \(status)")
        }
    }

    private static func defaultOutputDeviceID() -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var deviceID = AudioDeviceID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
        guard status == noErr, deviceID != kAudioObjectUnknown else {
            return nil
        }
        return deviceID
    }

    // MARK: - Display Brightness (DisplayServices via dlopen, IOKit fallback)

    private typealias GetBrightnessFn = @convention(c) (CGDirectDisplayID, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetBrightnessFn = @convention(c) (CGDirectDisplayID, Float) -> Int32

    private final class DisplayServicesBridge: @unchecked Sendable {
        static let shared = DisplayServicesBridge()

        let getFn: GetBrightnessFn?
        let setFn: SetBrightnessFn?

        private init() {
            let path = "/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices"
            guard let handle = dlopen(path, RTLD_LAZY) else {
                Log.actions.warning("Failed to dlopen DisplayServices.framework; will use IOKit fallback.")
                self.getFn = nil
                self.setFn = nil
                return
            }
            if let getSym = dlsym(handle, "DisplayServicesGetBrightness") {
                self.getFn = unsafeBitCast(getSym, to: GetBrightnessFn.self)
            } else {
                self.getFn = nil
            }
            if let setSym = dlsym(handle, "DisplayServicesSetBrightness") {
                self.setFn = unsafeBitCast(setSym, to: SetBrightnessFn.self)
            } else {
                self.setFn = nil
            }
        }
    }

    static func getBrightness() -> Double? {
        if let getFn = DisplayServicesBridge.shared.getFn {
            var value: Float = 0
            if getFn(CGMainDisplayID(), &value) == 0 {
                return Double(min(1.0, max(0.0, value)))
            }
        }

        // IOKit fallback
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        let service = IOIteratorNext(iterator)
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }

        var value: Float = 0
        let err = IODisplayGetFloatParameter(service, 0, kIODisplayBrightnessKey as CFString, &value)
        guard err == kIOReturnSuccess else { return nil }
        return Double(min(1.0, max(0.0, value)))
    }

    static func setBrightness(_ value: Double) {
        let clamped = Float(min(1.0, max(0.0, value)))
        if let setFn = DisplayServicesBridge.shared.setFn {
            if setFn(CGMainDisplayID(), clamped) == 0 {
                return
            }
        }

        // IOKit fallback
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IODisplayConnect"), &iterator) == KERN_SUCCESS else {
            return
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            IODisplaySetFloatParameter(service, 0, kIODisplayBrightnessKey as CFString, clamped)
            IOObjectRelease(service)
            service = IOIteratorNext(iterator)
        }
    }

    // MARK: - Power / Screen

    static func sleepDisplay() {
        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
            process.arguments = ["displaysleepnow"]
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus != 0 {
                    Log.actions.error("pmset displaysleepnow exited with status \(process.terminationStatus)")
                }
            } catch {
                Log.actions.error("Failed to run pmset displaysleepnow: \(error.localizedDescription)")
            }
        }
    }

    static func lockScreen() {
        // ⌘⌃Q (keyCode 12 = Q)
        KeyboardAction.post(keyCode: 12, flags: [.maskCommand, .maskControl])
    }
}
