import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// What the scanner learns about one entry from `lstat`.
public struct EntryInfo: Sendable, Equatable {
    public enum EntryType: Sendable { case directory, file, symlink, other }

    public var name: String
    public var type: EntryType
    public var size: Int64
    public var allocated: Int64
    public var device: UInt64
    public var inode: UInt64
    public var linkCount: UInt64
    public var modified: Double

    public init(name: String, type: EntryType, size: Int64, allocated: Int64,
                device: UInt64 = 0, inode: UInt64 = 0, linkCount: UInt64 = 1,
                modified: Double = 0) {
        self.name = name
        self.type = type
        self.size = size
        self.allocated = allocated
        self.device = device
        self.inode = inode
        self.linkCount = linkCount
        self.modified = modified
    }
}

public enum FileSystemError: Error, Equatable {
    case cannotOpen(path: String, code: Int32)
    case cannotStat(path: String, code: Int32)
}

/// The scanner reads the disk through this, so tests can hand it a fake disk.
public protocol FileSystemReading: Sendable {
    /// Everything directly inside a folder (not following symlinks). A folder's own size may be left at 0.
    func entries(in path: String) throws -> [EntryInfo]
    /// Details about one path (not following symlinks).
    func info(at path: String) throws -> EntryInfo
}

/// Reads the real disk and never follows symlinks, so nothing is counted twice
/// through a link. On the Mac a folder's files are read many at a time
/// (BulkFolderReader.swift); elsewhere, or on a disk that can't do that, one by
/// one with `opendir`, `readdir` and `lstat`.
public struct POSIXFileSystem: FileSystemReading {
    public init() {}

    public func info(at path: String) throws -> EntryInfo {
        var st = stat()
        guard lstat(path, &st) == 0 else {
            throw FileSystemError.cannotStat(path: path, code: errno)
        }
        let name = path == "/" ? "/" : (path as NSString).lastPathComponent
        return Self.entry(name: name, st: st)
    }

    public func entries(in path: String) throws -> [EntryInfo] {
        #if canImport(Darwin)
        if let found = try BulkFolderReader.read(path) {
            let base = path.hasSuffix("/") ? path : path + "/"
            return found.compactMap { one in
                switch one {
                case .known(let info): return info
                case .askAbout(let name):
                    var st = stat()
                    return lstat(base + name, &st) == 0 ? Self.entry(name: name, st: st) : nil
                }
            }
        }
        #endif
        return try entriesOneByOne(in: path)
    }

    /// The same list, asking about every entry on its own.
    func entriesOneByOne(in path: String) throws -> [EntryInfo] {
        guard let dir = opendir(path) else {
            throw FileSystemError.cannotOpen(path: path, code: errno)
        }
        defer { closedir(dir) }
        var result: [EntryInfo] = []
        let base = path.hasSuffix("/") ? path : path + "/"
        while let raw = readdir(dir) {
            let name = Self.name(of: raw)
            if name == "." || name == ".." { continue }
            var st = stat()
            guard lstat(base + name, &st) == 0 else { continue }
            result.append(Self.entry(name: name, st: st))
        }
        return result
    }

    private static func name(of raw: UnsafeMutablePointer<dirent>) -> String {
        withUnsafePointer(to: &raw.pointee.d_name) { pointer in
            pointer.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: raw.pointee.d_name)) {
                String(cString: $0)
            }
        }
    }

    private static func entry(name: String, st: stat) -> EntryInfo {
        let format = st.st_mode & S_IFMT
        let type: EntryInfo.EntryType
        switch format {
        case S_IFDIR: type = .directory
        case S_IFREG: type = .file
        case S_IFLNK: type = .symlink
        default: type = .other
        }
        #if canImport(Darwin)
        let modified = Double(st.st_mtimespec.tv_sec) + Double(st.st_mtimespec.tv_nsec) / 1e9
        #else
        let modified = Double(st.st_mtim.tv_sec) + Double(st.st_mtim.tv_nsec) / 1e9
        #endif
        return EntryInfo(
            name: name,
            type: type,
            size: Int64(st.st_size),
            allocated: Int64(st.st_blocks) * 512,
            device: UInt64(truncatingIfNeeded: st.st_dev),
            inode: UInt64(truncatingIfNeeded: st.st_ino),
            linkCount: UInt64(truncatingIfNeeded: st.st_nlink),
            modified: modified
        )
    }
}
