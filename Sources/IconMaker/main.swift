// Draws Clearance's app icon at every size macOS wants, into an .iconset
// folder. Setup.command then turns that folder into an .icns file.
//
// The icon: the cleared-disc mark (an aqua disc with a centre hole with one quarter pulled
// out as an outline) over flat ice, lavender and aqua wave bands, on an
// icy tile. Flat shapes only, with a hard-edged silver shadow for depth.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
}

let paper = rgb(0xF3F7FA)
let ink = rgb(0x313D45)
let aqua = rgb(0x3CC4D8)
let silver = rgb(0xC3CDD5)

/// A ribbon across the tile with two gentle sine edges (y grows upward here).
func band(in tile: CGRect, middle: CGFloat, thickness: CGFloat, phase: CGFloat) -> CGPath {
    let steps = 64
    func y(_ x: CGFloat, _ edge: CGFloat) -> CGFloat {
        let t = (x - tile.minX) / tile.width * .pi * 2
        let wave = sin(t * 0.9 + phase) * tile.height * 0.06
        let swell = (0.55 + 0.45 * sin(t * 0.6 + phase * 1.3)) * tile.height * thickness / 2
        return tile.minY + tile.height * middle + wave + edge * swell
    }
    let path = CGMutablePath()
    for i in 0...steps {
        let x = tile.minX + tile.width * CGFloat(i) / CGFloat(steps)
        let point = CGPoint(x: x, y: y(x, -1))
        if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    for i in stride(from: steps, through: 0, by: -1) {
        let x = tile.minX + tile.width * CGFloat(i) / CGFloat(steps)
        path.addLine(to: CGPoint(x: x, y: y(x, 1)))
    }
    path.closeSubpath()
    return path
}

/// A ring sector, angles in radians counter-clockwise from three o'clock.
func sector(center: CGPoint, outer: CGFloat, inner: CGFloat, from start: CGFloat, to end: CGFloat) -> CGPath {
    let path = CGMutablePath()
    path.addArc(center: center, radius: outer, startAngle: start, endAngle: end, clockwise: false)
    path.addArc(center: center, radius: inner, startAngle: end, endAngle: start, clockwise: true)
    path.closeSubpath()
    return path
}

func drawIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let unit = s / 1024
    // Icy tile on the standard macOS icon grid.
    let tile = CGRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit)
    let tilePath = CGPath(roundedRect: tile, cornerWidth: 185 * unit, cornerHeight: 185 * unit, transform: nil)
    context.addPath(tilePath)
    context.setFillColor(paper)
    context.fillPath()

    // Wave bands, low across the tile.
    context.saveGState()
    context.addPath(tilePath)
    context.clip()
    for (colour, middle, thickness, phase) in [(rgb(0xCFE9F3), 0.30, 0.34, 0.0) as (CGColor, CGFloat, CGFloat, CGFloat),
                                               (rgb(0xC8C6F0, 0.55), 0.24, 0.24, 1.9),
                                               (rgb(0x3CC4D8, 0.35), 0.18, 0.16, 3.6)] {
        context.addPath(band(in: tile, middle: middle, thickness: thickness, phase: phase))
        context.setFillColor(colour)
        context.fillPath()
    }
    context.restoreGState()

    context.addPath(CGPath(roundedRect: tile.insetBy(dx: 2 * unit, dy: 2 * unit),
                           cornerWidth: 183 * unit, cornerHeight: 183 * unit, transform: nil))
    context.setStrokeColor(rgb(0x313D45, 0.14))
    context.setLineWidth(4 * unit)
    context.strokePath()

    // The mark: three quarters of a disc, and the cleared quarter pulled out.
    let center = CGPoint(x: 482 * unit, y: 520 * unit)
    let radius: CGFloat = 250 * unit
    let line: CGFloat = max(20 * unit, 1)
    let hole: CGFloat = radius * 0.3
    let body = sector(center: center, outer: radius, inner: hole, from: .pi / 2, to: .pi * 2)
    context.saveGState()
    context.translateBy(x: 18 * unit, y: -18 * unit)
    context.addPath(body)
    context.setFillColor(silver)
    context.fillPath()
    context.restoreGState()
    context.addPath(body)
    context.setFillColor(aqua)
    context.fillPath()
    context.setLineJoin(.round)
    context.addPath(body)
    context.setStrokeColor(ink)
    context.setLineWidth(line)
    context.strokePath()
    let shift: CGFloat = 62 * unit
    let slice = sector(center: CGPoint(x: center.x + shift, y: center.y + shift), outer: radius, inner: hole,
                       from: 0, to: .pi / 2)
    context.addPath(slice)
    context.setFillColor(rgb(0xFFFFFF))
    context.fillPath()
    context.addPath(slice)
    context.setStrokeColor(ink)
    context.setLineWidth(line)
    context.strokePath()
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
