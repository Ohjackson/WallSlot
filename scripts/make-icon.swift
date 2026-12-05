#!/usr/bin/env swift
// Draws the app icon and writes Resources/AppIcon.icns and docs/icon.png.
// Usage: swift scripts/make-icon.swift   (run from the repo root)
import AppKit

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

func roundedRect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> NSBezierPath {
    NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: r, yRadius: r)
}

func polygon(_ points: [(CGFloat, CGFloat)]) -> NSBezierPath {
    let path = NSBezierPath()
    path.move(to: NSPoint(x: points[0].0, y: points[0].1))
    for point in points.dropFirst() { path.line(to: NSPoint(x: point.0, y: point.1)) }
    path.close()
    return path
}

/// Drawn on a 1024pt canvas (macOS icon grid: 824pt body, 100pt margin for the shadow),
/// in the same frame as Quotepad's and Shotpad's icons: a colored body with a cream card on it.
func drawIcon() {
    // Body: violet with the standard drop shadow.
    let body = roundedRect(100, 100, 824, 824, 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.28)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    color(0x6C5CE7).setFill()
    body.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0x7E70EE), ending: color(0x5A4AD6))!.draw(in: body, angle: -90)

    // Card with nine slots, 3×3.
    let card = NSRect(x: 262, y: 262, width: 500, height: 500)
    NSGraphicsContext.saveGraphicsState()
    let cardShadow = NSShadow()
    cardShadow.shadowColor = color(0x2A1F7A, 0.32)
    cardShadow.shadowBlurRadius = 20
    cardShadow.shadowOffset = NSSize(width: 0, height: -8)
    cardShadow.set()
    color(0xFDFCF8).setFill()
    roundedRect(card.minX, card.minY, card.width, card.height, 40).fill()
    NSGraphicsContext.restoreGraphicsState()

    let padding: CGFloat = 44, gap: CGFloat = 24
    let cell = (card.width - padding * 2 - gap * 2) / 3
    func cellRect(_ column: Int, _ row: Int) -> NSRect {
        NSRect(x: card.minX + padding + CGFloat(column) * (cell + gap),
               y: card.minY + padding + CGFloat(row) * (cell + gap), width: cell, height: cell)
    }
    color(0xDCD6C8).setFill()
    for column in 0..<3 {
        for row in 0..<3 where !(column == 1 && row == 1) {
            let rect = cellRect(column, row)
            roundedRect(rect.minX, rect.minY, rect.width, rect.height, 18).fill()
        }
    }

    // The slot in use: a dark tile with a violet mountain and a small sun.
    let current = cellRect(1, 1)
    let tile = roundedRect(current.minX, current.minY, current.width, current.height, 18)
    color(0x2A2640).setFill()
    tile.fill()
    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    let x = current.minX, y = current.minY, w = current.width
    color(0xFDFCF8).setFill()
    NSBezierPath(ovalIn: NSRect(x: x + w * 0.60, y: y + w * 0.58, width: w * 0.20, height: w * 0.20)).fill()
    color(0x8B7CF6).setFill()
    polygon([(x, y), (x, y + w * 0.28), (x + w * 0.36, y + w * 0.62), (x + w * 0.58, y + w * 0.40),
             (x + w * 0.72, y + w * 0.50), (x + w, y + w * 0.24), (x + w, y)]).fill()
    NSGraphicsContext.restoreGraphicsState()
}

func png(size: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current!.imageInterpolation = .high
    let scale = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    drawIcon()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon-\(UUID().uuidString).iconset")
try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try png(size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try png(size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}

try fm.createDirectory(atPath: "Resources", withIntermediateDirectories: true)
try fm.createDirectory(atPath: "docs", withIntermediateDirectories: true)
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try iconutil.run()
iconutil.waitUntilExit()
guard iconutil.terminationStatus == 0 else { fatalError("iconutil failed") }
try png(size: 512).write(to: URL(fileURLWithPath: "docs/icon.png"))
try? fm.removeItem(at: iconset)
print("Wrote Resources/AppIcon.icns and docs/icon.png")
