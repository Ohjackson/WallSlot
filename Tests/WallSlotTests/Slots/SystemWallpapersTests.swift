import Foundation
import XCTest
@testable import WallSlot

final class SystemWallpapersTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent("SystemWallpapersTests-\(UUID().uuidString)")
        let fm = FileManager.default
        for folder in [".thumbnails", ".wallpapers/Sonoma Horizon", "Solid Colors"] {
            try fm.createDirectory(at: directory.appendingPathComponent(folder), withIntermediateDirectories: true)
        }
        for file in ["Sonoma.heic", "Mac Blue.heic", "Big Sur.madesktop", ".thumbnails/Sonoma.heic",
                     ".wallpapers/Sonoma Horizon/Sonoma Horizon.heic", ".wallpapers/Sonoma Horizon/Sonoma Horizon Thumbnail.png",
                     "Solid Colors/Black.png", "Solid Colors/Teal.png", "Solid Colors/notes.txt"] {
            try Data().write(to: directory.appendingPathComponent(file))
        }
        let order = try PropertyListSerialization.data(fromPropertyList: ["Sonoma.heic", "Big Sur.madesktop", "Teal.png", "Mac Blue.heic", "Black.png"], format: .xml, options: 0)
        try order.write(to: directory.appendingPathComponent(".orderedPictures.plist"))
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: directory)
    }

    func testListsPicturesAndColorsButNotDownloadPointers() {
        let list = SystemWallpapers.list(in: directory)
        XCTAssertEqual(list.map(\.name), ["Sonoma", "Teal", "Mac Blue", "Black", "Sonoma Horizon"])
        XCTAssertEqual(list.filter { $0.kind == .color }.map(\.name), ["Teal", "Black"])
        XCTAssertFalse(list.contains { $0.url.pathExtension == "madesktop" })
    }

    func testUsesReadyMadeThumbnails() {
        let list = SystemWallpapers.list(in: directory)
        let byName = Dictionary(uniqueKeysWithValues: list.map { ($0.name, $0) })
        XCTAssertEqual(byName["Sonoma"]?.thumbnailURL?.lastPathComponent, "Sonoma.heic")
        XCTAssertEqual(byName["Sonoma"]?.thumbnailURL?.deletingLastPathComponent().lastPathComponent, ".thumbnails")
        XCTAssertNil(byName["Mac Blue"]?.thumbnailURL)
        XCTAssertEqual(byName["Sonoma Horizon"]?.thumbnailURL?.lastPathComponent, "Sonoma Horizon Thumbnail.png")
    }

    func testMissingDirectoryGivesAnEmptyList() {
        XCTAssertEqual(SystemWallpapers.list(in: directory.appendingPathComponent("nope")), [])
    }

    func testRealSystemFolderHasPictures() throws {
        let list = SystemWallpapers.list()
        try XCTSkipIf(list.isEmpty, "No /System/Library/Desktop Pictures on this machine")
        for wallpaper in list {
            XCTAssertTrue(FileManager.default.fileExists(atPath: wallpaper.url.path), wallpaper.name)
        }
    }
}
