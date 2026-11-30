import Foundation

/// The printed report as a list of lines, and how those lines fall onto
/// pages. Heights are in points; the app draws each line at this height.
extension SpaceReport {
    public enum PrintItem: Equatable {
        case section(title: String, note: String)
        case entry(rank: Int, Entry)
        case duplicate(DuplicateSet)
        case growth(GrowthFlag)
        case nothing(String)

        public var height: Double {
            switch self {
            case .section: return 40
            case .entry, .growth: return 27
            // A line for the file, then one small line per copy (up to four).
            case .duplicate(let set): return 22 + 9 * Double(min(set.paths.count, 4))
            case .nothing: return 24
            }
        }

        public var isSection: Bool {
            if case .section = self { return true }
            return false
        }
    }

    /// Every line of the printed report, in order.
    public func printItems() -> [PrintItem] {
        var items: [PrintItem] = []
        func list(_ title: String, _ note: String, _ entries: [Entry], empty: String) {
            items.append(.section(title: title, note: note))
            if entries.isEmpty { items.append(.nothing(empty)); return }
            for (index, entry) in entries.enumerated() { items.append(.entry(rank: index + 1, entry)) }
        }
        list("Top level", "What sits directly inside \(scanRoot)", topLevel, empty: "Nothing here.")
        list("Biggest folders", "At any depth. A folder that only wraps one bigger folder is left out.",
             biggestFolders, empty: "No folders.")
        list("Biggest files", "Single files anywhere in the scan", biggestFiles, empty: "No files.")

        items.append(.section(title: "Duplicates",
                              note: duplicates.isEmpty ? "Files with the same content"
                                  : "\(SizeFormat.string(duplicateWaste)) in extra copies"))
        if duplicates.isEmpty {
            items.append(.nothing("None found yet. Run Find on the Duplicates tab."))
        } else {
            items += duplicates.map(PrintItem.duplicate)
        }

        items.append(.section(title: "Growing fast", note: "Up a gigabyte or more this week"))
        if growth.isEmpty {
            items.append(.nothing("Nothing is ballooning."))
        } else {
            items += growth.map(PrintItem.growth)
        }
        return items
    }

    /// Splits lines onto pages: the first page has less room (it carries
    /// the summary). A section title never ends a page on its own.
    public static func paginate(_ items: [PrintItem], firstPage: Double, otherPages: Double) -> [[PrintItem]] {
        var pages: [[PrintItem]] = [[]]
        var room = firstPage
        var index = 0
        while index < items.count {
            let item = items[index]
            var needed = item.height
            if item.isSection, index + 1 < items.count { needed += items[index + 1].height }
            if needed > room, !pages[pages.count - 1].isEmpty {
                pages.append([])
                room = otherPages
            }
            pages[pages.count - 1].append(item)
            room -= item.height
            index += 1
        }
        return pages
    }
}
