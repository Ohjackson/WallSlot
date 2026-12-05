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

/// Drawn on a 1024pt canvas (macOS icon grid: 824pt body, 100pt margin for the shadow).
func drawIcon() {
    // Body: deep night-blue gradient with the standard drop shadow.
    let body = roundedRect(100, 100, 824, 824, 185)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x000000, 0.28)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    color(0x23264A).setFill()
    body.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0x2E3363), ending: color(0x171933))!.draw(in: body, angle: -90)

    // Nine slots: one landscape seen through a 3×3 grid of tiles.
    let tile: CGFloat = 200, gap: CGFloat = 24, origin: CGFloat = 188
    let tiles = NSBezierPath()
    for row in 0..<3 {
        for column in 0..<3 {
            tiles.append(roundedRect(origin + CGFloat(column) * (tile + gap), origin + CGFloat(row) * (tile + gap), tile, tile, 44))
        }
    }
    NSGraphicsContext.saveGraphicsState()
    tiles.addClip()
    let scene = NSRect(x: origin, y: origin, width: 3 * tile + 2 * gap, height: 3 * tile + 2 * gap)
    NSGradient(colors: [color(0xFFD2A0), color(0xF79FB4), color(0x8F8EF2), color(0x4560DA)],
               atLocations: [0.25, 0.45, 0.72, 1], colorSpace: .sRGB)!.draw(in: scene, angle: 90)
    // Sun with a soft glow, inside the top-right tile.
    color(0xFFF3D6, 0.3).setFill()
    NSBezierPath(ovalIn: NSRect(x: 666, y: 646, width: 132, height: 132)).fill()
    color(0xFFF6E0).setFill()
    NSBezierPath(ovalIn: NSRect(x: 688, y: 668, width: 88, height: 88)).fill()
    // Mountains, back to front.
    color(0xA48BE3).setFill()
    polygon([(188, 430), (290, 500), (370, 465), (512, 575), (650, 470), (730, 520), (836, 440), (836, 188), (188, 188)]).fill()
    color(0x6449C2).setFill()
    polygon([(188, 360), (300, 450), (420, 380), (530, 455), (680, 340), (836, 390), (836, 188), (188, 188)]).fill()
    color(0x2B1F6B).setFill()
    polygon([(188, 260), (400, 310), (620, 245), (836, 300), (836, 188), (188, 188)]).fill()
    NSGraphicsContext.restoreGraphicsState()

    // The current slot: a white ring around the center tile.
    let ring = roundedRect(origin + tile + gap - 9, origin + tile + gap - 9, tile + 18, tile + 18, 52)
    ring.lineWidth = 12
    color(0xFFFFFF).setStroke()
    ring.stroke()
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
