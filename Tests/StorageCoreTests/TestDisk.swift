import Foundation
@testable import StorageCore

/// A real folder tree in a temporary directory, removed after the test.
final class TestDisk {
    let root: String

    init() throws {
        let base = FileManager.default.temporaryDirectory
            .appendingPathComponent("clearance-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        // Resolve symlinks (macOS temp lives behind /var -> /private/var).
        root = base.resolvingSymlinksInPath().path
    }

    deinit { try? FileManager.default.removeItem(atPath: root) }

    func path(_ relative: String) -> String { root + "/" + relative }

    func folder(_ relative: String) throws {
        try FileManager.default.createDirectory(atPath: path(relative), withIntermediateDirectories: true)
    }

    /// Writes a file of `size` bytes, filled with `byte`.
    func file(_ relative: String, size: Int, byte: UInt8 = 0x41) throws {
        let url = URL(fileURLWithPath: path(relative))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try Data(repeating: byte, count: size).write(to: url)
    }

    func file(_ relative: String, bytes: [UInt8]) throws {
        let url = URL(fileURLWithPath: path(relative))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try Data(bytes).write(to: url)
    }

    func remove(_ relative: String) throws {
        try FileManager.default.removeItem(atPath: path(relative))
    }

    func scanner(fileNodeMinimum: Int64 = 1_000) -> DiskScanner {
        DiskScanner(options: ScanOptions(root: root, fileNodeMinimum: fileNodeMinimum))
    }
}

/// An in-memory disk, for exact control over sizes.
struct FakeDisk: FileSystemReading {
    var folders: [String: [EntryInfo]]

    func entries(in path: String) throws -> [EntryInfo] {
        guard let list = folders[path] else { throw FileSystemError.cannotOpen(path: path, code: 13) }
        return list
    }

    func info(at path: String) throws -> EntryInfo {
        if folders[path] != nil {
            return EntryInfo(name: (path as NSString).lastPathComponent, type: .directory,
                             size: 0, allocated: 0, device: 1, inode: 1)
        }
        throw FileSystemError.cannotStat(path: path, code: 2)
    }

    static func dir(_ name: String) -> EntryInfo {
        EntryInfo(name: name, type: .directory, size: 0, allocated: 0, device: 1)
    }

    static func file(_ name: String, _ size: Int64, inode: UInt64 = 0, links: UInt64 = 1,
                     device: UInt64 = 1) -> EntryInfo {
        EntryInfo(name: name, type: .file, size: size, allocated: size, device: device,
                  inode: inode, linkCount: links)
    }
}
