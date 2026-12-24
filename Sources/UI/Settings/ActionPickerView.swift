import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension PadAction {
    var displayName: String {
        switch self {
        case .playPause: return "Play / Pause"
        case .nextTrack: return "Next Track"
        case .previousTrack: return "Previous Track"
        case .muteToggle: return "Mute Toggle"
        case .sleepDisplay: return "Sleep Display"
        case .lockScreen: return "Lock Screen"
        case .screenshotInteractive: return "Screenshot (Selection)"
        case .screenshotFull: return "Screenshot (Full)"
        case .missionControl: return "Mission Control"
        case .appWindows: return "App Windows"
        case .showDesktop: return "Show Desktop"
        case .spotlight: return "Spotlight"
        case .copy: return "Copy"
        case .paste: return "Paste"
        case .cut: return "Cut"
        case .undo: return "Undo"
        case .redo: return "Redo"
        case .selectAll: return "Select All"
        case .newTab: return "New Tab"
        case .closeTab: return "Close Tab"
        case .nextTab: return "Next Tab"
        case .browserBack: return "Browser Back"
        case .browserForward: return "Browser Forward"
        case .reload: return "Reload"
        case .minimizeWindow: return "Minimize Window"
        case .toggleFullScreen: return "Toggle Full Screen"
        case .switchToLastApp: return "Switch to Last App"
        case .openApp(let bundleID):
            if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                return "Open \(url.deletingPathExtension().lastPathComponent)"
            }
            return "Open App (\(bundleID))"
        case .openFile(let path):
            return "Open File: \(URL(fileURLWithPath: path).lastPathComponent)"
        case .openFolder(let path):
            return "Open Folder: \(URL(fileURLWithPath: path).lastPathComponent)"
        case .openURL(let url):
            return "Open URL: \(url)"
        case .keyboardShortcut(let shortcut):
            return "Shortcut: \(shortcut.displayString)"
        case .typeText(let text):
            let preview = text.count > 16 ? String(text.prefix(16)) + "…" : text
            return "Type: \(preview)"
        case .runShortcut(let name):
            return "Run Shortcut: \(name)"
        case .none:
            return "None"
        }
    }

    var defaultSystemImage: String {
        switch self {
        case .playPause: return "playpause.fill"
        case .nextTrack: return "forward.fill"
        case .previousTrack: return "backward.fill"
        case .muteToggle: return "speaker.slash.fill"
        case .sleepDisplay: return "moon.fill"
        case .lockScreen: return "lock.fill"
        case .screenshotInteractive, .screenshotFull: return "camera.viewfinder"
        case .missionControl: return "rectangle.3.group"
        case .appWindows: return "macwindow.on.rectangle"
        case .showDesktop: return "menubar.dock.rectangle"
        case .spotlight: return "magnifyingglass"
        case .copy: return "doc.on.doc"
        case .paste: return "doc.on.clipboard"
        case .cut: return "scissors"
        case .undo: return "arrow.uturn.backward"
        case .redo: return "arrow.uturn.forward"
        case .selectAll: return "selection.pin.in.out"
        case .newTab: return "plus.square"
        case .closeTab: return "xmark.square"
        case .nextTab: return "arrow.right.square"
        case .browserBack: return "chevron.left"
        case .browserForward: return "chevron.right"
        case .reload: return "arrow.clockwise"
        case .minimizeWindow: return "minus.square"
        case .toggleFullScreen: return "arrow.up.left.and.arrow.down.right"
        case .switchToLastApp: return "arrow.left.arrow.right"
        case .openApp: return "app.badge"
        case .openFile: return "doc"
        case .openFolder: return "folder"
        case .openURL: return "globe"
        case .keyboardShortcut: return "keyboard"
        case .typeText: return "text.cursor"
        case .runShortcut: return "sparkles"
        case .none: return "circle.dashed"
        }
    }
}

struct ActionPickerView: View {
    @Binding var action: PadAction

    @State private var activePrompt: PromptKind?
    @State private var textInput: String = ""
    @State private var recordedShortcut: KeyShortcut?

    private enum PromptKind: Identifiable {
        case openURL, typeText, runShortcut, keyboardShortcut

        var id: Int {
            switch self {
            case .openURL: return 1
            case .typeText: return 2
            case .runShortcut: return 3
            case .keyboardShortcut: return 4
            }
        }
    }

