import XCTest
@testable import StorageCore

final class TreemapTests: XCTestCase {
    let bounds = MapRect(x: 0, y: 0, width: 600, height: 400)

    func testAreasAreProportionalAndFillTheBounds() {
        let items: [(id: String, value: Double)] = [("a", 6), ("b", 6), ("c", 4), ("d", 3), ("e", 2), ("f", 2), ("g", 1)]
        let tiles = Treemap.layout(items, in: bounds)
        XCTAssertEqual(tiles.count, 7)
        let total = tiles.reduce(0) { $0 + $1.rect.area }
        XCTAssertEqual(total, bounds.area, accuracy: 0.001)
        let a = tiles.first { $0.id == "a" }!.rect.area
        let g = tiles.first { $0.id == "g" }!.rect.area
        XCTAssertEqual(a / g, 6, accuracy: 0.001)
    }

    func testTilesStayInsideAndDontOverlap() {
        let items = (1...40).map { (id: $0, value: Double($0 * $0)) }
        let tiles = Treemap.layout(items, in: bounds)
        for tile in tiles {
            XCTAssertGreaterThanOrEqual(tile.rect.x, -0.001)
            XCTAssertGreaterThanOrEqual(tile.rect.y, -0.001)
            XCTAssertLessThanOrEqual(tile.rect.x + tile.rect.width, 600.001)
            XCTAssertLessThanOrEqual(tile.rect.y + tile.rect.height, 400.001)
        }
        for i in tiles.indices {
            for j in tiles.indices where j > i {
                let a = tiles[i].rect, b = tiles[j].rect
                let overlapW = min(a.x + a.width, b.x + b.width) - max(a.x, b.x)
                let overlapH = min(a.y + a.height, b.y + b.height) - max(a.y, b.y)
                XCTAssertFalse(overlapW > 0.001 && overlapH > 0.001, "tiles \(i) and \(j) overlap")
            }
        }
    }

    func testTilesAreReasonablySquare() {
        let items = (1...12).map { (id: $0, value: 1.0) }
        let tiles = Treemap.layout(items, in: bounds)
        for tile in tiles {
            let ratio = max(tile.rect.width / tile.rect.height, tile.rect.height / tile.rect.width)
            XCTAssertLessThan(ratio, 3)
        }
    }

    func testEmptyAndZeroItemsGiveNoTiles() {
        XCTAssertTrue(Treemap.layout([(id: "a", value: 0.0)], in: bounds).isEmpty)
        XCTAssertTrue(Treemap.layout([(id: "a", value: 1.0)], in: MapRect(x: 0, y: 0, width: 0, height: 10)).isEmpty)
    }

    func testLimitFoldsTheTailIntoOther() {
        let items: [(id: String, value: Double)] = [("a", 90), ("b", 5), ("c", 3), ("d", 2)]
        let limited = Treemap.limit(items, maxCount: 2, minShare: 0.04, other: "other")
        XCTAssertEqual(limited.map(\.id), ["a", "b", "other"])
        XCTAssertEqual(limited.last?.value, 5)
    }
}
