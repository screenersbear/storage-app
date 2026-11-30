import StorageCore
import SwiftUI

/// First run: why Full Disk Access helps, and how to turn it on.
struct AccessView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(alignment: .top, spacing: 56) {
            VStack(alignment: .leading, spacing: 18) {
                Text("Everything must go?")
                    .font(Theme.display(42))
                Text("Only what you pick.")
                    .font(Theme.display(24, weight: .regular))
                    .foregroundStyle(Theme.quietText)
                Text("Clearance maps every folder on your Mac by size, so you can see what's filling it and send clutter to the Trash. To see inside every folder, macOS asks for Full Disk Access once. Clearance only reads sizes. Nothing leaves your Mac, and nothing is ever deleted for good.")
                    .font(Theme.caption(14))
                    .lineSpacing(3)
                    .frame(maxWidth: 520, alignment: .leading)
            }
            VStack(alignment: .leading, spacing: 14) {
                Theme.label("Three steps")
                Step(number: 1, text: "Open Full Disk Access in System Settings.")
                Step(number: 2, text: "Turn on Clearance in the list. If it's missing, press + and pick it from Applications.")
                Step(number: 3, text: "Come back here. The scan starts by itself.")
                HStack(spacing: 18) {
                    WordButton(title: "Open System Settings") { model.openAccessSettings() }
                    WordButton(title: "Scan without it") { model.continueWithoutAccess() }
                }
                .padding(.top, 8)
            }
            .frame(width: 320, alignment: .leading)
        }
        .padding(56)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct Step: View {
    let number: Int
    let text: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("\(number)")
                .font(Theme.mono(14, weight: .bold))
                .foregroundStyle(Theme.phosphor)
                .frame(width: 30, height: 30)
                .overlay(Circle().strokeBorder(Theme.phosphor, lineWidth: 1.3))
                .glow(strength: 0.5)
            Text(text)
                .font(Theme.caption(13))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// The first full scan, before there's a map to show.
struct ScanningView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Spacer()
            Theme.label("Taking stock")
            Text(SizeFormat.string(model.scanProgress?.bytesSeen ?? 0))
                .font(Theme.display(64))
                .foregroundStyle(Theme.pale)
                .monospacedDigit()
            Text("\(SizeFormat.items(model.scanProgress?.itemsSeen ?? 0)) counted so far")
                .font(Theme.caption(14))
                .monospacedDigit()
            if let used = model.capacity?.used, used > 0, model.isStartupDisk {
                ScanBar(fraction: Double(model.scanProgress?.bytesSeen ?? 0) / Double(used))
                    .frame(width: 420)
            }
            Text(model.scanProgress?.currentPath ?? "")
                .font(Theme.mono(11))
                .foregroundStyle(Theme.quietText)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: 560, alignment: .leading)
            WordButton(title: "Stop") { model.cancelScan() }
            Spacer()
        }
        .padding(56)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

/// How much of the used space has been read. Never starts empty.
struct ScanBar: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.panelFill)
                Capsule()
                    .fill(Theme.phosphor)
                    .frame(width: geo.size.width * min(max(fraction, 0.03), 1))
                    .overlay(ScanShimmer().clipShape(Capsule()))
                    .glow()
                Capsule().strokeBorder(Theme.dim, lineWidth: 1)
            }
        }
        .frame(height: 10)
        .animation(.easeOut(duration: 0.3), value: fraction)
    }
}

/// A pale band that slides slowly along the scan bar while it reads, so a
/// long scan never looks frozen. Still with Reduce Motion on.
struct ScanShimmer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if reduceMotion {
            Color.clear
        } else {
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                GeometryReader { geo in
                    let cycle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 2.6) / 2.6
                    let band = max(geo.size.width * 0.35, 40)
                    LinearGradient(colors: [.clear, Color.white.opacity(0.45), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: band)
                        .offset(x: -band + (geo.size.width + band) * cycle)
                }
            }
            .allowsHitTesting(false)
        }
    }
}
