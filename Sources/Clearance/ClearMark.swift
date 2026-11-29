import SwiftUI

/// Clearance's mark: a disc (think Y2K optical media) with one quarter
/// cleared out and pulled away, so it reads both as a disk and as the space
/// you get back. Built from one ring cut into parts, like a split-circle
/// specimen.
struct ClearMark: View {
    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let line = max(side * 0.065, 1)
            let radius = side * 0.40
            let hole = radius * 0.3
            let center = CGPoint(x: size.width / 2 - side * 0.04, y: size.height / 2 + side * 0.04)
            let style = StrokeStyle(lineWidth: line, lineJoin: .round)
            // Three quarters of the disc, filled aqua with an ink edge.
            let body = Self.sector(center: center, outer: radius, inner: hole, from: 0, to: 270)
            context.fill(body, with: .color(Theme.aqua))
            context.stroke(body, with: .color(Theme.ink), style: style)
            // The cleared quarter: white with an ink edge, pulled up and right.
            let shift = side * 0.08
            let slice = Self.sector(center: CGPoint(x: center.x + shift, y: center.y - shift),
                                    outer: radius, inner: hole, from: 270, to: 360)
            context.fill(slice, with: .color(.white))
            context.stroke(slice, with: .color(Theme.ink), style: style)
        }
        .accessibilityHidden(true)
    }

    /// A ring sector. Angles in degrees, 0 at three o'clock, growing
    /// clockwise on screen.
    static func sector(center: CGPoint, outer: CGFloat, inner: CGFloat, from start: Double, to end: Double) -> Path {
        var path = Path()
        path.addArc(center: center, radius: outer, startAngle: .degrees(start), endAngle: .degrees(end),
                    clockwise: false)
        path.addArc(center: center, radius: inner, startAngle: .degrees(end), endAngle: .degrees(start),
                    clockwise: true)
        path.closeSubpath()
        return path
    }
}

/// Flat wave bands that sweep across the top of the window, like a
/// handheld's menu backdrop. Flat, overlapping tints with no gloss, kept
/// behind the header only so they never sit under content.
struct WaveBands: View {
    var body: some View {
        Canvas { context, size in
            let bands: [(Color, Double, CGFloat, CGFloat, CGFloat)] = [
                // colour, strength, centre line (share of height), height, phase
                (Theme.ice, 0.9, 0.62, 0.42, 0.0),
                (Theme.lavender, 0.45, 0.70, 0.30, 1.9),
                (Theme.aqua, 0.22, 0.78, 0.20, 3.6),
            ]
            for (colour, strength, middle, thickness, phase) in bands {
                context.fill(Self.band(in: size, middle: middle, thickness: thickness, phase: phase),
                             with: .color(colour.opacity(strength)))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A ribbon: two gentle sine edges that pinch and widen across the width.
    static func band(in size: CGSize, middle: CGFloat, thickness: CGFloat, phase: CGFloat) -> Path {
        let steps = 48
        func y(_ x: CGFloat, edge: CGFloat) -> CGFloat {
            let t = x / max(size.width, 1) * .pi * 2
            let wave = sin(t * 0.9 + phase) * size.height * 0.12
            let swell = (0.55 + 0.45 * sin(t * 0.6 + phase * 1.3)) * size.height * thickness / 2
            return size.height * middle + wave + edge * swell
        }
        var path = Path()
        for i in 0...steps {
            let x = size.width * CGFloat(i) / CGFloat(steps)
            let point = CGPoint(x: x, y: y(x, edge: -1))
            if i == 0 { path.move(to: point) } else { path.addLine(to: point) }
        }
        for i in stride(from: steps, through: 0, by: -1) {
            let x = size.width * CGFloat(i) / CGFloat(steps)
            path.addLine(to: CGPoint(x: x, y: y(x, edge: 1)))
        }
        path.closeSubpath()
        return path
    }
}
