import AppKit

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: 1)
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1,2] {
        let n = points * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8,
                        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                        bytesPerRow: 0, bitsPerPixel: 0)!
        let context = NSGraphicsContext(bitmapImageRep: image)!
        NSGraphicsContext.current = context
        let factor = CGFloat(n) / 1024
        context.cgContext.scaleBy(x:factor, y:factor)
        let base = NSBezierPath(roundedRect:NSRect(x:92,y:92,width:840,height:840), xRadius:193, yRadius:193)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowOffset = NSSize(width:0,height:-22*factor)
        shadow.shadowBlurRadius = 29*factor
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.33)
        shadow.set()
        color(52,56,180).setFill()
        base.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting:color(94,103,248), ending:color(45,34,144))!.draw(in:base,angle:-65)
        func letter(_ value: String,_ x:CGFloat,_ y:CGFloat, _ ink:NSColor) {
            let style: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:385,weight:.bold), .foregroundColor:ink]
            let text = value as NSString
            let size = text.size(withAttributes:style)
            text.draw(at:NSPoint(x:x-size.width/2,y:y-size.height/2),withAttributes:style)
        }
        let mint = color(141,250,222)
        letter("A",359,594,.white)
        letter("Я",665,430,mint)
        func arrow(_ ink:NSColor) {
            let a = NSBezierPath()
            a.move(to:NSPoint(x:545,y:744))
            a.line(to:NSPoint(x:775,y:744))
            a.move(to:NSPoint(x:704,y:811))
            a.line(to:NSPoint(x:775,y:744))
            a.line(to:NSPoint(x:704,y:677))
            a.lineWidth = 45
            a.lineCapStyle = .round
            a.lineJoinStyle = .round
            ink.setStroke()
            a.stroke()
        }
        arrow(mint)
        context.cgContext.translateBy(x:1024,y:1024)
        context.cgContext.rotate(by:.pi)
        arrow(.white)
        NSGraphicsContext.current = nil
        let filename = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
        try image.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:".build/Smena.iconset/" + filename))
    }
}
