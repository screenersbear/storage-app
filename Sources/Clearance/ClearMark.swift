import SwiftUI

/// Clearance's mark: a disc's grooves drawn as eccentric rings (all leaning
/// toward the lower left, like a record or the cover of an old acoustics
/// book), with the top-right quarter cleared out and pulled away as a
/// dashed ghost. It reads as a disk, and as the space you get back.
struct ClearMark: View {
    var rings = 5
    var color = Theme.phosphor
    var glows = true

    var body: some View {
        Canvas { context, size in
            Self.draw(in: &context, size: size, rings: rings, color: color, glows: glows)
        }
        .accessibilityHidden(true)
    }

    static func draw(in context: inout GraphicsContext, size: CGSize, rings: Int, color: Color, glows: Bool) {
        let side = min(size.width, size.height)
        let r = side / 2.36
        let c = CGPoint(x: size.width / 2 - r * 0.08, y: size.height / 2 + r * 0.08)
        let line = max(side * 0.045, 1)
        var layer = context
        if glows {
            layer.addFilter(.shadow(color: color.opacity(0.7), radius: max(side * 0.05, 1.5)))
        }
        layer.drawLayer { inner in
            // Three quarters: everything but the top-right quadrant.
            var main = inner
            var keep = Path()
            keep.move(to: CGPoint(x: c.x - r - 4, y: c.y - r - 4))
            keep.addLine(to: CGPoint(x: c.x, y: c.y - r - 4))
            keep.addLine(to: CGPoint(x: c.x, y: c.y))
            keep.addLine(to: CGPoint(x: c.x + r + 4, y: c.y))
            keep.addLine(to: CGPoint(x: c.x + r + 4, y: c.y + r + 4))
            keep.addLine(to: CGPoint(x: c.x - r - 4, y: c.y + r + 4))
            keep.closeSubpath()
            main.clip(to: keep)
            main.stroke(grooves(center: c, radius: r, rings: rings), with: .color(color), lineWidth: line)

            // The cleared quarter, pulled up and right, as a dashed ghost.
            var ghost = inner
            let shift = r * 0.16
            ghost.translateBy(x: shift, y: -shift)
            ghost.clip(to: Path(CGRect(x: c.x, y: c.y - r - 4, width: r + 4, height: r + 4)))
            ghost.opacity = 0.8
            ghost.stroke(grooves(center: c, radius: r, rings: rings), with: .color(color),
                         style: StrokeStyle(lineWidth: line, dash: [line * 2, line * 1.8]))

            // The edges of the cut.
            var cut = Path()
            cut.move(to: CGPoint(x: c.x, y: c.y - r))
            cut.addLine(to: c)
            cut.addLine(to: CGPoint(x: c.x + r, y: c.y))
            inner.stroke(cut, with: .color(color), style: StrokeStyle(lineWidth: line, lineCap: .square))
        }
    }

    /// Rings shrinking toward the lower left, all inside the outer one.
    static func grooves(center c: CGPoint, radius r: CGFloat, rings: Int) -> Path {
        var path = Path()
        for i in 0..<max(rings, 1) {
            let rr = r * (1 - CGFloat(i) / CGFloat(max(rings, 1)))
            let o = CGPoint(x: c.x - (r - rr) * 0.45, y: c.y + (r - rr) * 0.45)
            path.addEllipse(in: CGRect(x: o.x - rr, y: o.y - rr, width: rr * 2, height: rr * 2))
        }
        return path
    }
}

/// A wire floor grid that bends up into a wave on the right, drawn faintly
/// behind the header. It never sits under content.
struct WarpedGrid: View {
    var color = Theme.faint
    var columns = 26
    var rows = 9
    var lift: CGFloat = 0.55
    /// Seconds; the wave drifts slowly as this grows. Zero is the still wave.
    var time: Double = 0

    var body: some View {
        Canvas { context, size in
            context.stroke(Self.path(in: CGRect(origin: .zero, size: size), columns: columns, rows: rows,
                                     lift: lift, time: time),
                           with: .color(color), lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    static func path(in rect: CGRect, columns: Int, rows: Int, lift: CGFloat, time: Double = 0) -> Path {
        // Three slow motions with periods of 14 s, 9 s and about 10 s, so the
        // swell never visibly repeats: the crest sways, breathes, and a low
        // ripple rolls toward you.
        let t = CGFloat(time)
        let sway = 0.035 * sin(t * .pi * 2 / 14)
        let breathe = 1 + 0.12 * sin(t * .pi * 2 / 9)
        let ripplePhase = t * 0.6
        let rippleSize: CGFloat = time == 0 ? 0 : 0.03
        func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
            // u runs across (0...1), v runs from far (0) to near (1).
            let perspective = 0.35 + 0.65 * v
            let x = rect.minX + rect.width / 2 + (u - 0.5) * rect.width * perspective * 1.15
            var y = rect.minY + rect.height * (0.25 + 0.75 * pow(v, 1.6))
            let crest = (u - 0.78 - sway) / 0.16
            y -= exp(-crest * crest) * (0.6 + 0.4 * v) * rect.height * lift * breathe
            y += sin(u * .pi * 2.4 + v * 2 - ripplePhase) * rect.height * rippleSize * (0.3 + 0.7 * v)
            return CGPoint(x: x, y: y)
        }
        var path = Path()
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
}

/// Faint eccentric rings, used as a quiet backdrop behind big numbers.
struct EchoRings: View {
    var rings = 7
    var color = Theme.faint

    var body: some View {
        Canvas { context, size in
            let r = min(size.width, size.height) / 2 - 1
            let c = CGPoint(x: size.width / 2 + r * 0.2, y: size.height / 2 - r * 0.2)
            var path = Path()
            for i in 0..<rings {
                let rr = r * (1 - CGFloat(i) / CGFloat(rings))
                let o = CGPoint(x: c.x - (r - rr) * 0.45, y: c.y + (r - rr) * 0.45)
                path.addEllipse(in: CGRect(x: o.x - rr, y: o.y - rr, width: rr * 2, height: rr * 2))
            }
            context.stroke(path, with: .color(color), lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The header's wire wave, moving slowly. It holds still with Reduce Motion
/// on, and pauses while Clearance isn't the app in front, so it costs nothing
/// in the background.
struct LiveWave: View {
    var color = Theme.faint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activeState

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: reduceMotion || activeState == .inactive)) { timeline in
            WarpedGrid(color: color, time: reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { NSLog("Clearance motion: reduce=\(reduceMotion) active=\(String(describing: activeState))") }
        .onChange(of: activeState) { NSLog("Clearance motion: active=\(String(describing: $0))") }
    }
}
