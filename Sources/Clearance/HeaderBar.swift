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
            CapacityGauge(status: model.capacity)
        }
        .padding(.horizontal, 22)
        .frame(height: 78)
    }

    private var targetMenu: some View {
        Menu {
            Button("Startup disk") { model.scanStartupDisk() }
            Button("A folder or drive…") { model.chooseFolder() }
        } label: {
            HStack(spacing: 10) {
                Text(model.isStartupDisk ? "Startup disk" : (model.scanRoot as NSString).lastPathComponent)
                    .font(Theme.caption(12, weight: .medium))
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
            }
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .overlay(Capsule().strokeBorder(Theme.dim, lineWidth: 1.2).allowsHitTesting(false))
        .help("Choose what to scan")
    }
}

/// "clearance" in wide lowercase, with the cleared-disc mark.
struct Wordmark: View {
    var body: some View {
        HStack(spacing: 11) {
            ClearMark(rings: 5)
                .frame(width: 34, height: 34)
            Text("clearance")
                .font(Theme.display(24, weight: .regular))
                .tracking(0.3)
                .foregroundStyle(Theme.text)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clearance")
    }
}

/// Free space in words beside a ring gauge. When space is low a filled pill
/// says so in words, so it's never colour alone.
struct CapacityGauge: View {
    let status: CapacityStatus?

    var body: some View {
        HStack(spacing: 14) {
            if let status, status.level != .fine {
                Pill(text: status.level == .critical ? "Almost full" : "Low space", filled: true)
            }
            VStack(alignment: .trailing, spacing: 2) {
                Text(status.map { "\(SizeFormat.string($0.free)) free" } ?? "Checking space")
                    .font(Theme.caption(14, weight: .demiBold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.text)
                if let status {
                    Text("of \(SizeFormat.string(status.total))")
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.muted)
                }
            }
            RingGauge(usedFraction: status?.usedFraction ?? 0)
                .frame(width: 52, height: 52)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(status?.summary ?? "Checking space")
    }
}

/// Used space as an arc, with a few quiet rings inside it and a dot in the
/// middle, like the round badge on a HUD.
struct RingGauge: View {
    let usedFraction: Double

    var body: some View {
        ZStack {
            Circle().stroke(Theme.faint, lineWidth: 4)
            Circle()
                .trim(from: 0, to: max(min(usedFraction, 1), 0.01))
                .stroke(Theme.phosphor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .glow()
            Circle().stroke(Theme.dim, lineWidth: 1).padding(10)
            Circle().stroke(Theme.faint, lineWidth: 1).padding(16)
            Circle().fill(Theme.phosphor).frame(width: 5, height: 5).glow()
        }
        .padding(2)
    }
}
