// Draws the app icon and the repository preview image. Run through scripts/make-icons.sh.
import AppKit

let output = URL(filePath: CommandLine.arguments[1], directoryHint: .isDirectory)

func rotate(byDegrees angle: CGFloat, around center: NSPoint) {
    let transform = NSAffineTransform()
    transform.translateX(by: center.x, yBy: center.y)
    transform.rotate(byDegrees: angle)
    transform.translateX(by: -center.x, yBy: -center.y)
    transform.concat()
}

/// Everything is drawn on a 1024-point square.
func drawIcon() {
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = .black.withAlphaComponent(0.3)
    shadow.shadowBlurRadius = 20
    shadow.shadowOffset = NSSize(width: 0, height: -10)
    shadow.set()
    NSColor.black.setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(
        starting: NSColor(srgbRed: 0.27, green: 0.60, blue: 0.62, alpha: 1),
        ending: NSColor(srgbRed: 0.08, green: 0.25, blue: 0.36, alpha: 1))!.draw(in: tile, angle: -90)

    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    let shoulders = NSBezierPath(ovalIn: NSRect(x: 252, y: -130, width: 520, height: 430))
    NSColor.white.withAlphaComponent(0.92).setFill()
    shoulders.fill()

    // Where the head was a moment ago.
    NSGraphicsContext.saveGraphicsState()
    rotate(byDegrees: 8, around: NSPoint(x: 512, y: 250))
    NSColor.white.withAlphaComponent(0.22).setFill()
    NSBezierPath(ovalIn: NSRect(x: 312, y: 355, width: 400, height: 400)).fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    rotate(byDegrees: -12, around: NSPoint(x: 512, y: 250))
    let head = NSBezierPath(ovalIn: NSRect(x: 312, y: 355, width: 400, height: 400))
    for x in [432.0, 552] {
        let eye = NSBezierPath(roundedRect: NSRect(x: x, y: 505, width: 52, height: 104), xRadius: 26, yRadius: 26)
        head.append(eye.reversed)
    }
    NSColor.white.setFill()
    head.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()
}

func write(width: Int, height: Int, to name: String, draw: () -> Void) throws {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    try bitmap.representation(using: .png, properties: [:])!.write(to: output.appending(path: name))
}

func scaled(_ factor: CGFloat, x: CGFloat = 0, y: CGFloat = 0, _ draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let transform = NSAffineTransform()
    transform.translateX(by: x, yBy: y)
    transform.scale(by: factor)
    transform.concat()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

try FileManager.default.createDirectory(
    at: output.appending(path: "AppIcon.iconset"), withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let suffix = scale == 2 ? "@2x" : ""
        try write(width: pixels, height: pixels, to: "AppIcon.iconset/icon_\(size)x\(size)\(suffix).png") {
            scaled(CGFloat(pixels) / 1024, drawIcon)
        }
    }
}

try write(width: 1280, height: 640, to: "social-preview.png") {
    NSGradient(
        starting: NSColor(srgbRed: 0.96, green: 0.98, blue: 0.98, alpha: 1),
        ending: NSColor(srgbRed: 0.85, green: 0.92, blue: 0.93, alpha: 1))!
        .draw(in: NSRect(x: 0, y: 0, width: 1280, height: 640), angle: -90)
    scaled(0.42, x: 70, y: 105, drawIcon)
    let ink = NSColor(srgbRed: 0.07, green: 0.17, blue: 0.23, alpha: 1)
    NSAttributedString(
        string: "Claude Nod", attributes: [.font: NSFont.systemFont(ofSize: 96, weight: .bold), .foregroundColor: ink]
    ).draw(at: NSPoint(x: 530, y: 320))
    NSAttributedString(
        string: "Start Claude Code on your Mac\nfrom your phone. No terminal.",
        attributes: [.font: NSFont.systemFont(ofSize: 40), .foregroundColor: ink.withAlphaComponent(0.8)]
    ).draw(at: NSPoint(x: 534, y: 205))
}
