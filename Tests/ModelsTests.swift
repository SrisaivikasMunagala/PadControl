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
}
