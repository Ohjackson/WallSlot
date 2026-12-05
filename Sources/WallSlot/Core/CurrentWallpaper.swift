import Foundation

/// Decides whether the picture macOS reports as the wallpaper is a real file worth copying.
/// For moving (Aerial) wallpapers, pictures from Photos and other non-file wallpapers, macOS 27 reports
/// a stand-in (`DefaultDesktop.heic`, a link into `/System/Library/Wallpapers/`) instead of what is on screen.
enum CurrentWallpaper {
    static let standInPaths: Set<String> = ["/System/Library/CoreServices/DefaultDesktop.heic"]
    static let standInFolder = "/System/Library/Wallpapers/"

    static func savableFile(_ url: URL?, fileManager: FileManager = .default) -> URL? {
        guard let url, url.isFileURL else { return nil }
        let resolved = url.resolvingSymlinksInPath().path
        if standInPaths.contains(url.path) || standInPaths.contains(resolved) || resolved.hasPrefix(standInFolder) { return nil }
        guard SlotImageFiles.isAccepted(url), fileManager.fileExists(atPath: resolved) else { return nil }
        return url
    }
}
