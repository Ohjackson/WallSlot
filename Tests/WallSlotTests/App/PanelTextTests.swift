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
        XCTAssertEqual(PanelText.headerSubtitle(lockEnabled: true), "Lock switching on")
        XCTAssertEqual(PanelText.headerSubtitle(lockEnabled: false), "Lock switching off")
    }
}
