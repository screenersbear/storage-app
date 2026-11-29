import XCTest
@testable import StorageCore

final class DuplicateTests: XCTestCase {
    func testFindsCopiesWithTheSameContent() throws {
        let disk = try TestDisk()
        let content = (0..<40_000).map { UInt8($0 % 251) }
        try disk.file("photos/shot.raw", bytes: content)
        try disk.file("backup/shot copy.raw", bytes: content)
        try disk.file("old/shot.raw", bytes: content)
        try disk.file("other/unique.raw", size: 40_000, byte: 7)
        let root = try disk.scanner().scan().root

        let sets = DuplicateFinder.find(DuplicateFinder.candidates(in: root, minimumSize: 1_000))
        XCTAssertEqual(sets.count, 1)
        XCTAssertEqual(sets.first?.paths.count, 3)
        XCTAssertEqual(sets.first?.fileSize, 40_000)
        XCTAssertEqual(sets.first?.wasted, 2 * sets.first!.allocatedEach)
        XCTAssertFalse(sets.first!.paths.contains(disk.path("other/unique.raw")))
    }

    func testSameSizeSameEndsButDifferentMiddleIsNotADuplicate() throws {
        let disk = try TestDisk()
        var first = [UInt8](repeating: 1, count: 100_000)
        var second = first
        second[50_000] = 2
        try disk.file("one.bin", bytes: first)
        try disk.file("two.bin", bytes: second)
        first[0] = 1
        let root = try disk.scanner().scan().root
        XCTAssertTrue(DuplicateFinder.find(DuplicateFinder.candidates(in: root, minimumSize: 1)).isEmpty)
    }

    func testHardLinksAreNotDuplicates() throws {
        let disk = try TestDisk()
        try disk.file("a.bin", size: 20_000, byte: 9)
        try FileManager.default.linkItem(atPath: disk.path("a.bin"), toPath: disk.path("b.bin"))
        // The scanner keeps only one of the two links, and the finder
        // also ignores repeated inodes in what it's given.
        let candidates = [
            DuplicateCandidate(path: disk.path("a.bin"), size: 20_000, allocated: 20_480, device: 1, inode: 5),
            DuplicateCandidate(path: disk.path("b.bin"), size: 20_000, allocated: 20_480, device: 1, inode: 5),
        ]
        XCTAssertTrue(DuplicateFinder.find(candidates).isEmpty)
    }

    func testSmallFilesBelowTheMinimumAreIgnored() throws {
        let disk = try TestDisk()
        try disk.file("a.txt", size: 500, byte: 3)
        try disk.file("b.txt", size: 500, byte: 3)
        let root = try disk.scanner(fileNodeMinimum: 1).scan().root
        XCTAssertTrue(DuplicateFinder.find(DuplicateFinder.candidates(in: root, minimumSize: 1_000)).isEmpty)
        XCTAssertEqual(DuplicateFinder.find(DuplicateFinder.candidates(in: root, minimumSize: 100)).count, 1)
    }

    func testSetsAreSortedBySpaceWasted() {
        let small = DuplicateSet(key: "s", fileSize: 10, allocatedEach: 10, paths: ["/a", "/b"])
        let big = DuplicateSet(key: "b", fileSize: 1_000, allocatedEach: 1_000, paths: ["/c", "/d"])
        XCTAssertEqual(DuplicateFinder.sort([small, big]).map(\.key), ["b", "s"])
    }

    func testHashIsStableAndSensitive() throws {
        let disk = try TestDisk()
        try disk.file("a", size: 3_000_000, byte: 1)
        try disk.file("b", size: 3_000_000, byte: 1)
        try disk.file("c", size: 3_000_000, byte: 2)
        XCTAssertEqual(ContentHash.full(path: disk.path("a")), ContentHash.full(path: disk.path("b")))
        XCTAssertNotEqual(ContentHash.full(path: disk.path("a")), ContentHash.full(path: disk.path("c")))
        XCTAssertNil(ContentHash.full(path: disk.path("missing")))
    }
}

final class KeeperOrderTests: XCTestCase {
    func testOriginalLookingCopyComesFirst() {
        let paths = ["/a/Archive/Portrait set copy.zip",
                     "/a/Photos/2025 Shoots/Portrait set.zip",
                     "/a/Downloads/Portrait set.zip",
                     "/a/Portrait set (1).zip"]
        XCTAssertEqual(DuplicateFinder.keeperFirst(paths), [
            "/a/Downloads/Portrait set.zip",
            "/a/Photos/2025 Shoots/Portrait set.zip",
            "/a/Portrait set (1).zip",
            "/a/Archive/Portrait set copy.zip"])
    }
}
