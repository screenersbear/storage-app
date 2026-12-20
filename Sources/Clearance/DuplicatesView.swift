import StorageCore
import SwiftUI

/// Sets of identical files. Nothing is picked for him: he ticks the copies
/// to let go, and at least one copy of each file always stays.
struct DuplicatesView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            actionRow
            Rule()
            if model.duplicates.isEmpty {
                empty
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(model.duplicates) { set in
                            DuplicateSetView(set: set)
                            Rule()
                        }
                    }
                }
            }
        }
    }

    private var pickedSize: Int64 {
        model.duplicates.reduce(0) { total, set in
            total + Int64(set.paths.filter { model.pickedCopies.contains($0) }.count) * set.allocatedEach
        }
    }

    private var actionRow: some View {
        HStack(spacing: Theme.gap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(summary)
                    .font(Theme.display(24))
                    .monospacedDigit()
                    .foregroundStyle(Theme.pale)
                Text(subline)
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.quietText)
            }
            Spacer()
            HStack(spacing: 0) {
                if case .running = model.duplicateState {
                    RingButton(icon: "stop", title: "Stop") { model.stopDuplicates() }
                } else {
                    RingButton(icon: "doc.on.doc", title: "Find") { model.findDuplicates() }
                }
                RingButton(icon: "xmark.square", title: "Unpick all", isEnabled: !model.pickedCopies.isEmpty) {
                    model.unpickAllCopies()
                }
                RingButton(icon: "trash", title: "Trash picked", isEnabled: !model.pickedCopies.isEmpty) {
                    model.askToTrashPickedCopies()
                }
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }

    private var summary: String {
        if case .running(let done, let total) = model.duplicateState {
            return total > 0 ? "Checking \(done) of \(total)" : "Looking"
        }
        let wasted = model.duplicates.reduce(0) { $0 + $1.wasted }
        return model.duplicates.isEmpty ? "Duplicates" : "\(SizeFormat.string(wasted)) in extra copies"
    }

    private var subline: String {
        if !model.pickedCopies.isEmpty {
            return "\(model.pickedCopies.count) picked, \(SizeFormat.string(pickedSize)) to free"
        }
        switch model.duplicateState {
        case .notRun: return "Files over \(SizeFormat.string(Prefs.duplicateMinimum)) with the same content"
        case .running: return "Comparing files of the same size, then their content"
        case .finished(let date):
            let n = model.duplicates.count
            return "\(n) \(n == 1 ? "set" : "sets"). Checked \(date.formatted(.relative(presentation: .named)))"
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer()
            Text(model.duplicateState == .notRun ? "Two of everything?" : "No doubles on the shelf.")
                .font(Theme.display(34))
            Text(model.duplicateState == .notRun
                 ? "Find looks for files of yours with the same content. Files that apps load are left alone."
                 : "No duplicate files above the size limit. You can change the limit in Settings.")
                .font(Theme.caption(14))
                .foregroundStyle(Theme.quietText)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(48)
    }
}

/// One set: the file's name and size, then a row per copy.
struct DuplicateSetView: View {
    @EnvironmentObject var model: AppModel
    let set: DuplicateSet

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text((set.paths.first.map { ($0 as NSString).lastPathComponent }) ?? "")
                    .font(Theme.caption(14, weight: .demiBold))
                    .lineLimit(1)
                Text("\(set.paths.count) copies of \(SizeFormat.string(set.fileSize)), \(SizeFormat.string(set.wasted)) extra")
                    .font(Theme.mono(11))
                    .foregroundStyle(Theme.quietText)
                Spacer()
                // Picks the extras, or takes this set's picks back once any are picked.
                if model.hasPicks(in: set) {
                    WordButton(title: "Unpick this set") { model.unpickCopies(in: set) }
                } else {
                    WordButton(title: "Pick all but the first") { model.pickExtraCopies(in: set) }
                }
            }
            ForEach(Array(set.paths.enumerated()), id: \.element) { index, path in
                CopyRow(path: path, isFirst: index == 0)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}

struct CopyRow: View {
    @EnvironmentObject var model: AppModel
    let path: String
    let isFirst: Bool

    private var isPicked: Bool { model.pickedCopies.contains(path) }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                model.togglePick(path)
            } label: {
                ZStack {
                    Circle().strokeBorder(Theme.phosphor, lineWidth: 1.3)
                    if isPicked {
                        Circle().fill(Theme.phosphor).padding(2)
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Theme.onPhosphor)
                    }
                }
                .frame(width: 20, height: 20)
                .glow(strength: isPicked ? 0.8 : 0.4)
                .frame(width: 44, height: 36)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressFlash())
            .accessibilityLabel(isPicked ? "Picked for the Trash" : "Not picked")
            Text(path)
                .font(Theme.mono(12))
                .lineLimit(1)
                .truncationMode(.middle)
                .strikethrough(isPicked, color: Theme.muted)
                .textSelection(.enabled)
            if isFirst {
                Theme.label("First")
            }
            Spacer(minLength: 8)
            SmallRing(icon: "arrow.up.forward", help: "Reveal in Finder") { model.reveal(path) }
        }
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(isPicked ? Theme.litTile : Color.clear))
    }
}
