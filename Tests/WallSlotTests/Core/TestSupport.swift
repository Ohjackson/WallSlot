import AppKit
import XCTest
@testable import WallSlot

/// In-memory wallpaper for tests: one fake display (id 1) unless `displays` is changed.
@MainActor
final class FakeWallpaper: WallpaperSetting {
    var displays: [CGDirectDisplayID] = [1]
    var images: [CGDirectDisplayID: URL] = [:]
    var setCount = 0
    var onScreensChanged: (@MainActor () -> Void)?

    func snapshot() -> WallpaperSnapshot { WallpaperSnapshot(images: images, slot: nil) }

    func mainImageURL() -> URL? { displays.first.flatMap { images[$0] } }

    func set(_ url: URL) throws {
        setCount += 1
        for id in displays { images[id] = url }
    }

    func restore(_ snapshot: WallpaperSnapshot) throws {
        for (id, url) in snapshot.images where displays.contains(id) { images[id] = url }
    }
}

/// A fresh temporary folder, removed when the test ends.
func makeTempDirectory(_ test: XCTestCase) throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("WallSlotTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    test.addTeardownBlock { try? FileManager.default.removeItem(at: url) }
    return url
}

/// Writes a tiny PNG and returns its URL.
func makeImage(in directory: URL, name: String = "picture.png") throws -> URL {
    let url = directory.appendingPathComponent(name)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    try rep.representation(using: .png, properties: [:])!.write(to: url)
    return url
}
