#if canImport(Darwin)
import Darwin

/// Lists a folder together with its files' sizes and dates, many at a time, with macOS's `getattrlistbulk`.
///
/// Asking about each file on its own (`lstat`) was four fifths of a scan's work (the flame graph of 2026-12-26).
/// Plain files and ordinary folders are answered this way. Still asked about one by one: links, anything unusual, a
/// folder that is another disk's front door, and every folder on macOS's own sealed volume, where some are doors to the
/// data volume (/Users, /Library). Those answer differently in bulk.
struct BulkFolderReader {
    /// One name in the folder: something with all the scanner needs, or something still to be asked about.
    /// A folder's own few bytes aren't given (the scanner adds up what's inside it): its size is 0.
    enum Found {
        case known(EntryInfo)
        case askAbout(String)
    }

    private static let bufferSize = 64 * 1024
    private static let plainFile: UInt32 = 1        // VREG in sys/vnode.h
    private static let folderKind: UInt32 = 2       // VDIR
    /// The volume macOS itself is on, which has the doors to the data volume.
    private static let systemVolume: dev_t = {
        var st = stat()
        return lstat("/", &st) == 0 ? st.st_dev : 0
    }()

    private static let commonWanted = bits(ATTR_CMN_NAME) | bits(ATTR_CMN_DEVID) | bits(ATTR_CMN_OBJTYPE)
        | bits(ATTR_CMN_MODTIME) | bits(ATTR_CMN_FILEID)
    private static let fileWanted = bits(ATTR_FILE_LINKCOUNT) | bits(ATTR_FILE_ALLOCSIZE) | bits(ATTR_FILE_DATALENGTH)

    private static let folderWanted = bits(ATTR_DIR_MOUNTSTATUS)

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
        wanted.dirattr = folderWanted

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

        guard !failed, given.commonattr & commonWanted == commonWanted else { return .askAbout(name) }
        let device = next(dev_t.self)
        let kind = next(UInt32.self)
        let modified = next(timespec.self)
        let inode = next(UInt64.self)
        var info = EntryInfo(name: name, type: .file, size: 0, allocated: 0,
                             device: UInt64(truncatingIfNeeded: device), inode: inode,
                             modified: Double(modified.tv_sec) + Double(modified.tv_nsec) / 1e9)
        if kind == plainFile && given.fileattr & fileWanted == fileWanted {
            info.linkCount = UInt64(next(UInt32.self))
            info.allocated = Int64(next(off_t.self))
            info.size = Int64(next(off_t.self))
            return .known(info)
        }
        if kind == folderKind && given.dirattr & folderWanted == folderWanted && device != systemVolume
            && next(UInt32.self) == 0 {
            info.type = .directory
            return .known(info)
        }
        return .askAbout(name)
    }
}
#endif
