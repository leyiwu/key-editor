// Draws the app icon at every size macOS uses, into an .iconset folder. Run through scripts/make-icon.sh.
// A keycap with the Shift arrow over a globe: Shift doing the job of the globe key, which switches
// input sources on Mac keyboards. Every shape is drawn here; SF Symbols are not used, because Apple
// does not allow them in app icons.
import AppKit

/// The size being drawn, in pixels. The icon is designed on a 1024-unit canvas with an 824-unit
/// tile (the standard macOS grid). Each size is drawn on its own, with the tile's edges on whole
/// pixels, so small sizes stay sharp instead of being scaled down from the large one.
var pixels = 1024
/// Pixels per design unit.
var scale: CGFloat { 2 * (412 * CGFloat(pixels) / 1024).rounded() / 824 }

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
    )
}

/// Shadows ignore the drawing scale, so they are scaled here.
func withShadow(blur: CGFloat, offset: CGFloat, alpha: CGFloat, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = blur * scale
    shadow.shadowOffset = NSSize(width: 0, height: -offset * scale)
    shadow.shadowColor = NSColor.black.withAlphaComponent(alpha)
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

/// The outline arrow printed on Shift keys, filled light. `box` is its size without the line.
func shiftArrow(in box: NSRect, line: CGFloat) {
    let stem = box.width * 0.45, shoulder = box.minY + box.height * 0.46
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: box.midX, y: box.maxY))
    for (x, y) in [
        (box.maxX, shoulder), (box.midX + stem / 2, shoulder), (box.midX + stem / 2, box.minY),
        (box.midX - stem / 2, box.minY), (box.midX - stem / 2, shoulder), (box.minX, shoulder),
    ] {
        arrow.line(to: NSPoint(x: x, y: y))
    }
    arrow.close()
    arrow.lineJoinStyle = .round
    color(0xC9EFE5).setFill()
    arrow.fill()
    color(0x22312F).setStroke()
    arrow.lineWidth = line
    arrow.stroke()
}

/// A wireframe globe: the outline, a pair of meridians and three parallels.
func globe(at center: NSPoint, radius r: CGFloat, line: CGFloat) {
    let lines = NSBezierPath()
    lines.appendOval(in: NSRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
    lines.appendOval(in: NSRect(x: center.x - r * 0.46, y: center.y - r, width: r * 0.92, height: r * 2))
    for dy in [-0.5, 0, 0.5] as [CGFloat] {
        let half = (r * r - dy * dy * r * r).squareRoot()
        lines.move(to: NSPoint(x: center.x - half, y: center.y + dy * r))
        lines.line(to: NSPoint(x: center.x + half, y: center.y + dy * r))
    }
    color(0x11645B).setStroke()
    lines.lineWidth = line
    lines.stroke()
}

func icon() -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let margin = (CGFloat(pixels) - 1024 * scale) / 2
    NSGraphicsContext.current!.cgContext.translateBy(x: margin, y: margin)
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)

    // Background tile.
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    withShadow(blur: 24, offset: 12, alpha: 0.3) {
        color(0x0F5F57).setFill()
        tile.fill()
    }
    NSGradient(starting: color(0x3CC2A6), ending: color(0x11645B))!.draw(in: tile, angle: -90)

    // The keycap: a darker base under a light top, like a key seen from slightly above.
    let cap = NSRect(x: 232, y: 262, width: 560, height: 520)
    withShadow(blur: 40, offset: 20, alpha: 0.45) {
        color(0xB4BBC4).setFill()
        NSBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: -26), xRadius: 96, yRadius: 96).fill()
    }
    let top = NSBezierPath(roundedRect: cap, xRadius: 96, yRadius: 96)
    NSGradient(starting: color(0xFFFFFF), ending: color(0xE3E7EC))!.draw(in: top, angle: -90)
    color(0x000000, 0.10).setStroke()
    top.lineWidth = 4
    top.stroke()

    if pixels <= 32 {
        // At Finder-list sizes the globe would be a smudge, so only a larger arrow is drawn.
        shiftArrow(in: NSRect(x: cap.midX - 184, y: cap.midY - 152, width: 368, height: 318), line: 46)
    } else {
        shiftArrow(in: NSRect(x: cap.midX - 108, y: cap.minY + 268, width: 216, height: 184), line: 29)
        globe(at: NSPoint(x: cap.midX, y: cap.minY + 132), radius: 80, line: 14)
    }
    NSGraphicsContext.current = nil
    return rep
}

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
// The files of an .iconset, by their size in pixels.
let files = [
    16: ["16x16"], 32: ["16x16@2x", "32x32"], 64: ["32x32@2x"], 128: ["128x128"],
    256: ["128x128@2x", "256x256"], 512: ["256x256@2x", "512x512"], 1024: ["512x512@2x"],
]
for (size, names) in files {
    pixels = size
    let png = icon().representation(using: .png, properties: [:])!
    for name in names {
        try png.write(to: folder.appendingPathComponent("icon_\(name).png"))
    }
}
