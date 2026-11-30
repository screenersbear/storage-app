import StorageCore
import SwiftUI

/// The small form (docs/DESIGN.md, "Windowed mode"): a rounded badge you can leave in a corner while you clear
/// space. The bar keeps the four buttons and CLEARANCE; the header's ring gauge is grown to fill it, its arc the free
/// space, draining as the drive fills; the free space is the big number. The bottom line says what needs him in
/// words ("Low space", "2 growing fast", or "All clear"), and a click on it opens the normal window on the matching
/// tab. No scanning, trashing or browsing happens here.
struct SmallBadge: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var window = WindowSwitch.shared
    @State private var word = ""

    static var corner: CGFloat { 22 }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
        VStack(spacing: 0) {
            bar
            gauge
                .padding(.horizontal, 26)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            needsLine
        }
        .padding(WindowRules.edge)
        .background(shape.fill(Theme.ground))
        .clipShape(shape)
        .overlay(shape.strokeBorder(Theme.phosphor, lineWidth: 1.5).glow(strength: 0.6).allowsHitTesting(false))
    }

    private var bar: some View {
        HStack(spacing: 10) {
            WindowButtons(word: $word, size: 17)
            Text((word.isEmpty ? "Clearance" : word).uppercased())
                .font(Theme.mono(10, weight: .semibold)).tracking(2.2)
                .foregroundStyle(word.isEmpty ? Theme.text : Theme.muted)
                .lineLimit(1)
                .allowsHitTesting(false)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(height: 32)
        .background(DragArea())
        .background(Theme.panelFill)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.dim).frame(height: 1) }
    }

    private var gauge: some View {
        let status = model.capacity
        return ZStack {
            Circle().stroke(Theme.faint, lineWidth: 6)
            Circle()
                .trim(from: 0, to: WindowRules.freeArc(status))
                .stroke(Theme.phosphor, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .glow()
            Circle().stroke(Theme.dim, lineWidth: 1).padding(16)
            Circle().stroke(Theme.faint, lineWidth: 1).padding(26)
            VStack(spacing: 6) {
                Text(status.map { SizeFormat.string($0.free) } ?? "…")
                    .font(Theme.display(30, weight: .semibold)).monospacedDigit()
                    .foregroundStyle(Theme.pale)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(status.map { "Free of \(SizeFormat.string($0.total))" } ?? "Checking space")
                    .font(Theme.mono(9, weight: .semibold)).tracking(1.8)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.muted)
                    .lineLimit(1)
            }
            .padding(.horizontal, 34)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status?.summary ?? "Checking space")
    }

    /// What needs him, in words; a click opens the normal window on the tab that shows it.
    private var needsLine: some View {
        let needs = WindowRules.needs(model.capacity, growing: model.growthFlags.count)
        return Button {
            model.tab = needs.tab == .growing ? .growing : .map
            window.compact()
        } label: {
            HStack(spacing: 10) {
                if let pill = needs.pill { Pill(text: pill, filled: needs.filled, size: 9) }
                Spacer(minLength: 0)
                Text(needs.words.uppercased())
                    .font(Theme.mono(10, weight: .semibold)).tracking(1.8)
                    .foregroundStyle(Theme.phosphor)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .frame(height: 38)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help("Open Clearance")
        .accessibilityLabel([needs.pill, needs.words].compactMap { $0 }.joined(separator: ", ") + ". Open Clearance")
        .overlay(alignment: .top) { Rectangle().fill(Theme.faint).frame(height: 1) }
    }
}
