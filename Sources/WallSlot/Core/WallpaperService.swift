import AppKit

/// The wallpaper on each display at one moment, plus the slot that was current then (nil if none).
/// Keys are display ids (`NSScreen.displayID`).
struct WallpaperSnapshot: Equatable, Sendable {
    var images: [CGDirectDisplayID: URL]
    var slot: Int?
}

/// Sets and reads the desktop picture. A protocol so tests can use a fake.
@MainActor
protocol WallpaperSetting: AnyObject {
    /// Current image per connected display.
    func snapshot() -> WallpaperSnapshot
    /// Sets `url` on every connected display.
    func set(_ url: URL) throws
    /// Sets each display back to its image in `snapshot`. Displays not in the snapshot are left alone.
    func restore(_ snapshot: WallpaperSnapshot) throws
    /// The picture macOS reports for the main display, if any.
    func mainImageURL() -> URL?
    /// Called after displays are added, removed or rearranged.
    var onScreensChanged: (@MainActor () -> Void)? { get set }
}

/// `NSWorkspace` desktop-picture calls. macOS applies them to the current Space of each display only.
@MainActor
final class WallpaperService: WallpaperSetting {
    var onScreensChanged: (@MainActor () -> Void)?
    private var screenObserver: NSObjectProtocol?

    init() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.onScreensChanged?() }
        }
    }

    func snapshot() -> WallpaperSnapshot {
        var images: [CGDirectDisplayID: URL] = [:]
        for screen in NSScreen.screens {
            if let id = screen.displayID, let url = NSWorkspace.shared.desktopImageURL(for: screen) {
                images[id] = url
            }
        }
        return WallpaperSnapshot(images: images, slot: nil)
    }

    func mainImageURL() -> URL? {
        (NSScreen.main ?? NSScreen.screens.first).flatMap { NSWorkspace.shared.desktopImageURL(for: $0) }
    }

    func set(_ url: URL) throws {
        for screen in NSScreen.screens {
            try setImage(url, on: screen)
        }
    }

    func restore(_ snapshot: WallpaperSnapshot) throws {
        for screen in NSScreen.screens {
            guard let id = screen.displayID, let url = snapshot.images[id] else { continue }
            try setImage(url, on: screen)
        }
    }

    private func setImage(_ url: URL, on screen: NSScreen) throws {
        guard NSWorkspace.shared.desktopImageURL(for: screen) != url else { return }
        // Keep the display's current scaling / fill color.
        let options = NSWorkspace.shared.desktopImageOptions(for: screen) ?? [:]
        try NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: options)
    }
}

extension NSScreen {
    var displayID: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}
