import XCTest
@testable import StorageCore

final class TreeCacheTests: XCTestCase {
    func testRoundTripKeepsEveryNode() throws {
        let disk = try TestDisk()
        try disk.file("a/big.bin", size: 50_000)
        try disk.file("a/b/c/deep.bin", size: 2_000)
        try disk.file("é ü/naïve.txt", size: 12)
        let scan = try disk.scanner().scan()
        let cached = CachedScan(root: scan.root, scannedAt: Date(timeIntervalSince1970: 1_000),
                                eventID: 42, unreadableFolders: 3)
        let decoded = try TreeCache.decode(TreeCache.encode(cached))

        XCTAssertEqual(decoded.eventID, 42)
        XCTAssertEqual(decoded.unreadableFolders, 3)
        XCTAssertEqual(decoded.scannedAt, Date(timeIntervalSince1970: 1_000))
        XCTAssertEqual(describe(decoded.root), describe(scan.root))
        XCTAssertEqual(decoded.root.find(path: disk.path("a/b/c"))?.parent?.name, "b")
    }

    func testSaveAndLoadFromFile() throws {
        let disk = try TestDisk()
        try disk.file("x.bin", size: 4_000)
        let scan = try disk.scanner().scan()
        let url = URL(fileURLWithPath: disk.path("cache/scan.bin"))
        try TreeCache.save(CachedScan(root: scan.root, scannedAt: Date()), to: url)
        let loaded = try TreeCache.load(from: url)
        XCTAssertEqual(loaded.root.size, scan.root.size)
    }

    func testRejectsGarbage() {
        XCTAssertThrowsError(try TreeCache.decode(Data([1, 2, 3, 4, 5, 6])))
        var truncated = TreeCache.encode(CachedScan(root: Node(name: "/", kind: .folder), scannedAt: Date()))
        truncated.removeLast(4)
        XCTAssertThrowsError(try TreeCache.decode(truncated))
    }

    private func describe(_ node: Node) -> [String] {
        var lines: [String] = []
        node.forEach { lines.append("\($0.path)|\($0.kind)|\($0.size)|\($0.allocated)|\($0.itemCount)|\($0.children.count)") }
        return lines
    }
}
