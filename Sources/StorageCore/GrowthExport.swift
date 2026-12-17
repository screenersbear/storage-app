import Foundation

/// The Growing tab as a Markdown file to hand to Claude (or anyone): what
/// the rule is, the folders it flagged, each flagged folder's size at every
/// check, and the biggest changes across the whole record, so there is
/// something to read even when nothing is flagged this week.
public enum GrowthExport {
    /// "clearance-growth-2026-12-17".
    public static func fileName(for date: Date) -> String {
        "clearance-growth-" + SpaceReport.day(date)
    }

    public static func markdown(history: GrowthHistory, flags: [GrowthFlag],
                                rule: GrowthRule = GrowthRule(), madeAt: Date = Date(),
                                biggestChanges limit: Int = 25) -> String {
        let snapshots = history.snapshots
        var out: [String] = []
        out.append("# Folder growth on this Mac (Clearance, \(SpaceReport.day(madeAt)))")
        out.append("")
        out.append("Clearance notes folder sizes (space used on disk) each time it checks the startup disk. "
                   + "It keeps folders up to \(snapshots.last?.depth ?? 4) levels deep that are at least "
                   + "\(SizeFormat.string(snapshots.last?.minimumSize ?? 100_000_000)), and up to "
                   + "\(history.maximumSnapshots) checks. Sizes use 1 GB = 1,000,000,000 bytes.")
        out.append("")
        out.append("- Checks on record: \(snapshots.count)"
                   + (snapshots.isEmpty ? "" : ", from \(stamp(snapshots[0].date)) to \(stamp(snapshots[snapshots.count - 1].date))"))
        out.append("- Flagged when a folder grows by at least \(SizeFormat.string(rule.minimumGrowth)) "
                   + "and \(Int((rule.minimumRatio * 100).rounded()))% of its size within "
                   + "\(Int((rule.window / 86_400).rounded())) days")
        out.append("")

        out.append("## Growing fast now")
        out.append("")
        if flags.isEmpty {
            out.append("None.")
        } else {
            out.append("| Folder | Growth | From | To | Since | Path |")
            out.append("|---|---|---|---|---|---|")
            for flag in flags {
                out.append("| \(cell(name(flag.path))) | \(SizeFormat.growth(flag.growth)) | \(SizeFormat.string(flag.oldSize)) "
                           + "| \(SizeFormat.string(flag.newSize)) | \(SpaceReport.day(flag.since)) | `\(cell(flag.path))` |")
            }
        }
        out.append("")

        if !flags.isEmpty && !snapshots.isEmpty {
            out.append("## Size at each check, for the flagged folders")
            out.append("")
            for flag in flags {
                out.append("### \(name(flag.path))")
                out.append("")
                out.append("`\(flag.path)`")
                out.append("")
                out.append("| Checked | Size | Bytes |")
                out.append("|---|---|---|")
                for snapshot in snapshots {
                    if let size = snapshot.sizes[flag.path] {
                        out.append("| \(stamp(snapshot.date)) | \(SizeFormat.string(size)) | \(size) |")
                    } else {
                        out.append("| \(stamp(snapshot.date)) | under the floor or not recorded | |")
                    }
                }
                out.append("")
            }
        }

        out.append("## Biggest changes over the whole record")
        out.append("")
        let changes = biggestChanges(snapshots, limit: limit)
        if changes.isEmpty {
            out.append(snapshots.count < 2 ? "Not enough checks yet: it takes two." : "No folder changed size.")
        } else {
            out.append("From the first check to the latest. Folders that appeared count from zero; folders that went away (or fell under the floor) count to zero.")
            out.append("")
            out.append("| Change | First | Latest | Path |")
            out.append("|---|---|---|---|")
            for change in changes {
                out.append("| \(SizeFormat.growth(change.new - change.old)) | \(SizeFormat.string(change.old)) "
                           + "| \(SizeFormat.string(change.new)) | `\(cell(change.path))` |")
            }
        }
        out.append("")
        return out.joined(separator: "\n")
    }

    struct Change: Equatable {
        var path: String
        var old: Int64
        var new: Int64
    }

    /// First snapshot against the latest, largest change either way first.
    static func biggestChanges(_ snapshots: [SizeSnapshot], limit: Int) -> [Change] {
        guard snapshots.count >= 2, let first = snapshots.first, let last = snapshots.last else { return [] }
        let paths = Set(first.sizes.keys).union(last.sizes.keys)
        let changes = paths.map { Change(path: $0, old: first.sizes[$0] ?? 0, new: last.sizes[$0] ?? 0) }
            .filter { $0.old != $0.new }
        return changes.sorted {
            let a = abs($0.new - $0.old), b = abs($1.new - $1.old)
            return a != b ? a > b : $0.path < $1.path
        }.prefix(limit).map { $0 }
    }

    private static func name(_ path: String) -> String {
        let last = (path as NSString).lastPathComponent
        return last.isEmpty ? path : last
    }

    /// A pipe would break the table row.
    private static func cell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
    }

    /// "2026-12-17 14:05", in the Mac's own time zone.
    static func stamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
