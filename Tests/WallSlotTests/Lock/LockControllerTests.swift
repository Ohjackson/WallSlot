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
        var lockedWhenPosted: Bool?
        var reasonWhenPosted: ApplyReason?
        let token = NotificationCenter.default.addObserver(
            forName: SessionState.lockDidChange, object: session, queue: nil
        ) { [session] _ in
            MainActor.assumeIsolated {
                lockedWhenPosted = session?.isLocked
                reasonWhenPosted = session?.lastApply?.reason
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        controller.screenLocked()

        XCTAssertTrue(session.isLocked)
        XCTAssertEqual(store.currentSlot, 2)
        XCTAssertEqual(wallpaper.images[1], store.imageURL(for: 2))
        XCTAssertEqual(lockedWhenPosted, true)
        XCTAssertEqual(reasonWhenPosted, .lock, "slot is applied before isLocked changes")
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

    func testUnlockAppliesSlotBeforeMarkingUnlocked() {
        settings.settings.lock = LockSettings(onUnlock: .slot(3))
        controller.screenLocked()
        var stateWhenPosted: (locked: Bool, apply: AppliedChange?)?
        let token = NotificationCenter.default.addObserver(
            forName: SessionState.lockDidChange, object: session, queue: nil
        ) { [session] _ in
            MainActor.assumeIsolated {
                guard let session else { return }
                stateWhenPosted = (session.isLocked, session.lastApply)
            }
        }
        defer { NotificationCenter.default.removeObserver(token) }

        controller.screenUnlocked()

        XCTAssertEqual(store.currentSlot, 3)
        XCTAssertEqual(stateWhenPosted?.locked, false)
        XCTAssertEqual(stateWhenPosted?.apply?.slot, 3)
        XCTAssertEqual(stateWhenPosted?.apply?.reason, .unlock)
    }

    func testUnlockFollowsSchedule() {
        let now = Date(timeIntervalSince1970: 1_000_000)
        controller = LockController(store: store, settings: settings, session: session, now: { now })
        var askedFor: Date?
        session.scheduledSlot = { date in
            askedFor = date
            return 2
        }
        settings.settings.lock = LockSettings(onUnlock: .followSchedule)
        controller.screenLocked()
        controller.screenUnlocked()
        XCTAssertEqual(askedFor, now)
        XCTAssertEqual(store.currentSlot, 2)
        XCTAssertEqual(session.lastApply?.reason, .unlock)
    }

    func testFollowScheduleWithoutScheduleLeavesWallpaper() {
        settings.settings.lock = LockSettings(onUnlock: .followSchedule)
        controller.screenLocked()
        let setCount = wallpaper.setCount
        controller.screenUnlocked()
        XCTAssertFalse(session.isLocked)
        XCTAssertEqual(wallpaper.setCount, setCount)
        XCTAssertEqual(session.lastApply?.reason, .manual)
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
        var posts = 0
        let token = NotificationCenter.default.addObserver(
            forName: SessionState.lockDidChange, object: session, queue: nil
        ) { _ in MainActor.assumeIsolated { posts += 1 } }
        defer { NotificationCenter.default.removeObserver(token) }

        controller.screenUnlocked()

        XCTAssertEqual(store.currentSlot, 2)
        XCTAssertEqual(posts, 0)
    }

    func testUnlockWithoutLockIsIgnored() {
        settings.settings.lock = LockSettings(onUnlock: .slot(3))
        controller.screenUnlocked()
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertFalse(session.isLocked)
    }
}
