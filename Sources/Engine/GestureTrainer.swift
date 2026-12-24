import Foundation
import Observation

@MainActor
@Observable
final class GestureTrainer {
    static let requiredSamples: Int = 3
    static let conflictThreshold: Double = 0.85

    var name: String = ""
    var action: PadAction = .missionControl
    var samples: [[StrokePoint]] = []
    var livePoints: [TouchPoint] = []
    var conflictingGestureName: String? = nil
    var overrideConflict: Bool = false
    var isArmed: Bool = false
    var targetSampleCount: Int

    private let existingBindings: [GestureBinding]
    private let excludedBindingID: UUID?

    init(existingBindings: [GestureBinding], editing binding: GestureBinding? = nil) {
        self.existingBindings = existingBindings
        self.excludedBindingID = binding?.id
        if let binding {
            self.name = binding.name
            self.action = binding.action
            self.samples = binding.samples
            self.targetSampleCount = binding.samples.count + 1
        } else {
            self.targetSampleCount = Self.requiredSamples
        }
    }

    var isCollecting: Bool {
        isArmed && samples.count < targetSampleCount
    }

    var isReadyToSave: Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, samples.count >= Self.requiredSamples else {
            return false
        }
        if conflictingGestureName != nil && !overrideConflict {
            return false
        }
        return true
    }

    func startRecording() {
        guard samples.count < targetSampleCount else { return }
        isArmed = true
    }

    func addSample(_ stroke: [StrokePoint]) {
        guard isCollecting else { return }
        guard stroke.count >= CentreClassifier.minStrokePointCount else { return }
        samples.append(stroke)
        livePoints = []
        if samples.count >= targetSampleCount {
            isArmed = false
        }
        checkConflicts()
    }

    func clearSamples() {
        samples.removeAll()
        livePoints = []
        conflictingGestureName = nil
        overrideConflict = false
        isArmed = false
        targetSampleCount = Self.requiredSamples
    }

    func checkConflicts() {
        let others = existingBindings.filter { $0.id != excludedBindingID }
        guard !others.isEmpty else {
            conflictingGestureName = nil
            return
        }

        var highestConflict: (name: String, score: Double)?
        for sample in samples {
            if let match = GestureRecognizer.bestScore(candidate: sample, against: others),
               match.score >= Self.conflictThreshold {
                if highestConflict == nil || match.score > highestConflict!.score {
                    highestConflict = (match.binding.name, match.score)
                }
            }
        }
        conflictingGestureName = highestConflict?.name
    }

    func buildBinding() -> GestureBinding {
        GestureBinding(
            id: excludedBindingID ?? UUID(),
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            samples: samples,
            action: action
        )
    }
}
