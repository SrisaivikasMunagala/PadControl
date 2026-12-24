import Foundation
import Observation

@MainActor
@Observable
final class Store {
    var settings: AppSettings
    var layouts: [Layout]

    private let directoryURL: URL
    private let settingsURL: URL
    private let layoutsURL: URL

    init(directoryURL: URL? = nil) {
        let baseDir: URL
        if let directoryURL {
            baseDir = directoryURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            baseDir = appSupport.appendingPathComponent("PadControl", isDirectory: true)
        }
        self.directoryURL = baseDir
        self.settingsURL = baseDir.appendingPathComponent("settings.json")
        self.layoutsURL = baseDir.appendingPathComponent("layouts.json")

        self.settings = AppSettings()
        self.layouts = []

        ensureDirectoryExists()
        loadOrSeed()
    }

    func saveSettings() {
        writeJSON(settings, to: settingsURL)
    }

    func saveLayouts() {
        writeJSON(layouts, to: layoutsURL)
    }

    private func ensureDirectoryExists() {
        do {
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        } catch {
            Log.store.error("Failed to create store directory: \(error.localizedDescription)")
        }
    }

    private func loadOrSeed() {
        if let loadedSettings: AppSettings = loadJSON(from: settingsURL) {
            settings = loadedSettings
        } else {
            settings = AppSettings()
            saveSettings()
        }

        if let loadedLayouts: [Layout] = loadJSON(from: layoutsURL), !loadedLayouts.isEmpty {
            layouts = loadedLayouts
        } else {
            layouts = [Self.defaultGlobalLayout()]
            saveLayouts()
        }
    }

    private func loadJSON<T: Decodable>(from url: URL) -> T? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            Log.store.error("Failed to decode \(url.lastPathComponent): \(error.localizedDescription)")
            backupCorruptFile(at: url)
            return nil
        }
    }

    private func writeJSON<T: Encodable>(_ value: T, to url: URL) {
        do {
            ensureDirectoryExists()
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            let data = try encoder.encode(value)
            try data.write(to: url, options: .atomic)
        } catch {
            Log.store.error("Failed to write \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    private func backupCorruptFile(at url: URL) {
        let formatter = ISO8601DateFormatter()
        let stamp = formatter.string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let stem = url.deletingPathExtension().lastPathComponent
        let backupURL = url.deletingLastPathComponent()
            .appendingPathComponent("\(stem).corrupt-\(stamp).json")
        try? FileManager.default.moveItem(at: url, to: backupURL)
    }

    static func defaultGlobalLayout() -> Layout {
        Layout(
            name: "Default",
            appBundleID: nil,
            leftSlider: SliderConfig(action: .brightness),
            rightSlider: SliderConfig(action: .volume),
            bottomSlider: nil,
            buttons: [],
            bottomButtons: [
                ButtonConfig(action: .previousTrack, label: "Previous", systemImage: "backward.fill"),
                ButtonConfig(action: .playPause, label: "Play/Pause", systemImage: "playpause.fill"),
                ButtonConfig(action: .nextTrack, label: "Next", systemImage: "forward.fill")
            ],
            gestures: []
        )
    }
}
