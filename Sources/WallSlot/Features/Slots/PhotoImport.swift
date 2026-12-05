import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Turns picture data from the Photos picker into a file a slot can copy.
/// PNG, JPEG and HEIC are kept as they are; anything else (TIFF, RAW, …) is converted to JPEG.
enum PhotoImport {
    struct Failure: LocalizedError {
        var errorDescription: String? { L("The picture could not be read.") }
    }

    /// Writes `data` into `directory` under a new name and returns the file.
    static func write(_ data: Data, contentType: UTType?, to directory: URL = FileManager.default.temporaryDirectory) throws -> URL {
        let keep = contentType.flatMap { type in SlotImageFiles.allowedContentTypes.first { type.conforms(to: $0) } }
        let name = "WallSlot-photo-\(UUID().uuidString.prefix(8))"
        if let keep, let ext = keep.preferredFilenameExtension {
            let url = directory.appendingPathComponent("\(name).\(ext)")
            try data.write(to: url, options: .atomic)
            return url
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary)
        else { throw Failure() }
        let url = directory.appendingPathComponent("\(name).jpg")
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else { throw Failure() }
        CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw Failure() }
        return url
    }
}
