// Draws the app icon and writes a 1024×1024 PNG. Run through scripts/make-icon.sh.
// A keycap with the Shift arrow, and 中 / A for the two input sources it switches between.
import AppKit

let size = 1024
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
    samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
    )
}

func withShadow(blur: CGFloat, offset: CGFloat, alpha: CGFloat, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = NSSize(width: 0, height: -offset)
    shadow.shadowColor = NSColor.black.withAlphaComponent(alpha)
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

// Background tile, in the standard macOS icon grid (824 pt tile on a 1024 pt canvas).
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
withShadow(blur: 24, offset: 12, alpha: 0.3) {
    color(0x0F5F57).setFill()
    tile.fill()
}
NSGradient(starting: color(0x3CC2A6), ending: color(0x11645B))!.draw(in: tile, angle: -90)

// The keycap: a darker base under a light top, like a key seen from slightly above.
let cap = NSRect(x: 232, y: 262, width: 560, height: 520)
let base = NSBezierPath(roundedRect: cap.offsetBy(dx: 0, dy: -26), xRadius: 96, yRadius: 96)
withShadow(blur: 40, offset: 20, alpha: 0.45) {
    color(0xB4BBC4).setFill()
    base.fill()
}
let top = NSBezierPath(roundedRect: cap, xRadius: 96, yRadius: 96)
NSGradient(starting: color(0xFFFFFF), ending: color(0xE3E7EC))!.draw(in: top, angle: -90)
color(0x000000, 0.10).setStroke()
top.lineWidth = 4
top.stroke()

// The Shift arrow.
let ink = color(0x22312F)
let arrowConfig = NSImage.SymbolConfiguration(pointSize: 250, weight: .semibold)
    .applying(NSImage.SymbolConfiguration(paletteColors: [ink]))
if let arrow = NSImage(systemSymbolName: "shift", accessibilityDescription: nil)?.withSymbolConfiguration(arrowConfig) {
    let arrowSize = arrow.size
    arrow.draw(in: NSRect(
        x: cap.midX - arrowSize.width / 2, y: cap.minY + 210,
        width: arrowSize.width, height: arrowSize.height
    ))
}

// 中 / A under the arrow.
let label = NSAttributedString(string: "中 / A", attributes: [
    .font: NSFont.systemFont(ofSize: 112, weight: .semibold),
    .foregroundColor: color(0x11645B),
])
let labelSize = label.size()
label.draw(at: NSPoint(x: cap.midX - labelSize.width / 2, y: cap.minY + 62))

NSGraphicsContext.current = nil
let output = URL(fileURLWithPath: CommandLine.arguments[1])
try rep.representation(using: .png, properties: [:])!.write(to: output)
