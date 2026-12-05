import AppKit

/// The menu bar icon: a monochrome template image, 18 pt. A rounded picture frame with a
/// mountain and a small sun, drawn in code so it stays sharp at every scale.
enum MenuBarIcon {
    static let size = NSSize(width: 18, height: 18)

    @MainActor
    static func image() -> NSImage {
        let image = NSImage(size: size, flipped: false) { _ in
            draw()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "WallSlot"
        return image
    }

    /// Draws the glyph in black into the current context, in an 18×18 pt box (origin bottom left).
    /// On Retina the 1.5 pt stroke has its edges on half points (whole pixels); on a 1x screen the
    /// stroke is 1 pt on whole points, so the frame stays sharp there too.
    static func draw() {
        let pixelsPerPoint = NSGraphicsContext.current?.cgContext.ctm.a ?? 2
        let isRetina = pixelsPerPoint >= 1.5
        let stroke: CGFloat = isRetina ? 1.5 : 1
        let outer = isRetina ? NSRect(x: 1, y: 2.5, width: 16, height: 13) : NSRect(x: 1, y: 3, width: 16, height: 12)
        let frameRect = outer.insetBy(dx: stroke / 2, dy: stroke / 2)
        NSColor.black.set()

        // Frame.
        let frame = NSBezierPath(roundedRect: frameRect, xRadius: 3, yRadius: 3)
        frame.lineWidth = stroke
        frame.stroke()

        // Sun.
        NSBezierPath(ovalIn: NSRect(x: 11, y: isRetina ? 9.5 : 10, width: 3, height: 3)).fill()

        // Mountains, clipped to the inside of the frame so they meet the frame's bottom edge.
        NSGraphicsContext.saveGraphicsState()
        let inner = frameRect.insetBy(dx: stroke / 4, dy: stroke / 4)
        NSBezierPath(roundedRect: inner, xRadius: 3 - stroke / 4, yRadius: 3 - stroke / 4).addClip()
        let mountains = NSBezierPath()
        mountains.move(to: NSPoint(x: 1, y: 3))
        mountains.line(to: NSPoint(x: 1, y: 5.5))
        mountains.line(to: NSPoint(x: 6.5, y: 10.5))
        mountains.line(to: NSPoint(x: 10, y: 7))
        mountains.line(to: NSPoint(x: 11.75, y: 8.5))
        mountains.line(to: NSPoint(x: 17, y: 4))
        mountains.line(to: NSPoint(x: 17, y: 3))
        mountains.close()
        mountains.fill()
        NSGraphicsContext.restoreGraphicsState()
    }
}
