import XCTest
@testable import StorageCore

final class ScannerTests: XCTestCase {
    func testSizesRollUpAndMatchFiles() throws {
        let disk = try TestDisk()
        try disk.file("a/big.bin", size: 50_000)
        try disk.file("a/small.txt", size: 10)
        try disk.file("a/b/deep.bin", size: 20_000)
        try disk.file("top.txt", size: 300)
        let result = try disk.scanner().scan()
        let root = result.root

        XCTAssertEqual(root.size, 70_310)
        XCTAssertEqual(root.find(path: disk.path("a"))?.size, 70_010)
        XCTAssertEqual(root.find(path: disk.path("a/b"))?.size, 20_000)
        // a, a/big.bin, a/small.txt, a/b, a/b/deep.bin, top.txt
        XCTAssertEqual(root.itemCount, 6)
        XCTAssertEqual(root.find(path: disk.path("a"))?.itemCount, 4)
        XCTAssertGreaterThan(root.allocated, 0)
    }

    func testBigFilesGetNodesAndSmallFilesAreBundled() throws {
        let disk = try TestDisk()
        try disk.file("big.bin", size: 5_000)
        try disk.file("one.txt", size: 10)
        try disk.file("two.txt", size: 20)
        let root = try disk.scanner(fileNodeMinimum: 1_000).scan().root
        let kinds = root.children.map(\.kind)
        XCTAssertEqual(kinds.filter { $0 == .file }.count, 1)
        let bundle = root.children.first { $0.kind == .smallFiles }
        XCTAssertEqual(bundle?.itemCount, 2)
        XCTAssertEqual(bundle?.size, 30)
        XCTAssertEqual(bundle?.path, root.path)
    }

    func testSymlinksAreNotFollowed() throws {
        let disk = try TestDisk()
        try disk.file("real/data.bin", size: 40_000)
        try FileManager.default.createSymbolicLink(atPath: disk.path("link"),
                                                   withDestinationPath: disk.path("real"))
        let root = try disk.scanner().scan().root
        XCTAssertEqual(root.size, 40_000 + Int64(disk.path("real").utf8.count))
        XCTAssertNil(root.find(path: disk.path("link"))?.children.first)
    }

    func testHardLinksCountOnce() throws {
        let disk = try TestDisk()
        try disk.file("x/original.bin", size: 30_000)
        try FileManager.default.createDirectory(atPath: disk.path("y"), withIntermediateDirectories: true)
        try FileManager.default.linkItem(atPath: disk.path("x/original.bin"), toPath: disk.path("y/link.bin"))
        let root = try disk.scanner().scan().root
        XCTAssertEqual(root.size, 30_000)
        XCTAssertEqual(root.itemCount, 4)
    }

    func testSkipPathsAndOtherDevicesAreLeftOut() throws {
        let fake = FakeDisk(folders: [
            "/r": [FakeDisk.dir("keep"), FakeDisk.dir("skip"),
                   EntryInfo(name: "mount", type: .directory, size: 0, allocated: 0, device: 2)],
            "/r/keep": [FakeDisk.file("a", 100)],
            "/r/skip": [FakeDisk.file("b", 900)],
            "/r/mount": [FakeDisk.file("c", 700, device: 2)],
        ])
        let scanner = DiskScanner(options: ScanOptions(root: "/r", skipPaths: ["/r/skip"]), fileSystem: fake)
        let root = try scanner.scan().root
        XCTAssertEqual(root.size, 100)
        XCTAssertNil(root.child(named: "skip"))
        XCTAssertNil(root.child(named: "mount"))
    }

    func testUnreadableFoldersAreCountedNotFatal() throws {
        let fake = FakeDisk(folders: ["/r": [FakeDisk.dir("locked"), FakeDisk.file("f", 10)]])
        let result = try DiskScanner(options: ScanOptions(root: "/r", fileNodeMinimum: 1), fileSystem: fake).scan()
        XCTAssertEqual(result.unreadableFolders, 1)
        XCTAssertEqual(result.root.child(named: "locked")?.isReadable, false)
        XCTAssertEqual(result.root.size, 10)
    }

    func testCancelStopsEarly() throws {
        let disk = try TestDisk()
        for index in 0..<20 { try disk.file("f\(index)/x.bin", size: 2_000) }
        let result = try disk.scanner().scan(isCancelled: { true })
        XCTAssertTrue(result.wasCancelled)
        XCTAssertEqual(result.root.size, 0)
    }

    func testProgressIsReported() throws {
        let disk = try TestDisk()
        try disk.file("a.bin", size: 10)
        var last: ScanProgress?
        _ = try disk.scanner().scan(progress: { last = $0 })
        XCTAssertEqual(last?.itemsSeen, 1)
    }
}
