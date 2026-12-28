// Draws the background of the disk image window: background.swift <out.png> <scale>
import AppKit
let scale = CGFloat(Double(CommandLine.arguments[2])!), w: CGFloat = 640, h: CGFloat = 400
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(w * scale), pixelsHigh: Int(h * scale), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = NSSize(width: w, height: h)
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
NSColor(red: 0xF5/255, green: 0xF6/255, blue: 0xF8/255, alpha: 1).setFill()
NSRect(x: 0, y: 0, width: w, height: h).fill()
// Arrow between the two icons, whose centres are 180 pt from the top
let y = h - 180, gold = NSColor(red: 0xF0/255, green: 0xB9/255, blue: 0x3A/255, alpha: 1)
let p = NSBezierPath()
p.lineWidth = 11; p.lineCapStyle = .round; p.lineJoinStyle = .round
p.move(to: NSPoint(x: 274, y: y)); p.line(to: NSPoint(x: 364, y: y))
p.move(to: NSPoint(x: 342, y: y + 22)); p.line(to: NSPoint(x: 366, y: y)); p.line(to: NSPoint(x: 342, y: y - 22))
gold.setStroke(); p.stroke()
func text(_ s: String, _ size: CGFloat, _ weight: NSFont.Weight, _ color: NSColor, _ top: CGFloat) {
    let a = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color])
    a.draw(at: NSPoint(x: (w - a.size().width) / 2, y: h - top - a.size().height))
}
text("把刷百遍拖进“应用程序”", 17, .semibold, NSColor(red: 0x14/255, green: 0x1A/255, blue: 0x2E/255, alpha: 1), 296)
text("Drag the app to Applications", 13, .regular, NSColor(red: 0x5A/255, green: 0x61/255, blue: 0x75/255, alpha: 1), 323)
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
