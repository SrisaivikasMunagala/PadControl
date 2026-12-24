import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var store: Store
    var onActivationKeyChanged: (ActivationKey) -> Void = { _ in }

    var body: some View {
        Form {
            Section("Activation") {
                LabeledContent("Activation Key") {
                    ActivationKeyRecorderView(
                        activationKey: Binding(
                            get: { store.settings.activationKey },
                            set: {
                                store.settings.activationKey = $0
                                store.saveSettings()
                            }
                        ),
                        onChanged: onActivationKeyChanged
                    )
                }
                Toggle("Launch at login", isOn: Binding(
                    get: { store.settings.launchAtLogin },
                    set: { enabled in
                        if LaunchAtLogin.setEnabled(enabled) {
                            store.settings.launchAtLogin = enabled
                            store.saveSettings()
                        }
                    }
                ))
                if LaunchAtLogin.status == .requiresApproval {
                    Text("Requires approval in System Settings → General → Login Items.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Feedback") {
                Picker("Overlay Mode", selection: Binding(
                    get: { store.settings.overlayMode },
                    set: {
                        store.settings.overlayMode = $0
                        store.saveSettings()
                    }
                )) {
                    Text("Minimal").tag(OverlayMode.minimal)
                    Text("Full Pad").tag(OverlayMode.fullPad)
                    Text("Off").tag(OverlayMode.off)
                }

                Picker("Overlay Position", selection: Binding(
                    get: { store.settings.overlayPosition },
                    set: {
                        store.settings.overlayPosition = $0
                        store.saveSettings()
                    }
                )) {
                    Text("Bottom Centre").tag(OverlayPosition.bottomCentre)
                    Text("Beside Pointer").tag(OverlayPosition.besidePointer)
                }

                Toggle("Haptic Feedback", isOn: Binding(
                    get: { store.settings.hapticsEnabled },
                    set: {
                        store.settings.hapticsEnabled = $0
                        store.saveSettings()
                    }
                ))
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
