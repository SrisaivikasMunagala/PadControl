import SwiftUI

struct ButtonsSettingsView: View {
    var store: Store

    private let curatedSymbols = [
        "playpause.fill", "backward.fill", "forward.fill", "speaker.slash.fill",
        "doc.on.doc", "doc.on.clipboard", "scissors", "arrow.uturn.backward",
        "plus.square", "xmark.square", "chevron.left", "chevron.right",
        "arrow.clockwise", "magnifyingglass", "rectangle.3.group", "camera.viewfinder",
        "lock.fill", "moon.fill", "sparkles", "keyboard", "globe", "folder"
    ]

    private var globalIndex: Int {
        store.layouts.firstIndex(where: { $0.appBundleID == nil }) ?? 0
    }

    private var buttons: [ButtonConfig] {
        store.layouts.indices.contains(globalIndex) ? store.layouts[globalIndex].buttons : []
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Stepper("Top Buttons: \(buttons.count)", value: Binding(
                    get: { buttons.count },
                    set: { setButtonCount($0) }
                ), in: 0...8)
                Spacer()
                if buttons.isEmpty {
                    Text("Top band disabled")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()

            Divider()

            if buttons.isEmpty {
                ContentUnavailableView(
                    "No Top Buttons",
                    systemImage: "rectangle.grid.3x1",
                    description: Text("Increase the button count above to enable top-edge buttons.")
                )
            } else {
                List {
                    ForEach(Array(buttons.enumerated()), id: \.element.id) { index, button in
                        buttonRow(index: index, button: button)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func buttonRow(index: Int, button: ButtonConfig) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Menu {
                    ForEach(curatedSymbols, id: \.self) { sym in
                        Button {
                            updateButton(at: index) { $0.systemImage = sym }
                        } label: {
                            Label(sym, systemImage: sym)
                        }
                    }
                } label: {
                    Image(systemName: button.systemImage)
                        .frame(width: 24, height: 24)
                }
                .frame(width: 44)

                TextField("Label", text: Binding(
                    get: { button.label },
                    set: { newLabel in
                        updateButton(at: index) { $0.label = newLabel }
                    }
                ))
                .textFieldStyle(.roundedBorder)
                .frame(width: 140)

                ActionPickerView(action: Binding(
                    get: { button.action },
                    set: { newAction in
                        updateButton(at: index) { b in
                            let oldDefault = b.action.displayName
                            b.action = newAction
                            if b.label == oldDefault || b.label.isEmpty {
                                b.label = newAction.displayName
                            }
                            b.systemImage = newAction.defaultSystemImage
                        }
                    }
                ))

                Spacer()
            }

            if buttons.count <= 3 {
                HStack {
                    Text("Width")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Slider(
                        value: Binding(
                            get: { button.widthFraction ?? (1.0 / Double(buttons.count)) },
                            set: { newWidth in
                                updateButton(at: index) { $0.widthFraction = newWidth }
                            }
                        ),
                        in: 0.15...0.70
                    )
                    Text("\(Int(((button.widthFraction ?? (1.0 / Double(buttons.count))) * 100).rounded()))%")
                        .font(.caption.monospacedDigit())
                        .frame(width: 36, alignment: .trailing)
                }
            }
        }
        .padding(.vertical, 4)
    }

    private func setButtonCount(_ newCount: Int) {
        guard store.layouts.indices.contains(globalIndex) else { return }
        var current = store.layouts[globalIndex].buttons
        if newCount > current.count {
            while current.count < newCount {
                current.append(ButtonConfig(
                    action: .none,
                    label: "Button \(current.count + 1)",
                    systemImage: "circle.dashed"
                ))
            }
        } else if newCount < current.count {
            current.removeLast(current.count - newCount)
        }
        store.layouts[globalIndex].buttons = current
        store.saveLayouts()
    }

    private func updateButton(at index: Int, _ mutate: (inout ButtonConfig) -> Void) {
        guard store.layouts.indices.contains(globalIndex),
              store.layouts[globalIndex].buttons.indices.contains(index) else {
            return
        }
        mutate(&store.layouts[globalIndex].buttons[index])
        store.saveLayouts()
    }
}
