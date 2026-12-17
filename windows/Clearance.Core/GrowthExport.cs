using System.Globalization;
using System.Text;

namespace Clearance.Core;

/// <summary>
/// The Growing tab as a Markdown file to hand to Claude (or anyone): the rule,
/// the folders it flagged, each flagged folder's size at every scan, and the
/// biggest changes across the whole record, so there is something to read
/// even when nothing is flagged this week. Same layout as the Mac app's.
/// </summary>
public static class GrowthExport
{
    public static string FileName(DateTime date) => "clearance-growth-" + SpaceReport.Day(date);

    public sealed record Change(string Path, long Old, long New);

    public static string Markdown(GrowthHistory history, IReadOnlyList<GrowthFlag> flags, GrowthRule? rule = null,
                                  DateTime? madeAt = null, int limit = 25)
    {
        rule ??= GrowthRule.Default;
        var snaps = history.Snapshots;
        var last = snaps.Count > 0 ? snaps[^1] : null;
        var o = new StringBuilder();
        void L(string line = "") => o.Append(line).Append('\n');
        L($"# Folder growth on this PC (Clearance, {SpaceReport.Day(madeAt ?? DateTime.Now)})");
        L();
        L($"Clearance notes folder sizes (space used on disk) each time it scans. It keeps folders up to {last?.Depth ?? 4} levels deep "
          + $"that are at least {SizeFormat.Text(last?.MinimumSize ?? 100_000_000)}, and up to {history.MaximumSnapshots} scans. "
          + "Sizes use 1 GB = 1,000,000,000 bytes.");
        L();
        L($"- Scans on record: {snaps.Count}" + (snaps.Count == 0 ? "" : $", from {Stamp(snaps[0].Date)} to {Stamp(snaps[^1].Date)}"));
        L($"- Flagged when a folder grows by at least {SizeFormat.Text(rule.MinimumGrowth)} and "
          + $"{Math.Round(rule.MinimumRatio * 100)}% of its size within {Math.Round(rule.Window.TotalDays)} days");
        L();
        L("## Growing fast now");
        L();
        if (flags.Count == 0) L("None.");
        else
        {
            L("| Folder | Growth | From | To | Since | Path |");
            L("|---|---|---|---|---|---|");
            foreach (var f in flags)
                L($"| {Cell(PathText.Name(f.Path))} | {SizeFormat.Growth(f.Growth)} | {SizeFormat.Text(f.OldSize)} | {SizeFormat.Text(f.NewSize)} | {SpaceReport.Day(f.Since)} | `{Cell(f.Path)}` |");
        }
        L();
        if (flags.Count > 0 && snaps.Count > 0)
        {
            L("## Size at each scan, for the flagged folders");
            L();
            foreach (var f in flags)
            {
                L($"### {PathText.Name(f.Path)}");
                L();
                L($"`{f.Path}`");
                L();
                L("| Scanned | Size | Bytes |");
                L("|---|---|---|");
                foreach (var s in snaps)
                    L(s.Sizes.TryGetValue(f.Path, out var size)
                        ? $"| {Stamp(s.Date)} | {SizeFormat.Text(size)} | {size} |"
                        : $"| {Stamp(s.Date)} | under the floor or not recorded | |");
                L();
            }
        }
        L("## Biggest changes over the whole record");
        L();
        var changes = BiggestChanges(snaps, limit);
        if (changes.Count == 0) L(snaps.Count < 2 ? "Not enough scans yet: it takes two." : "No folder changed size.");
        else
        {
            L("From the first scan to the latest. Folders that appeared count from zero; folders that went away (or fell under the floor) count to zero.");
            L();
            L("| Change | First | Latest | Path |");
            L("|---|---|---|---|");
            foreach (var c in changes)
                L($"| {SizeFormat.Growth(c.New - c.Old)} | {SizeFormat.Text(c.Old)} | {SizeFormat.Text(c.New)} | `{Cell(c.Path)}` |");
        }
        L();
        return o.ToString();
    }

    /// <summary>First scan against the latest, largest change either way first.</summary>
    public static List<Change> BiggestChanges(IReadOnlyList<SizeSnapshot> snaps, int limit)
    {
        if (snaps.Count < 2) return new();
        var first = snaps[0]; var last = snaps[^1];
        return first.Sizes.Keys.Union(last.Sizes.Keys, StringComparer.OrdinalIgnoreCase)
            .Select(p => new Change(p, first.Sizes.GetValueOrDefault(p), last.Sizes.GetValueOrDefault(p)))
            .Where(c => c.Old != c.New)
            .OrderByDescending(c => Math.Abs(c.New - c.Old)).ThenBy(c => c.Path, StringComparer.Ordinal)
            .Take(limit).ToList();
    }

    /// <summary>A pipe would break the table row.</summary>
    static string Cell(string text) => text.Replace("|", "\\|");

    public static string Stamp(DateTime date) => date.ToString("yyyy-MM-dd HH:mm", CultureInfo.InvariantCulture);
}
