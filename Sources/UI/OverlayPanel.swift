import AppKit
import SwiftUI

@MainActor
final class OverlayPanel {
    private let panel: NSPanel
    private let padState: PadState

    init(padState: PadState) {
        self.padState = padState

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 96),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.ignoresMouseEvents = true
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.alphaValue = 0

        let hosting = NSHostingView(rootView: OverlayView(padState: padState))
        hosting.frame = NSRect(x: 0, y: 0, width: 220, height: 96)
        panel.contentView = hosting

        self.panel = panel
    }

    func show(mode: OverlayMode, position: OverlayPosition, pointerLocation: CGPoint) {
        guard mode != .off else { return }

        let size = (mode == .fullPad) ? NSSize(width: 340, height: 240) : NSSize(width: 220, height: 96)
        panel.contentView?.frame = NSRect(origin: .zero, size: size)
        let origin = calculateOrigin(size: size, position: position, pointerLocation: pointerLocation)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1.0
        }
    }

    func hide() {
        guard panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.padState.mode == .off else { return }
                self.panel.orderOut(nil)
            }
        })
    }

    private func calculateOrigin(size: NSSize, position: OverlayPosition, pointerLocation: CGPoint) -> NSPoint {
        let screen = screenContaining(cgPoint: pointerLocation) ?? NSScreen.main ?? NSScreen.screens.first
        guard let screen else {
            return NSPoint(x: 200, y: 100)
        }

        let visible = screen.visibleFrame
        switch position {
        case .bottomCentre:
            let x = visible.midX - (size.width / 2.0)
            let y = visible.minY + 24.0
            return NSPoint(x: x, y: y)

        case .besidePointer:
            // Convert CG top-left coordinates to AppKit bottom-left coordinates
            let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
            let appKitY = primaryHeight - pointerLocation.y
            let rawX = pointerLocation.x + 24.0
            let rawY = appKitY - size.height - 24.0
            let clampedX = min(max(rawX, visible.minX + 8), visible.maxX - size.width - 8)
            let clampedY = min(max(rawY, visible.minY + 8), visible.maxY - size.height - 8)
            return NSPoint(x: clampedX, y: clampedY)
        }
    }

    private func screenContaining(cgPoint: CGPoint) -> NSScreen? {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        let appKitPoint = NSPoint(x: cgPoint.x, y: primaryHeight - cgPoint.y)
        return NSScreen.screens.first { $0.frame.contains(appKitPoint) }
    }
}
