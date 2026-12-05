import XCTest
@testable import WallSlot

final class ScheduleSettingsTests: XCTestCase {
    private func decode(_ json: String) throws -> ScheduleSettings {
        try JSONDecoder().decode(ScheduleSettings.self, from: Data(json.utf8))
    }

    func testEmptyObjectUsesDefaults() throws {
        let settings = try decode("{}")
        XCTAssertEqual(settings, ScheduleSettings())
        XCTAssertEqual(settings.mode, .off)
        XCTAssertEqual(settings.rules, [])
        XCTAssertEqual(settings.rotation.intervalMinutes, 30)
        XCTAssertEqual(settings.rotation.slots, [])
        XCTAssertFalse(settings.rotation.shuffle)
        XCTAssertFalse(settings.paused)
    }

    func testMissingScheduleInAppSettingsUsesDefaults() throws {
        let settings = try JSONDecoder().decode(AppSettings.self, from: Data(#"{ "slots": {} }"#.utf8))
        XCTAssertEqual(settings.schedule, ScheduleSettings())
    }

    func testUnknownModeAndUnknownKeysFallBack() throws {
        let settings = try decode(#"{ "mode": "weather", "paused": true, "future": [1, 2] }"#)
        XCTAssertEqual(settings.mode, .off)
        XCTAssertTrue(settings.paused)
    }

    func testRuleWithMissingFieldsIsDroppedOthersKept() throws {
        let json = #"""
        { "mode": "timeRules", "rules": [
            { "time": "18:00", "slot": 3 },
            { "time": "25:00", "slot": 1 },
            { "time": "07:30" },
            { "time": "07:45", "slot": 12 },
            "nonsense",
            { "time": "06:05", "slot": 2, "weekdays": [2, 9, 3, 2] }
        ] }
        """#
        let settings = try decode(json)
        XCTAssertEqual(settings.mode, .timeRules)
        XCTAssertEqual(settings.rules.count, 2)
        XCTAssertEqual(settings.rules[0].hour, 18)
        XCTAssertEqual(settings.rules[0].minute, 0)
        XCTAssertEqual(settings.rules[0].slot, 3)
        XCTAssertEqual(settings.rules[0].weekdays, [], "missing weekdays means every day")
        XCTAssertEqual(settings.rules[1].timeText, "06:05")
        XCTAssertEqual(settings.rules[1].weekdays, [2, 3], "invalid and duplicate weekdays are cleaned up")
    }

    func testRotationIsCleanedUp() throws {
        let settings = try decode(#"{ "mode": "rotation", "rotation": { "intervalMinutes": 2, "slots": [5, 1, 1, 0, 10] } }"#)
        XCTAssertEqual(settings.mode, .rotation)
        XCTAssertEqual(settings.rotation.intervalMinutes, 5)
        XCTAssertEqual(settings.rotation.slots, [1, 5])
        XCTAssertFalse(settings.rotation.shuffle)

        let big = try decode(#"{ "rotation": { "intervalMinutes": 5000, "shuffle": true } }"#)
        XCTAssertEqual(big.rotation.intervalMinutes, 720)
        XCTAssertTrue(big.rotation.shuffle)
    }

    func testWrongTypesFallBack() throws {
        let settings = try decode(#"{ "mode": 3, "rules": "none", "rotation": [], "paused": "yes" }"#)
        XCTAssertEqual(settings, ScheduleSettings())
    }

    func testRoundTrip() throws {
        var settings = ScheduleSettings()
        settings.mode = .rotation
        settings.paused = true
        settings.rules = [TimeRule(hour: 7, minute: 5, slot: 2, weekdays: [7, 1]), TimeRule(hour: 22, minute: 0, slot: 9)]
        settings.rotation = RotationSettings(intervalMinutes: 45, slots: [3, 1], shuffle: true)
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(ScheduleSettings.self, from: data), settings)
        let text = String(decoding: data, as: UTF8.self)
        XCTAssertTrue(text.contains(#""time":"07:05""#), text)
    }

    func testSwitchRemembersTheMode() {
        var settings = ScheduleSettings()
        XCTAssertFalse(settings.isOn)
        XCTAssertEqual(settings.chosenMode, .timeRules, "time rules until something else is picked")

        settings.chosenMode = .rotation
        XCTAssertEqual(settings.mode, .off, "picking a mode while off doesn't turn it on")
        settings.isOn = true
        XCTAssertEqual(settings.mode, .rotation)

        settings.isOn = false
        XCTAssertEqual(settings.mode, .off)
        XCTAssertEqual(settings.chosenMode, .rotation)
        settings.isOn = true
        XCTAssertEqual(settings.mode, .rotation)

        settings.chosenMode = .timeRules
        XCTAssertEqual(settings.mode, .timeRules, "switching mode while on takes effect")
    }

    func testOldFilesRememberTheirMode() throws {
        XCTAssertEqual(try decode(#"{ "mode": "rotation" }"#).lastMode, .rotation)
        XCTAssertEqual(try decode(#"{ "mode": "off" }"#).lastMode, .timeRules)
    }

    func testRotationSettersClampAndSort() {
        var rotation = RotationSettings()
        rotation.intervalMinutes = 1
        XCTAssertEqual(rotation.intervalMinutes, 5)
        rotation.intervalMinutes = 1000
        XCTAssertEqual(rotation.intervalMinutes, 720)
        rotation.slots = [4, 2, 4, 11]
        XCTAssertEqual(rotation.slots, [2, 4])
    }
}
