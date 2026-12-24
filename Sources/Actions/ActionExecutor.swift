import AppKit
import CoreGraphics
import Foundation

protocol ActionExecuting {
    @MainActor func execute(_ action: PadAction)
}

@MainActor
final class ActionExecutor: ActionExecuting {
    func execute(_ action: PadAction) {
        switch action {
        // Media / System
        case .playPause:
            MediaKeyAction.post(.playPause)
        case .nextTrack:
            MediaKeyAction.post(.next)
        case .previousTrack:
            MediaKeyAction.post(.previous)
        case .muteToggle:
            MediaKeyAction.post(.mute)
        case .sleepDisplay:
            SystemAction.sleepDisplay()
        case .lockScreen:
            SystemAction.lockScreen()
        case .screenshotInteractive:
            KeyboardAction.post(keyCode: 21, flags: [.maskCommand, .maskShift]) // ⌘⇧4
        case .screenshotFull:
            KeyboardAction.post(keyCode: 20, flags: [.maskCommand, .maskShift]) // ⌘⇧3
        case .missionControl:
            let mcURL = URL(fileURLWithPath: "/System/Applications/Mission Control.app")
            if FileManager.default.fileExists(atPath: mcURL.path) {
                NSWorkspace.shared.open(mcURL)
            } else {
                KeyboardAction.post(keyCode: 126, flags: [.maskControl, .maskSecondaryFn])
            }
        case .appWindows:
            KeyboardAction.post(keyCode: 125, flags: [.maskControl, .maskSecondaryFn]) // ⌃↓
        case .showDesktop:
            KeyboardAction.post(keyCode: 103, flags: .maskSecondaryFn) // F11
        case .spotlight:
            KeyboardAction.post(keyCode: 49, flags: .maskCommand) // ⌘Space

        // Editing / Navigation
        case .copy:
            KeyboardAction.post(keyCode: 8, flags: .maskCommand) // ⌘C
        case .paste:
            KeyboardAction.post(keyCode: 9, flags: .maskCommand) // ⌘V
        case .cut:
            KeyboardAction.post(keyCode: 7, flags: .maskCommand) // ⌘X
        case .undo:
            KeyboardAction.post(keyCode: 6, flags: .maskCommand) // ⌘Z
        case .redo:
            KeyboardAction.post(keyCode: 6, flags: [.maskCommand, .maskShift]) // ⌘⇧Z
        case .selectAll:
            KeyboardAction.post(keyCode: 0, flags: .maskCommand) // ⌘A
        case .newTab:
            KeyboardAction.post(keyCode: 17, flags: .maskCommand) // ⌘T
        case .closeTab:
            KeyboardAction.post(keyCode: 13, flags: .maskCommand) // ⌘W
        case .nextTab:
            KeyboardAction.post(keyCode: 48, flags: .maskControl) // ⌃Tab
        case .browserBack:
            KeyboardAction.post(keyCode: 33, flags: .maskCommand) // ⌘[
        case .browserForward:
            KeyboardAction.post(keyCode: 30, flags: .maskCommand) // ⌘]
        case .reload:
            KeyboardAction.post(keyCode: 15, flags: .maskCommand) // ⌘R
        case .minimizeWindow:
            KeyboardAction.post(keyCode: 46, flags: .maskCommand) // ⌘M
        case .toggleFullScreen:
            KeyboardAction.post(keyCode: 3, flags: [.maskControl, .maskCommand]) // ⌃⌘F
        case .switchToLastApp:
            KeyboardAction.post(keyCode: 48, flags: .maskCommand) // ⌘Tab

        // Openers
        case .openApp(let bundleID):
            WorkspaceAction.openApp(bundleID: bundleID)
        case .openFile(let path):
            WorkspaceAction.openFile(path: path)
        case .openFolder(let path):
            WorkspaceAction.openFolder(path: path)
        case .openURL(let url):
            WorkspaceAction.openURL(url)

        // General
        case .keyboardShortcut(let shortcut):
            KeyboardAction.post(shortcut: shortcut)
        case .typeText(let text):
            KeyboardAction.typeText(text)
        case .runShortcut(let name):
            ShortcutAction.run(name: name)
        case .none:
            break
        }
    }
}
