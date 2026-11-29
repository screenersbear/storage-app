import SwiftUI

/// Textures for big areas: dot screens for files, hatching for bundles of
/// small things, and the small "growing" mark. Never used on text.
enum Patterns {
    /// Dots on an even grid, like a radar screen.
    static func halftone(in rect: CGRect, context: inout GraphicsContext, lit: Bool = false) {
        let step: CGFloat = 7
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
        context.fill(dots, with: .color(lit ? Theme.phosphor.opacity(0.8) : Theme.dim))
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
        layer.stroke(lines, with: .color(Theme.faint), lineWidth: 1)
    }

    /// A small solid triangle pointing up: "this folder is growing fast".
    static func growthMark(at point: CGPoint, context: inout GraphicsContext) {
        var mark = Path()
        mark.move(to: CGPoint(x: point.x, y: point.y))
        mark.addLine(to: CGPoint(x: point.x + 6, y: point.y + 9))
        mark.addLine(to: CGPoint(x: point.x - 6, y: point.y + 9))
        mark.closeSubpath()
        context.fill(mark, with: .color(Theme.phosphor))
    }
}

/// The growth mark as a view, for lists.
struct GrowthMark: View {
    var body: some View {
        Canvas { context, size in
            Patterns.growthMark(at: CGPoint(x: size.width / 2, y: 1), context: &context)
        }
        .frame(width: 14, height: 12)
        .glow(strength: 0.6)
        .accessibilityLabel("Growing fast")
    }
}

/// Where the picked tile and the picked row sit, so a dashed curve can
/// join them across the map and the list.
struct ConnectorAnchors: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]
    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// The dashed curve from a picked tile's edge to its row's dot in the list.
struct Connector: View {
    let from: CGPoint
    let to: CGPoint

    var body: some View {
        Canvas { context, _ in
            var path = Path()
            path.move(to: from)
            let pull = max(abs(to.x - from.x) * 0.45, 30)
            path.addCurve(to: to, control1: CGPoint(x: from.x + pull, y: from.y),
                          control2: CGPoint(x: to.x - pull, y: to.y))
            context.stroke(path, with: .color(Theme.phosphor),
                           style: StrokeStyle(lineWidth: 1.4, lineCap: .round, dash: [5, 5]))
            // A node dot where it leaves the tile.
            context.fill(Path(ellipseIn: CGRect(x: from.x - 3.5, y: from.y - 3.5, width: 7, height: 7)),
                         with: .color(Theme.phosphor))
        }
        .glow(strength: 0.6)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
