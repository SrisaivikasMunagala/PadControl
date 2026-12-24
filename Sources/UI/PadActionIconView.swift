import AppKit
import SwiftUI

struct PadActionIconView: View {
    let action: PadAction
    let systemImage: String
    var size: CGFloat = 16

    var body: some View {
        if case .openApp(let bundleID) = action,
           let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: systemImage)
                .font(.system(size: size * 0.88, weight: .semibold))
                .frame(width: size, height: size)
        }
    }
}
