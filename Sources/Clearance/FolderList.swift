import AppKit
import StorageCore
import SwiftUI

/// The current folder's contents from biggest to smallest, each one click
/// from Finder. Click to pick, double-click a folder to go in.
struct FolderList: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Rule()
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { node in
                        FolderRow(node: node, share: share(of: node))
                        Rule()
                    }
                    if hiddenCount > 0 {
                        Text("\(hiddenCount) smaller items not listed")
                            .font(Theme.caption(11))
                            .foregroundStyle(Theme.quietText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                }
            }
        }
        .id(model.version)
    }

    private var all: [Node] { model.current?.childrenBySize.filter { $0.allocated > 0 || $0.isFolder } ?? [] }
    private var rows: [Node] { Array(all.prefix(300)) }
    private var hiddenCount: Int { max(all.count - 300, 0) }

    private func share(of node: Node) -> Double {
        guard let total = model.current?.allocated, total > 0 else { return 0 }
        return Double(node.allocated) / Double(total)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Theme.label(model.current?.parent == nil ? "Everything scanned" : "In this folder")
            Text(model.current?.name == "/" ? "Startup disk" : (model.current?.name ?? ""))
                .font(Theme.caption(15, weight: .demiBold))
                .lineLimit(1)
                .truncationMode(.middle)
            Text(SizeFormat.string(model.current?.allocated ?? 0))
                .font(Theme.display(40))
                .monospacedDigit()
            Text(SizeFormat.items(model.current?.itemCount ?? 0))
                .font(Theme.caption(12))
                .foregroundStyle(Theme.quietText)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct FolderRow: View {
    @EnvironmentObject var model: AppModel
    let node: Node
    let share: Double

    private var isSelected: Bool { node === model.selected }

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    kindMark
                    Text(node.kind == .smallFiles ? "Smaller files (\(node.itemCount))" : node.name)
                        .font(Theme.caption(13, weight: .medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if model.growingPaths.contains(node.path) { GrowthMark() }
                }
                ShareBar(share: share, isSelected: isSelected)
            }
            Text(SizeFormat.string(node.allocated))
                .font(Theme.caption(12, weight: .demiBold))
                .monospacedDigit()
                .frame(width: 70, alignment: .trailing)
            if node.kind == .smallFiles {
                Color.clear.frame(width: 44, height: 44)
            } else {
                SmallRing(icon: "arrow.up.forward", help: "Reveal in Finder") { model.reveal(node) }
            }
        }
        .padding(.leading, 14)
        .padding(.trailing, 4)
        .frame(minHeight: 48)
        .background(isSelected ? Theme.aqua.opacity(0.35) : (node === model.hovered ? Theme.ink(0.05) : Color.clear))
        .contentShape(Rectangle())
        .onTapGesture {
            let isDouble = (NSApp.currentEvent?.clickCount ?? 1) >= 2
            if isDouble && node.isFolder {
                model.open(node)
                model.flash("Opened \(node.name)")
            } else {
                model.select(node)
            }
        }
        .onHover { inside in
            if inside { model.hovered = node } else if model.hovered === node { model.hovered = nil }
        }
        .contextMenu { TileMenu(node: node) }
    }

    /// A small shape that says what the row is, matching the map's textures.
    @ViewBuilder private var kindMark: some View {
        switch node.kind {
        case .folder:
            RoundedRectangle(cornerRadius: 2.5).fill(Theme.aqua.opacity(0.7)).frame(width: 9, height: 9)
        case .file:
            Circle().fill(Theme.ink(0.5)).frame(width: 8, height: 8)
        case .smallFiles:
            RoundedRectangle(cornerRadius: 2.5).strokeBorder(Theme.ink(0.5), lineWidth: 1).frame(width: 9, height: 9)
        }
    }
}

/// A hairline bar showing a row's share of the folder.
struct ShareBar: View {
    let share: Double
    let isSelected: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.ink(0.07))
                Capsule()
                    .fill(isSelected ? Theme.deepAqua : Theme.aqua)
                    .frame(width: max(geo.size.width * share, share > 0 ? 1 : 0))
            }
        }
        .frame(height: 3)
    }
}
