import XCTest
@testable import StorageCore

final class SpaceReportTests: XCTestCase {
    /// /root
    ///   Users (wrapper: sam holds nearly all of it)
    ///     sam
    ///       Movies (one 500 file + 100 file)
    ///       Photos (spread: 2 files of 150)
    ///   Library (spread: 3 files of 40)
    ///   small files bundle (5)
    private func tree() -> Node {
        func file(_ name: String, _ bytes: Int64) -> Node {
            let node = Node(name: name, kind: .file)
            node.size = bytes; node.allocated = bytes
            return node
        }
        func folder(_ name: String, _ children: [Node]) -> Node {
            let node = Node(name: name, kind: .folder)
            node.setChildren(children)
            return node
        }
        let small = Node(name: "", kind: .smallFiles)
        small.size = 5; small.allocated = 5; small.itemCount = 3
        let movies = folder("Movies", [file("reel.mov", 500), file("cut.mov", 100)])
        let photos = folder("Photos", [file("a.zip", 150), file("b.zip", 150)])
        let sam = folder("sam", [movies, photos])
        let users = folder("Users", [sam])
        let library = folder("Library", [file("x", 40), file("y", 40), file("z", 40)])
        let root = folder("/root", [users, library, small])
        root.recomputeTotalsDeep()
        return root
    }

    func testListsTheBiggestThingsAndSkipsWrappers() {
        let root = tree()
        let report = SpaceReport.make(root: root, scannedAt: nil, capacity: nil)
        XCTAssertEqual(report.scannedTotal, 1025)
        XCTAssertEqual(report.topLevel.map(\.name), ["Users", "Library", "Smaller files"])
        XCTAssertEqual(report.topLevel.first?.share ?? 0, 900.0 / 1025.0, accuracy: 0.0001)
        // Users is a wrapper around sam, and sam around Movies (600 of 900), so both are left out.
        XCTAssertFalse(report.biggestFolders.map(\.path).contains("/root/Users"))
        XCTAssertFalse(report.biggestFolders.map(\.path).contains("/root/Users/sam"))
        XCTAssertEqual(report.biggestFolders.map(\.name), ["Movies", "Photos", "Library"])
        XCTAssertEqual(report.biggestFiles.map(\.name), ["reel.mov", "a.zip", "b.zip", "cut.mov", "x", "y", "z"])
        XCTAssertEqual(report.biggestFiles.first?.path, "/root/Users/sam/Movies/reel.mov")
        XCTAssertEqual(report.biggestFiles.first?.items, 0)
    }

    func testRespectsLimits() {
        var limits = SpaceReport.Limits()
        limits.files = 2
        limits.topLevel = 1
        limits.folders = 1
        let report = SpaceReport.make(root: tree(), scannedAt: nil, capacity: nil, limits: limits)
        XCTAssertEqual(report.biggestFiles.map(\.name), ["reel.mov", "a.zip"])
        XCTAssertEqual(report.topLevel.map(\.name), ["Users"])
        XCTAssertEqual(report.biggestFolders.map(\.name), ["Movies"])
    }

    func testDuplicatesAndGrowthAreSortedBySavings() {
        let small = DuplicateSet(key: "a", fileSize: 10, allocatedEach: 10, paths: ["/1", "/2"])
        let big = DuplicateSet(key: "b", fileSize: 50, allocatedEach: 50, paths: ["/3", "/4", "/5"])
        let slow = GrowthFlag(path: "/slow", oldSize: 1, newSize: 2, since: Date())
        let fast = GrowthFlag(path: "/fast", oldSize: 1, newSize: 9, since: Date())
        let report = SpaceReport.make(root: tree(), scannedAt: nil, capacity: nil,
                                      duplicates: [small, big], growth: [slow, fast])
        XCTAssertEqual(report.duplicates.map(\.key), ["b", "a"])
        XCTAssertEqual(report.duplicateWaste, 110)
        XCTAssertEqual(report.growth.map(\.path), ["/fast", "/slow"])
    }

    func testCSVHasAHeaderEveryRowAndSafeFields() {
        let capacity = CapacityStatus.evaluate(total: 1_000_000_000_000, free: 400_000_000_000)
        let dupes = [DuplicateSet(key: "d", fileSize: 150, allocatedEach: 150, paths: ["/p/a, copy.zip", "/q/b.zip"])]
        let report = SpaceReport.make(root: tree(), scannedAt: nil, capacity: capacity, duplicates: dupes)
        let lines = report.csv().components(separatedBy: "\r\n").filter { !$0.isEmpty }
        XCTAssertEqual(lines.first, "Section,Name,Path,Bytes on disk,Size,Share of scan (%),Items")
        XCTAssertTrue(lines.contains("Scanned,/root,/root,1025,1 KB,100.0,15"))
        XCTAssertTrue(lines.contains("Free space,Disk,,400000000000,400 GB,,"))
        XCTAssertTrue(lines.contains("Biggest file,reel.mov,/root/Users/sam/Movies/reel.mov,500,500 bytes,48.8,"))
        XCTAssertTrue(lines.contains("Duplicate copy,\"a, copy.zip\",\"/p/a, copy.zip\",150,150 bytes,,first"))
        // 1 header + scanned + free + 3 top + 3 folders + 7 files + 2 copies
        XCTAssertEqual(lines.count, 18)
        XCTAssertEqual(SpaceReport.csvField("=SUM(A1)"), "'=SUM(A1)")
        XCTAssertEqual(SpaceReport.csvField("say \"hi\""), "\"say \"\"hi\"\"\"")
        XCTAssertEqual(SpaceReport.csvField("-5"), "-5")
    }

