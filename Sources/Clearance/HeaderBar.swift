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

/// "clearance" in rounded lowercase, with the cleared-disc mark.
struct Wordmark: View {
    var body: some View {
        HStack(spacing: 9) {
            ClearMark()
                .frame(width: 26, height: 26)
            Text("clearance")
                .font(.system(size: 23, weight: .medium, design: .rounded))
                .tracking(0.4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Clearance")
    }
}

/// Free space in words, with a thin gauge. When space is low the used
/// part turns aqua and a word says so, so it's never colour alone.
struct CapacityMeter: View {
    let status: CapacityStatus?

    var body: some View {
        VStack(alignment: .trailing, spacing: 5) {
            HStack(spacing: 6) {
                if let status, status.level != .fine {
                    Text(status.level == .critical ? "ALMOST FULL" : "LOW ON SPACE")
                        .font(Theme.caption(10, weight: .demiBold))
                        .tracking(1)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 1)
                        .background(Capsule().fill(status.level == .critical ? Theme.ink : Theme.aqua))
                        .foregroundStyle(status.level == .critical ? Theme.paper : Theme.ink)
                }
                Text(status?.summary ?? "Checking space")
                    .font(Theme.caption(12, weight: .medium))
                    .monospacedDigit()
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.8))
                    Capsule()
                        .fill(status.map { $0.level == .fine ? Theme.deepAqua : Theme.aqua } ?? Theme.ink(0.3))
                        .frame(width: geo.size.width * (status?.usedFraction ?? 0))
                    Capsule().strokeBorder(status.map { $0.level == .fine ? Theme.hairline : Theme.ink }
                                           ?? Theme.hairline, lineWidth: 1)
                }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .combine)
    }
}
