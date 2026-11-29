import XCTest
@testable import StorageCore

final class SmallPartsTests: XCTestCase {
    func testSizeFormatMatchesFinderStyle() {
        XCTAssertEqual(SizeFormat.string(0), "0 bytes")
        XCTAssertEqual(SizeFormat.string(999), "999 bytes")
        XCTAssertEqual(SizeFormat.string(1_000), "1 KB")
        XCTAssertEqual(SizeFormat.string(12_345), "12 KB")
        XCTAssertEqual(SizeFormat.string(1_234_567), "1.23 MB")
        XCTAssertEqual(SizeFormat.string(12_345_678), "12.3 MB")
        XCTAssertEqual(SizeFormat.string(123_456_789), "123 MB")
        XCTAssertEqual(SizeFormat.string(1_000_000_000), "1 GB")
        XCTAssertEqual(SizeFormat.string(2_500_000_000_000), "2.5 TB")
        XCTAssertEqual(SizeFormat.items(12_345), "12,345 items")
        XCTAssertEqual(SizeFormat.items(1), "1 item")
        XCTAssertEqual(SizeFormat.growth(4_000_000_000), "+4 GB")
    }

    func testCapacityLevels() {
        let tb: Int64 = 1_000_000_000_000
        XCTAssertEqual(CapacityStatus.evaluate(total: tb, free: 400_000_000_000).level, .fine)
        XCTAssertEqual(CapacityStatus.evaluate(total: tb, free: 100_000_000_000).level, .low)
        XCTAssertEqual(CapacityStatus.evaluate(total: tb, free: 40_000_000_000).level, .critical)
        XCTAssertEqual(CapacityStatus.evaluate(total: 256_000_000_000, free: 25_000_000_000).level, .low)
        XCTAssertEqual(CapacityStatus.evaluate(total: tb, free: 400_000_000_000).summary, "400 GB free of 1 TB")
    }

    func testAlertMemoryWaitsBeforeRepeating() {
        var memory = AlertMemory()
        let now = Date(timeIntervalSince1970: 1_000_000)
        XCTAssertTrue(memory.shouldSend("x", now: now))
        XCTAssertFalse(memory.shouldSend("x", now: now.addingTimeInterval(3600)))
        XCTAssertTrue(memory.shouldSend("x", now: now.addingTimeInterval(4 * 86_400)))
        XCTAssertTrue(memory.shouldSend("y", now: now))
    }

    func testProtectionRules() {
        let rules = ProtectionRules(root: "/", home: "/Users/sam")
        XCTAssertTrue(rules.isProtected("/"))
        XCTAssertTrue(rules.isProtected("/Applications"))
        XCTAssertTrue(rules.isProtected("/Users"))
        XCTAssertTrue(rules.isProtected("/Users/sam"))
        XCTAssertTrue(rules.isProtected("/Users/sam/Library"))
        XCTAssertTrue(rules.isProtected("/System/Library/Fonts"))
        XCTAssertTrue(rules.isProtected("/usr/bin"))
        XCTAssertFalse(rules.isProtected("/usr/local/Cellar"))
        XCTAssertFalse(rules.isProtected("/Users/sam/Downloads"))
        XCTAssertFalse(rules.isProtected("/Users/sam/Library/Caches/Big"))
        XCTAssertFalse(rules.isProtected("/Applications/Old.app"))
        XCTAssertFalse(rules.isProtected("/Users/other"), "another account's folder isn't the root's direct child")
    }

    func testTrashPlanDropsNestedAndProtected() {
        let rules = ProtectionRules(root: "/", home: "/Users/sam")
        let plan = TrashPlan.make([
            .init(path: "/Users/sam/Movies/Old", allocated: 5_000, itemCount: 10),
            .init(path: "/Users/sam/Movies/Old/clip.mov", allocated: 1_000),
            .init(path: "/Users/sam/Downloads/a.zip", allocated: 2_000),
            .init(path: "/Users/sam", allocated: 99_000),
            .init(path: "/System/Library", allocated: 9_000),
        ], rules: rules)
        XCTAssertEqual(plan.paths, ["/Users/sam/Downloads/a.zip", "/Users/sam/Movies/Old"])
        XCTAssertEqual(plan.totalAllocated, 7_000)
        XCTAssertEqual(plan.itemCount, 11)
        XCTAssertEqual(plan.protectedPaths, ["/System/Library", "/Users/sam"])
    }

    func testSmallFilesBundleCannotBeTrashed() {
        let bundle = Node(name: "Smaller files", kind: .smallFiles)
        XCTAssertNil(TrashPlan.item(for: bundle))
    }

    func testNodePathsAndFind() {
        let root = Node(name: "/", kind: .folder)
        let users = Node(name: "Users", kind: .folder)
        let sam = Node(name: "sam", kind: .folder)
        users.setChildren([sam])
        root.setChildren([users])
        XCTAssertEqual(sam.path, "/Users/sam")
        XCTAssertEqual(sam.depth, 2)
        XCTAssertTrue(root.find(path: "/Users/sam") === sam)
        XCTAssertTrue(root.deepestExisting(path: "/Users/sam/Nope/Deeper") === sam)
        XCTAssertNil(root.find(path: "/Nope"))
    }
}
