import XCTest
@testable import WallSlot

final class LockSettingsTests: XCTestCase {
    private func decode(_ json: String) throws -> LockSettings {
        try JSONDecoder().decode(AppSettings.self, from: Data(json.utf8)).lock
    }

    func testDefaults() {
        let settings = LockSettings()
        XCTAssertTrue(settings.enabled)
        XCTAssertEqual(settings.onLock, .none)
        XCTAssertEqual(settings.onUnlock, .none)
    }

    func testMissingLockSectionUsesDefaults() throws {
        XCTAssertEqual(try decode("{}"), LockSettings())
    }

    func testMissingKeysUseDefaults() throws {
        XCTAssertEqual(try decode(#"{ "lock": {} }"#), LockSettings())
        XCTAssertEqual(
            try decode(#"{ "lock": { "onUnlock": "restore" } }"#),
            LockSettings(enabled: true, onLock: .none, onUnlock: .restore)
        )
    }

    func testReadsEveryOption() throws {
        XCTAssertEqual(
            try decode(#"{ "lock": { "enabled": false, "onLock": "slot:3", "onUnlock": "restore" } }"#),
            LockSettings(enabled: false, onLock: .slot(3), onUnlock: .restore)
        )
        XCTAssertEqual(try decode(#"{ "lock": { "onUnlock": "slot:9" } }"#).onUnlock, .slot(9))
        XCTAssertEqual(try decode(#"{ "lock": { "onUnlock": "none" } }"#).onUnlock, .none)
    }

    func testOldFollowScheduleFallsBackToNothing() throws {
        let settings = try decode(#"{ "lock": { "onLock": "slot:2", "onUnlock": "schedule" } }"#)
        XCTAssertEqual(settings, LockSettings(onLock: .slot(2), onUnlock: .none))
    }

    func testUnknownOrBadValuesFallBack() throws {
        let json = #"{ "lock": { "enabled": "yes", "onLock": "slot:12", "onUnlock": "weather", "future": 1 } }"#
        XCTAssertEqual(try decode(json), LockSettings())
        XCTAssertEqual(try decode(#"{ "lock": { "onLock": "slot:x", "onUnlock": 3 } }"#), LockSettings())
        XCTAssertEqual(try decode(#"{ "lock": { "onLock": "slot:0" } }"#).onLock, .none)
    }

    func testOneBadFieldKeepsTheOthers() throws {
        let json = #"{ "lock": { "enabled": false, "onLock": "bogus", "onUnlock": "slot:2" } }"#
        XCTAssertEqual(try decode(json), LockSettings(enabled: false, onLock: .none, onUnlock: .slot(2)))
    }

    func testRoundTrip() throws {
        let cases = [
            LockSettings(),
            LockSettings(enabled: false, onLock: .slot(1), onUnlock: .restore),
            LockSettings(onLock: .slot(9), onUnlock: .slot(4)),
            LockSettings(onLock: .none, onUnlock: .none),
        ]
        for settings in cases {
            var root = AppSettings()
            root.lock = settings
            let data = try JSONEncoder().encode(root)
            XCTAssertEqual(try JSONDecoder().decode(AppSettings.self, from: data).lock, settings)
        }
    }

    func testSavedTokens() throws {
        let data = try JSONEncoder().encode(LockSettings(enabled: true, onLock: .slot(2), onUnlock: .restore))
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(object["onLock"] as? String, "slot:2")
        XCTAssertEqual(object["onUnlock"] as? String, "restore")
        XCTAssertEqual(object["enabled"] as? Bool, true)
    }
}
