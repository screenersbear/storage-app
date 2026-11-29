import StorageCore
import SwiftUI

/// The bottom bar: the full path of whatever is hovered or picked, its
/// size and item count, the last action's confirmation, and the actions.
/// The four buttons always keep their places; ones that don't apply dim.
struct InfoBar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        let node = model.focusNode
        HStack(alignment: .center, spacing: Theme.gap) {
            VStack(alignment: .leading, spacing: 6) {
                Text(node.map { $0.kind == .smallFiles ? $0.path + "  (small files)" : $0.path } ?? "Nothing picked")
                    .font(Theme.mono(13))
                    .foregroundStyle(Theme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                HStack(spacing: 14) {
                    Text(details(node))
                        .font(Theme.mono(11))
                        .foregroundStyle(Theme.quietText)
                        .monospacedDigit()
                        .lineLimit(1)
                    FeedbackText(feedback: model.feedback)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                RingButton(icon: "arrow.up", title: "Up", isEnabled: model.current?.parent != nil) {
                    model.goUp()
                    model.flash("Up to \(model.current?.name ?? "")")
                }
                RingButton(icon: "arrow.up.forward", title: "Reveal",
                           isEnabled: node != nil) { model.reveal(node) }
                RingButton(icon: "trash", title: "Trash", isEnabled: canTrash(node)) {
                    model.askToTrash(model.selected ?? node)
                }
                RingButton(icon: "arrow.clockwise", title: "Rescan", isEnabled: model.scanProgress == nil) {
                    model.flash("Rescanning")
                    model.startScan()
                }
            }
        }
        .padding(.leading, 22)
        .padding(.trailing, 14)
        .frame(height: 80)
    }

    private func details(_ node: Node?) -> String {
        guard let node else { return "" }
        var parts = ["\(SizeFormat.string(node.allocated)) on disk"]
        if node.size != node.allocated { parts.append("\(SizeFormat.string(node.size)) in size") }
        if node.isFolder { parts.append(SizeFormat.items(node.itemCount)) }
        if node.kind == .smallFiles { parts.append(SizeFormat.items(node.itemCount)) }
        if !node.isReadable { parts.append("couldn't be read") }
        if model.protection.isProtected(node.path) && node.kind != .smallFiles { parts.append("protected") }
        return parts.joined(separator: "  ·  ")
    }

    private func canTrash(_ node: Node?) -> Bool {
        guard let target = model.selected ?? node else { return false }
        return target.kind != .smallFiles && !model.protection.isProtected(target.path)
    }
}

/// The confirmation after an action: a filled phosphor pill, or an
/// outlined one when something went wrong. It clears itself after a moment.
struct FeedbackText: View {
    let feedback: Feedback?

    var body: some View {
        if let feedback {
            HStack(spacing: 6) {
                Image(systemName: feedback.isProblem ? "exclamationmark" : "checkmark")
                    .font(.system(size: 10, weight: .semibold))
                Text(feedback.text)
                    .font(Theme.caption(12, weight: .demiBold))
                    .lineLimit(1)
            }
            .foregroundStyle(feedback.isProblem ? Theme.phosphor : Theme.onPhosphor)
            .padding(.horizontal, 11)
            .padding(.vertical, 3)
            .background(Capsule().fill(feedback.isProblem ? Color.clear : Theme.phosphor))
            .overlay(Capsule().strokeBorder(Theme.phosphor, lineWidth: 1.2))
            .glow(strength: 0.5)
            .transition(.opacity)
            .id(feedback.id)
            .accessibilityAddTraits(.updatesFrequently)
        }
    }
}
