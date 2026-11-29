// Draws Clearance's app icon at every size macOS wants, into an .iconset
// folder. Setup.command then turns that folder into an .icns file.
//
// The icon: a mango shop tag with an ink edge and hole, tilted, on
// near-white paper, with a thin ink string. Flat shapes only.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let paper = CGColor(red: 0xFA / 255, green: 0xFA / 255, blue: 0xF7 / 255, alpha: 1)
let ink = CGColor(red: 0x31 / 255, green: 0x3D / 255, blue: 0x45 / 255, alpha: 1)
let mango = CGColor(red: 1, green: 0xD1 / 255, blue: 0, alpha: 1)

func drawIcon(size: Int) -> CGImage? {
    let s = CGFloat(size)
    guard let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    let unit = s / 1024
    // Paper tile on the standard macOS icon grid.
    let tile = CGRect(x: 100 * unit, y: 100 * unit, width: 824 * unit, height: 824 * unit)
    context.addPath(CGPath(roundedRect: tile, cornerWidth: 185 * unit, cornerHeight: 185 * unit, transform: nil))
    context.setFillColor(paper)
    context.fillPath()
    context.addPath(CGPath(roundedRect: tile.insetBy(dx: 2 * unit, dy: 2 * unit),
                           cornerWidth: 183 * unit, cornerHeight: 183 * unit, transform: nil))
    context.setStrokeColor(CGColor(red: 0x31 / 255, green: 0x3D / 255, blue: 0x45 / 255, alpha: 0.14))
    context.setLineWidth(4 * unit)
    context.strokePath()

    // String from the hole up to the top left.
    context.saveGState()
    context.translateBy(x: 512 * unit, y: 500 * unit)
    context.rotate(by: 12 * .pi / 180)
    let holeX: CGFloat = -175 * unit
    context.setStrokeColor(ink)
    context.setLineWidth(10 * unit)
    context.setLineCap(.round)
    context.move(to: CGPoint(x: holeX, y: 0))
    context.addCurve(to: CGPoint(x: -330 * unit, y: 300 * unit),
                     control1: CGPoint(x: -260 * unit, y: 60 * unit),
                     control2: CGPoint(x: -230 * unit, y: 240 * unit))
    context.strokePath()

    // The tag: a rectangle with a pointed left end.
    let w: CGFloat = 560 * unit, h: CGFloat = 330 * unit, notch: CGFloat = 150 * unit
    let tag = CGMutablePath()
    tag.move(to: CGPoint(x: -w / 2 + notch, y: h / 2))
    tag.addLine(to: CGPoint(x: w / 2, y: h / 2))
    tag.addLine(to: CGPoint(x: w / 2, y: -h / 2))
    tag.addLine(to: CGPoint(x: -w / 2 + notch, y: -h / 2))
    tag.addLine(to: CGPoint(x: -w / 2, y: 0))
    tag.closeSubpath()
    // A hard-edged flat shadow, offset down and right, for print depth.
    context.saveGState()
    context.translateBy(x: 22 * unit, y: -22 * unit)
    context.addPath(tag)
    context.setFillColor(ink)
    context.fillPath()
    context.restoreGState()
    context.addPath(tag)
    context.setFillColor(mango)
    context.fillPath()
    context.addPath(tag)
    context.setStrokeColor(ink)
    context.setLineWidth(14 * unit)
    context.setLineJoin(.miter)
    context.strokePath()
    // Hole.
    let hole: CGFloat = 70 * unit
    context.setFillColor(ink)
    context.fillEllipse(in: CGRect(x: holeX - hole / 2, y: -hole / 2, width: hole, height: hole))
    // Three bars on the tag, like a price line.
    context.setFillColor(ink)
    for (index, length) in [220.0, 160.0, 100.0].enumerated() {
        let y = (60 - CGFloat(index) * 60) * unit
        context.fill(CGRect(x: -40 * unit, y: y - 14 * unit, width: CGFloat(length) * unit, height: 28 * unit))
    }
    context.restoreGState()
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
