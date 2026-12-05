import XCTest
@testable import WallSlot

final class SlotsMenuLogicTests: XCTestCase {
    func testTitleUsesTwoSpacesAndDisplayName() {
        XCTAssertEqual(SlotsMenuLogic.title(for: Slot(index: 1, name: "Mountain")), "1  Mountain")
        XCTAssertEqual(SlotsMenuLogic.title(for: Slot(index: 4, name: "   ")), "4  Slot 4")
    }

    func testEntriesListOnlyFilledSlotsInOrder() {
        let slots = [
            Slot(index: 5, name: "Ocean", imageFileName: "5-a.png"),
            Slot(index: 2),
            Slot(index: 1, name: "", imageFileName: "1-b.jpg"),
        ]
        let entries = SlotsMenuLogic.entries(slots: slots, current: 5)
        XCTAssertEqual(entries.map(\.index), [1, 5])
        XCTAssertEqual(entries.map(\.title), ["1  Slot 1", "5  Ocean"])
        XCTAssertEqual(entries.map(\.isCurrent), [false, true])
        XCTAssertEqual(entries.map(\.imageFileName), ["1-b.jpg", "5-a.png"])
    }

    func testEmptyWhenNothingFilled() {
        let slots = Slot.range.map { Slot(index: $0) }
        XCTAssertTrue(SlotsMenuLogic.entries(slots: slots, current: nil).isEmpty)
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
    func testMenuThumbnailIsSmall() {
        XCTAssertTrue((16...18).contains(ThumbnailGeometry.menuSize.height))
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
        let a = ThumbnailGeometry.cacheKey(fileName: "1-a.png", size: ThumbnailGeometry.menuSize, scale: 2)
        XCTAssertNotEqual(a, ThumbnailGeometry.cacheKey(fileName: "1-b.png", size: ThumbnailGeometry.menuSize, scale: 2))
        XCTAssertNotEqual(a, ThumbnailGeometry.cacheKey(fileName: "1-a.png", size: ThumbnailGeometry.tileSize, scale: 2))
        XCTAssertEqual(a, ThumbnailGeometry.cacheKey(fileName: "1-a.png", size: ThumbnailGeometry.menuSize, scale: 2))
    }
}
