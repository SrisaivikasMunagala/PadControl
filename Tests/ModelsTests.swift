import Foundation
import XCTest
@testable import PadControl

final class ModelsTests: XCTestCase {
    func testAppSettingsRoundTrip() throws {
        let original = AppSettings(
            activationKey: ActivationKey(modifiers: [
                ModifierSpec(modifier: .option, side: .left),
                ModifierSpec(modifier: .command, side: .right)
            ]),
            launchAtLogin: true,
            overlayMode: .fullPad,
            overlayPosition: .besidePointer,
            hapticsEnabled: false,
            hasCompletedOnboarding: true
        )

        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        XCTAssertEqual(original, decoded)
    }

    @MainActor
    func testDefaultLayoutRoundTrip() throws {
        let original = Store.defaultGlobalLayout()
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(Layout.self, from: data)
        XCTAssertEqual(original, decoded)
    }

    @MainActor
    func testStoreSeedsDefaultsInTemporaryDirectory() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PadControlTests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = Store(directoryURL: tempDir)
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent("settings.json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: tempDir.appendingPathComponent("layouts.json").path))
        XCTAssertEqual(store.layouts.count, 1)
        XCTAssertNil(store.layouts.first?.appBundleID)
    }

    @MainActor
    func testLayoutExportImportAssignsFreshUUIDAndPreservesBindings() throws {
        let sourceDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PadControlSrc-\(UUID().uuidString)", isDirectory: true)
        let destDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PadControlDst-\(UUID().uuidString)", isDirectory: true)
        defer {
            try? FileManager.default.removeItem(at: sourceDir)
            try? FileManager.default.removeItem(at: destDir)
        }

        let sourceStore = Store(directoryURL: sourceDir)
        let custom = Layout(
            name: "Safari",
            appBundleID: "com.apple.Safari",
            leftSlider: SliderConfig(action: .scroll),
            rightSlider: SliderConfig(action: .zoom),
            bottomSlider: nil,
            buttons: [ButtonConfig(action: .newTab, label: "New Tab", systemImage: "plus.square")],
            bottomButtons: [ButtonConfig(action: .reload, label: "Reload", systemImage: "arrow.clockwise")],
            gestures: []
        )
        let data = try sourceStore.exportLayoutData(custom)

        let destStore = Store(directoryURL: destDir)
        let imported = try destStore.importLayout(from: data)

        XCTAssertNotEqual(imported.id, custom.id)
        XCTAssertEqual(imported.name, custom.name)
        XCTAssertEqual(imported.appBundleID, custom.appBundleID)
        XCTAssertEqual(imported.leftSlider, custom.leftSlider)
        XCTAssertEqual(imported.rightSlider, custom.rightSlider)
        XCTAssertEqual(imported.buttons, custom.buttons)
        XCTAssertEqual(imported.bottomButtons, custom.bottomButtons)
        XCTAssertEqual(destStore.layouts.count, 2)
    }

    func testAllBuiltInTemplatesDecodeCleanly() {
        let loaded = Templates.loadAll()
        XCTAssertEqual(loaded.count, 42)
    }

    @MainActor
    func testCorruptStoreFilesAreBackedUpAndDefaultsRestored() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("PadControlCorrupt-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        try Data("{not valid json".utf8).write(to: tempDir.appendingPathComponent("settings.json"))
        try Data("[bad".utf8).write(to: tempDir.appendingPathComponent("layouts.json"))

        let store = Store(directoryURL: tempDir)
        XCTAssertEqual(store.layouts.count, 1)
        XCTAssertEqual(store.settings, AppSettings())

        let contents = try FileManager.default.contentsOfDirectory(atPath: tempDir.path)
        XCTAssertTrue(contents.contains { $0.hasPrefix("settings.corrupt-") && $0.hasSuffix(".json") })
        XCTAssertTrue(contents.contains { $0.hasPrefix("layouts.corrupt-") && $0.hasSuffix(".json") })
    }
}
