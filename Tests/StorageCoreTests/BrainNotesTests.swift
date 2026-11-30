import XCTest
@testable import StorageCore

/// For the brain: the lines Clearance writes down for shakusky's mother,
/// his switches, and the three checks every add-on passes.
final class BrainNotesTests: XCTestCase {
    private var temp: URL!
    private var connected: URL!
    private let at = Date(timeIntervalSince1970: 1_796_022_909) // 2026-11-29T...Z

    override func setUpWithError() throws {
        temp = FileManager.default.temporaryDirectory.appendingPathComponent("clearance-brain-\(UUID().uuidString)")
        connected = temp.appendingPathComponent("shakusky-brain/connected")
        try FileManager.default.createDirectory(at: connected.deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: temp) }

    private func rows(_ name: String = "actions.jsonl") throws -> [[String: Any]] {
        let text = try String(contentsOf: connected.appendingPathComponent("clearance/\(name)"), encoding: .utf8)
        return try text.split(separator: "\n").map { try XCTUnwrap(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }
    }

    func testShortTrimsCutsAndTurnsAwayOddNames() {
        XCTAssertEqual(BrainLines.short("  Old Projects  "), "Old Projects")
        XCTAssertEqual(BrainLines.short(String(repeating: "a", count: 200))?.count, 80)
        XCTAssertNil(BrainLines.short(""))
        XCTAssertNil(BrainLines.short("   "))
        XCTAssertNil(BrainLines.short("a\u{0007}b"))
    }

    func testALineHasTheSharedShape() throws {
        let row = try XCTUnwrap(BrainLines.line(kind: "reports", action: "pick", item: "PDF", at: at))
        XCTAssertEqual(row["v"] as? Int, 1)
        XCTAssertEqual(row["app"] as? String, "clearance")
        XCTAssertEqual(row["kind"] as? String, "reports")
        XCTAssertEqual(row["action"] as? String, "pick")
        XCTAssertEqual(row["item"] as? String, "PDF")
        XCTAssertNil(row["context"])
        let stamp = try XCTUnwrap(row["at"] as? String)
        XCTAssertNotNil(stamp.range(of: #"^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\dZ$"#, options: .regularExpression))
        XCTAssertNil(BrainLines.line(kind: "notes", action: "add", item: "x"))
        XCTAssertNil(BrainLines.line(kind: "reports", action: "pick", item: " "))
    }

    func testClearingNamesTheThingNeverItsPath() {
        let lines = BrainLines.cleared(paths: ["/Users/him/Private Clients/Old Projects"], bytes: 2_500_000_000, at: at)
        XCTAssertEqual(lines.count, 1)
        XCTAssertEqual(lines[0]["item"] as? String, "Old Projects")
        XCTAssertEqual(lines[0]["action"] as? String, "remove")
        let context = lines[0]["context"] as? [String: Any]
        XCTAssertEqual(context?["freed"] as? String, "2.5 GB")
        XCTAssertEqual(context?["items"] as? Int, 1)
        let text = String(data: try! JSONSerialization.data(withJSONObject: lines), encoding: .utf8)!
        XCTAssertFalse(text.contains("Private Clients"))
    }

    func testClearingWritesAtMostFiveLinesAndNoneForNothing() {
        let many = (1...9).map { "/tmp/thing \($0)" }
        let lines = BrainLines.cleared(paths: many, bytes: 10, at: at)
        XCTAssertEqual(lines.map { $0["item"] as? String }, ["thing 1", "thing 2", "thing 3", "thing 4", "thing 5"])
        XCTAssertEqual((lines[0]["context"] as? [String: Any])?["items"] as? Int, 9)
        XCTAssertTrue(BrainLines.cleared(paths: [], bytes: 0).isEmpty)
    }

    func testDuplicateCopiesAreCountedNeverNamed() {
        let one = BrainLines.copiesCleared(count: 1, bytes: 1_000_000, at: at)
        XCTAssertEqual(one[0]["item"] as? String, "1 copy")
        let three = BrainLines.copiesCleared(count: 3, bytes: 3_000_000_000, at: at)
        XCTAssertEqual(three[0]["item"] as? String, "3 copies")
        XCTAssertEqual(three[0]["kind"] as? String, "duplicates")
        XCTAssertEqual((three[0]["context"] as? [String: Any])?["freed"] as? String, "3 GB")
        XCTAssertEqual((three[0]["context"] as? [String: Any])?["copies"] as? Int, 3)
        XCTAssertTrue(BrainLines.copiesCleared(count: 0, bytes: 0).isEmpty)
    }

    func testAnExportSaysTheFormat() {
        XCTAssertEqual(BrainLines.exported("pdf", at: at)[0]["item"] as? String, "PDF")
        XCTAssertEqual(BrainLines.exported("csv", at: at)[0]["item"] as? String, "CSV")
        XCTAssertTrue(BrainLines.exported("").isEmpty)
    }

    func testAppJSONCarriesHisSwitchesAndReadsThemBack() {
        let app = BrainLines.appJSON(off: ["duplicates"])
        XCTAssertEqual(app["id"] as? String, "clearance")
        XCTAssertEqual(app["popups"] as? String, "none")
        let kinds = app["kinds"] as? [[String: Any]]
        XCTAssertEqual(kinds?.map { $0["id"] as? String }, ["clearing", "duplicates", "reports"])
        XCTAssertEqual(kinds?.map { $0["on"] as? Bool }, [true, false, true])
        XCTAssertEqual(BrainLines.offKinds(from: app), ["duplicates"])
        XCTAssertEqual(BrainLines.offKinds(from: nil), [])
        XCTAssertEqual(BrainLines.offKinds(from: ["kinds": [["id": "other", "on": false], ["id": "reports"]]]), [])
        XCTAssertEqual(BrainLines.words(["action": "remove", "item": "Old Projects"]), "remove Old Projects")
    }

    func testCheckOneEachChoiceLandsAsALine() throws {
        let notes = BrainNotes(connected: connected)
        XCTAssertTrue(notes.present)
        XCTAssertTrue(notes.record(BrainLines.cleared(paths: ["/a/Old Projects"], bytes: 10, at: at)))
        XCTAssertTrue(notes.record(BrainLines.exported("pdf", at: at)))
        XCTAssertEqual(try rows().map { $0["item"] as? String }, ["Old Projects", "PDF"])
        XCTAssertEqual(notes.recent().map(BrainLines.words), ["pick PDF", "remove Old Projects"])
        XCTAssertEqual(notes.recent(1).count, 1)
        let app = try JSONSerialization.jsonObject(with: Data(contentsOf: connected.appendingPathComponent("clearance/app.json")))
        XCTAssertEqual(BrainLines.offKinds(from: app), [])
    }

    func testCheckTwoAKindSwitchedOffStopsAndTheOthersCarryOn() throws {
        let notes = BrainNotes(connected: connected)
        notes.flip("reports", on: false)
        XCTAssertEqual(notes.kinds.map(\.on), [true, true, false])
        notes.record(BrainLines.exported("pdf", at: at))
        notes.record(BrainLines.copiesCleared(count: 2, bytes: 10, at: at))
        XCTAssertEqual(try rows().map { $0["kind"] as? String }, ["duplicates"])
        // Kept for the next run, and it turns back on.
        let next = BrainNotes(connected: connected)
        XCTAssertEqual(next.kinds.map(\.on), [true, true, false])
        next.flip("reports", on: true)
        next.flip("other", on: false)
        XCTAssertEqual(BrainNotes(connected: connected).kinds.map(\.on), [true, true, true])
    }

    func testCheckThreeWithNoBrainNothingIsWritten() {
        let nowhere = temp.appendingPathComponent("nowhere/connected")
        let notes = BrainNotes(connected: nowhere)
        XCTAssertFalse(notes.present)
        XCTAssertTrue(notes.record(BrainLines.exported("pdf", at: at)))
        notes.flip("reports", on: false)
        XCTAssertTrue(notes.recent().isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: temp.appendingPathComponent("nowhere").path))
    }

    func testALineThatCannotBeWrittenIsLeftOut() throws {
        try Data("a file where the folder should be".utf8).write(to: connected)
        let notes = BrainNotes(connected: connected)
        XCTAssertFalse(notes.record(BrainLines.exported("pdf", at: at)))
        XCTAssertTrue(notes.recent().isEmpty)
    }

    func testTheFolderCanBeNamedByTheEnvironment() {
        let notes = BrainNotes(environment: ["BRAIN_CONNECTED_DIR": connected.path])
        notes.record(BrainLines.exported("csv", at: at))
        XCTAssertEqual(notes.recent().map(BrainLines.words), ["pick CSV"])
    }
}
