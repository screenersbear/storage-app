import XCTest
@testable import StorageCore
final class TimesTests: XCTestCase {
    private struct OneByOne: FileSystemReading {
        let disk = POSIXFileSystem()
        func entries(in path: String) throws -> [EntryInfo] { try disk.entriesOneByOne(in: path) }
        func info(at path: String) throws -> EntryInfo { try disk.info(at: path) }
    }
    func testTimes() throws {
        for path in ["/usr", "/System/Library", "/Library/Developer", "/Users/runner", "/Applications"] {
            let o = ScanOptions(root: path); _ = try DiskScanner(options: o).scan()
            var a: [Double] = [], b: [Double] = [], n: Int64 = 0
            for _ in 0..<3 { let r = try DiskScanner(options: o, fileSystem: OneByOne()).scan(); a.append(r.duration); n = r.root.itemCount; b.append(try DiskScanner(options: o).scan().duration) }
            print("TIMES \(path) \(n) items before \(a.sorted()[1]) after \(b.sorted()[1])")
        }
        // Just the reading, no tree: how much each way costs by itself.
        func walk(_ fs: FileSystemReading, _ p: String) -> Int { guard let e = try? fs.entries(in: p) else { return 0 }; return e.reduce(e.count) { $1.type == .directory ? $0 + walk(fs, p + "/" + $1.name) : $0 } }
        for path in ["/Library/Developer", "/System/Library"] {
            var t = Date(); let n = walk(OneByOne(), path); let a = Date().timeIntervalSince(t); t = Date(); _ = walk(POSIXFileSystem(), path); print("READ \(path) \(n) before \(a) after \(Date().timeIntervalSince(t))")
        }
    }
}
