import XCTest
@testable import StorageCore

final class RefreshTests: XCTestCase {
    func testShallowRefreshPicksUpNewFilesAndKeepsSubfolders() throws {
        let disk = try TestDisk()
        try disk.file("a/one.bin", size: 5_000)
        try disk.file("a/sub/two.bin", size: 7_000)
        let scanner = disk.scanner()
        let root = try scanner.scan().root
        let oldSub = root.find(path: disk.path("a/sub"))

        try disk.file("a/three.bin", size: 9_000)
        scanner.refresh([ChangedFolder(path: disk.path("a"))], in: root)

        XCTAssertEqual(root.size, 21_000)
        XCTAssertEqual(root.find(path: disk.path("a"))?.size, 21_000)
        XCTAssertTrue(root.find(path: disk.path("a/sub")) === oldSub, "untouched sub-folder is reused")
    }

    func testRefreshFindsNewFolderBelowChangedParent() throws {
        let disk = try TestDisk()
        try disk.file("a/one.bin", size: 5_000)
        let scanner = disk.scanner()
        let root = try scanner.scan().root
        try disk.file("a/new/deep/four.bin", size: 4_000)
        scanner.refresh([ChangedFolder(path: disk.path("a/new/deep"))], in: root)
        XCTAssertEqual(root.find(path: disk.path("a/new/deep"))?.size, 4_000)
        XCTAssertEqual(root.size, 9_000)
    }

    func testDeletedFolderIsDropped() throws {
        let disk = try TestDisk()
        try disk.file("a/one.bin", size: 5_000)
        try disk.file("b/two.bin", size: 6_000)
        let scanner = disk.scanner()
        let root = try scanner.scan().root
        try disk.remove("b")
        scanner.refresh([ChangedFolder(path: disk.path("b"))], in: root)
        XCTAssertNil(root.find(path: disk.path("b")))
        XCTAssertEqual(root.size, 5_000)
    }

    func testDeepRefreshRescansEverythingBelow() throws {
        let disk = try TestDisk()
        try disk.file("a/sub/two.bin", size: 7_000)
        let scanner = disk.scanner()
        let root = try scanner.scan().root
        try disk.file("a/sub/more.bin", size: 3_000)
        // Only the parent is reported, but deep: the sub-folder must be read too.
        scanner.refresh([ChangedFolder(path: disk.path("a"), deep: true)], in: root)
        XCTAssertEqual(root.find(path: disk.path("a/sub"))?.size, 10_000)
        XCTAssertEqual(root.size, 10_000)
    }

    func testPlanDropsChangesUnderDeepOnesAndSortsTopDown() {
        let plan = DiskScanner.plan([
            ChangedFolder(path: "/x/a/b"),
            ChangedFolder(path: "/x/a", deep: true),
            ChangedFolder(path: "/x/c/d"),
            ChangedFolder(path: "/x/c"),
        ])
        XCTAssertEqual(plan.map(\.path), ["/x/a", "/x/c", "/x/c/d"])
        XCTAssertEqual(plan.first?.deep, true)
    }
}