    var body: some View {
        Menu {
            Section("Media & System") {
                actionButton(.playPause)
                actionButton(.nextTrack)
                actionButton(.previousTrack)
                actionButton(.muteToggle)
                Divider()
                actionButton(.missionControl)
                actionButton(.appWindows)
                actionButton(.showDesktop)
                actionButton(.spotlight)
                Divider()
                actionButton(.screenshotInteractive)
                actionButton(.screenshotFull)
                actionButton(.sleepDisplay)
                actionButton(.lockScreen)
            }

            Section("Editing") {
                actionButton(.copy)
                actionButton(.paste)
                actionButton(.cut)
                actionButton(.undo)
                actionButton(.redo)
                actionButton(.selectAll)
            }

            Section("Browser & Windows") {
                actionButton(.newTab)
                actionButton(.closeTab)
                actionButton(.nextTab)
                actionButton(.browserBack)
                actionButton(.browserForward)
                actionButton(.reload)
                Divider()
                actionButton(.minimizeWindow)
                actionButton(.toggleFullScreen)
                actionButton(.switchToLastApp)
            }

            Section("Openers") {
                Button("Open App…") { pickApp() }
                Button("Open File…") { pickFile() }
                Button("Open Folder…") { pickFolder() }
                Button("Open URL…") {
                    textInput = "https://"
                    activePrompt = .openURL
                }
            }

            Section("General") {
                Button("Keyboard Shortcut…") {
                    if case .keyboardShortcut(let existing) = action {
                        recordedShortcut = existing
                    } else {
                        recordedShortcut = nil
                    }
                    activePrompt = .keyboardShortcut
                }
                Button("Type Text…") {
                    if case .typeText(let existing) = action {
                        textInput = existing
                    } else {
                        textInput = ""
                    }
                    activePrompt = .typeText
                }
                Button("Run Apple Shortcut…") {
                    if case .runShortcut(let existing) = action {
                        textInput = existing
                    } else {
                        textInput = ""
                    }
                    activePrompt = .runShortcut
                }
                Divider()
                actionButton(.none)
            }
        } label: {
            Label(action.displayName, systemImage: action.defaultSystemImage)
        }
        .sheet(item: $activePrompt) { prompt in
            promptSheet(for: prompt)
        }
    }

    @ViewBuilder
    private func actionButton(_ candidate: PadAction) -> some View {
        Button {
            action = candidate
        } label: {
            Label(candidate.displayName, systemImage: candidate.defaultSystemImage)
        }
    }

    @ViewBuilder
    private func promptSheet(for prompt: PromptKind) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            switch prompt {
            case .openURL:
                Text("Open URL")
                    .font(.headline)
                TextField("https://example.com", text: $textInput)
                    .textFieldStyle(.roundedBorder)
            case .typeText:
                Text("Type Text")
                    .font(.headline)
                TextField("Text to type", text: $textInput)
                    .textFieldStyle(.roundedBorder)
            case .runShortcut:
                Text("Run Apple Shortcut")
                    .font(.headline)
                TextField("Shortcut name", text: $textInput)
                    .textFieldStyle(.roundedBorder)
            case .keyboardShortcut:
                Text("Keyboard Shortcut")
                    .font(.headline)
                ShortcutRecorderView(shortcut: $recordedShortcut)
            }

            HStack {
                Spacer()
                Button("Cancel") {
                    activePrompt = nil
                }
                Button("Save") {
                    switch prompt {
                    case .openURL:
                        action = .openURL(textInput)
                    case .typeText:
                        action = .typeText(textInput)
                    case .runShortcut:
                        action = .runShortcut(name: textInput)
                    case .keyboardShortcut:
                        if let recordedShortcut {
                            action = .keyboardShortcut(recordedShortcut)
                        }
                    }
                    activePrompt = nil
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(20)
        .frame(width: 340)
    }

    private func pickApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url,
           let bundle = Bundle(url: url), let id = bundle.bundleIdentifier {
            action = .openApp(bundleID: id)
        }
    }

    private func pickFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            action = .openFile(path: url.path)
        }
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        if panel.runModal() == .OK, let url = panel.url {
            action = .openFolder(path: url.path)
        }
    }
}
