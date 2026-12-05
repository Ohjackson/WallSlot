import Foundation
import XCTest
@testable import WallSlot

final class CurrentWallpaperTests: XCTestCase {
    func testRealPictureIsSavable() throws {
        let dir = try makeTempDirectory(self)
        let url = try makeImage(in: dir, name: "Mountain.heic")
        XCTAssertEqual(CurrentWallpaper.savableFile(url), url)
    }

    func testStandInsAndOtherFilesAreNot() throws {
        let dir = try makeTempDirectory(self)
        XCTAssertNil(CurrentWallpaper.savableFile(nil))
        XCTAssertNil(CurrentWallpaper.savableFile(URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic")))
        XCTAssertNil(CurrentWallpaper.savableFile(URL(fileURLWithPath: "/System/Library/Wallpapers/.default/DefaultAerial.heic")))
        XCTAssertNil(CurrentWallpaper.savableFile(dir.appendingPathComponent("missing.png")))
        let notAPicture = dir.appendingPathComponent("Big Sur.madesktop")
        try Data().write(to: notAPicture)
        XCTAssertNil(CurrentWallpaper.savableFile(notAPicture))
        XCTAssertNil(CurrentWallpaper.savableFile(URL(string: "https://example.com/a.png")))
    }
}
