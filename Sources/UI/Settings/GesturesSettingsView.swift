import SwiftUI

struct GesturesSettingsView: View {
    var store: Store
    var coordinator: AppCoordinator

    @State private var trainer: GestureTrainer?

    private var globalIndex: Int {
        store.selectedLayoutIndex
    }

    private var gestures: [GestureBinding] {
        store.layouts.indices.contains(globalIndex) ? store.layouts[globalIndex].gestures : []
    }

    var body: some View {
        VStack(spacing: 0) {
            EditingLayoutHeader(store: store)
            Divider()
            HStack {
                Text("Draw shapes in the centre of the trackpad while holding the activation key.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Add Gesture…") {
                    trainer = GestureTrainer(existingBindings: gestures)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()

            Divider()

            if gestures.isEmpty {
                ContentUnavailableView(
                    "No Custom Gestures",
                    systemImage: "scribble.variable",
                    description: Text("Click “Add Gesture…” to train a shape with 3 trackpad strokes.")
                )
            } else {
                List {
                    ForEach(gestures) { binding in
                        HStack(spacing: 12) {
                            PadActionIconView(
                                action: binding.action,
                                systemImage: binding.action.defaultSystemImage,
                                size: 20
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text(binding.name)
                                    .font(.headline)
                                Text("\(binding.action.displayName) • \(binding.samples.count) sample(s)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Draw again to improve") {
                                trainer = GestureTrainer(existingBindings: gestures, editing: binding)
                            }
                            Button(role: .destructive) {
                                deleteGesture(id: binding.id)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .sheet(item: Binding(
            get: { trainer.map { TrainerSheetItem(trainer: $0) } },
            set: { if $0 == nil { trainer = nil } }
        )) { item in
            GestureTrainerSheet(
                trainer: item.trainer,
                coordinator: coordinator,
                onCancel: {
                    trainer = nil
                },
                onSave: { binding in
                    saveGesture(binding)
                    trainer = nil
                }
            )
        }
    }

    private func saveGesture(_ binding: GestureBinding) {
        guard store.layouts.indices.contains(globalIndex) else { return }
        if let idx = store.layouts[globalIndex].gestures.firstIndex(where: { $0.id == binding.id }) {
            store.layouts[globalIndex].gestures[idx] = binding
        } else {
            store.layouts[globalIndex].gestures.append(binding)
        }
        store.saveLayouts()
    }

    private func deleteGesture(id: UUID) {
        guard store.layouts.indices.contains(globalIndex) else { return }
        store.layouts[globalIndex].gestures.removeAll { $0.id == id }
        store.saveLayouts()
    }
}

private struct TrainerSheetItem: Identifiable {
    let id = UUID()
    let trainer: GestureTrainer
}

private struct GestureTrainerSheet: View {
    @Bindable var trainer: GestureTrainer
    var coordinator: AppCoordinator
    var onCancel: () -> Void
    var onSave: (GestureBinding) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Train Gesture")
                .font(.headline)

            Text("Draw the shape \(GestureTrainer.requiredSamples) times directly on your trackpad below.")
                .font(.caption)
                .foregroundStyle(.secondary)

            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(.separator, lineWidth: 1)
                    )

                Canvas { context, size in
                    for sample in trainer.samples {
                        drawStroke(sample.map { TouchPoint(x: $0.x, y: $0.y, t: $0.t) }, in: size, context: &context, color: .secondary.opacity(0.35), width: 2)
                    }
                    if trainer.livePoints.count >= 2 {
                        drawStroke(trainer.livePoints, in: size, context: &context, color: .accentColor, width: 3)
                    }
                }
                .padding(8)

                if trainer.samples.isEmpty && trainer.livePoints.isEmpty {
                    Text(trainer.isArmed ? "Draw on your trackpad now…" : "Click Start, then draw on your trackpad")
                        .font(.caption)
                        .foregroundStyle(trainer.isArmed ? Color.accentColor : .secondary)
                }
            }
            .frame(height: 170)

            HStack {
                Text("Samples: \(trainer.samples.count) / \(trainer.targetSampleCount)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(trainer.samples.count >= trainer.targetSampleCount ? .green : .secondary)
                if trainer.samples.count >= trainer.targetSampleCount {
                    Text("• Done")
                        .font(.caption)
                        .foregroundStyle(.green)
                }
                Spacer()
                if trainer.samples.count < trainer.targetSampleCount {
                    Button(trainer.isArmed ? "Recording…" : "Start") {
                        trainer.startRecording()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(trainer.isArmed)
                }
                Button("Clear Samples") {
                    trainer.clearSamples()
                }
                .disabled(trainer.samples.isEmpty && !trainer.isArmed)
            }

            if let conflict = trainer.conflictingGestureName {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text("Too close to “\(conflict)”")
                        .font(.caption)
                    Spacer()
                    Toggle("Override", isOn: $trainer.overrideConflict)
                        .toggleStyle(.checkbox)
                        .font(.caption)
                }
                .padding(8)
                .background(.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
            }

            TextField("Gesture Name (e.g. Circle)", text: $trainer.name)
                .textFieldStyle(.roundedBorder)

            HStack {
                Text("Action")
                Spacer()
                ActionPickerView(action: $trainer.action)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    onCancel()
                }
                Button("Save") {
                    onSave(trainer.buildBinding())
                }
                .buttonStyle(.borderedProminent)
                .disabled(!trainer.isReadyToSave)
            }
        }
        .padding(20)
        .frame(width: 380)
        .onAppear {
            updateTrainingCaptureState()
        }
        .onChange(of: trainer.isCollecting) { _, _ in
            updateTrainingCaptureState()
        }
        .onDisappear {
            coordinator.endGestureTraining()
        }
    }

    private func updateTrainingCaptureState() {
        if trainer.isCollecting {
            coordinator.beginGestureTraining(
                onLivePoints: { points in
                    guard trainer.isCollecting else { return }
                    trainer.livePoints = points
                },
                onStrokeCompleted: { stroke in
                    trainer.addSample(stroke)
                }
            )
        } else {
            trainer.livePoints = []
            coordinator.endGestureTraining()
        }
    }

    private func drawStroke(_ points: [TouchPoint], in size: CGSize, context: inout GraphicsContext, color: Color, width: CGFloat) {
        guard points.count >= 2 else { return }
        var path = Path()
        for (i, pt) in points.enumerated() {
            let p = CGPoint(x: pt.x * size.width, y: (1.0 - pt.y) * size.height)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}
