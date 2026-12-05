import AppKit
import XCTest
@testable import WallSlot

@MainActor
final class SlotsMenuSectionTests: XCTestCase {
    private var dir: URL!
    private var wallpaper: FakeWallpaper!
    private var store: SlotStore!
    private var settings: SettingsStore!

    override func setUp() async throws {
        dir = try makeTempDirectory(self)
        wallpaper = FakeWallpaper()
        store = SlotStore(directory: dir, wallpaper: wallpaper, session: SessionState())
        settings = SettingsStore(directory: dir)
    }

    func testEmptyStoreShowsOneDisabledHint() {
        let items = SlotsMenuSection.items(store: store, settings: settings)
        XCTAssertEqual(items.count, 1)
        XCTAssertFalse(items[0].isEnabled)
        XCTAssertEqual(items[0].title, SlotsMenuLogic.emptyHint)
    }

    func testFilledSlotsWithThumbnailCheckmarkAndHint() throws {
        try store.setImage(try makeImage(in: dir), for: 2)
        try store.setImage(try makeImage(in: dir, name: "b.png"), for: 7)
        store.rename(7, to: "Ocean")
        store.apply(7, reason: .schedule)

        let items = SlotsMenuSection.items(store: store, settings: settings)
        XCTAssertEqual(items.map(\.title), ["2  Slot 2", "7  Ocean"])
        XCTAssertEqual(items.map(\.state), [.off, .on])
        XCTAssertEqual(items.map(\.keyEquivalent), ["2", "7"])
        XCTAssertTrue(items.allSatisfy { $0.keyEquivalentModifierMask == [.control, .option] })
        XCTAssertTrue(items.allSatisfy { $0.image?.size == ThumbnailGeometry.menuSize })
    }

    func testNoKeyHintWhenHotkeysOff() throws {
        try store.setImage(try makeImage(in: dir), for: 1)
        settings.settings.slots.hotkeysEnabled = false
        let items = SlotsMenuSection.items(store: store, settings: settings)
        XCTAssertEqual(items.map(\.keyEquivalent), [""])
    }

    func testClickingAppliesManually() throws {
        let session = SessionState()
        store = SlotStore(directory: dir, wallpaper: wallpaper, session: session)
        try store.setImage(try makeImage(in: dir), for: 4)
        let item = try XCTUnwrap(SlotsMenuSection.items(store: store, settings: settings).first)
        let target = try XCTUnwrap(item.target as? NSObject)
        target.perform(try XCTUnwrap(item.action), with: item)
        XCTAssertEqual(store.currentSlot, 4)
        XCTAssertEqual(session.lastApply?.reason, .manual)
        XCTAssertEqual(wallpaper.images[1], store.imageURL(for: 4))
    }
}

@MainActor
final class ThumbnailCacheTests: XCTestCase {
    func testThumbnailHasRequestedSizeAndIsCached() throws {
        let dir = try makeTempDirectory(self)
        let url = try makeImage(in: dir, name: "1-abc.png")
        let cache = ThumbnailCache()
        let first = try XCTUnwrap(cache.thumbnail(for: url, size: ThumbnailGeometry.menuSize, scale: 2))
        XCTAssertEqual(first.size, ThumbnailGeometry.menuSize)
        let second = try XCTUnwrap(cache.thumbnail(for: url, size: ThumbnailGeometry.menuSize, scale: 2))
        XCTAssertTrue(first === second)
        XCTAssertEqual(cache.count, 1)
    }

    func testUnreadableFileGivesNil() throws {
        let dir = try makeTempDirectory(self)
        let cache = ThumbnailCache()
        XCTAssertNil(cache.thumbnail(for: dir.appendingPathComponent("missing.png"), size: ThumbnailGeometry.menuSize))
        let junk = dir.appendingPathComponent("junk.png")
        try Data("not an image".utf8).write(to: junk)
        XCTAssertNil(cache.thumbnail(for: junk, size: ThumbnailGeometry.menuSize))
        XCTAssertEqual(cache.count, 0)
    }

    func testPruneDropsFilesNoLongerInSlots() throws {
        let dir = try makeTempDirectory(self)
        let a = try makeImage(in: dir, name: "1-a.png")
        let b = try makeImage(in: dir, name: "2-b.png")
        let cache = ThumbnailCache()
        _ = cache.thumbnail(for: a, size: ThumbnailGeometry.menuSize)
        _ = cache.thumbnail(for: a, size: ThumbnailGeometry.tileSize)
        _ = cache.thumbnail(for: b, size: ThumbnailGeometry.menuSize)
        XCTAssertEqual(cache.count, 3)
        cache.prune(keeping: ["2-b.png"])
        XCTAssertEqual(cache.count, 1)
    }
}
