import Foundation
import IOKit

final class KeyboardBrightnessController: @unchecked Sendable {
    static let shared = KeyboardBrightnessController()

    let isAvailable: Bool
    private let clientObject: NSObject?

    private init() {
        var resolvedClient: NSObject? = nil
        var available = false

        let cbPath = "/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness"
        if dlopen(cbPath, RTLD_LAZY) != nil,
           let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type {
            let instance = cls.init()
            let getSel = NSSelectorFromString("brightnessForKeyboard:")
            let setSel = NSSelectorFromString("setBrightness:forKeyboard:")
            if instance.responds(to: getSel) && instance.responds(to: setSel) {
                typealias GetFn = @convention(c) (AnyObject, Selector, UInt64) -> Float
                let imp = instance.method(for: getSel)
                let fn = unsafeBitCast(imp, to: GetFn.self)
                let val = fn(instance, getSel, 1)
                if val >= 0.0 && val <= 1.0 {
                    resolvedClient = instance
                    available = true
                    Log.actions.info("KeyboardBrightnessController available via CoreBrightness (initial=\(val)).")
                }
            }
        }

        if !available {
            let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleLMUController"))
            if service != 0 {
                IOObjectRelease(service)
            }
            Log.actions.info("KeyboardBrightnessController unavailable on this Mac.")
        }

        self.clientObject = resolvedClient
        self.isAvailable = available
    }

    func getBrightness() -> Double? {
        guard isAvailable, let clientObject else { return nil }
        let sel = NSSelectorFromString("brightnessForKeyboard:")
        typealias GetFn = @convention(c) (AnyObject, Selector, UInt64) -> Float
        let imp = clientObject.method(for: sel)
        let fn = unsafeBitCast(imp, to: GetFn.self)
        let val = fn(clientObject, sel, 1)
        guard val >= 0.0 && val <= 1.0 else { return nil }
        return Double(val)
    }

    func setBrightness(_ value: Double) {
        guard isAvailable, let clientObject else { return }
        let clamped = Float(min(1.0, max(0.0, value)))
        let sel = NSSelectorFromString("setBrightness:forKeyboard:")
        typealias SetFn = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
        let imp = clientObject.method(for: sel)
        let fn = unsafeBitCast(imp, to: SetFn.self)
        _ = fn(clientObject, sel, clamped, 1)
    }
}
