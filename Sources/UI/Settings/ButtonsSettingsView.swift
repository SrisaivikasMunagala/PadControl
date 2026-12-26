import SwiftUI

struct ButtonsSettingsView: View {
    enum ButtonRow: String, CaseIterable {
        case top = "Top Row"
        case bottom = "Bottom Row"
    }

    var store: Store
    @State private var selectedRow: ButtonRow = .bottom

    private let curatedSymbols = [
        "playpause.fill", "backward.fill", "forward.fill", "speaker.slash.fill",
        "doc.on.doc", "doc.on.clipboard", "scissors", "arrow.uturn.backward",
        "plus.square", "xmark.square", "chevron.left", "chevron.right",
        "arrow.clockwise", "magnifyingglass", "rectangle.3.group", "camera.viewfinder",
        "lock.fill", "moon.fill", "sparkles", "keyboard", "globe", "folder"
    ]

    private var globalIndex: Int {
        store.selectedLayoutIndex
    }

    private var buttons: [ButtonConfig] {
        guard store.layouts.indices.contains(globalIndex) else { return [] }
        switch selectedRow {
        case .top: return store.layouts[globalIndex].buttons
        case .bottom: return store.layouts[globalIndex].bottomButtons
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            EditingLayoutHeader(store: store)
            Divider()
            HStack(spacing: 16) {
                Picker("Row", selection: $selectedRow) {
                    ForEach(ButtonRow.allCases, id: \.self) { row in
                        Text(row.rawValue).tag(row)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 200)

                Stepper("Buttons: \(buttons.count)", value: Binding(
                    get: { buttons.count },
                    set: { setButtonCount($0) }
                ), in: 0...8)

                Spacer()

                if buttons.isEmpty {
                    Text("\(selectedRow.rawValue) disabled")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()

            Divider()

            if buttons.isEmpty {
                ContentUnavailableView(
                    "No \(selectedRow.rawValue) Buttons",
                    systemImage: "rectangle.grid.3x1",
                    description: Text("Increase the button count above to enable \(selectedRow.rawValue.lowercased()) buttons.")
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
                    PadActionIconView(action: button.action, systemImage: button.systemImage, size: 18)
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
        var current = buttons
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
        switch selectedRow {
        case .top:
            store.layouts[globalIndex].buttons = current
        case .bottom:
            store.layouts[globalIndex].bottomButtons = current
            if !current.isEmpty {
                store.layouts[globalIndex].bottomSlider = nil
            }
        }
        store.saveLayouts()
    }

    private func updateButton(at index: Int, _ mutate: (inout ButtonConfig) -> Void) {
        guard store.layouts.indices.contains(globalIndex) else { return }
        switch selectedRow {
        case .top:
            guard store.layouts[globalIndex].buttons.indices.contains(index) else { return }
            mutate(&store.layouts[globalIndex].buttons[index])
        case .bottom:
            guard store.layouts[globalIndex].bottomButtons.indices.contains(index) else { return }
            mutate(&store.layouts[globalIndex].bottomButtons[index])
        }
        store.saveLayouts()
    }
}
