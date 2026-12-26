import SwiftUI

struct GuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                guideSection(
                    icon: "command",
                    title: "1. Hold to Activate",
                    items: [
                        "Hold your activation key (default: Right ⌘) to turn your trackpad into a control pad.",
                        "While held, your cursor freezes so you won't accidentally click anything.",
                        "Release the key at any time to return immediately to normal trackpad use.",
                        "Two-finger scrolling, pinch-to-zoom, and multi-finger gestures always pass through normally."
                    ]
                )

                guideSection(
                    icon: "rectangle.and.hand.point.up.left",
                    title: "2. Trackpad Zones (1 Finger)",
                    items: [
                        "Left & Right Edges: Slide up or down to adjust Brightness, Volume, Scroll, Zoom, Switch Apps, and more.",
                        "Bottom Edge: Slide left/right (when set to a slider) or tap/press media buttons (Previous, Play/Pause, Next).",
                        "Top Edge: Tap or physically press to trigger up to 8 custom buttons (empty by default—add yours in the Buttons tab).",
                        "Centre Area: Quick tap to click under the frozen cursor, or draw a trained gesture."
                    ]
                )

                guideSection(
                    icon: "scribble.variable",
                    title: "3. Custom Drawn Gestures",
                    items: [
                        "Go to the Gestures tab and click Add Gesture…",
                        "Click Start, draw the same shape 3 times on your trackpad, then pick a name and action and click Save.",
                        "Hold Right ⌘ and draw that shape in the centre of your trackpad to trigger the action."
                    ]
                )

                guideSection(
                    icon: "square.stack.3d.up",
                    title: "4. Per-App Layouts & Templates",
                    items: [
                        "In the Layouts tab, click Add App… to create a custom layout for any app (Safari, Xcode, Spotify, etc.).",
                        "Click Apply Template… to load ready-made shortcuts for 40+ apps and workflows.",
                        "PadControl automatically switches layouts as you switch apps—even while holding Right ⌘."
                    ]
                )

                guideSection(
                    icon: "eye",
                    title: "Tip: Try Full-Pad Overlay",
                    items: [
                        "In General → Overlay Mode, switch from Minimal to Full Pad to see a live map of all zones, button labels, and your finger position while learning your layout."
                    ]
                )
            }
            .padding(24)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("How to Use PadControl")
                .font(.title2.bold())
            Text("Turn your Mac trackpad into a temporary control pad whenever you hold a modifier key.")
                .foregroundStyle(.secondary)
        }
    }

    private func guideSection(icon: String, title: String, items: [String]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: icon)
                .font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(items, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Text("•")
                            .foregroundStyle(.secondary)
                        Text(item)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .font(.callout)
                }
            }
            .padding(.leading, 4)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
