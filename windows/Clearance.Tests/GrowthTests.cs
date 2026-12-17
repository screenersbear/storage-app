using Clearance.Core;

namespace Clearance.Tests;

static class GrowthTests
{
    static Node Tree(long downloads, long photos)
    {
        var root = new Node(@"C:\", NodeKind.Folder);
        var users = new Node("Users", NodeKind.Folder);
        root.AddChild(users);
        foreach (var (name, size) in new[] { ("Downloads", downloads), ("Photos", photos) })
        {
            var folder = new Node(name, NodeKind.Folder);
            folder.AddChild(new Node("Smaller files", NodeKind.SmallFiles) { Allocated = size, Size = size, ItemCount = 1 });
            folder.RecomputeTotals();
            users.AddChild(folder);
        }
        users.RecomputeTotals();
        root.RecomputeTotals();
        return root;
    }

    [Test] static void FastGrowthIsFlaggedAtTheDeepestFolder()
    {
        var history = new GrowthHistory();
        var monday = new DateTime(2026, 12, 14, 9, 0, 0);
        history.Record(Tree(2_000_000_000, 5_000_000_000), monday);
        history.Record(Tree(6_000_000_000, 5_100_000_000), monday.AddDays(3));
        var flags = history.Flags(GrowthRule.Default, monday.AddDays(3));
        Check.Equal(1, flags.Count, "only Downloads");
        Check.Equal(@"C:\Users\Downloads", flags[0].Path);
        Check.Equal(4_000_000_000L, flags[0].Growth);
    }

    [Test] static void ARescanWithinTheHourReplacesTheLast()
    {
        var history = new GrowthHistory();
        var now = new DateTime(2026, 12, 17, 9, 0, 0);
        history.Record(Tree(1, 1), now);
        history.Record(Tree(1, 1), now.AddMinutes(20));
        Check.Equal(1, history.Snapshots.Count);
    }

    [Test] static void ANewFolderCountsFromNothing()
    {
        var history = new GrowthHistory();
        var day = new DateTime(2026, 12, 10);
        var before = Tree(2_000_000_000, 0);
        history.Record(before, day);
        history.Record(Tree(2_000_000_000, 3_000_000_000), day.AddDays(2));
        var flags = history.Flags(GrowthRule.Default, day.AddDays(2));
        Check.True(flags.Any(f => f.Path.EndsWith("Photos") && f.OldSize == 0), "Photos grew from nothing");
    }
}
