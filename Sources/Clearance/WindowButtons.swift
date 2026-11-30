import SwiftUI

/// The bar's four buttons, the same in every app of Starky's, in this order: close, hide, compact, full screen.
/// Thin line glyphs in phosphor rings; on hover or press the ring fills phosphor with a dark glyph, and the button's
/// word shows beside them. Compact is an arrow dropping into a small box at the bottom left (Starky picked it,
/// 2026-11-29); on the small form it says Expand.
struct WindowButtons: View {
    @ObservedObject var window = WindowSwitch.shared
    @Binding var word: String
    var size: CGFloat = 19

    private var buttons: [(Glyph.Kind, String, () -> Void)] {
        [(.close, "Close", { window.close() }),
         (.hide, "Hide", { window.hide() }),
         (.compact, window.form == .small ? "Expand" : "Compact", { window.compact() }),
         (.full, "Full screen", { window.fullScreen() })]
    }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(Array(buttons.enumerated()), id: \.offset) { _, button in
                Button(action: button.2) {
                    Glyph(kind: button.0)
                        .stroke(style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                        .frame(width: size, height: size)
                        .contentShape(Circle())
                }
                .buttonStyle(BarRingStyle())
                .help(button.1)
                .accessibilityLabel(button.1)
                .onHover { inside in word = inside ? button.1 : (word == button.1 ? "" : word) }
            }
        }
    }
}

/// A bar button: a phosphor ring, filled phosphor with a dark glyph on hover or press.
struct BarRingStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        BarRing(configuration: configuration)
    }

    private struct BarRing: View {
        let configuration: ButtonStyleConfiguration
        @State private var hover = false

        var body: some View {
            let lit = hover || configuration.isPressed
            configuration.label
                .foregroundStyle(lit ? Theme.onPhosphor : Theme.phosphor)
                .background {
                    Circle()
                        .fill(lit ? Theme.phosphor : Color.clear)
                        .overlay(Circle().strokeBorder(Theme.phosphor, lineWidth: 1.2))
                        .glow(strength: lit ? 0.8 : 0.45)
                }
                .onHover { hover = $0 }
                .animation(.easeOut(duration: 0.12), value: lit)
        }
    }
}

/// The four glyphs, drawn on a 15-point grid inside the ring (the same lines as the other apps' frames).
struct Glyph: Shape {
    enum Kind { case close, hide, compact, full }
    let kind: Kind

    func path(in rect: CGRect) -> Path {
        let s = rect.width / 15
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        var path = Path()
        func line(_ points: [(CGFloat, CGFloat)]) {
            path.move(to: p(points[0].0, points[0].1))
            for point in points.dropFirst() { path.addLine(to: p(point.0, point.1)) }
        }
        switch kind {
        case .close:
            line([(5.2, 5.2), (9.8, 9.8)])
            line([(9.8, 5.2), (5.2, 9.8)])
        case .hide:
            line([(4.8, 7.5), (10.2, 7.5)])
        case .compact:
            line([(10.2, 4.8), (7.2, 7.8)])                                  // the arrow's shaft
            line([(7.2, 5.8), (7.2, 7.8), (9.2, 7.8)])                       // its head
            line([(4.6, 8.4), (7.0, 8.4), (7.0, 10.4), (4.6, 10.4), (4.6, 8.4)])   // the small box
        case .full:
            line([(5, 8.2), (5, 10), (6.8, 10)])
            line([(10, 6.8), (10, 5), (8.2, 5)])
        }
        return path
    }
}
