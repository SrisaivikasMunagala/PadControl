import AppKit
import Foundation

enum WorkspaceAction {
    static func openApp(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            Log.actions.error("App not found for bundleID=\(bundleID, privacy: .public)")
            return
        }
        let config = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.openApplication(at: url, configuration: config) { _, error in
            if let error {
                Log.actions.error("Failed to open app \(bundleID, privacy: .public): \(error.localizedDescription)")
            }
        }
    }

    static func openFile(path: String) {
        let url = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: url.path) else {
            Log.actions.error("File does not exist at path=\(path, privacy: .public)")
            return
        }
        NSWorkspace.shared.open(url)
    }

    static func openFolder(path: String) {
        let url = URL(fileURLWithPath: path)
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue else {
            Log.actions.error("Folder does not exist at path=\(path, privacy: .public)")
            return
        }
        NSWorkspace.shared.open(url)
    }

    static func openURL(_ raw: String) {
        guard let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https" else {
            Log.actions.error("Rejected invalid or non-HTTP(S) URL: \(raw, privacy: .public)")
            return
        }
        NSWorkspace.shared.open(url)
    }
}
