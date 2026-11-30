import AppKit
import StorageCore
import SwiftUI

/// The map: each tile is a folder or file inside the current folder, sized
/// by how much disk it takes. Folders are contour maps (more lines for
/// bigger folders), files are dot screens, bundles of small things are
/// hatched with a dashed edge. No paths on the tiles; the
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
                draw(all: tiles, in: &context)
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
            .overlay(alignment: .topLeading) {
                if let rect = Self.selectedRect(in: tiles, selected: model.selected) {
                    let card = cardShape(for: rect)
                    PickBloom(radius: card.radius, key: model.selected?.path ?? "")
                        .frame(width: card.rect.width, height: card.rect.height)
                        .padding(.leading, card.rect.minX)
                        .padding(.top, card.rect.minY)
                    Color.clear
                        .frame(width: rect.width, height: rect.height)
                        .anchorPreference(key: ConnectorAnchors.self, value: .bounds) { ["tile": $0] }
                        .padding(.leading, rect.minX)
                        .padding(.top, rect.minY)
                        .allowsHitTesting(false)
                }
            }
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

    /// The picked tile's rect, so the list can draw a connector to it.
    static func selectedRect(in tiles: [Tile], selected: Node?) -> CGRect? {
        guard let selected else { return nil }
        return tiles.first { $0.node === selected }?.rect
    }

    private func cardShape(for rect: CGRect) -> (rect: CGRect, radius: CGFloat) {
        let card = rect.insetBy(dx: min(2, rect.width / 4), dy: min(2, rect.height / 4))
        return (card, min(12, card.width / 3, card.height / 3))
    }

    private func draw(all tiles: [Tile], in context: inout GraphicsContext) {
        let largest = tiles.map(\.size).max() ?? 1
        // 1. Tile grounds and their insides (no glow).
        for tile in tiles { drawInside(tile, largest: largest, in: &context) }
        // 2. Outlines and node dots, glowing, in one layer.
        var lines = context
        lines.addFilter(.shadow(color: Theme.phosphor.opacity(0.55), radius: 4))
        lines.drawLayer { layer in
            for tile in tiles { drawOutline(tile, in: &layer) }
        }
        // 3. Labels on top, crisp.
        for tile in tiles { label(tile, in: &context) }
    }

    private func drawInside(_ tile: Tile, largest: Int64, in context: inout GraphicsContext) {
        let rect = tile.rect
        guard rect.width > 0.5, rect.height > 0.5 else { return }
        let node = tile.node
        let isSelected = node != nil && node === model.selected
        let (card, radius) = cardShape(for: rect)
        let shape = Path(roundedRect: card, cornerRadius: radius, style: .continuous)
        context.fill(shape, with: .color(isSelected ? Theme.litTile : Theme.tile))
        var inside = context
        inside.clip(to: shape)
        switch node?.kind {
        case .folder:
            // A contour map: bigger folders get more lines, so the map
            // ranks at a glance without colour.
            let share = largest > 0 ? Double(tile.size) / Double(largest) : 0
            let rings = (2 + 6 * share.squareRoot()).rounded()
            let step = max(min(card.width, card.height) / 2 / CGFloat(rings + 0.6), 7)
            inside.stroke(Self.contours(in: card, radius: radius, step: step),
                          with: .color(isSelected ? Theme.phosphor.opacity(0.9) : Theme.dim),
                          lineWidth: isSelected ? 1.2 : 1.1)
        case .file: Patterns.halftone(in: card, context: &inside, lit: isSelected)
        case .smallFiles, .none: Patterns.hatch(in: card, context: &inside)
        }
    }

    private func drawOutline(_ tile: Tile, in context: inout GraphicsContext) {
        let rect = tile.rect
        guard rect.width > 0.5, rect.height > 0.5 else { return }
        let node = tile.node
        let isSelected = node != nil && node === model.selected
        let isHovered = node != nil && node === model.hovered
        let (card, radius) = cardShape(for: rect)
        let edge = Path(roundedRect: card.insetBy(dx: 0.75, dy: 0.75), cornerRadius: radius, style: .continuous)
        if node == nil || node?.kind == .smallFiles {
            context.stroke(edge, with: .color(Theme.dim), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
        } else if let node, !node.isReadable {
            context.stroke(edge, with: .color(Theme.phosphor.opacity(0.7)), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
        } else {
            context.stroke(edge, with: .color(Theme.phosphor.opacity(isSelected || isHovered ? 1 : 0.85)),
                           lineWidth: isSelected ? 3 : (isHovered ? 2.2 : 1.3))
        }
        // A node dot at the top right, like a wireframe's joints.
        if node != nil, card.width > 30, card.height > 30 {
            let center = CGPoint(x: card.maxX - 13, y: card.minY + 13)
            let ring = Path(ellipseIn: CGRect(x: center.x - 4.5, y: center.y - 4.5, width: 9, height: 9))
            context.stroke(ring, with: .color(Theme.phosphor), lineWidth: 1.3)
            context.fill(Path(ellipseIn: CGRect(x: center.x - 1.8, y: center.y - 1.8, width: 3.6, height: 3.6)),
                         with: .color(Theme.phosphor))
        }
        if let node, model.growingPaths.contains(node.path), rect.width > 40, rect.height > 30 {
            Patterns.growthMark(at: CGPoint(x: card.maxX - 32, y: card.minY + 8), context: &context)
        }
    }

    /// Concentric rounded rectangles inside a tile, like a contour map.
    static func contours(in rect: CGRect, radius: CGFloat, step: CGFloat) -> Path {
        var path = Path()
        var k: CGFloat = 1
        while k < 60 {
            let inset = k * step
            let width = rect.width - 2 * inset
            let height = rect.height - 2 * inset
            if width < 10 || height < 10 { break }
            let corner = max(min(radius + inset * 0.6, width / 2, height / 2), 2)
            path.addRoundedRect(in: CGRect(x: rect.minX + inset, y: rect.minY + inset, width: width, height: height),
                                cornerSize: CGSize(width: corner, height: corner), style: .continuous)
            k += 1
        }
        return path
    }

    private func label(_ tile: Tile, in context: inout GraphicsContext) {
        let rect = tile.rect
        guard rect.width > 84, rect.height > 44 else { return }
        let isSelected = tile.node != nil && tile.node === model.selected
        let name = tile.node?.name ?? "Everything else"
        var layer = context
        layer.clip(to: Path(rect.insetBy(dx: 4, dy: 4)))
        let title = layer.resolve(Text(name)
            .font(Theme.caption(12, weight: .demiBold))
            .foregroundColor(isSelected ? Theme.onPhosphor : Theme.text))
        let size = layer.resolve(Text(SizeFormat.string(tile.size))
            .font(Theme.mono(11))
            .foregroundColor(isSelected ? Theme.onPhosphor.opacity(0.8) : Theme.muted))
        let limit = CGSize(width: rect.width - 50, height: 20)
        let titleSize = title.measure(in: limit)
        let sizeSize = size.measure(in: limit)
        let backing = CGRect(x: rect.minX + 8, y: rect.minY + 8,
                             width: min(max(titleSize.width, sizeSize.width) + 18, rect.width - 44),
                             height: 40)
        layer.fill(Path(roundedRect: backing, cornerRadius: 9, style: .continuous),
                   with: .color(isSelected ? Theme.pale : Theme.tile))
        layer.draw(title, in: CGRect(x: backing.minX + 9, y: backing.minY + 5, width: backing.width - 14, height: 16))
        layer.draw(size, in: CGRect(x: backing.minX + 9, y: backing.minY + 21, width: backing.width - 14, height: 15))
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

/// A soft ring of light that swells off a tile once when it's picked, then
/// fades. Nothing repeats, and Reduce Motion turns it off.
struct PickBloom: View {
    let radius: CGFloat
    let key: String
    @State private var bloom: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .strokeBorder(Theme.phosphor, lineWidth: 2)
            .glow(strength: 1.2)
            .scaleEffect(1 + 0.05 * bloom)
            .opacity(Double(1 - bloom) * 0.9)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear(perform: play)
            .onChange(of: key) { _ in play() }
    }

    private func play() {
        guard !reduceMotion else { bloom = 1; return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { bloom = 0 }
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: 0.8)) { bloom = 1 }
        }
    }
}
