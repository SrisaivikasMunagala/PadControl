import SwiftUI

struct OverlayView: View {
    var padState: PadState

    var body: some View {
        Group {
            if let slider = padState.sliderOverlay {
                sliderPill(slider)
            } else {
                idlePill
            }
        }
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
}
