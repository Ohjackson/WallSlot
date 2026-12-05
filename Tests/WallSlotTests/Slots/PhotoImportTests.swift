import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import WallSlot

final class PhotoImportTests: XCTestCase {
    private func imageData(_ type: NSBitmapImageRep.FileType) throws -> Data {
        let rep = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 2, bitsPerSample: 8,
                                                 samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        return try XCTUnwrap(rep.representation(using: type, properties: [:]))
    }

    func testKeepsAcceptedFormats() throws {
        let dir = try makeTempDirectory(self)
        let data = try imageData(.png)
        let url = try PhotoImport.write(data, contentType: .png, to: dir)
        XCTAssertEqual(url.pathExtension, "png")
        XCTAssertEqual(try Data(contentsOf: url), data)
        XCTAssertTrue(SlotImageFiles.isAccepted(url))
    }

    func testConvertsOtherFormatsToJPEG() throws {
        let dir = try makeTempDirectory(self)
        let url = try PhotoImport.write(try imageData(.tiff), contentType: .tiff, to: dir)
        XCTAssertEqual(url.pathExtension, "jpg")
        XCTAssertTrue(SlotImageFiles.isAccepted(url))
        XCTAssertNotNil(NSImage(contentsOf: url))
    }

    func testRejectsDataThatIsNotAPicture() throws {
        let dir = try makeTempDirectory(self)
        XCTAssertThrowsError(try PhotoImport.write(Data("hello".utf8), contentType: nil, to: dir))
    }
}
