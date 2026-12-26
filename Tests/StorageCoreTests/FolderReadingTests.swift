import XCTest
@testable import StorageCore

/// The real disk read two ways: many files at a time (the Mac) and one by one. They must always say the same.
final class FolderReadingTests: XCTestCase {
    private let disk = POSIXFileSystem()

    /// Asks about every entry on its own, as the app did until 2026-12-26.
    private struct OneByOne: FileSystemReading {
        let disk = POSIXFileSystem()
        func entries(in path: String) throws -> [EntryInfo] { try disk.entriesOneByOne(in: path) }
        func info(at path: String) throws -> EntryInfo { try disk.info(at: path) }
    }

    private func assertSame(_ path: String, file: StaticString = #filePath, line: UInt = #line) throws {
        // A folder's own few bytes aren't given in bulk, so they're left out on both sides.
        func bare(_ one: EntryInfo) -> EntryInfo {
            guard one.type == .directory else { return one }
            return EntryInfo(name: one.name, type: one.type, size: 0, allocated: 0,
                             device: one.device, inode: one.inode, modified: one.modified)
        }
        let quick = try disk.entries(in: path).map(bare).sorted { $0.name < $1.name }
        let slow = try disk.entriesOneByOne(in: path).map(bare).sorted { $0.name < $1.name }
        XCTAssertEqual(quick.map(\.name), slow.map(\.name), path, file: file, line: line)
        let different = zip(quick, slow).filter { $0 != $1 }.prefix(5).map { "\($0) / \($1)" }
        XCTAssertEqual(different, [], path, file: file, line: line)
    }

    func testAMixedFolderReadsTheSameBothWays() throws {
        let test = try TestDisk()
        try test.file("empty.txt", size: 0)
        try test.file("one byte", size: 1)
        try test.file("big.bin", size: 300_000)
        try test.file(".hidden", size: 40)
        try test.file("Café ☕️ 写真.jpg", size: 77)
        try test.file(String(repeating: "n", count: 250), size: 5)
        try test.file("inside/deeper.bin", size: 9_000)
        try test.folder("nothing in here")
        let files = FileManager.default
        try files.createSymbolicLink(atPath: test.path("link"), withDestinationPath: test.path("inside"))
        try files.createSymbolicLink(atPath: test.path("broken link"), withDestinationPath: test.path("gone"))
        try files.linkItem(atPath: test.path("big.bin"), toPath: test.path("same as big.bin"))
        let modified = Date(timeIntervalSince1970: 1_000_000_000.25)
        try files.setAttributes([.modificationDate: modified], ofItemAtPath: test.path("one byte"))

        try assertSame(test.root)
        let found = Dictionary(uniqueKeysWithValues: try disk.entries(in: test.root).map { ($0.name, $0) })
        XCTAssertEqual(found.count, 11)
        XCTAssertEqual(found["empty.txt"]?.size, 0)
        XCTAssertEqual(found["Café ☕️ 写真.jpg"]?.size, 77)
        XCTAssertEqual(found["big.bin"]?.linkCount, 2)
        XCTAssertEqual(found["big.bin"]?.inode, found["same as big.bin"]?.inode)
        XCTAssertEqual(found["link"]?.type, .symlink)
        XCTAssertEqual(found["inside"]?.type, .directory)
        XCTAssertEqual(found["one byte"]?.modified ?? 0, 1_000_000_000.25, accuracy: 0.001)
    }

    func testAnEmptyFolderHasNothingInIt() throws {
        let test = try TestDisk()
        XCTAssertEqual(try disk.entries(in: test.root), [])
    }

    func testAFolderTooBigForOneAnswerIsReadToItsEnd() throws {
        let test = try TestDisk()
        for number in 0..<3_000 { try test.file("a file with quite a long name, number \(number)", size: number % 7) }
        XCTAssertEqual(try disk.entries(in: test.root).count, 3_000)
        try assertSame(test.root)
    }

    func testAFolderThatIsMissingOrIsAFileCannotBeOpened() throws {
        let test = try TestDisk()
        try test.file("a file", size: 3)
        for path in [test.path("missing"), test.path("a file")] {
            XCTAssertThrowsError(try disk.entries(in: path)) { error in
                guard case FileSystemError.cannotOpen(let named, _) = error else { return XCTFail("\(error)") }
                XCTAssertEqual(named, path)
            }
        }
    }

    #if os(macOS)
    /// macOS's own folders have what a made-up one can't: squeezed files, shared names, other disks' front doors.
    func testTheMacsOwnFoldersReadTheSameBothWays() throws {
        for path in ["/", "/usr/bin", "/usr/lib", "/System", "/System/Volumes", "/System/Library/CoreServices",
                     "/System/Library/Fonts", "/Applications", "/Library", "/Users", "/Volumes", "/dev"] {
            try assertSame(path)
        }
    }

    /// The same scan both ways: the same totals. It prints how long each took, for the log.
    func testAWholeScanAddsUpTheSameBothWays() throws {
        for path in ["/usr", "/Library/Developer", "/System/Library/Frameworks"]
        where FileManager.default.fileExists(atPath: path) {
            let options = ScanOptions(root: path)
            _ = try DiskScanner(options: options, fileSystem: disk).scan()     // so neither way meets a cold disk
            let slow = try DiskScanner(options: options, fileSystem: OneByOne()).scan()
            let quick = try DiskScanner(options: options, fileSystem: disk).scan()
            print("SCAN \(path): \(slow.root.itemCount) items, one by one \(slow.duration) s, many at a time \(quick.duration) s")
            XCTAssertEqual(quick.root.itemCount, slow.root.itemCount, path)
            XCTAssertEqual(quick.root.size, slow.root.size, path)
            XCTAssertEqual(quick.root.allocated, slow.root.allocated, path)
            XCTAssertEqual(quick.unreadableFolders, slow.unreadableFolders, path)
        }
    }
    #endif
}
