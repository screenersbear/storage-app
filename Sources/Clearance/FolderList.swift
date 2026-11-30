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
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(rows) { node in
                        FolderRow(node: node, share: share(of: node))
                    }
                    if hiddenCount > 0 {
                        Text("\(hiddenCount) smaller items not listed")
                            .font(Theme.mono(11))
                            .foregroundStyle(Theme.quietText)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 8)
            }
            // Adds the list's bounds without replacing the picked row's anchor from inside.
            .transformAnchorPreference(key: ConnectorAnchors.self, value: .bounds) { anchors, bounds in
                anchors["list"] = bounds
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
        VStack(alignment: .leading, spacing: 6) {
            Pill(text: model.current?.parent == nil ? "Everything scanned" : "In this folder")
                .padding(.bottom, 8)
            Text(model.current?.name == "/" ? "Startup disk" : (model.current?.name ?? ""))
                .font(Theme.caption(15, weight: .demiBold))
                .lineLimit(1)
                .truncationMode(.middle)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(SizeFormat.string(model.current?.allocated ?? 0))
                    .font(Theme.display(38, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(Theme.pale)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("used")
                    .font(Theme.display(16, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .fixedSize()
            }
            Text(SizeFormat.items(model.current?.itemCount ?? 0))
                .font(Theme.mono(12))
                .foregroundStyle(Theme.muted)
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(alignment: .topTrailing) {
            EchoRings(rings: 7, color: Theme.faint)
                .frame(width: 170, height: 170)
                .offset(x: 30, y: -14)
        }
        .clipped()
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
                    .padding(.leading, 18)
            }
            Text(SizeFormat.string(node.allocated))
                .font(Theme.mono(12, weight: isSelected ? .semibold : .regular))
                .monospacedDigit()
                .frame(width: 70, alignment: .trailing)
            if node.kind == .smallFiles {
                Color.clear.frame(width: 44, height: 44)
            } else {
                SmallRing(icon: "arrow.up.forward", help: "Reveal in Finder") { model.reveal(node) }
            }
        }
        .padding(.leading, 9)
        .padding(.trailing, 2)
        .frame(minHeight: 52)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(isSelected ? Theme.litTile : (node === model.hovered ? Theme.faint.opacity(0.45) : Color.clear)))
        .anchorPreference(key: ConnectorAnchors.self, value: .bounds) { isSelected ? ["row": $0] : [:] }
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

    /// A small node dot that says what the row is, matching the map:
    /// a ring for a folder (lit when picked), a dot for a file, a dashed
    /// ring for the bundle of small files.
    @ViewBuilder private var kindMark: some View {
        switch node.kind {
        case .folder:
            ZStack {
                Circle().strokeBorder(Theme.phosphor, lineWidth: 1.3)
                if isSelected { Circle().fill(Theme.phosphor).padding(3) }
            }
            .frame(width: 11, height: 11)
            .glow(strength: isSelected ? 0.9 : 0.4)
        case .file:
            Circle().fill(Theme.dim).frame(width: 7, height: 7).frame(width: 11, height: 11)
        case .smallFiles:
            Circle().strokeBorder(Theme.dim, style: StrokeStyle(lineWidth: 1.2, dash: [2, 2]))
                .frame(width: 11, height: 11)
        }
    }
}

/// A row's share of the folder: a solid phosphor line over a dashed track.
struct ShareBar: View {
    let share: Double
    let isSelected: Bool

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Path { path in
                    path.move(to: CGPoint(x: 0, y: 1.5))
                    path.addLine(to: CGPoint(x: geo.size.width, y: 1.5))
                }
                .stroke(Theme.faint, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                Capsule()
                    .fill(Theme.phosphor.opacity(isSelected ? 1 : 0.85))
                    .frame(width: max(geo.size.width * share, share > 0 ? 2 : 0))
                    .glow(strength: 0.5)
            }
        }
        .frame(height: 3)
    }
}
