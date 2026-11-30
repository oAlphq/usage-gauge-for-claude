// Draws the app icon: swift make-icon.swift <out.iconset>
import AppKit

func draw(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(px) / 1024
    let transform = NSAffineTransform()
    transform.scale(by: scale)
    transform.concat()

    // The macOS icon grid: an 824 pt tile centred in 1024.
    let tile = NSBezierPath(
        roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(
        starting: NSColor(srgbRed: 0.25, green: 0.24, blue: 0.23, alpha: 1),
        ending: NSColor(srgbRed: 0.12, green: 0.115, blue: 0.11, alpha: 1))!
        .draw(in: tile, angle: -90)

    // Slightly low, so the open arc looks centred.
    let center = NSPoint(x: 512, y: 486)
    func arc(_ fraction: CGFloat) -> NSBezierPath {
        let path = NSBezierPath()
        path.appendArc(
            withCenter: center, radius: 238, startAngle: 225,
            endAngle: 225 - 270 * fraction, clockwise: true)
        path.lineWidth = 88
        path.lineCapStyle = .round
        return path
    }
    NSColor(white: 1, alpha: 0.16).setStroke()
    arc(1).stroke()
    NSColor(srgbRed: 0.89, green: 0.49, blue: 0.35, alpha: 1).setStroke()
    arc(0.66).stroke()

    NSColor(srgbRed: 0.97, green: 0.94, blue: 0.90, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: center.x - 58, y: center.y - 58, width: 116, height: 116)).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try draw(size).write(to: out.appendingPathComponent("icon_\(size)x\(size).png"))
    try draw(size * 2).write(to: out.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
