import AppKit

/// Three quarters of a circle, open at the bottom, filled from the left.
func gaugeImage(percent: Int?, size: CGFloat = 18) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        let width = size * 0.14
        let radius = (size - width) / 2 - 0.5
        let center = NSPoint(x: rect.midX, y: rect.midY)

        func arc(_ fraction: CGFloat, _ color: NSColor) {
            let path = NSBezierPath()
            path.appendArc(
                withCenter: center, radius: radius,
                startAngle: 225, endAngle: 225 - 270 * fraction, clockwise: true)
            path.lineWidth = width
            path.lineCapStyle = .round
            color.setStroke()
            path.stroke()
        }

        arc(1, NSColor.labelColor.withAlphaComponent(0.25))
        if let percent, percent > 0 {
            let color: NSColor =
                percent >= 95 ? NSColor(srgbRed: 0.84, green: 0.27, blue: 0.27, alpha: 1)
                : percent >= 80 ? NSColor(srgbRed: 0.85, green: 0.63, blue: 0.23, alpha: 1)
                : NSColor(srgbRed: 0.85, green: 0.47, blue: 0.34, alpha: 1)
            arc(CGFloat(percent) / 100, color)
        }
        return true
    }
    image.isTemplate = false
    return image
}
