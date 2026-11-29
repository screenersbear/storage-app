import StorageCore
import SwiftUI

/// Wordmark, where you are, how full the disk is.
struct HeaderBar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(alignment: .center, spacing: Theme.gap) {
            Wordmark()
            targetMenu
            Spacer(minLength: Theme.gap)
            if !model.hasAccess && model.isStartupDisk && model.phase == .ready {
                WordButton(title: "Full Disk Access is off. Turn on") { model.openAccessSettings() }
            }
            CapacityMeter(status: model.capacity)
                .frame(width: 220)
        }
        .padding(.horizontal, 20)
        .frame(height: 64)
    }

    private var targetMenu: some View {
        Menu {
            Button("Startup disk") { model.scanStartupDisk() }
            Button("A folder or drive…") { model.chooseFolder() }
        } label: {
            Text(model.isStartupDisk ? "Startup disk" : (model.scanRoot as NSString).lastPathComponent)
                .font(Theme.caption(12, weight: .demiBold))
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
        .help("Choose what to scan")
    }
}

/// CLEARANCE, set heavy and condensed, with the price-tag mark.
struct Wordmark: View {
    var body: some View {
        HStack(spacing: 8) {
            TagMark()
                .frame(width: 22, height: 22)
            Text("CLEARANCE")
                .font(Theme.display(24))
                .tracking(0.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clearance")
    }
}

/// A notched tag built from flat shapes: mango body, ink hole, ink edge.
struct TagMark: View {
    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            ZStack {
                TagShape()
                    .fill(Theme.mango)
                TagShape()
                    .stroke(Theme.ink, lineWidth: max(side * 0.06, 1))
                Circle()
                    .fill(Theme.ink)
                    .frame(width: side * 0.2, height: side * 0.2)
                    .offset(x: -side * 0.22)
            }
            .rotationEffect(.degrees(-12))
            .frame(width: side, height: side)
        }
    }
}

/// A rectangle with its left end cut to a point, like a shop tag.
struct TagShape: Shape {
    func path(in rect: CGRect) -> Path {
        let h = rect.height * 0.6
        let top = rect.midY - h / 2
        let notch = rect.width * 0.28
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + notch, y: top))
        path.addLine(to: CGPoint(x: rect.maxX, y: top))
        path.addLine(to: CGPoint(x: rect.maxX, y: top + h))
        path.addLine(to: CGPoint(x: rect.minX + notch, y: top + h))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        path.closeSubpath()
        return path
    }
}

/// Free space in words, with a thin gauge. When space is low the used
/// part turns mango and a word says so, so it's never colour alone.
struct CapacityMeter: View {
    let status: CapacityStatus?

    var body: some View {
        VStack(alignment: .trailing, spacing: 5) {
            HStack(spacing: 6) {
                if let status, status.level != .fine {
                    Text(status.level == .critical ? "ALMOST FULL" : "LOW ON SPACE")
                        .font(Theme.caption(10, weight: .demiBold))
                        .tracking(1)
                        .padding(.horizontal, 5)
                        .background(Theme.mango)
                }
                Text(status?.summary ?? "Checking space")
                    .font(Theme.caption(12, weight: .medium))
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Theme.ink(0.12))
                    Rectangle()
                        .fill(status.map { $0.level == .fine ? Theme.ink : Theme.mango } ?? Theme.ink(0.3))
                        .frame(width: geo.size.width * (status?.usedFraction ?? 0))
                    if let status, status.level != .fine {
                        Rectangle().strokeBorder(Theme.ink, lineWidth: 1)
                    }
                }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .combine)
    }
}
