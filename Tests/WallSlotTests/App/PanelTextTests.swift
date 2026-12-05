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
