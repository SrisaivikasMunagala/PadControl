import Foundation

enum ShortcutAction {
    static func run(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        DispatchQueue.global(qos: .userInitiated).async {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["run", trimmed]
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus != 0 {
                    Log.actions.error("Shortcut '\(trimmed, privacy: .public)' exited with status \(process.terminationStatus)")
                }
            } catch {
                Log.actions.error("Failed to launch shortcuts CLI for '\(trimmed, privacy: .public)': \(error.localizedDescription)")
            }
        }
    }
}
