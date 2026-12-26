import SwiftUI

extension SliderAction {
    var displayName: String {
        switch self {
        case .volume: return "Volume"
        case .brightness: return "Display Brightness"
        case .keyboardBrightness: return "Keyboard Brightness"
        case .scroll: return "Scroll"
        case .zoom: return "Zoom"
        case .switchApps: return "Switch Apps"
        case .switchTabs: return "Switch Tabs"
        case .switchDesktops: return "Switch Desktops"
        case .undoRedo: return "Undo / Redo"
        case .mediaScrub: return "Media Scrub"
        case .customPair: return "Custom Shortcuts"
        }
    }
}

struct PadSettingsView: View {
    var store: Store

    private var globalIndex: Int {
        store.selectedLayoutIndex
    }

    private var layout: Layout {
        store.layouts.indices.contains(globalIndex) ? store.layouts[globalIndex] : Store.defaultGlobalLayout()
    }

    var body: some View {
        VStack(spacing: 0) {
            EditingLayoutHeader(store: store)
            Divider()
            ScrollView {
                VStack(spacing: 20) {
                    trackpadDiagram

                    Form {
                        sliderSection(title: "Left Slider", keyPath: \.leftSlider, defaultAction: .brightness)
                        sliderSection(title: "Right Slider", keyPath: \.rightSlider, defaultAction: .volume)
                        sliderSection(title: "Bottom Slider", keyPath: \.bottomSlider, defaultAction: .mediaScrub)
                    }
                    .formStyle(.grouped)
                }
                .padding()
            }
        }
    }

    private var trackpadDiagram: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.separator, lineWidth: 1.5)
                )

            VStack(spacing: 4) {
                // Top buttons band
                RoundedRectangle(cornerRadius: 6)
                    .fill(layout.buttons.isEmpty ? Color.secondary.opacity(0.08) : Color.accentColor.opacity(0.22))
                    .frame(height: 26)
                    .overlay {
                        Text(layout.buttons.isEmpty ? "Top Buttons (Off)" : "Top Buttons (\(layout.buttons.count))")
                            .font(.caption)
                            .foregroundStyle(layout.buttons.isEmpty ? .secondary : .primary)
                    }

                HStack(spacing: 4) {
                    // Left slider band
                    RoundedRectangle(cornerRadius: 6)
                        .fill(layout.leftSlider == nil ? Color.secondary.opacity(0.08) : Color.accentColor.opacity(0.22))
                        .frame(width: 44)
                        .overlay {
                            Text(layout.leftSlider?.action.displayName ?? "Off")
                                .font(.system(size: 9))
                                .multilineTextAlignment(.center)
                                .padding(2)
                        }

                    // Centre pad
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.secondary.opacity(0.08))
                        .overlay {
                            Text("Gestures / Click")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                    // Right slider band
                    RoundedRectangle(cornerRadius: 6)
                        .fill(layout.rightSlider == nil ? Color.secondary.opacity(0.08) : Color.accentColor.opacity(0.22))
                        .frame(width: 44)
                        .overlay {
                            Text(layout.rightSlider?.action.displayName ?? "Off")
                                .font(.system(size: 9))
                                .multilineTextAlignment(.center)
                                .padding(2)
                        }
                }

                // Bottom band
                RoundedRectangle(cornerRadius: 6)
                    .fill((layout.bottomButtons.isEmpty && layout.bottomSlider == nil) ? Color.secondary.opacity(0.08) : Color.accentColor.opacity(0.22))
                    .frame(height: 24)
                    .overlay {
                        Text(bottomBandLabel)
                            .font(.caption2)
                            .foregroundStyle((layout.bottomButtons.isEmpty && layout.bottomSlider == nil) ? .secondary : .primary)
                    }
            }
            .padding(8)
        }
        .frame(width: 280, height: 185)
    }

    private var bottomBandLabel: String {
        if !layout.bottomButtons.isEmpty {
            return "Bottom Buttons (\(layout.bottomButtons.count))"
        }
        if let bottom = layout.bottomSlider {
            return bottom.action.displayName
        }
        return "Bottom (Off)"
    }

    @ViewBuilder
    private func sliderSection(
        title: String,
        keyPath: WritableKeyPath<Layout, SliderConfig?>,
        defaultAction: SliderAction
    ) -> some View {
        let current = layout[keyPath: keyPath]
        Section(title) {
            Toggle("Enabled", isOn: Binding(
                get: { current != nil },
                set: { enabled in
                    updateLayout { l in
                        l[keyPath: keyPath] = enabled ? SliderConfig(action: defaultAction) : nil
                        if enabled && keyPath == \.bottomSlider {
                            l.bottomButtons = []
                        }
                    }
                }
            ))

            if let config = current {
                Picker("Action", selection: Binding(
                    get: { config.action },
                    set: { newAction in
                        updateLayout { l in
                            l[keyPath: keyPath]?.action = newAction
                        }
                    }
                )) {
                    ForEach(SliderAction.allCases, id: \.self) { action in
                        if action == .keyboardBrightness && !KeyboardBrightnessController.shared.isAvailable {
                            Text("\(action.displayName) (Unavailable on this Mac)")
                                .tag(action)
                                .disabled(true)
                        } else {
                            Text(action.displayName).tag(action)
                        }
                    }
                }

                if config.action == .keyboardBrightness && !KeyboardBrightnessController.shared.isAvailable {
                    Text("Keyboard backlight control is not available on this Mac.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if config.action == .customPair {
                    LabeledContent("Slide Up") {
                        ShortcutRecorderView(shortcut: Binding(
                            get: { config.customShortcutPositive },
                            set: { newVal in
                                updateLayout { l in
                                    l[keyPath: keyPath]?.customShortcutPositive = newVal
                                }
                            }
                        ))
                    }
                    LabeledContent("Slide Down") {
                        ShortcutRecorderView(shortcut: Binding(
                            get: { config.customShortcutNegative },
                            set: { newVal in
                                updateLayout { l in
                                    l[keyPath: keyPath]?.customShortcutNegative = newVal
                                }
                            }
                        ))
                    }
                }
            }
        }
    }

    private func updateLayout(_ mutate: (inout Layout) -> Void) {
        guard store.layouts.indices.contains(globalIndex) else { return }
        mutate(&store.layouts[globalIndex])
        store.saveLayouts()
    }
}