    func testCopyTextListsOneSectionWithSizesAndPaths() {
        let report = SpaceReport.make(root: tree(), scannedAt: nil, capacity: nil)
        let lines = report.copyText(for: .biggestFiles).components(separatedBy: "\n")
        XCTAssertTrue(lines[0].hasPrefix("Biggest files in /root (Clearance, 20"))
        XCTAssertEqual(lines[1], "")
        XCTAssertEqual(Array(lines[2...5]), ["1. reel.mov, 500 bytes", "   /root/Users/sam/Movies/reel.mov",
                                            "2. a.zip, 150 bytes", "   /root/Users/sam/Photos/a.zip"])
        // Header, blank, two lines for each of 7 files, and the final newline.
        XCTAssertEqual(lines.count, 2 + 14 + 1)
        XCTAssertFalse(report.copyText(for: .biggestFiles).contains("Library\n"))
        XCTAssertTrue(report.copyText(for: .topLevel).contains("3. Smaller files, 5 bytes\n"))
    }

    func testCopyTextForDuplicatesGrowthAndEmptySections() {
        let set = DuplicateSet(key: "d", fileSize: 50, allocatedEach: 50, paths: ["/a/one.zip", "/b/one.zip", "/c/one.zip"])
        let flag = GrowthFlag(path: "/x/Cache", oldSize: 1_000_000_000, newSize: 3_000_000_000,
                              since: Date(timeIntervalSince1970: 1_796_000_000))
        let report = SpaceReport.make(root: tree(), scannedAt: nil, capacity: nil, duplicates: [set], growth: [flag])
        let dupes = report.copyText(for: .duplicates)
        XCTAssertTrue(dupes.contains("): 100 bytes in extra copies\n\n1. one.zip, 3 copies of 50 bytes each, 100 bytes extra\n   /a/one.zip\n   /b/one.zip\n   /c/one.zip\n"))
        XCTAssertTrue(report.copyText(for: .growth).contains("1. Cache, +2 GB since 20"))
        XCTAssertTrue(report.copyText(for: .growth).hasSuffix("(now 3 GB)\n   /x/Cache\n"))
        let empty = SpaceReport.make(root: tree(), scannedAt: nil, capacity: nil)
        XCTAssertTrue(empty.copyText(for: .duplicates).hasSuffix("\n\nNone found.\n"))
        XCTAssertTrue(empty.copyText(for: .growth).hasSuffix("\n\nNone found.\n"))
    }

    func testFileNameUsesTheDate() {
        let date = Date(timeIntervalSince1970: 1_796_000_000)
        XCTAssertTrue(SpaceReport.fileName(for: date).hasPrefix("Clearance report 20"))
    }
}

final class SpaceReportPrintTests: XCTestCase {
    private func entry(_ n: Int) -> SpaceReport.Entry {
        SpaceReport.Entry(name: "f\(n)", path: "/r/f\(n)", bytes: Int64(100 - n), items: 0, share: 0.1, isFolder: false)
    }

    private func report(files: Int, duplicates: [DuplicateSet] = []) -> SpaceReport {
        SpaceReport(scanRoot: "/r", scannedAt: nil, madeAt: Date(timeIntervalSince1970: 0), scannedTotal: 100,
                    itemCount: 10, capacity: nil, topLevel: [entry(1)], biggestFolders: [],
                    biggestFiles: (0..<files).map(entry), duplicates: duplicates, growth: [], unreadable: 0)
    }

    func testItemsCoverEverySectionInOrder() {
        let dupe = DuplicateSet(key: "k", fileSize: 10, allocatedEach: 10, paths: ["/a", "/b"])
        let items = report(files: 2, duplicates: [dupe]).printItems()
        let titles = items.compactMap { item -> String? in
            if case .section(let title, _) = item { return title }
            return nil
        }
        XCTAssertEqual(titles, ["Top level", "Biggest folders", "Biggest files", "Duplicates", "Growing fast"])
        XCTAssertEqual(items.count, 5 + 1 + 1 + 2 + 1 + 1) // sections, top, "No folders", files, dupe, growth note
        XCTAssertTrue(items.contains(.duplicate(dupe)))
        XCTAssertTrue(items.contains(.entry(rank: 2, entry(1))))
    }

    func testPagesFitAndKeepTitlesWithTheirFirstLine() {
        let items = report(files: 20).printItems()
        let pages = SpaceReport.paginate(items, firstPage: 300, otherPages: 500)
        XCTAssertEqual(pages.flatMap { $0 }, items)
        for (number, page) in pages.enumerated() {
            let used = page.reduce(0) { $0 + $1.height }
            XCTAssertLessThanOrEqual(used, number == 0 ? 300 : 500)
            XCTAssertFalse(page.last?.isSection ?? false, "page \(number + 1) ends on a title")
        }
        XCTAssertGreaterThan(pages.count, 1)
    }

    func testShortReportIsOnePage() {
        let pages = SpaceReport.paginate(report(files: 1).printItems(), firstPage: 2000, otherPages: 2000)
        XCTAssertEqual(pages.count, 1)
    }
}
