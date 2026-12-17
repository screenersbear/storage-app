import StorageCore
import SwiftUI

/// Folders that grew fast in the last week, with how much and since when.
struct GrowthView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            if model.isStartupDisk {
                header
                Rule()
            }
            content
        }
    }

    /// What is recorded, and the export for Claude.
    private var header: some View {
        HStack(spacing: Theme.gap) {
            VStack(alignment: .leading, spacing: 4) {
                Theme.label("Growing")
                Text(model.history.snapshots.count == 1 ? "1 check on record"
                     : "\(model.history.snapshots.count) checks on record")
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.quietText)
            }
            Spacer()
            RingButton(icon: "square.and.arrow.up", title: "Export",
                       isEnabled: !model.history.snapshots.isEmpty) { model.exportGrowth() }
                .help("Save folder growth as a Markdown file you can give to Claude")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }

    @ViewBuilder private var content: some View {
        if !model.isStartupDisk {
            message("Growth is watched on the startup disk.",
                    "Switch back to the startup disk to see folders that are filling up.")
        } else if model.growthFlags.isEmpty {
            message(model.history.snapshots.count < 2 ? "Give it a few days." : "Nothing is ballooning.",
                    model.history.snapshots.count < 2
                    ? "Clearance notes folder sizes each time it checks. After a couple of checks it can spot folders that grow by a gigabyte or more in a week."
                    : "No folder grew by more than a gigabyte (and a fifth of its size) this week.")
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(model.growthFlags) { flag in
                        GrowthRow(flag: flag)
                        Rule()
                    }
                }
            }
        }
    }

    private func message(_ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer()
            Text(title).font(Theme.display(34))
            Text(body)
                .font(Theme.caption(14))
                .foregroundStyle(Theme.quietText)
                .frame(maxWidth: 520, alignment: .leading)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(48)
    }
}

struct GrowthRow: View {
    @EnvironmentObject var model: AppModel
    let flag: GrowthFlag

    var body: some View {
        HStack(spacing: Theme.gap) {
            Text(SizeFormat.growth(flag.growth))
                .font(Theme.display(26))
                .monospacedDigit()
                .foregroundStyle(Theme.pale)
                .frame(width: 150, alignment: .leading)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    GrowthMark()
                    Text((flag.path as NSString).lastPathComponent)
                        .font(Theme.caption(14, weight: .demiBold))
                }
                Text("Since \(flag.since.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())), from \(SizeFormat.string(flag.oldSize)) to \(SizeFormat.string(flag.newSize))")
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.quietText)
                Text(flag.path)
                    .font(Theme.mono(11))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
            }
            Spacer()
            HStack(spacing: 0) {
                RingButton(icon: "square.grid.2x2", title: "On map") { model.focus(path: flag.path) }
                RingButton(icon: "arrow.up.forward", title: "Reveal") { model.reveal(flag.path) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}
