import XCTest
@testable import WallSlot

@MainActor
final class SlotStoreTests: XCTestCase {
    private var dir: URL!
    private var wallpaper: FakeWallpaper!
    private var session: SessionState!

    override func setUp() async throws {
        dir = try makeTempDirectory(self)
        wallpaper = FakeWallpaper()
        session = SessionState()
    }

    private func makeStore() -> SlotStore {
        SlotStore(directory: dir, wallpaper: wallpaper, session: session)
    }

    func testStartsWithNineEmptySlots() {
        let store = makeStore()
        XCTAssertEqual(store.slots.map(\.index), Array(1...9))
        XCTAssertTrue(store.slots.allSatisfy { !$0.isFilled })
        XCTAssertNil(store.currentSlot)
    }

    func testSetImageCopiesIntoSlotsFolder() throws {
        let store = makeStore()
        let source = try makeImage(in: dir)
        try store.setImage(source, for: 2)
        let copied = try XCTUnwrap(store.imageURL(for: 2))
        XCTAssertEqual(copied.deletingLastPathComponent().lastPathComponent, "Slots")
        XCTAssertTrue(FileManager.default.fileExists(atPath: copied.path))
        try FileManager.default.removeItem(at: source)
        XCTAssertTrue(FileManager.default.fileExists(atPath: copied.path), "copy survives deleting the original")
    }

