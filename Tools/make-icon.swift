import AppKit
import CoreGraphics

// App icon: a calm orange with a gentle light-to-deep fall, and ONE white hand-drawn symbol — a printer's nozzle
// laying down the layers of a print. 24-point grid, one 1.9 stroke with round ends, no fill, opaque on iPhone
// (TestFlight refuses transparency). Hand-drawn, because Apple's licence does not allow SF Symbols in app icons.
//   Run from the repo:  swift Tools/make-icon.swift
let top = CGColor(red: 0xF2 / 255.0, green: 0x95 / 255.0, blue: 0x36 / 255.0, alpha: 1)
let bottom = CGColor(red: 0xD8 / 255.0, green: 0x6C / 255.0, blue: 0x12 / 255.0, alpha: 1)
func symbol(_ ctx: CGContext) {
    // The nozzle's block: a soft box, its sides not quite straight.
    let block = CGMutablePath()
    block.move(to: CGPoint(x: 8.3, y: 3.3))
    block.addCurve(to: CGPoint(x: 15.8, y: 3.4), control1: CGPoint(x: 10.8, y: 3.15), control2: CGPoint(x: 13.3, y: 3.2))
    block.addCurve(to: CGPoint(x: 15.7, y: 8.6), control1: CGPoint(x: 15.95, y: 5.1), control2: CGPoint(x: 15.9, y: 6.9))
    block.addCurve(to: CGPoint(x: 8.2, y: 8.5), control1: CGPoint(x: 13.2, y: 8.75), control2: CGPoint(x: 10.7, y: 8.7))
    block.addCurve(to: CGPoint(x: 8.3, y: 3.3), control1: CGPoint(x: 8.05, y: 6.8), control2: CGPoint(x: 8.1, y: 5.0))
    ctx.addPath(block)
    // The tip: narrowing to a small flat end.
    let tip = CGMutablePath()
    tip.move(to: CGPoint(x: 9.7, y: 8.7))
    tip.addCurve(to: CGPoint(x: 11.2, y: 12.3), control1: CGPoint(x: 10.1, y: 10.0), control2: CGPoint(x: 10.6, y: 11.2))
    tip.addLine(to: CGPoint(x: 12.9, y: 12.3))
    tip.addCurve(to: CGPoint(x: 14.3, y: 8.7), control1: CGPoint(x: 13.5, y: 11.2), control2: CGPoint(x: 13.9, y: 10.0))
    ctx.addPath(tip)
    // Three layers, each a little wider than the one above, each a little uneven.
    for (y, x0, x1, bend) in [(15.3, 8.6, 15.4, 0.12), (18.1, 6.4, 17.7, -0.14), (20.9, 4.2, 19.9, 0.1)] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
        let line = CGMutablePath()
        line.move(to: CGPoint(x: x0, y: y))
        line.addCurve(to: CGPoint(x: x1, y: y + bend), control1: CGPoint(x: x0 + (x1 - x0) / 3, y: y - bend), control2: CGPoint(x: x0 + (x1 - x0) * 2 / 3, y: y + bend * 1.5))
        ctx.addPath(line)
    }
    ctx.setLineWidth(1.9); ctx.strokePath()
}
/// `tile`: the part of the canvas the coloured tile fills (1 = edge to edge, for iPhone; the Mac tile is smaller and rounded).
func draw(size: Int, tile: CGFloat, rounded: Bool, alpha: Bool) -> CGImage {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let info = alpha ? CGImageAlphaInfo.premultipliedLast.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: info)!
    let side = CGFloat(size) * tile, inset = (CGFloat(size) - side) / 2
    let rect = CGRect(x: inset, y: inset, width: side, height: side)
    ctx.saveGState()
    if rounded { ctx.addPath(CGPath(roundedRect: rect, cornerWidth: side * 0.2237, cornerHeight: side * 0.2237, transform: nil)); ctx.clip() } else { ctx.clip(to: rect) }
    let g = CGGradient(colorsSpace: cs, colors: [top, bottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: CGPoint(x: 0, y: rect.maxY), end: CGPoint(x: 0, y: rect.minY), options: [])
    ctx.restoreGState()
    let share: CGFloat = 0.78, s = side * share / 24, off = inset + (side - 24 * s) / 2
    ctx.translateBy(x: off, y: CGFloat(size) - off)   // flip so the 24 grid reads top-down like an SVG
    ctx.scaleBy(x: s, y: -s)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
    ctx.setLineCap(.round); ctx.setLineJoin(.round)
    symbol(ctx)
    return ctx.makeImage()!
}
let dir = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("App/Resources/Assets.xcassets/AppIcon.appiconset")
try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
func write(_ img: CGImage, _ name: String) { try! NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name)) }
write(draw(size: 1024, tile: 1, rounded: false, alpha: false), "icon-1024.png")
for (name, px) in [("mac-16", 16), ("mac-16@2x", 32), ("mac-32", 32), ("mac-32@2x", 64), ("mac-128", 128), ("mac-128@2x", 256), ("mac-256", 256), ("mac-256@2x", 512), ("mac-512", 512), ("mac-512@2x", 1024)] {
    write(draw(size: px, tile: 0.805, rounded: true, alpha: true), name + ".png")
}
print("wrote icons to", dir.path)
