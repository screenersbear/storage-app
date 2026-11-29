import AppKit
import StorageCore
import SwiftUI

/// The map: each tile is a folder or file inside the current folder, sized
/// by how much disk it takes. Folders are flat ink, files are halftone
/// dots, bundles of small things are hatched. No paths on the tiles; the
/// full path lives in the info bar.
struct TreemapView: View {
    @EnvironmentObject var model: AppModel

    enum TileID: Hashable { case node(ObjectIdentifier), rest }

    struct Tile {
        let id: TileID
        let node: Node?
        let rect: CGRect
        let size: Int64
    }

    var body: some View {
        GeometryReader { geo in
            let tiles = layout(in: CGRect(origin: .zero, size: geo.size))
            Canvas { context, _ in
                let largest = tiles.map(\.size).max() ?? 1
                for tile in tiles { draw(tile, largest: largest, in: &context) }
            }
            .contentShape(Rectangle())
            .onContinuousHover { phase in
                switch phase {
                case .active(let point): model.hovered = hit(point, in: tiles)?.node
                case .ended: model.hovered = nil
                }
            }
            .gesture(SpatialTapGesture().onEnded { value in tap(at: value.location, in: tiles) })
            .contextMenu { TileMenu(node: model.hovered ?? model.selected) }
            .overlay {
                if tiles.isEmpty {
                    Text("This folder is empty")
                        .font(Theme.caption(14))
                        .foregroundStyle(Theme.quietText)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Map of \(model.current?.name ?? "folder")")
        }
        .id(model.version)
    }

    // MARK: Layout

    private func layout(in bounds: CGRect) -> [Tile] {
        guard let folder = model.current else { return [] }
        let children = folder.children
        var byID: [TileID: Node] = [:]
        var items: [(id: TileID, value: Double)] = []
        for child in children where child.allocated > 0 {
            let id = TileID.node(ObjectIdentifier(child))
            byID[id] = child
            items.append((id: id, value: Double(child.allocated)))
        }
        let limited = Treemap.limit(items, maxCount: 60, minShare: 0.002, other: .rest)
        let mapBounds = MapRect(x: 0, y: 0, width: bounds.width, height: bounds.height)
        return Treemap.layout(limited, in: mapBounds).map { tile in
            let rect = CGRect(x: tile.rect.x, y: tile.rect.y, width: tile.rect.width, height: tile.rect.height)
                .insetBy(dx: 1.5, dy: 1.5)
            let node = byID[tile.id]
            let value = limited.first { $0.id == tile.id }?.value ?? 0
            return Tile(id: tile.id, node: node, rect: rect, size: Int64(node?.allocated ?? Int64(value)))
        }
    }

    private func hit(_ point: CGPoint, in tiles: [Tile]) -> Tile? {
        tiles.first { $0.rect.contains(point) }
    }

    private func tap(at point: CGPoint, in tiles: [Tile]) {
        guard let tile = hit(point, in: tiles) else { return }
        guard let node = tile.node else {
            model.flash("The smallest items are grouped here. The list on the right has them all.")
            return
        }
        let isDouble = (NSApp.currentEvent?.clickCount ?? 1) >= 2
        if isDouble && node.isFolder {
            model.open(node)
            model.flash("Opened \(node.name)")
        } else {
            model.select(node)
        }
    }

    // MARK: Drawing

    private func draw(_ tile: Tile, largest: Int64, in context: inout GraphicsContext) {
        let rect = tile.rect
        guard rect.width > 0.5, rect.height > 0.5 else { return }
        let node = tile.node
        let isSelected = node != nil && node === model.selected
        let isHovered = node != nil && node === model.hovered
        // Tiles are rounded sheets with a small gap, like menu cards.
        let card = rect.insetBy(dx: min(1.5, rect.width / 4), dy: min(1.5, rect.height / 4))
        let radius = min(6, card.width / 3, card.height / 3)
        let shape = Path(roundedRect: card, cornerRadius: radius, style: .continuous)

        context.fill(shape, with: .color(isSelected ? Theme.aqua : Color.white))
        if !isSelected {
            var inside = context
            inside.clip(to: shape)
            switch node?.kind {
            case .folder:
                // Bigger folders read deeper, so the map ranks at a glance.
                let share = largest > 0 ? Double(tile.size) / Double(largest) : 0
                inside.fill(shape, with: .color(Theme.aqua.opacity(0.14 + 0.36 * share.squareRoot())))
            case .file: Patterns.halftone(in: card, context: &inside)
            case .smallFiles, .none: Patterns.hatch(in: card, context: &inside)
            }
        }
        context.stroke(shape, with: .color(Theme.hairline), lineWidth: 1)
        if let node, !node.isReadable {
            context.stroke(shape, with: .color(Theme.ink(0.6)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        }
        if isHovered || isSelected {
            context.stroke(Path(roundedRect: card.insetBy(dx: 0.75, dy: 0.75), cornerRadius: radius, style: .continuous),
                           with: .color(Theme.ink), lineWidth: 1.5)
        }
        if let node, model.growingPaths.contains(node.path), rect.width > 18, rect.height > 18 {
            Patterns.growthMark(at: CGPoint(x: rect.maxX - 14, y: rect.minY + 8), context: &context)
        }
        label(tile, in: &context)
    }

    private func label(_ tile: Tile, in context: inout GraphicsContext) {
        let rect = tile.rect
        guard rect.width > 84, rect.height > 38 else { return }
        let name = tile.node?.name ?? "Everything else"
        var layer = context
        layer.clip(to: Path(rect.insetBy(dx: 6, dy: 4)))
        let title = Text(name)
            .font(Theme.caption(12, weight: .demiBold))
            .foregroundColor(Theme.ink)
        let size = Text(SizeFormat.string(tile.size))
            .font(Theme.caption(11))
            .foregroundColor(Theme.ink)
        layer.draw(title, at: CGPoint(x: rect.minX + 8, y: rect.minY + 6), anchor: .topLeading)
        layer.draw(size, at: CGPoint(x: rect.minX + 8, y: rect.minY + 22), anchor: .topLeading)
    }
}

/// Right-click menu for a tile or row.
struct TileMenu: View {
    @EnvironmentObject var model: AppModel
    let node: Node?

    var body: some View {
        if let node {
            if node.isFolder {
                Button("Open \(node.name)") { model.open(node) }
            }
            Button("Reveal in Finder") { model.reveal(node) }
            Divider()
            Button("Move to Trash…") { model.askToTrash(node) }
                .disabled(node.kind == .smallFiles || model.protection.isProtected(node.path))
        }
    }
}