    func testReplacingImageDeletesOldCopy() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 1)
        let first = try XCTUnwrap(store.imageURL(for: 1))
        try store.setImage(try makeImage(in: dir, name: "b.png"), for: 1)
        XCTAssertNotEqual(store.imageURL(for: 1), first)
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path))
    }

    func testApplySetsWallpaperAndRecordsChange() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 3)
        XCTAssertTrue(store.apply(3, reason: .manual))
        XCTAssertEqual(store.currentSlot, 3)
        XCTAssertEqual(wallpaper.images[1], store.imageURL(for: 3))
        XCTAssertEqual(session.lastApply?.slot, 3)
        XCTAssertEqual(session.lastApply?.reason, .manual)
        XCTAssertNotNil(session.lastManualChange)
    }

    func testScheduleApplyIsNotManual() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 3)
        store.apply(3, reason: .schedule)
        XCTAssertEqual(session.lastApply?.reason, .schedule)
        XCTAssertNil(session.lastManualChange)
    }

    func testApplyingEmptySlotDoesNothing() {
        let store = makeStore()
        XCTAssertFalse(store.apply(5, reason: .manual))
        XCTAssertNil(store.currentSlot)
        XCTAssertEqual(wallpaper.setCount, 0)
    }

    func testApplySetsEveryDisplay() throws {
        wallpaper.displays = [1, 2, 3]
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 1)
        store.apply(1, reason: .manual)
        XCTAssertEqual(Set(wallpaper.images.values), [store.imageURL(for: 1)!])
        XCTAssertEqual(wallpaper.images.count, 3)
    }

    func testNewDisplayGetsCurrentSlot() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 1)
        store.apply(1, reason: .manual)
        wallpaper.displays = [1, 2]
        wallpaper.onScreensChanged?()
        XCTAssertEqual(wallpaper.images[2], store.imageURL(for: 1))
    }

    func testSnapshotAndRestore() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 1)
        try store.setImage(try makeImage(in: dir, name: "b.png"), for: 2)
        store.apply(1, reason: .manual)
        let before = store.snapshot()
        XCTAssertEqual(before.slot, 1)
        store.apply(2, reason: .lock)
        store.restore(before)
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertEqual(wallpaper.images[1], store.imageURL(for: 1))
        XCTAssertEqual(session.lastApply?.reason, .unlock)
    }

    func testClearEmptiesSlotAndCurrent() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 4)
        let copied = try XCTUnwrap(store.imageURL(for: 4))
        store.apply(4, reason: .manual)
        store.clear(4)
        XCTAssertFalse(store.slot(4)!.isFilled)
        XCTAssertNil(store.currentSlot)
        XCTAssertFalse(FileManager.default.fileExists(atPath: copied.path))
    }

    func testPersistsAcrossLaunches() throws {
        let store = makeStore()
        try store.setImage(try makeImage(in: dir), for: 6)
        store.rename(6, to: "Ocean")
        store.apply(6, reason: .manual)
        let reloaded = makeStore()
        XCTAssertEqual(reloaded.slot(6)?.name, "Ocean")
        XCTAssertTrue(reloaded.slot(6)!.isFilled)
        XCTAssertEqual(reloaded.currentSlot, 6)
    }

    func testSaveCurrentWallpaperFillsTheFirstEmptySlot() throws {
        let store = makeStore()
        let picture = try makeImage(in: dir, name: "Mountain.png")
        wallpaper.images = [1: picture]
        XCTAssertEqual(try store.saveCurrentWallpaper(), 1)
        XCTAssertTrue(store.slot(1)!.isFilled)
        XCTAssertEqual(store.slot(1)?.name, "Mountain")
        XCTAssertEqual(store.currentSlot, 1)
        XCTAssertEqual(wallpaper.setCount, 0, "the wallpaper itself is not touched")
        XCTAssertEqual(try store.saveCurrentWallpaper(), 2)
    }

    func testSaveCurrentWallpaperFailsWithoutAFile() throws {
        let store = makeStore()
        XCTAssertThrowsError(try store.saveCurrentWallpaper()) { XCTAssertEqual($0 as? SlotStore.SaveCurrentError, .unreadable) }
        wallpaper.images = [1: URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")]
        XCTAssertThrowsError(try store.saveCurrentWallpaper()) { XCTAssertEqual($0 as? SlotStore.SaveCurrentError, .unreadable) }
        XCTAssertFalse(store.slots.contains(where: \.isFilled))
    }

    func testSaveCurrentWallpaperFailsWhenEverySlotIsFull() throws {
        let store = makeStore()
        for index in Slot.range { try store.setImage(try makeImage(in: dir, name: "\(index).png"), for: index) }
        wallpaper.images = [1: try makeImage(in: dir, name: "x.png")]
        XCTAssertThrowsError(try store.saveCurrentWallpaper()) { XCTAssertEqual($0 as? SlotStore.SaveCurrentError, .noEmptySlot) }
    }

    func testDisplayName() {
        XCTAssertEqual(Slot(index: 2).displayName, "Slot 2")
        XCTAssertEqual(Slot(index: 2, name: "  Mountain ").displayName, "Mountain")
    }
}

@MainActor
final class SessionHistoryTests: XCTestCase {
    func testApplyAndRestoreAreRecordedNewestFirst() throws {
        let dir = try makeTempDirectory(self)
        let session = SessionState()
        let store = SlotStore(directory: dir, wallpaper: FakeWallpaper(), session: session)
        try store.setImage(try makeImage(in: dir), for: 1)
        try store.setImage(try makeImage(in: dir, name: "b.png"), for: 2)
        store.apply(1, reason: .manual)
        let before = store.snapshot()
        store.apply(2, reason: .lock)
        store.restore(before)
        XCTAssertEqual(session.history.map(\.reason), [.unlock, .lock, .manual])
        XCTAssertEqual(session.history.map(\.slot), [1, 2, 1])
        XCTAssertEqual(session.lastApply, session.history.first)
    }

    func testHistoryIsCapped() {
        let session = SessionState()
        for i in 0..<(SessionState.historyLimit + 5) {
            session.record(AppliedChange(slot: 1, reason: .schedule, date: Date(timeIntervalSince1970: Double(i))))
        }
        XCTAssertEqual(session.history.count, SessionState.historyLimit)
        XCTAssertEqual(session.history.first?.date, Date(timeIntervalSince1970: Double(SessionState.historyLimit + 4)))
    }
}
