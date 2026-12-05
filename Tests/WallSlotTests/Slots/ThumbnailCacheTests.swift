import AppKit
import XCTest
@testable import WallSlot

@MainActor
final class ThumbnailCacheTests: XCTestCase {
    func testThumbnailHasRequestedSizeAndIsCached() throws {
        let dir = try makeTempDirectory(self)
        let url = try makeImage(in: dir, name: "1-abc.png")
        let cache = ThumbnailCache()
        let first = try XCTUnwrap(cache.thumbnail(for: url, size: ThumbnailGeometry.panelSize, scale: 2))
        XCTAssertEqual(first.size, ThumbnailGeometry.panelSize)
        let second = try XCTUnwrap(cache.thumbnail(for: url, size: ThumbnailGeometry.panelSize, scale: 2))
        XCTAssertTrue(first === second)
        XCTAssertEqual(cache.count, 1)
    }

    func testUnreadableFileGivesNil() throws {
        let dir = try makeTempDirectory(self)
        let cache = ThumbnailCache()
        XCTAssertNil(cache.thumbnail(for: dir.appendingPathComponent("missing.png"), size: ThumbnailGeometry.panelSize))
        let junk = dir.appendingPathComponent("junk.png")
        try Data("not an image".utf8).write(to: junk)
        XCTAssertNil(cache.thumbnail(for: junk, size: ThumbnailGeometry.panelSize))
        XCTAssertEqual(cache.count, 0)
    }

    func testPruneDropsFilesNoLongerInSlots() throws {
        let dir = try makeTempDirectory(self)
        let a = try makeImage(in: dir, name: "1-a.png")
        let b = try makeImage(in: dir, name: "2-b.png")
        let cache = ThumbnailCache()
        _ = cache.thumbnail(for: a, size: ThumbnailGeometry.panelSize)
        _ = cache.thumbnail(for: a, size: ThumbnailGeometry.tileSize)
        _ = cache.thumbnail(for: b, size: ThumbnailGeometry.panelSize)
        XCTAssertEqual(cache.count, 3)
        cache.prune(keeping: ["2-b.png"])
        XCTAssertEqual(cache.count, 1)
    }
}
