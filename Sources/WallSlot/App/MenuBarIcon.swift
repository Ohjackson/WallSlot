import AppKit

/// The menu bar icon: a monochrome template image, 18 pt.
enum MenuBarIcon {
    @MainActor
    static func image() -> NSImage {
        let image = NSImage(systemSymbolName: "photo.on.rectangle", accessibilityDescription: "WallSlot")
            ?? NSImage(size: NSSize(width: 18, height: 18))
        image.isTemplate = true
        return image
    }
}
