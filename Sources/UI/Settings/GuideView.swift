import SwiftUI

struct GuideView: View {
    var store: Store
    var padState: PadState
    var permissionManager: PermissionManager
    var onNavigate: (SettingsTab) -> Void = { _ in }

    @State private var step: Int = 0
    @State private var didActivatePad = false
    @State private var didUseSlider = false
    @State private var didUseButton = false
    @State private var testClickCount = 0
    @State private var didDrawStroke = false

    private let totalSteps = 5

    var body: some View {
        VStack(spacing: 0) {
            progressHeader
            Divider()

            ScrollView {
                VStack(spacing: 20) {
                    stepContent
                }
                .padding(24)
            }

            Divider()
            footerNav
        }
        .onChange(of: padState.mode) { _, newMode in
            if newMode == .active { didActivatePad = true }
        }
        .onChange(of: padState.sliderOverlay) { _, newVal in
            if newVal != nil { didUseSlider = true }
        }
        .onChange(of: padState.buttonOverlay?.activatedIndex) { _, newVal in
            if newVal != nil { didUseButton = true }
        }
        .onChange(of: padState.strokeOverlay) { _, newVal in
            if let pts = newVal?.points, pts.count >= 8 { didDrawStroke = true }
        }
    }

    private var progressHeader: some View {
        HStack(spacing: 12) {
            Text("Interactive Walkthrough")
                .font(.headline)
            Spacer()
            HStack(spacing: 6) {
                ForEach(0..<totalSteps, id: \.self) { idx in
                    Button {
                        step = idx
                    } label: {
                        Circle()
                            .fill(idx == step ? Color.accentColor : (isStepCompleted(idx) ? Color.green : Color.secondary.opacity(0.3)))
                            .frame(width: 10, height: 10)
                    }
                    .buttonStyle(.plain)
                    .help("Step \(idx + 1)")
                }
            }
            Text("\(step + 1) / \(totalSteps)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case 0: permissionStep
        case 1: activationStep
        case 2: sliderStep
        case 3: buttonAndClickStep
        default: gestureAndTemplatesStep
        }
    }

    private var permissionStep: some View {
        stepCard(
            icon: padState.hasAccessibilityPermission ? "checkmark.shield.fill" : "hand.raised.fill",
            iconColor: padState.hasAccessibilityPermission ? .green : .orange,
            title: "Step 1: Grant Accessibility",
            subtitle: "PadControl needs Accessibility permission to freeze your pointer and send shortcuts while you hold your activation key."
        ) {
            VStack(spacing: 14) {
                statusBadge(
                    ok: padState.hasAccessibilityPermission,
                    okText: "Accessibility Granted — Ready!",
                    pendingText: "Waiting for Accessibility Permission"
                )

                if !padState.hasAccessibilityPermission {
                    HStack(spacing: 12) {
                        Button("Grant Accessibility…") {
                            permissionManager.requestPermissionAndOpenSettings()
                        }
                        .buttonStyle(.borderedProminent)

                        Button("Refresh") {
                            permissionManager.refresh()
                        }
                    }
                }
            }
        }
    }

    private var activationStep: some View {
        let isActive = padState.mode == .active
        let keyLabel = store.settings.activationKey.displayString

        return stepCard(
            icon: "command",
            iconColor: isActive ? .green : .accentColor,
            title: "Step 2: Hold \(keyLabel) to Activate",
            subtitle: "Hold your activation key now. Your cursor will freeze and the overlay will appear. Release to return to normal."
        ) {
            VStack(spacing: 16) {
                Text(keyLabel)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .padding(.horizontal, 24)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isActive ? Color.accentColor.opacity(0.25) : Color.secondary.opacity(0.12))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(isActive ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: 2)
                    )
                    .scaleEffect(isActive ? 1.05 : 1.0)
                    .animation(.easeOut(duration: 0.12), value: isActive)

                statusBadge(
                    ok: didActivatePad,
                    okText: isActive ? "Pad Mode Active!" : "Tested ✓ (Hold again anytime)",
                    pendingText: "Try holding \(keyLabel) now…"
                )
            }
        }
    }

    private var sliderStep: some View {
        let keyLabel = store.settings.activationKey.displayString

        return stepCard(
            icon: "slider.horizontal.3",
            iconColor: didUseSlider ? .green : .accentColor,
            title: "Step 3: Try an Edge Slider",
            subtitle: "Hold \(keyLabel) and slide 1 finger up or down along the left edge (Brightness) or right edge (Volume)."
        ) {
            VStack(spacing: 14) {
                interactiveTrackpadPreview(highlightLeft: true, highlightRight: true)

                if let slider = padState.sliderOverlay {
                    HStack(spacing: 8) {
                        Image(systemName: slider.symbolName)
                        Text(slider.label)
                            .fontWeight(.medium)
                        if let progress = slider.progress {
                            ProgressView(value: progress)
                                .frame(width: 120)
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(.caption.monospacedDigit())
                        }
                    }
                    .padding(10)
                    .background(.quaternary, in: Capsule())
                }

                statusBadge(
                    ok: didUseSlider,
                    okText: "Slider Detected ✓",
                    pendingText: "Hold \(keyLabel) and slide the left or right edge…"
                )
            }
        }
    }

    private var buttonAndClickStep: some View {
        let keyLabel = store.settings.activationKey.displayString

        return stepCard(
            icon: "hand.tap.fill",
            iconColor: (didUseButton || testClickCount > 0) ? .green : .accentColor,
            title: "Step 4: Tap Buttons & Click Through",
            subtitle: "Hold \(keyLabel) and tap the bottom edge for media controls, OR hover over the button below and quick-tap the centre of your trackpad."
        ) {
            VStack(spacing: 14) {
                interactiveTrackpadPreview(highlightBottom: true, highlightCentre: true)

                HStack(spacing: 12) {
                    Button("Click Me While Holding \(keyLabel)") {
                        testClickCount += 1
                    }
                    .buttonStyle(.borderedProminent)

                    if testClickCount > 0 {
                        Text("Clicked \(testClickCount)× ✓")
                            .font(.callout.bold())
                            .foregroundStyle(.green)
                    }
                }

                statusBadge(
                    ok: didUseButton || testClickCount > 0,
                    okText: "Button / Centre Tap Verified ✓",
                    pendingText: "Try tapping a bottom button or clicking the button above…"
                )
            }
        }
    }

    private var gestureAndTemplatesStep: some View {
        let keyLabel = store.settings.activationKey.displayString

        return stepCard(
            icon: "scribble.variable",
            iconColor: didDrawStroke ? .green : .accentColor,
            title: "Step 5: Draw & Customize",
            subtitle: "Hold \(keyLabel) and draw in the centre of your trackpad. Train your own shapes in Gestures, or pick from 40+ app presets in Layouts."
        ) {
            VStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(nsColor: .controlBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(.separator, lineWidth: 1)
                        )

                    if let stroke = padState.strokeOverlay, stroke.points.count >= 2 {
                        Canvas { context, size in
                            var path = Path()
                            for (i, pt) in stroke.points.enumerated() {
                                let p = CGPoint(x: pt.x * size.width, y: (1.0 - pt.y) * size.height)
                                if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
                            }
                            context.stroke(path, with: .color(.accentColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                        }
                        .padding(8)
                    } else {
                        Text("Hold \(keyLabel) and draw a shape in the centre")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 260, height: 110)

                HStack(spacing: 12) {
                    Button("Open Gestures Tab") {
                        onNavigate(.gestures)
                    }
                    Button("Browse Templates") {
                        onNavigate(.layouts)
                    }
                }

                statusBadge(
                    ok: didDrawStroke,
                    okText: "Stroke Captured ✓ — You're all set!",
                    pendingText: "Optional: draw a stroke while holding \(keyLabel)"
                )
            }
        }
    }

    private var footerNav: some View {
        HStack {
            Button("Back") {
                step = max(0, step - 1)
            }
            .disabled(step == 0)

            Spacer()

            if step < totalSteps - 1 {
                Button("Next") {
                    step = min(totalSteps - 1, step + 1)
                }
                .buttonStyle(.borderedProminent)
            } else {
                Button("Start Using PadControl") {
                    onNavigate(.pad)
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    private func isStepCompleted(_ idx: Int) -> Bool {
        switch idx {
        case 0: return padState.hasAccessibilityPermission
        case 1: return didActivatePad
        case 2: return didUseSlider
        case 3: return didUseButton || testClickCount > 0
        case 4: return didDrawStroke
        default: return false
        }
    }

    @ViewBuilder
    private func stepCard<Content: View>(
        icon: String,
        iconColor: Color,
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 36))
                .foregroundStyle(iconColor)

            Text(title)
                .font(.title3.bold())

            Text(subtitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)

            content()
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(.quaternary.opacity(0.25), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func statusBadge(ok: Bool, okText: String, pendingText: String) -> some View {
        Label(ok ? okText : pendingText, systemImage: ok ? "checkmark.circle.fill" : "circle.dashed")
            .font(.caption.weight(.medium))
            .foregroundStyle(ok ? .green : .secondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background((ok ? Color.green : Color.secondary).opacity(0.12), in: Capsule())
    }

    private func interactiveTrackpadPreview(
        highlightLeft: Bool = false,
        highlightRight: Bool = false,
        highlightBottom: Bool = false,
        highlightCentre: Bool = false
    ) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.separator, lineWidth: 1.5)
                )

            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(highlightLeft ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.08))
                        .frame(width: 34)
                        .overlay { Text("L").font(.caption2.bold()) }

                    RoundedRectangle(cornerRadius: 6)
                        .fill(highlightCentre ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.06))
                        .overlay {
                            Text(highlightCentre ? "Centre Tap / Draw" : "Centre")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }

                    RoundedRectangle(cornerRadius: 6)
                        .fill(highlightRight ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.08))
                        .frame(width: 34)
                        .overlay { Text("R").font(.caption2.bold()) }
                }

                RoundedRectangle(cornerRadius: 6)
                    .fill(highlightBottom ? Color.accentColor.opacity(0.28) : Color.secondary.opacity(0.08))
                    .frame(height: 24)
                    .overlay { Text("Bottom").font(.caption2) }
            }
            .padding(8)

            if let finger = padState.liveFingerPoint {
                GeometryReader { geo in
                    Circle()
                        .fill(Color.accentColor)
                        .frame(width: 10, height: 10)
                        .position(
                            x: min(max(finger.x, 0), 1) * geo.size.width,
                            y: (1.0 - min(max(finger.y, 0), 1)) * geo.size.height
                        )
                }
            }
        }
        .frame(width: 240, height: 140)
    }
}
