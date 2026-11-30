import StorageCore
import SwiftUI

/// Clearance's own window out of full screen (docs/DESIGN.md, "Windowed mode"): a HUD readout on the desk. One
/// phosphor line runs all the way round with the rings' soft glow, rounded corners, reticle ticks at the two bottom
/// corners like a viewfinder, and a dark bar on top with the four buttons, the disc mark and CLEARANCE in spaced
/// monospaced capitals, and the free space at the right. Nothing inside the window changes.
struct WindowFrame<Content: View>: View {
    @EnvironmentObject var model: AppModel
    @State private var word = ""
    let content: Content

    init(@ViewBuilder content: () -> Content) { self.content = content() }

    static var corner: CGFloat { 16 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
        VStack(spacing: 0) {
            bar
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(WindowRules.edge)
        .background(shape.fill(Theme.ground))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.phosphor, lineWidth: 1.5).glow(strength: 0.6).allowsHitTesting(false))
        .overlay(ReticleTicks().stroke(Theme.phosphor, lineWidth: 1.5).glow(strength: 0.6).allowsHitTesting(false))
    }

    private var bar: some View {
        HStack(spacing: 12) {
            WindowButtons(word: $word)
            HStack(spacing: 8) {
                ClearMark(rings: 3).frame(width: 14, height: 14)
                Text("CLEARANCE").font(Theme.mono(11, weight: .semibold)).tracking(2.4)
                    .foregroundStyle(Theme.text)
            }
            .allowsHitTesting(false)
            Text(word.uppercased()).font(Theme.mono(9, weight: .semibold)).tracking(1.6)
                .foregroundStyle(Theme.muted)
                .allowsHitTesting(false)
            Spacer(minLength: 12)
            if let status = model.capacity {
                if status.level != .fine {
                    Pill(text: status.level == .critical ? "Almost full" : "Low space", size: 9)
                        .allowsHitTesting(false)
                }
                Text("\(SizeFormat.string(status.free)) free".uppercased())
                    .font(Theme.mono(10, weight: .medium)).tracking(1.6).monospacedDigit()
                    .foregroundStyle(Theme.muted)
                    .allowsHitTesting(false)
            }
        }
        .padding(.horizontal, 12)
        .frame(height: WindowRules.bar)
        .background(DragArea())
        .background(Theme.panelFill)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.dim).frame(height: 1) }
    }
}

/// Viewfinder ticks at the two bottom corners, just inside the edge.
struct ReticleTicks: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let inset: CGFloat = 7, long: CGFloat = 12
        let left = rect.minX + inset, right = rect.maxX - inset, bottom = rect.maxY - inset
        path.move(to: CGPoint(x: left, y: bottom - long))
        path.addLine(to: CGPoint(x: left, y: bottom))
        path.addLine(to: CGPoint(x: left + long, y: bottom))
        path.move(to: CGPoint(x: right, y: bottom - long))
        path.addLine(to: CGPoint(x: right, y: bottom))
        path.addLine(to: CGPoint(x: right - long, y: bottom))
        return path
    }
}
