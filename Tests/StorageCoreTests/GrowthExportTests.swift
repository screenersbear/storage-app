import XCTest
@testable import StorageCore

final class GrowthExportTests: XCTestCase {
    let day: TimeInterval = 86_400
    let start = Date(timeIntervalSince1970: 1_800_000_000)

    func tree(a: Int64, b: Int64) -> Node {
        let root = Node(name: "/d", kind: .folder)
        for (name, gb) in [("a", a), ("b|x", b)] {
            let folder = Node(name: name, kind: .folder)
            let file = Node(name: "f", kind: .file)
            file.allocated = gb * 1_000_000_000
            folder.setChildren([file])
            root.addChild(folder)
        }
        root.recomputeTotalsDeep()
        return root
    }

    func testListsFlagsAndEachCheck() {
        var history = GrowthHistory()
        history.record(tree(a: 2, b: 10), at: start)
        history.record(tree(a: 4, b: 10), at: start.addingTimeInterval(day))
        history.record(tree(a: 6, b: 9), at: start.addingTimeInterval(2 * day))
        let now = start.addingTimeInterval(2 * day)
        let flags = history.flags(now: now)
        let text = GrowthExport.markdown(history: history, flags: flags, madeAt: now)
        XCTAssertTrue(text.contains("- Checks on record: 3"))
        XCTAssertTrue(text.contains("| a | +4 GB | 2 GB | 6 GB |"), text)
        XCTAssertTrue(text.contains("### a"))
        XCTAssertTrue(text.contains("| 4 GB | 4000000000 |"), "every check, with exact bytes")
        XCTAssertTrue(text.contains("`/d/b\\|x`"), "a pipe in a name is escaped")
    }

    func testBiggestChangesWorkWithNothingFlagged() {
        var history = GrowthHistory()
        history.record(tree(a: 50, b: 10), at: start)
        history.record(tree(a: 55, b: 9), at: start.addingTimeInterval(day))
        let text = GrowthExport.markdown(history: history, flags: [], madeAt: start)
        XCTAssertTrue(text.contains("## Growing fast now\n\nNone."))
        let changes = GrowthExport.biggestChanges(history.snapshots, limit: 10)
        XCTAssertEqual(changes.map(\.path), ["/d/a", "/d", "/d/b|x"])
        XCTAssertEqual(changes.last?.new, 9_000_000_000)
        XCTAssertTrue(text.contains("| -1 GB | 10 GB | 9 GB |"))
    }

    func testEmptyHistorySaysSo() {
        let text = GrowthExport.markdown(history: GrowthHistory(), flags: [], madeAt: start)
        XCTAssertTrue(text.contains("- Checks on record: 0\n"))
        XCTAssertTrue(text.contains("Not enough checks yet"))
    }
}
