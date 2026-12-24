import AppKit

/// The menu bar icon: a small head that leans in to listen.
@MainActor
enum StatusIcon {
    enum Style: Equatable {
        case active, inactive, problem
    }

    /// `lean` goes from 0 (at rest) to 1 (fully nodding).
    static func image(_ style: Style, lean: CGFloat = 0) -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            draw(style, lean: lean)
            return true
        }
        // Problems keep their color. Everything else follows the menu bar.
        image.isTemplate = style != .problem
        return image
    }

    private static func draw(_ style: Style, lean: CGFloat) {
        let ink = style == .problem ? NSColor.labelColor : NSColor.black
        ink.set()

        let shoulders = NSBezierPath()
        shoulders.move(to: NSPoint(x: 3, y: 1.75))
        shoulders.curve(
            to: NSPoint(x: 15, y: 1.75), controlPoint1: NSPoint(x: 5.2, y: 4.6),
            controlPoint2: NSPoint(x: 12.8, y: 4.6))
        shoulders.lineWidth = 1.5
        shoulders.lineCapStyle = .round
        shoulders.stroke()

        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        rotate(byDegrees: -8 - 16 * lean, around: NSPoint(x: 9, y: 5))
        drawHead(style)
    }

    private static func drawHead(_ style: Style) {
        let frame = NSRect(x: 3.6, y: 5.7, width: 10.8, height: 10.8)
        let head = NSBezierPath(ovalIn: style == .active ? frame : frame.insetBy(dx: 0.7, dy: 0.7))
        switch style {
        case .active:
            head.append(eyes().reversed)
            head.fill()
        case .inactive:
            head.lineWidth = 1.4
            head.stroke()
            eyes().fill()
        case .problem:
            head.lineWidth = 1.4
            head.stroke()
            NSColor.systemOrange.setFill()
            NSBezierPath(roundedRect: NSRect(x: 8.1, y: 10.4, width: 1.8, height: 4.2), xRadius: 0.9, yRadius: 0.9)
                .fill()
            NSBezierPath(ovalIn: NSRect(x: 8.05, y: 7.6, width: 1.9, height: 1.9)).fill()
        }
    }

    private static func eyes() -> NSBezierPath {
        let path = NSBezierPath()
        for x in [6.7, 9.9] {
            path.appendRoundedRect(NSRect(x: x, y: 9.9, width: 1.5, height: 2.9), xRadius: 0.75, yRadius: 0.75)
        }
        return path
    }

    private static func rotate(byDegrees angle: CGFloat, around center: NSPoint) {
        let transform = NSAffineTransform()
        transform.translateX(by: center.x, yBy: center.y)
        transform.rotate(byDegrees: angle)
        transform.translateX(by: -center.x, yBy: -center.y)
        transform.concat()
    }
}
