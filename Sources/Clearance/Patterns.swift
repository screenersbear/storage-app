import SwiftUI

/// Print textures for big areas: halftone dots, hatching, and the small
/// "growing" mark. Never used on text.
enum Patterns {
    /// Dots on an even grid, like a halftone screen.
    static func halftone(in rect: CGRect, context: inout GraphicsContext) {
        let step: CGFloat = 6
        let radius: CGFloat = 1.1
        var dots = Path()
        var y = rect.minY + step / 2
        var row = 0
        var count = 0
        while y < rect.maxY && count < 12_000 {
            var x = rect.minX + step / 2 + (row.isMultiple(of: 2) ? 0 : step / 2)
            while x < rect.maxX {
                dots.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                x += step
                count += 1
            }
            y += step
            row += 1
        }
        context.fill(dots, with: .color(Theme.deepAqua.opacity(0.32)))
    }

    /// Thin diagonal lines, for bundles of small items.
    static func hatch(in rect: CGRect, context: inout GraphicsContext) {
        var layer = context
        layer.clip(to: Path(rect))
        var lines = Path()
        let step: CGFloat = 7
        var start = rect.minX - rect.height
        while start < rect.maxX {
            lines.move(to: CGPoint(x: start, y: rect.maxY))
            lines.addLine(to: CGPoint(x: start + rect.height, y: rect.minY))
            start += step
        }
        layer.stroke(lines, with: .color(Theme.ink(0.16)), lineWidth: 1)
    }

    /// A small solid triangle pointing up: "this folder is growing fast".
    static func growthMark(at point: CGPoint, context: inout GraphicsContext) {
        var mark = Path()
        mark.move(to: CGPoint(x: point.x, y: point.y))
        mark.addLine(to: CGPoint(x: point.x + 6, y: point.y + 9))
        mark.addLine(to: CGPoint(x: point.x - 6, y: point.y + 9))
        mark.closeSubpath()
        context.fill(mark, with: .color(Theme.ink))
    }
}

/// The growth mark as a view, for lists.
struct GrowthMark: View {
    var body: some View {
        Canvas { context, size in
            Patterns.growthMark(at: CGPoint(x: size.width / 2, y: 1), context: &context)
        }
        .frame(width: 14, height: 12)
        .accessibilityLabel("Growing fast")
    }
}
