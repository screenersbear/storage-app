import XCTest
@testable import StorageCore

final class GrowthTests: XCTestCase {
    let day: TimeInterval = 86_400
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    /// /d with children /d/a and /d/b, sizes in GB.
    func tree(a: Int64, b: Int64) -> Node {
        let root = Node(name: "/d", kind: .folder)
        for (name, gb) in [("a", a), ("b", b)] {
            let folder = Node(name: name, kind: .folder)
            let file = Node(name: "f", kind: .file)
            file.allocated = gb * 1_000_000_000
            folder.setChildren([file])
            root.addChild(folder)
        }
        root.recomputeTotalsDeep()
        return root
    }

    func testFlagsAFolderThatGrewFast() {
        var history = GrowthHistory()
        history.record(tree(a: 2, b: 10), at: start)
        history.record(tree(a: 6, b: 10), at: start.addingTimeInterval(2 * day))
        let flags = history.flags(now: start.addingTimeInterval(2 * day))
        XCTAssertEqual(flags.map(\.path), ["/d/a"], "the parent is explained by /d/a, so only /d/a shows")
        XCTAssertEqual(flags.first?.growth, 4_000_000_000)
        XCTAssertEqual(flags.first?.since, start)
    }

    func testSlowOrSmallGrowthIsNotFlagged() {
        var history = GrowthHistory()
        history.record(tree(a: 50, b: 10), at: start)
        history.record(tree(a: 55, b: 10), at: start.addingTimeInterval(day)) // +10%, under 20%
        XCTAssertTrue(history.flags(now: start.addingTimeInterval(day)).isEmpty)
    }

    func testOnlyGrowthInsideTheWindowCounts() {
        var history = GrowthHistory()
        history.record(tree(a: 2, b: 10), at: start)
        // Big growth happened weeks ago; this week it barely moved.
        history.record(tree(a: 6, b: 10), at: start.addingTimeInterval(20 * day))
        history.record(tree(a: 6, b: 10), at: start.addingTimeInterval(21 * day))
        XCTAssertTrue(history.flags(now: start.addingTimeInterval(21 * day)).isEmpty)
    }

    func testNewFolderCountsFromZero() {
        var history = GrowthHistory()
        let before = tree(a: 2, b: 10)
        history.record(before, at: start)
        let after = tree(a: 2, b: 10)
        let fresh = Node(name: "c", kind: .folder)
        let file = Node(name: "f", kind: .file)
        file.allocated = 5_000_000_000
        fresh.setChildren([file])
        after.addChild(fresh)
        after.recomputeTotalsDeep()
        history.record(after, at: start.addingTimeInterval(day))
        let flags = history.flags(now: start.addingTimeInterval(day))
        XCTAssertEqual(flags.first?.path, "/d/c")
        XCTAssertEqual(flags.first?.oldSize, 0)
    }

    func testCloseSnapshotsReplaceEachOtherAndHistoryIsCapped() {
        var history = GrowthHistory()
        history.maximumSnapshots = 3
        history.record(tree(a: 1, b: 1), at: start)
        history.record(tree(a: 2, b: 1), at: start.addingTimeInterval(60))
        XCTAssertEqual(history.snapshots.count, 1)
        for index in 1...5 { history.record(tree(a: 1, b: 1), at: start.addingTimeInterval(Double(index) * day)) }
        XCTAssertEqual(history.snapshots.count, 3)
    }

    func testHistoryEncodesAsJSON() throws {
        var history = GrowthHistory()
        history.record(tree(a: 1, b: 1), at: start)
        let data = try JSONEncoder().encode(history)
        XCTAssertEqual(try JSONDecoder().decode(GrowthHistory.self, from: data), history)
    }
}
