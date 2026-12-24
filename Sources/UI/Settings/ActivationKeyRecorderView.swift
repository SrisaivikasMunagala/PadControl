import AppKit
import CoreGraphics
import SwiftUI

extension ActivationKey {
    var displayString: String {
        if modifiers.isEmpty { return "None" }
        return modifiers.map(\.displayString).joined(separator: " + ")
    }
}

extension ModifierSpec {
    var displayString: String {
        let sidePrefix: String
        switch side {
        case .left: sidePrefix = "Left "
        case .right: sidePrefix = "Right "
        case .either: sidePrefix = ""
        }
        switch modifier {
        case .command: return "\(sidePrefix)⌘"
        case .option: return "\(sidePrefix)⌥"
        case .control: return "\(sidePrefix)⌃"
        case .shift: return "\(sidePrefix)⇧"
        case .fn: return "fn"
        }
    }
}

struct ActivationKeyRecorderView: View {
    @Binding var activationKey: ActivationKey
    var onChanged: (ActivationKey) -> Void = { _ in }

    @State private var isRecording = false
    @State private var peakModifiers: [ModifierSpec] = []
    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 8) {
            Button {
                toggleRecording()
            } label: {
                Text(buttonTitle)
                    .frame(minWidth: 160)
            }
            .buttonStyle(.bordered)
            .tint(isRecording ? .accentColor : nil)

            if activationKey != ActivationKey() {
                Button("Reset") {
                    let def = ActivationKey()
                    activationKey = def
                    onChanged(def)
                }
                .buttonStyle(.borderless)
                .font(.caption)
            }
        }
        .onDisappear {
            stopRecording()
        }
    }

    private var buttonTitle: String {
        if isRecording {
            if peakModifiers.isEmpty {
                return "Hold modifier(s)…"
            }
            return ActivationKey(modifiers: peakModifiers).displayString
        }
        return activationKey.displayString
    }

    private func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        peakModifiers = []
        monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
            guard let cgFlags = event.cgEvent?.flags else { return event }
            let current = Self.extractModifiers(from: cgFlags)
            if current.isEmpty {
                if !peakModifiers.isEmpty {
                    let recorded = ActivationKey(modifiers: peakModifiers)
                    activationKey = recorded
                    onChanged(recorded)
                    stopRecording()
                }
            } else {
                for spec in current where !peakModifiers.contains(spec) {
                    peakModifiers.append(spec)
                }
            }
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        peakModifiers = []
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }

    static func extractModifiers(from flags: CGEventFlags) -> [ModifierSpec] {
        var specs: [ModifierSpec] = []
        let raw = flags.rawValue

        if flags.contains(.maskCommand) {
            if (raw & 0x0000_0008) != 0 { specs.append(ModifierSpec(modifier: .command, side: .left)) }
            if (raw & 0x0000_0010) != 0 { specs.append(ModifierSpec(modifier: .command, side: .right)) }
            if (raw & 0x0000_0018) == 0 { specs.append(ModifierSpec(modifier: .command, side: .either)) }
        }
        if flags.contains(.maskAlternate) {
            if (raw & 0x0000_0020) != 0 { specs.append(ModifierSpec(modifier: .option, side: .left)) }
            if (raw & 0x0000_0040) != 0 { specs.append(ModifierSpec(modifier: .option, side: .right)) }
            if (raw & 0x0000_0060) == 0 { specs.append(ModifierSpec(modifier: .option, side: .either)) }
        }
        if flags.contains(.maskControl) {
            if (raw & 0x0000_0001) != 0 { specs.append(ModifierSpec(modifier: .control, side: .left)) }
            if (raw & 0x0000_2000) != 0 { specs.append(ModifierSpec(modifier: .control, side: .right)) }
            if (raw & 0x0000_2001) == 0 { specs.append(ModifierSpec(modifier: .control, side: .either)) }
        }
        if flags.contains(.maskShift) {
            if (raw & 0x0000_0002) != 0 { specs.append(ModifierSpec(modifier: .shift, side: .left)) }
            if (raw & 0x0000_0004) != 0 { specs.append(ModifierSpec(modifier: .shift, side: .right)) }
            if (raw & 0x0000_0006) == 0 { specs.append(ModifierSpec(modifier: .shift, side: .either)) }
        }
        if flags.contains(.maskSecondaryFn) {
            specs.append(ModifierSpec(modifier: .fn, side: .either))
        }

        return specs
    }
}
