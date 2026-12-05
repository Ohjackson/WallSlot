import AppKit
import ImageIO

/// Small slot thumbnails, made once per image file and size with ImageIO and kept in memory.
/// Slot image file names change whenever the image changes, so a cached entry never goes stale.
@MainActor
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private var images: [String: NSImage] = [:]
    private var fileNamesByKey: [String: String] = [:]

    var count: Int { images.count }

    /// A `size` (points) thumbnail of `url`, cropped to fill, with rounded corners. Nil if the file can't be read.
    func thumbnail(for url: URL, size: CGSize, scale: CGFloat = ThumbnailCache.screenScale, cornerRadius: CGFloat = 3) -> NSImage? {
        let fileName = url.lastPathComponent
        let key = ThumbnailGeometry.cacheKey(fileName: fileName, size: size, scale: scale)
        if let cached = images[key] { return cached }
        guard let image = Self.makeThumbnail(url: url, size: size, scale: scale, cornerRadius: cornerRadius) else { return nil }
        images[key] = image
        fileNamesByKey[key] = fileName
        return image
    }

    /// Drops thumbnails of files that are no longer in any slot.
    func prune(keeping fileNames: Set<String>) {
        for (key, name) in fileNamesByKey where !fileNames.contains(name) {
            images[key] = nil
            fileNamesByKey[key] = nil
        }
    }

    static var screenScale: CGFloat {
        max(2, NSScreen.screens.map(\.backingScaleFactor).max() ?? 2)
    }

    private static func makeThumbnail(url: URL, size: CGSize, scale: CGFloat, cornerRadius: CGFloat) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let imageSize = pixelSize(of: source) ?? .zero
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: ThumbnailGeometry.maxPixelSize(image: imageSize, box: size, scale: scale),
        ]
        guard let decoded = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }

        let decodedSize = CGSize(width: decoded.width, height: decoded.height)
        let crop = ThumbnailGeometry.cropRect(image: decodedSize, box: size)
        guard let cropped = decoded.cropping(to: crop.integral) else { return nil }

        let image = NSImage(size: size, flipped: false) { rect in
            NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius).addClip()
            NSGraphicsContext.current?.imageInterpolation = .high
            NSGraphicsContext.current?.cgContext.draw(cropped, in: rect)
            return true
        }
        return image
    }

    /// Pixel size as displayed (width and height swapped for rotated EXIF orientations).
    private static func pixelSize(of source: CGImageSource) -> CGSize? {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let orientation = props[kCGImagePropertyOrientation] as? Int ?? 1
        return orientation >= 5 ? CGSize(width: height, height: width) : CGSize(width: width, height: height)
    }
}
