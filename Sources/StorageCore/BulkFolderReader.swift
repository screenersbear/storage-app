#if canImport(Darwin)
import Darwin

/// Lists a folder together with its files' sizes and dates, many at a time, with macOS's `getattrlistbulk`.
///
/// Asking about each file on its own (`lstat`) was four fifths of a scan's work (the flame graph of 2026-12-26).
/// Only plain files are answered this way. Folders, links and anything else are still asked about one by one, since
/// a folder that is another disk's front door answers differently in bulk.
struct BulkFolderReader {
    /// One name in the folder: a plain file with all its details, or something still to be asked about.
    enum Found {
        case file(EntryInfo)
        case askAbout(String)
    }

    private static let bufferSize = 64 * 1024
    private static let plainFile: UInt32 = 1        // VREG in sys/vnode.h

    private static let commonWanted = bits(ATTR_CMN_NAME) | bits(ATTR_CMN_DEVID) | bits(ATTR_CMN_OBJTYPE)
        | bits(ATTR_CMN_MODTIME) | bits(ATTR_CMN_FILEID)
    private static let fileWanted = bits(ATTR_FILE_LINKCOUNT) | bits(ATTR_FILE_ALLOCSIZE) | bits(ATTR_FILE_DATALENGTH)

    private static func bits<T: BinaryInteger>(_ value: T) -> attrgroup_t { attrgroup_t(truncatingIfNeeded: value) }

    /// Everything in `path`, or nil when this disk can't answer in bulk (the caller then asks one by one).
    /// Throws when the folder can't be opened at all.
    static func read(_ path: String) throws -> [Found]? {
        let folder = open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard folder >= 0 else { throw FileSystemError.cannotOpen(path: path, code: errno) }
        defer { close(folder) }

        var wanted = attrlist()
        wanted.bitmapcount = u_short(ATTR_BIT_MAP_COUNT)
        wanted.commonattr = commonWanted | bits(ATTR_CMN_RETURNED_ATTRS) | bits(ATTR_CMN_ERROR)
        wanted.fileattr = fileWanted

        let buffer = UnsafeMutableRawPointer.allocate(byteCount: bufferSize, alignment: 8)
        defer { buffer.deallocate() }
        var found: [Found] = []
        while true {
            let count = getattrlistbulk(folder, &wanted, buffer, bufferSize, 0)
            if count == 0 { return found }
            if count < 0 {
                if errno == EINTR { continue }
                return nil
            }
            var entry = UnsafeRawPointer(buffer)
            for _ in 0..<count {
                if let one = parse(entry) { found.append(one) } else { return nil }
                entry += Int(entry.loadUnaligned(as: UInt32.self))
            }
        }
    }

    /// One entry of the answer: its length, which details follow, then the details in the order of their bits.
    private static func parse(_ entry: UnsafeRawPointer) -> Found? {
        let given = entry.loadUnaligned(fromByteOffset: 4, as: attribute_set_t.self)
        var at = entry + 4 + MemoryLayout<attribute_set_t>.size
        func next<T>(_ type: T.Type) -> T {
            defer { at += MemoryLayout<T>.size }
            return at.loadUnaligned(as: type)
        }
        let failed = given.commonattr & bits(ATTR_CMN_ERROR) != 0 && next(UInt32.self) != 0
        guard given.commonattr & bits(ATTR_CMN_NAME) != 0 else { return nil }
        let nameAt = at
        let reference = next(attrreference_t.self)
        let name = String(cString: (nameAt + Int(reference.attr_dataoffset)).assumingMemoryBound(to: CChar.self))

        guard !failed, given.commonattr & commonWanted == commonWanted, given.fileattr & fileWanted == fileWanted
        else { return .askAbout(name) }
        let device = next(dev_t.self)
        guard next(UInt32.self) == plainFile else { return .askAbout(name) }
        let modified = next(timespec.self)
        let inode = next(UInt64.self)
        let links = next(UInt32.self)
        let allocated = next(off_t.self)
        let size = next(off_t.self)
        return .file(EntryInfo(name: name, type: .file, size: Int64(size), allocated: Int64(allocated),
                               device: UInt64(truncatingIfNeeded: device), inode: inode, linkCount: UInt64(links),
                               modified: Double(modified.tv_sec) + Double(modified.tv_nsec) / 1e9))
    }
}
#endif
