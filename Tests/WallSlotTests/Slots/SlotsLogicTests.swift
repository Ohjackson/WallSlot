import XCTest
@testable import WallSlot

final class SlotsPanelLogicTests: XCTestCase {
    func testOnlyFilledTilesInOrderWithCurrentMarked() {
        let filled = [Slot(index: 5, name: "Ocean", imageFileName: "5-a.png"), Slot(index: 2, imageFileName: "2-a.png")]
        let slots = filled + (1...9).filter { $0 != 5 && $0 != 2 }.map { Slot(index: $0) }.reversed()
        let tiles = SlotsPanelLogic.tiles(slots: slots, current: 5)
        XCTAssertEqual(tiles.map(\.index), [2, 5])
        XCTAssertEqual(tiles.filter(\.isCurrent).map(\.index), [5])
        XCTAssertEqual(tiles[1].title, "Ocean")
        XCTAssertEqual(tiles[0].title, "Slot 2")
    }

    func testNoTilesWhenNothingIsSaved() {
        XCTAssertEqual(SlotsPanelLogic.tiles(slots: Slot.range.map { Slot(index: $0) }, current: nil), [])
    }

    func testNoCurrentWhenNothingApplied() {
        let tiles = SlotsPanelLogic.tiles(slots: Slot.range.map { Slot(index: $0) }, current: nil)
        XCTAssertFalse(tiles.contains(where: \.isCurrent))
    }
}

final class SlotImageFilesTests: XCTestCase {
    private func file(_ name: String) -> URL {
        URL(fileURLWithPath: "/tmp/\(name)")
    }

    func testAcceptsPNGJPEGHEIC() {
        for name in ["a.png", "b.jpg", "c.jpeg", "d.heic", "E.PNG", "F.JPG", "g.HEIC"] {
            XCTAssertTrue(SlotImageFiles.isAccepted(file(name)), name)
        }
    }

    func testRejectsOtherFiles() {
        for name in ["a.gif", "b.tiff", "c.txt", "d", "e.pdf", "f.mov"] {
            XCTAssertFalse(SlotImageFiles.isAccepted(file(name)), name)
        }
        XCTAssertFalse(SlotImageFiles.isAccepted(URL(fileURLWithPath: "/tmp/folder.png", isDirectory: true)))
        XCTAssertFalse(SlotImageFiles.isAccepted(URL(string: "https://example.com/a.png")!))
    }

    func testFirstAcceptedSkipsUnsupported() {
        let urls = [file("notes.txt"), file("pic.heic"), file("other.png")]
        XCTAssertEqual(SlotImageFiles.firstAccepted(urls), file("pic.heic"))
        XCTAssertNil(SlotImageFiles.firstAccepted([file("a.gif")]))
        XCTAssertNil(SlotImageFiles.firstAccepted([]))
    }

    func testOpenPanelTypes() {
        XCTAssertEqual(SlotImageFiles.allowedContentTypes, [.png, .jpeg, .heic])
    }
}

final class ThumbnailGeometryTests: XCTestCase {
    func testThreePanelTilesFitThePanel() {
        let grid = ThumbnailGeometry.panelSize.width * 3 + 8 * 2
        XCTAssertLessThanOrEqual(grid, PanelMetrics.width - PanelMetrics.padding * 2)
    }

    func testCropKeepsBoxAspectAndCenters() {
        // Wide image into a 3:2 box: crop the sides.
        let wide = ThumbnailGeometry.cropRect(image: CGSize(width: 1920, height: 1080), box: CGSize(width: 24, height: 16))
        XCTAssertEqual(wide.height, 1080)
        XCTAssertEqual(wide.width, 1620, accuracy: 0.001)
        XCTAssertEqual(wide.minX, 150, accuracy: 0.001)
        XCTAssertEqual(wide.minY, 0)

        // Tall image: crop top and bottom.
        let tall = ThumbnailGeometry.cropRect(image: CGSize(width: 1000, height: 2000), box: CGSize(width: 24, height: 16))
        XCTAssertEqual(tall.width, 1000)
        XCTAssertEqual(tall.height, 1000 * 16 / 24, accuracy: 0.001)
        XCTAssertEqual(tall.midY, 1000, accuracy: 0.001)
    }

    func testCropOfSameAspectIsWholeImage() {
        let rect = ThumbnailGeometry.cropRect(image: CGSize(width: 300, height: 200), box: CGSize(width: 24, height: 16))
        XCTAssertEqual(rect, CGRect(x: 0, y: 0, width: 300, height: 200))
    }

    func testCropOfEmptyImageDoesNotCrash() {
        XCTAssertEqual(ThumbnailGeometry.cropRect(image: .zero, box: CGSize(width: 24, height: 16)), .zero)
    }

    func testMaxPixelSizeCoversBoxAtScale() {
        // 6016×3384 (16:9) into 24×16 pt at 2×: height must reach 32 px → long side 32 × 16/9 ≈ 57.
        let px = ThumbnailGeometry.maxPixelSize(image: CGSize(width: 6016, height: 3384), box: CGSize(width: 24, height: 16), scale: 2)
        XCTAssertEqual(px, 57)
        let shortSide = Double(px) * 3384 / 6016
        XCTAssertGreaterThanOrEqual(shortSide, 31.9)
    }

    func testMaxPixelSizeNeverUpscales() {
        let px = ThumbnailGeometry.maxPixelSize(image: CGSize(width: 20, height: 10), box: CGSize(width: 168, height: 84), scale: 2)
        XCTAssertEqual(px, 20)
    }

    func testMaxPixelSizeWithUnknownImageSize() {
        let px = ThumbnailGeometry.maxPixelSize(image: .zero, box: CGSize(width: 24, height: 16), scale: 2)
        XCTAssertEqual(px, 96)
    }

    func testCacheKeyDependsOnFileAndSize() {
        let a = ThumbnailGeometry.cacheKey(fileName: "1-a.png", size: ThumbnailGeometry.panelSize, scale: 2)
        XCTAssertNotEqual(a, ThumbnailGeometry.cacheKey(fileName: "1-b.png", size: ThumbnailGeometry.panelSize, scale: 2))
        XCTAssertNotEqual(a, ThumbnailGeometry.cacheKey(fileName: "1-a.png", size: ThumbnailGeometry.tileSize, scale: 2))
        XCTAssertEqual(a, ThumbnailGeometry.cacheKey(fileName: "1-a.png", size: ThumbnailGeometry.panelSize, scale: 2))
    }
}
