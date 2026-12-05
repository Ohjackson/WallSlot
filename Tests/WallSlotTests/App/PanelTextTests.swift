import XCTest
@testable import WallSlot

/// Tests run without the app's translations, so every string comes back in English.
final class PanelTextTests: XCTestCase {
    func testHeaderTitle() {
        XCTAssertEqual(PanelText.headerTitle(current: nil), "No slot applied")
        XCTAssertEqual(PanelText.headerTitle(current: Slot(index: 3, name: " Mountain ")), "Slot 3 · Mountain")
        XCTAssertEqual(PanelText.headerTitle(current: Slot(index: 4)), "Slot 4")
    }

    func testHeaderSubtitle() {
        var schedule = ScheduleSettings()
        XCTAssertEqual(
            PanelText.headerSubtitle(schedule: schedule, scheduleStatus: "Off", lockEnabled: true),
            "Schedule off · Lock switching on"
        )
        schedule.mode = .timeRules
        XCTAssertEqual(
            PanelText.headerSubtitle(schedule: schedule, scheduleStatus: "Time rules · today 18:00 → 3", lockEnabled: false),
            "Time rules · today 18:00 → 3 · Lock switching off"
        )
    }

    func testActivityLines() {
        let date = Date(timeIntervalSince1970: 0)
        XCTAssertEqual(
            PanelText.activity(AppliedChange(slot: 3, reason: .schedule, date: date), slot: Slot(index: 3, name: "Mountain")),
            "Slot 3 · Mountain · schedule"
        )
        XCTAssertEqual(PanelText.activity(AppliedChange(slot: 2, reason: .manual, date: date), slot: nil), "Slot 2 · chosen by you")
        XCTAssertEqual(
            PanelText.activity(AppliedChange(slot: nil, reason: .unlock, date: date), slot: nil),
            "Previous wallpaper back · screen unlocked"
        )
    }

    func testTimeUsesLocale() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let date = calendar.date(from: DateComponents(year: 2026, month: 12, day: 5, hour: 19, minute: 49))!
        XCTAssertEqual(PanelText.time(date, locale: Locale(identifier: "en_US")), "7:49\u{202F}PM")
        XCTAssertEqual(PanelText.time(date, locale: Locale(identifier: "ko_KR")), "오후 7:49")
    }

    func testAutomationSwitch() {
        var settings = AppSettings()
        XCTAssertFalse(PanelText.automationIsOn(settings), "nothing configured")

        settings.lock.onLock = .slot(2)
        XCTAssertTrue(PanelText.automationIsOn(settings))
        settings.lock.onLock = .none
        settings.schedule.mode = .rotation
        XCTAssertTrue(PanelText.automationIsOn(settings))

        settings.lock.onUnlock = .restore
        let off = PanelText.settingAutomation(settings, on: false)
        XCTAssertFalse(PanelText.automationIsOn(off))
        XCTAssertFalse(off.lock.enabled)
        XCTAssertTrue(off.schedule.paused)
        XCTAssertEqual(off.schedule.mode, .rotation, "turning off keeps the chosen mode")
        XCTAssertEqual(off.lock.onUnlock, .restore, "and the lock actions")

        let on = PanelText.settingAutomation(off, on: true)
        XCTAssertTrue(PanelText.automationIsOn(on))
        XCTAssertTrue(on.lock.enabled)
        XCTAssertFalse(on.schedule.paused)
    }
}
