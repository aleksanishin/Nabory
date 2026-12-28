import AppKit

func color(_ hex: Int, alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

func gradient(_ colors: [Int]) -> NSGradient {
    NSGradient(colors: colors.map { color($0) })!
}

func drawLayer(y: CGFloat, side: [Int], face: [Int], shadowColor: NSColor) {
    let base = NSBezierPath(roundedRect: NSRect(x: 98, y: y, width: 828, height: 607),
                            xRadius: 175, yRadius: 175)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowOffset = NSSize(width: 0, height: -19)
    shadow.shadowBlurRadius = 25
    shadow.shadowColor = shadowColor
    shadow.set()
    shadowColor.withAlphaComponent(1).setFill()
    base.fill()
    NSGraphicsContext.restoreGraphicsState()
    gradient(side).draw(in: base, angle: -90)

    let top = NSBezierPath(roundedRect: NSRect(x: 101, y: y + 67, width: 822, height: 545),
                           xRadius: 173, yRadius: 173)
    gradient(face).draw(in: top, angle: -73)
    color(0xffffff, alpha: 0.55).setStroke()
    top.lineWidth = 6
    top.stroke()
}

func drawGlobe() {
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current!.cgContext.translateBy(x: 512, y: 653)
    let radius: CGFloat = 190
    let path = NSBezierPath()
    path.appendOval(in: NSRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
    path.appendOval(in: NSRect(x: -radius * 0.428, y: -radius, width: radius * 0.856, height: 2 * radius))
    let x = radius * 0.898
    for y in [-radius * 0.44, radius * 0.44] {
        path.move(to: NSPoint(x: -x, y: y))
        path.curve(to: NSPoint(x: x, y: y),
                   controlPoint1: NSPoint(x: -x * 0.44, y: y * 0.69),
                   controlPoint2: NSPoint(x: x * 0.44, y: y * 0.69))
    }
    color(0x1239c0).setStroke()
    path.lineWidth = 41
    path.stroke()
    NSGraphicsContext.restoreGraphicsState()
}

func bitmap(size: Int, draw: () -> Void) -> NSBitmapImageRep {
    let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                 bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                 colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)!
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return image
}

let master = bitmap(size: 1024) {
    drawLayer(y: 86, side: [0x4b68eb, 0x2036b9, 0x112675], face: [0x4ab6ff, 0x215bff],
              shadowColor: color(0x050c35, alpha: 0.31))
    drawLayer(y: 202, side: [0x009bec, 0x0081ef, 0x006be3], face: [0x7affff, 0x25dafa],
              shadowColor: color(0x141466, alpha: 0.48))
    drawLayer(y: 318, side: [0xe1e7fa, 0xb8c3da, 0xa5aec8], face: [0xffffff, 0xf8faff, 0xe4eaff],
              shadowColor: color(0x113da1, alpha: 0.41))
    drawGlobe()
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let size = points * scale
        let image = size == 1024 ? master : bitmap(size: size) {
            let context = NSGraphicsContext.current!.cgContext
            context.interpolationQuality = .high
            context.draw(master.cgImage!, in: CGRect(x: 0, y: 0, width: size, height: size))
        }
        let filename = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
        let url = URL(fileURLWithPath: ".build/Smena.iconset/" + filename)
        try image.representation(using: .png, properties: [:])!.write(to: url)
    }
}
