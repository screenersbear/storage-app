using Clearance.Core;

namespace Clearance.Tests;

static class GrowthExportTests
{
    static Node Tree(long a, long b)
    {
        var root = new Node(@"C:\d", NodeKind.Folder);
        foreach (var (name, size) in new[] { ("a", a), ("b|x", b) })
        {
            var folder = new Node(name, NodeKind.Folder);
            folder.AddChild(new Node("Smaller files", NodeKind.SmallFiles) { Allocated = size, Size = size, ItemCount = 1 });
            folder.RecomputeTotals();
            root.AddChild(folder);
        }
        root.RecomputeTotals();
        return root;
    }

    const long GB = 1_000_000_000;

    [Test] static void ListsFlagsAndEachScan()
    {
        var history = new GrowthHistory();
        var start = new DateTime(2026, 12, 14, 9, 0, 0);
        history.Record(Tree(2 * GB, 10 * GB), start);
        history.Record(Tree(4 * GB, 10 * GB), start.AddDays(1));
        history.Record(Tree(6 * GB, 9 * GB), start.AddDays(2));
        var flags = history.Flags(GrowthRule.Default, start.AddDays(2));
        var text = GrowthExport.Markdown(history, flags, madeAt: start.AddDays(2));
        Check.True(text.Contains("- Scans on record: 3, from 2026-12-14 09:00 to 2026-12-16 09:00"), text);
        Check.True(text.Contains("| a | +4 GB | 2 GB | 6 GB | 2026-12-14 |"), text);
        Check.True(text.Contains("| 2026-12-15 09:00 | 4 GB | 4000000000 |"), "every scan, with exact bytes");
        Check.True(text.Contains(@"`C:\d\b\|x`"), "a pipe in a name is escaped");
    }

    [Test] static void BiggestChangesWorkWithNothingFlagged()
    {
        var history = new GrowthHistory();
        var start = new DateTime(2026, 12, 14, 9, 0, 0);
        history.Record(Tree(50 * GB, 10 * GB), start);
        history.Record(Tree(55 * GB, 9 * GB), start.AddDays(1));
        var text = GrowthExport.Markdown(history, new List<GrowthFlag>(), madeAt: start);
        Check.True(text.Contains("## Growing fast now\n\nNone."), text);
        var changes = GrowthExport.BiggestChanges(history.Snapshots, 10);
        Check.Equal(@"C:\d\a|C:\d|C:\d\b|x", string.Join("|", changes.Select(c => c.Path)));
        Check.True(text.Contains("| -1 GB | 10 GB | 9 GB |"), text);
    }

    [Test] static void EmptyHistorySaysSo()
    {
        var text = GrowthExport.Markdown(new GrowthHistory(), new List<GrowthFlag>());
        Check.True(text.Contains("- Scans on record: 0\n"), text);
        Check.True(text.Contains("Not enough scans yet"), text);
    }
}
