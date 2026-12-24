import SwiftUI

struct OverlayView: View {
    var padState: PadState

    var body: some View {
        Group {
            if padState.overlayMode == .fullPad {
                fullPadView
            } else {
                minimalView
            }
        }
    }

    private var minimalView: some View {
        ZStack(alignment: .bottom) {
            if let stroke = padState.strokeOverlay {
                strokePad(stroke)
            } else if let slider = padState.sliderOverlay {
                pillContainer { sliderPill(slider) }
            } else if let buttonState = padState.buttonOverlay {
                pillContainer { buttonPill(buttonState) }
            } else {
                pillContainer { idlePill }
            }
        }
        .frame(width: 220, height: 96, alignment: .bottom)
    }

    private var fullPadView: some View {
        let layout = padState.activeLayout
        return ZStack {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(.white.opacity(0.22), lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.28), radius: 12, y: 6)

            VStack(spacing: 4) {
                if !layout.buttons.isEmpty {
                    fullPadButtonRow(layout.buttons)
                        .frame(height: 30)
                }

                HStack(spacing: 4) {
                    if let left = layout.leftSlider {
                        fullPadSliderStrip(title: left.action.displayName)
                            .frame(width: 42)
                    }

                    ZStack {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(.primary.opacity(0.05))

                        if let stroke = padState.strokeOverlay {
                            strokeCanvas(stroke)
                        } else if let slider = padState.sliderOverlay {
                            sliderPill(slider)
                                .padding(.horizontal, 8)
                        } else {
                            VStack(spacing: 4) {
                                Text(layout.name)
                                    .font(.system(size: 13, weight: .semibold))
                                Text("Draw or Tap")
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    if let right = layout.rightSlider {
                        fullPadSliderStrip(title: right.action.displayName)
                            .frame(width: 42)
                    }
                }

                if !layout.bottomButtons.isEmpty {
                    fullPadButtonRow(layout.bottomButtons)
                        .frame(height: 30)
                } else if let bottom = layout.bottomSlider {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.primary.opacity(0.08))
                        .frame(height: 26)
                        .overlay {
                            Text(bottom.action.displayName)
                                .font(.system(size: 10, weight: .medium))
                        }
                }
            }
            .padding(10)

            if let finger = padState.liveFingerPoint {
                GeometryReader { geo in
                    Circle()
                        .fill(Color.accentColor.opacity(0.85))
                        .frame(width: 12, height: 12)
                        .shadow(color: Color.accentColor.opacity(0.5), radius: 4)
                        .position(
                            x: min(max(finger.x, 0), 1) * geo.size.width,
                            y: (1.0 - min(max(finger.y, 0), 1)) * geo.size.height
                        )
                }
            }
        }
        .frame(width: 340, height: 240)
    }

    private func fullPadButtonRow(_ buttons: [ButtonConfig]) -> some View {
        HStack(spacing: 4) {
            ForEach(buttons) { button in
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(.primary.opacity(0.08))
                    .overlay {
                        HStack(spacing: 4) {
                            PadActionIconView(action: button.action, systemImage: button.systemImage, size: 13)
                            if buttons.count <= 4 {
                                Text(button.label)
                                    .font(.system(size: 10, weight: .medium))
                                    .lineLimit(1)
                            }
                        }
                        .padding(.horizontal, 4)
                    }
            }
        }
    }

    private func fullPadSliderStrip(title: String) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(.primary.opacity(0.08))
            .overlay {
                Text(title)
                    .font(.system(size: 9, weight: .medium))
                    .multilineTextAlignment(.center)
                    .padding(2)
            }
    }

    private func pillContainer<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(width: 220, height: 48)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay(
                Capsule()
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
    }

    private var idlePill: some View {
        HStack(spacing: 8) {
            Image(systemName: "rectangle.and.hand.point.up.left")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.secondary)
            Text(padState.currentLayoutName)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 14)
    }

    private func sliderPill(_ slider: SliderOverlayState) -> some View {
        HStack(spacing: 10) {
            Image(systemName: slider.symbolName)
                .font(.system(size: 15, weight: .semibold))
                .frame(width: 20)

            if let progress = slider.progress {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(.primary.opacity(0.18))
                        Capsule()
                            .fill(.primary)
                            .frame(width: max(4, geo.size.width * min(1, max(0, progress))))
                    }
                }
                .frame(height: 6)

                Text("\(Int((progress * 100).rounded()))%")
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .frame(width: 38, alignment: .trailing)
            } else {
                Text(slider.label)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Spacer()
            }
        }
        .padding(.horizontal, 14)
    }

    private func buttonPill(_ state: ButtonOverlayState) -> some View {
        HStack(spacing: 4) {
            ForEach(Array(state.buttons.enumerated()), id: \.element.id) { index, button in
                let isActivated = state.activatedIndex == index
                let isHighlighted = state.highlightedIndex == index
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isActivated ? Color.accentColor.opacity(0.45) : (isHighlighted ? Color.primary.opacity(0.16) : Color.clear))
                    PadActionIconView(action: button.action, systemImage: button.systemImage, size: 18)
                        .foregroundStyle(isHighlighted || isActivated ? .primary : .secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(6)
    }

    private func strokePad(_ stroke: StrokeOverlayState) -> some View {
        strokeCanvas(stroke)
            .frame(width: 120, height: 90)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
    }

    private func strokeCanvas(_ stroke: StrokeOverlayState) -> some View {
        ZStack(alignment: .bottom) {
            Canvas { context, size in
                guard stroke.points.count >= 2 else { return }
                var path = Path()
                for (index, pt) in stroke.points.enumerated() {
                    let cgPt = CGPoint(
                        x: pt.x * size.width,
                        y: (1.0 - pt.y) * size.height
                    )
                    if index == 0 {
                        path.move(to: cgPt)
                    } else {
                        path.addLine(to: cgPt)
                    }
                }
                context.stroke(
                    path,
                    with: .color(.primary),
                    style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
                )
            }
            .padding(8)

            if let label = stroke.recognizedLabel {
                Text(label)
                    .font(.system(size: 11, weight: .semibold))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.bottom, 6)
            }
        }
    }
}
