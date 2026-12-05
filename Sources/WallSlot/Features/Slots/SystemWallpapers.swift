import Foundation

/// A picture that ships with macOS and can be copied into a slot.
struct SystemWallpaper: Equatable, Identifiable, Sendable {
    enum Kind: Sendable { case picture, color }

    /// File name without the extension, e.g. "Mac Blue". Used as the slot name.
    let name: String
    let url: URL
    /// A small ready-made preview when macOS has one, so the picker doesn't decode 20 MB pictures.
    let thumbnailURL: URL?
    let kind: Kind

    var id: URL { url }
}

/// Finds the wallpapers in `/System/Library/Desktop Pictures` that are real files on disk.
/// The `.madesktop` entries are only pointers to pictures macOS downloads on demand, so they are left out.
enum SystemWallpapers {
    static let defaultDirectory = URL(fileURLWithPath: "/System/Library/Desktop Pictures", isDirectory: true)

    static func list(in directory: URL = defaultDirectory) -> [SystemWallpaper] {
        let fm = FileManager.default
        let thumbnails = directory.appendingPathComponent(".thumbnails", isDirectory: true)
        var found: [SystemWallpaper] = []

        func thumbnail(named name: String) -> URL? {
            let url = thumbnails.appendingPathComponent("\(name).heic")
            return fm.fileExists(atPath: url.path) ? url : nil
        }

        // Pictures at the top level.
        for url in contents(of: directory) where SlotImageFiles.isAccepted(url) {
            let name = url.deletingPathExtension().lastPathComponent
            found.append(SystemWallpaper(name: name, url: url, thumbnailURL: thumbnail(named: name), kind: .picture))
        }
        // Pictures kept in their own folder, e.g. `.wallpapers/Sonoma Horizon/Sonoma Horizon.heic`.
        for folder in contents(of: directory.appendingPathComponent(".wallpapers", isDirectory: true)) {
            let name = folder.lastPathComponent
            let url = folder.appendingPathComponent("\(name).heic")
            guard fm.fileExists(atPath: url.path) else { continue }
            let preview = folder.appendingPathComponent("\(name) Thumbnail.png")
            found.append(SystemWallpaper(
                name: name, url: url,
                thumbnailURL: fm.fileExists(atPath: preview.path) ? preview : thumbnail(named: name),
                kind: .picture
            ))
        }
        // Solid colors.
        for url in contents(of: directory.appendingPathComponent("Solid Colors", isDirectory: true)) where SlotImageFiles.isAccepted(url) {
            found.append(SystemWallpaper(name: url.deletingPathExtension().lastPathComponent, url: url, thumbnailURL: nil, kind: .color))
        }

        return sorted(found, order: order(in: directory))
    }

    /// The order System Settings uses (`.orderedPictures.plist`, a list of file names); anything not in it goes last, by name.
    static func sorted(_ wallpapers: [SystemWallpaper], order: [String]) -> [SystemWallpaper] {
        let rank = Dictionary(order.enumerated().map { ($1, $0) }, uniquingKeysWith: { first, _ in first })
        return wallpapers.sorted { a, b in
            let ra = rank[a.url.lastPathComponent] ?? Int.max
            let rb = rank[b.url.lastPathComponent] ?? Int.max
            if ra != rb { return ra < rb }
            return a.name.localizedStandardCompare(b.name) == .orderedAscending
        }
    }

    private static func order(in directory: URL) -> [String] {
        guard let data = try? Data(contentsOf: directory.appendingPathComponent(".orderedPictures.plist")),
              let list = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String]
        else { return [] }
        return list
    }

    private static func contents(of directory: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
    }
}
