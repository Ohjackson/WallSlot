import XCTest
@testable import WallSlot

@MainActor
final class LockControllerTests: XCTestCase {
    private var dir: URL!
    private var wallpaper: FakeWallpaper!
    private var session: SessionState!
    private var store: SlotStore!
    private var settings: SettingsStore!
    private var controller: LockController!

    override func setUp() async throws {
        dir = try makeTempDirectory(self)
        wallpaper = FakeWallpaper()
        session = SessionState()
        store = SlotStore(directory: dir, wallpaper: wallpaper, session: session)
        settings = SettingsStore(directory: dir)
        controller = LockController(store: store, settings: settings, session: session)
        for index in [1, 2, 3] {
            try store.setImage(try makeImage(in: dir, name: "\(index).png"), for: index)
        }
        store.apply(1, reason: .manual)
    }

    func testLockAppliesSlotThenMarksLocked() {
        settings.settings.lock = LockSettings(onLock: .slot(2))
        controller.screenLocked()

        XCTAssertTrue(session.isLocked)
        XCTAssertEqual(store.currentSlot, 2)
        XCTAssertEqual(wallpaper.images[1], store.imageURL(for: 2))
        XCTAssertEqual(session.lastApply?.reason, .lock)
        XCTAssertEqual(controller.snapshot?.slot, 1)
    }

    func testLockAlwaysTakesSnapshot() {
        settings.settings.lock = LockSettings(enabled: false)
        controller.screenLocked()
        XCTAssertTrue(session.isLocked)
        XCTAssertEqual(controller.snapshot?.slot, 1)
        XCTAssertEqual(store.currentSlot, 1)
    }

    func testDuplicateLockKeepsFirstSnapshot() {
        settings.settings.lock = LockSettings(onLock: .slot(2), onUnlock: .restore)
        controller.screenLocked()
        let setCount = wallpaper.setCount
        controller.screenLocked()
        XCTAssertEqual(controller.snapshot?.slot, 1, "a second lock event must not snapshot the lock slot")
        XCTAssertEqual(wallpaper.setCount, setCount)
    }

    func testUnlockRestoresPreviousWallpaper() {
        settings.settings.lock = LockSettings(onLock: .slot(2), onUnlock: .restore)
        let before = wallpaper.images
        controller.screenLocked()
        controller.screenUnlocked()
        XCTAssertFalse(session.isLocked)
        XCTAssertEqual(wallpaper.images, before)
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertEqual(session.lastApply?.reason, .unlock)
        XCTAssertNil(controller.snapshot)
    }

    func testUnlockAppliesSlotThenMarksUnlocked() {
        settings.settings.lock = LockSettings(onUnlock: .slot(3))
        controller.screenLocked()
        controller.screenUnlocked()

        XCTAssertEqual(store.currentSlot, 3)
        XCTAssertFalse(session.isLocked)
        XCTAssertEqual(session.lastApply?.slot, 3)
        XCTAssertEqual(session.lastApply?.reason, .unlock)
    }

    func testUnlockEmptySlotLeavesWallpaper() {
        settings.settings.lock = LockSettings(onLock: .slot(8), onUnlock: .slot(9))
        let setCount = wallpaper.setCount
        controller.screenLocked()
        controller.screenUnlocked()
        XCTAssertEqual(wallpaper.setCount, setCount)
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertFalse(session.isLocked)
    }

    func testDisabledSwitchStillTracksLockState() {
        settings.settings.lock = LockSettings(enabled: false, onLock: .slot(2), onUnlock: .slot(3))
        let setCount = wallpaper.setCount
        controller.screenLocked()
        XCTAssertTrue(session.isLocked)
        controller.screenUnlocked()
        XCTAssertFalse(session.isLocked)
        XCTAssertEqual(wallpaper.setCount, setCount)
    }

    func testDuplicateUnlockDoesNothing() {
        settings.settings.lock = LockSettings(onUnlock: .slot(3))
        controller.screenLocked()
        controller.screenUnlocked()
        store.apply(2, reason: .manual)
        let setCount = wallpaper.setCount

        controller.screenUnlocked()

        XCTAssertEqual(store.currentSlot, 2)
        XCTAssertEqual(wallpaper.setCount, setCount)
    }

    func testUnlockWithoutLockIsIgnored() {
        settings.settings.lock = LockSettings(onUnlock: .slot(3))
        controller.screenUnlocked()
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertFalse(session.isLocked)
    }
}
