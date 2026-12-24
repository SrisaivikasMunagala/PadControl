import SwiftUI

struct OverlayView: View {
    var padState: PadState

    var body: some View {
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
                    Image(systemName: button.systemImage)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(isHighlighted || isActivated ? .primary : .secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(6)
    }

    private func strokePad(_ stroke: StrokeOverlayState) -> some View {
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
        .frame(width: 120, height: 90)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.25), radius: 10, y: 4)
    }
}
