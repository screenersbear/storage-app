import Foundation

/// One section of the report as plain text, for the clipboard: a short
/// header, then each item with its size on one line and its full path under it.
extension SpaceReport {
    public enum Section: String, CaseIterable, Sendable {
        case topLevel = "Top level"
        case biggestFolders = "Biggest folders"
        case biggestFiles = "Biggest files"
        case duplicates = "Duplicates"
        case growth = "Growing fast"
    }

    public func copyText(for section: Section) -> String {
        var header = "\(section.rawValue) in \(scanRoot) (Clearance, \(Self.day(madeAt)))"
        var lines: [String] = []
        func entries(_ list: [Entry]) {
            for (index, entry) in list.enumerated() {
                lines.append("\(index + 1). \(entry.name), \(SizeFormat.string(entry.bytes))")
                lines.append("   \(entry.path)")
            }
        }
        switch section {
        case .topLevel: entries(topLevel)
        case .biggestFolders: entries(biggestFolders)
        case .biggestFiles: entries(biggestFiles)
        case .duplicates:
            if !duplicates.isEmpty { header += ": \(SizeFormat.string(duplicateWaste)) in extra copies" }
            for (index, set) in duplicates.enumerated() {
                let name = ((set.paths.first ?? "") as NSString).lastPathComponent
                lines.append("\(index + 1). \(name), \(set.paths.count) copies of \(SizeFormat.string(set.allocatedEach)) each, \(SizeFormat.string(set.wasted)) extra")
                lines += set.paths.map { "   \($0)" }
            }
        case .growth:
            for (index, flag) in growth.enumerated() {
                let name = (flag.path as NSString).lastPathComponent
                lines.append("\(index + 1). \(name), \(SizeFormat.growth(flag.growth)) since \(Self.day(flag.since)) (now \(SizeFormat.string(flag.newSize)))")
                lines.append("   \(flag.path)")
            }
        }
        if lines.isEmpty { lines = [section == .duplicates || section == .growth ? "None found." : "Nothing here."] }
        return ([header, ""] + lines).joined(separator: "\n") + "\n"
    }

    /// "2026-11-30", in the Mac's own time zone.
    static func day(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
