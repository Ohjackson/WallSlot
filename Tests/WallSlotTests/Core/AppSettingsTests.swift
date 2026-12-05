import XCTest
@testable import WallSlot

final class AppSettingsTests: XCTestCase {
    func testEmptyFileUsesDefaults() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(settings, AppSettings())
        XCTAssertTrue(settings.slots.hotkeysEnabled)
        XCTAssertFalse(settings.general.showSlotNumber)
    }

    func testMissingAndUnknownKeysAreTolerated() throws {
        let json = #"{ "slots": {}, "general": { "showSlotNumber": true, "future": 1 }, "weather": { "on": true } }"#
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertTrue(settings.slots.hotkeysEnabled)
        XCTAssertTrue(settings.general.showSlotNumber)
    }

    func testWrongTypeFallsBackToDefault() throws {
        let json = #"{ "slots": { "hotkeysEnabled": "yes" } }"#
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8))
        XCTAssertTrue(settings.slots.hotkeysEnabled)
    }

    func testRoundTrip() throws {
        var settings = AppSettings()
        settings.slots.hotkeysEnabled = false
        settings.general.showSlotNumber = true
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: data), settings)
    }

    @MainActor
    func testStoreSavesAndReloads() throws {
        let dir = try makeTempDirectory(self)
        let store = SettingsStore(directory: dir)
        store.settings.general.showSlotNumber = true
        XCTAssertTrue(SettingsStore(directory: dir).settings.general.showSlotNumber)
    }

    @MainActor
    func testStoreReadsBrokenFileAsDefaults() throws {
        let dir = try makeTempDirectory(self)
        try Data("not json".utf8).write(to: dir.appendingPathComponent("settings.json"))
        XCTAssertEqual(SettingsStore(directory: dir).settings, AppSettings())
    }
}
