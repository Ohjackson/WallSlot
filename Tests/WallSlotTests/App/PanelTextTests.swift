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
}
