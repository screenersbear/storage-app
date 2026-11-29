import Foundation

/// A plain rectangle, so the layout maths works without any UI framework.
public struct MapRect: Equatable, Sendable {
    public var x: Double, y: Double, width: Double, height: Double

    public init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    public var area: Double { width * height }
    public var shortSide: Double { min(width, height) }
}

/// One tile of the map: which item, and where it sits.
public struct MapTile<ID: Hashable>: Equatable {
    public var id: ID
    public var rect: MapRect
}

/// Squarified treemap layout (Bruls, Huizing and van Wijk): tiles keep
/// close to square, so sizes are easy to compare by eye.
public enum Treemap {
    /// Lays out `items` (any order) inside `bounds`. Items with no size are
    /// left out. Tile areas are in proportion to the values.
    public static func layout<ID: Hashable>(_ items: [(id: ID, value: Double)],
                                            in bounds: MapRect) -> [MapTile<ID>] {
        let positive = items.filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let total = positive.reduce(0) { $0 + $1.value }
        guard total > 0, bounds.area > 0 else { return [] }
        let scale = bounds.area / total
        let scaled = positive.map { (id: $0.id, area: $0.value * scale) }

        var tiles: [MapTile<ID>] = []
        var free = bounds
        var row: [(id: ID, area: Double)] = []
        var index = 0
        while index < scaled.count {
            let item = scaled[index]
            let side = free.shortSide
            if row.isEmpty || worst(row + [item], side: side) <= worst(row, side: side) {
                row.append(item)
                index += 1
            } else {
                place(row, in: &free, into: &tiles)
                row = []
            }
        }
        if !row.isEmpty { place(row, in: &free, into: &tiles) }
        return tiles
    }

    /// The worst width-to-height ratio in a row laid along a side.
    static func worst<ID>(_ row: [(id: ID, area: Double)], side: Double) -> Double {
        let sum = row.reduce(0) { $0 + $1.area }
        guard sum > 0, side > 0 else { return .infinity }
        let largest = row.map(\.area).max() ?? 0
        let smallest = row.map(\.area).min() ?? 0
        let sideSquared = side * side
        return max(sideSquared * largest / (sum * sum), (sum * sum) / (sideSquared * smallest))
    }

    /// Places a finished row along the short side and shrinks the free space.
    static func place<ID>(_ row: [(id: ID, area: Double)], in free: inout MapRect,
                          into tiles: inout [MapTile<ID>]) {
        let sum = row.reduce(0) { $0 + $1.area }
        guard sum > 0 else { return }
        if free.width >= free.height {
            // A column on the left.
            let columnWidth = free.height > 0 ? sum / free.height : 0
            var y = free.y
            for item in row {
                let height = columnWidth > 0 ? item.area / columnWidth : 0
                tiles.append(MapTile(id: item.id, rect: MapRect(x: free.x, y: y, width: columnWidth, height: height)))
                y += height
            }
            free = MapRect(x: free.x + columnWidth, y: free.y,
                           width: max(free.width - columnWidth, 0), height: free.height)
        } else {
            // A row along the top.
            let rowHeight = free.width > 0 ? sum / free.width : 0
            var x = free.x
            for item in row {
                let width = rowHeight > 0 ? item.area / rowHeight : 0
                tiles.append(MapTile(id: item.id, rect: MapRect(x: x, y: free.y, width: width, height: rowHeight)))
                x += width
            }
            free = MapRect(x: free.x, y: free.y + rowHeight,
                           width: free.width, height: max(free.height - rowHeight, 0))
        }
    }

    /// Keeps the biggest items and folds the rest into one "everything else"
    /// entry, so the map never fills with slivers too thin to see.
    public static func limit<ID: Hashable>(_ items: [(id: ID, value: Double)],
                                           maxCount: Int, minShare: Double,
                                           other: ID) -> [(id: ID, value: Double)] {
        let sorted = items.filter { $0.value > 0 }.sorted { $0.value > $1.value }
        let total = sorted.reduce(0) { $0 + $1.value }
        guard total > 0 else { return [] }
        var kept: [(id: ID, value: Double)] = []
        var rest = 0.0
        for item in sorted {
            if kept.count < maxCount && item.value / total >= minShare {
                kept.append(item)
            } else {
                rest += item.value
            }
        }
        if rest > 0 { kept.append((id: other, value: rest)) }
        return kept
    }
}
