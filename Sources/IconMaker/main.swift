// Draws Clearance's app icon at every size macOS wants, into an .iconset
// folder. Setup.command then turns that folder into an .icns file.
//
// The icon: the ring mark (a disc's grooves as eccentric rings, with the
// top-right quarter cleared out and pulled away as a dashed ghost) glowing
// phosphor green over a wire grid that bends up into a wave, on a
// near-black green tile.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let ground = rgb(0x06120C)
let faint = rgb(0x1E4128)
let dim = rgb(0x3F7A47)
let phosphor = rgb(0xB8F36B)

/// The wire floor grid, in a y-down space (the context is flipped).
func warpedGrid(in rect: CGRect, columns: Int, rows: Int, lift: CGFloat) -> CGPath {
    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        let perspective = 0.35 + 0.65 * v
        let x = rect.minX + rect.width / 2 + (u - 0.5) * rect.width * perspective * 1.15
        var y = rect.minY + rect.height * (0.25 + 0.75 * pow(v, 1.6))
        let crest = (u - 0.78) / 0.16
        y -= exp(-crest * crest) * (0.6 + 0.4 * v) * rect.height * lift
        return CGPoint(x: x, y: y)
    }
    let path = CGMutablePath()
    for i in 0...columns {
        let u = CGFloat(i) / CGFloat(columns)
        path.move(to: point(u, 0))
        for j in 1...40 { path.addLine(to: point(u, CGFloat(j) / 40)) }
    }
    for j in 0...rows {
        let v = CGFloat(j) / CGFloat(rows)
        path.move(to: point(0, v))
        for i in 1...80 { path.addLine(to: point(CGFloat(i) / 80, v)) }
    }
    return path
}

/// Rings shrinking toward the lower left, all inside the outer one.
func grooves(center c: CGPoint, radius r: CGFloat, rings: Int) -> CGPath {
    let path = CGMutablePath()
    for i in 0..<rings {
        let rr = r * (1 - CGFloat(i) / CGFloat(rings))
        let o = CGPoint(x: c.x - (r - rr) * 0.45, y: c.y + (r - rr) * 0.45)
        path.addEllipse(in: CGRect(x: o.x - rr, y: o.y - rr, width: rr * 2, height: rr * 2))
    }
    return path
}

/// The mark, drawn once; called twice for the glow and the crisp line.
func drawMark(_ context: CGContext, center c: CGPoint, radius r: CGFloat, rings: Int, line: CGFloat) {
    context.setStrokeColor(phosphor)
    context.setLineWidth(line)
    // Three quarters: everything but the top-right quadrant.
    context.saveGState()
    let keep = CGMutablePath()
    keep.move(to: CGPoint(x: c.x - r - line, y: c.y - r - line))
    keep.addLine(to: CGPoint(x: c.x, y: c.y - r - line))
    keep.addLine(to: c)
    keep.addLine(to: CGPoint(x: c.x + r + line, y: c.y))
    keep.addLine(to: CGPoint(x: c.x + r + line, y: c.y + r + line))
    keep.addLine(to: CGPoint(x: c.x - r - line, y: c.y + r + line))
    keep.closeSubpath()
    context.addPath(keep)
    context.clip()
    context.addPath(grooves(center: c, radius: r, rings: rings))
    context.strokePath()
    context.restoreGState()
    // The cleared quarter, pulled up and right, dashed.
    context.saveGState()
    let shift = r * 0.16
    context.translateBy(x: shift, y: -shift)
    context.clip(to: CGRect(x: c.x, y: c.y - r - line, width: r + line, height: r + line))
    context.setAlpha(0.8)
    context.setLineDash(phase: 0, lengths: [line * 2, line * 1.8])
    context.addPath(grooves(center: c, radius: r, rings: rings))
    context.strokePath()
    context.restoreGState()
    // The edges of the cut.
    context.saveGState()
    context.setLineCap(.square)
    context.move(to: CGPoint(x: c.x, y: c.y - r))
    context.addLine(to: c)
    context.addLine(to: CGPoint(x: c.x + r, y: c.y))
    context.strokePath()
    context.restoreGState()
}

func drawIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    // Work top-down, like the screen.
    context.translateBy(x: 0, y: s)
    context.scaleBy(x: 1, y: -1)
    let unit = s / 1024
    // The tile, on the standard macOS icon grid.
    let tile = CGRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185 * unit, cornerHeight: 185 * unit, transform: nil)
    context.addPath(tilePath)
    context.setFillColor(ground)
    context.fillPath()

    // The wire wave, low across the tile.
    if size >= 64 {
        context.saveGState()
        context.addPath(tilePath)
        context.clip()
        let grid = CGRect(x: tile.minX - 55 * unit, y: tile.minY + tile.height * 0.52,
                          width: tile.width + 110 * unit, height: tile.height * 0.5)
        context.addPath(warpedGrid(in: grid, columns: 18, rows: 7, lift: 0.5))
        context.setStrokeColor(dim)
        context.setLineWidth(max(1.6 * unit, 0.6))
        context.strokePath()
        context.restoreGState()
    }

    context.addPath(CGPath(roundedRect: tile.insetBy(dx: 2 * unit, dy: 2 * unit),
                           cornerWidth: 183 * unit, cornerHeight: 183 * unit, transform: nil))
    context.setStrokeColor(faint)
    context.setLineWidth(max(4 * unit, 1))
    context.strokePath()

    // The mark, with a phosphor glow under the crisp line.
    let center = CGPoint(x: tile.minX + tile.width * 0.47, y: tile.minY + tile.height * 0.45)
    let radius = tile.width * 0.27
    let rings = size >= 256 ? 7 : (size >= 64 ? 5 : 3)
    let line = max(tile.width * 7 / 600, size <= 32 ? 1.3 : 1)
    context.saveGState()
    context.setShadow(offset: .zero, blur: max(28 * unit, 2), color: rgb(0xB8F36B, 0.75))
    drawMark(context, center: center, radius: radius, rings: rings, line: line)
    context.setShadow(offset: .zero, blur: max(8 * unit, 1), color: rgb(0xB8F36B, 0.8))
    drawMark(context, center: center, radius: radius, rings: rings, line: line)
    context.restoreGState()
    drawMark(context, center: center, radius: radius, rings: rings, line: line)
    return context.makeImage()
}

func writePNG(_ image: CGImage, to url: URL) -> Bool {
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
    else { return false }
    CGImageDestinationAddImage(destination, image, nil)
    return CGImageDestinationFinalize(destination)
}

let output = URL(fileURLWithPath: CommandLine.arguments.dropFirst().first ?? "Clearance.iconset")
try? FileManager.default.removeItem(at: output)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
let sizes: [(name: String, pixels: Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32), ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256), ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024),
]
var failed = false
for entry in sizes {
    guard let image = drawIcon(size: entry.pixels),
          writePNG(image, to: output.appendingPathComponent(entry.name + ".png")) else {
        failed = true
        continue
    }
}
if failed {
    FileHandle.standardError.write("IconMaker: some sizes failed\n".data(using: .utf8)!)
    exit(1)
}
print("Icon images written to \(output.path)")
