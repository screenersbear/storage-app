namespace Clearance.Core;

/// <summary>Folder sizes (on disk) at one moment.</summary>
public sealed class SizeSnapshot
{
    public DateTime Date { get; set; }
    /// <summary>How many levels below the scan root were recorded.</summary>
    public int Depth { get; set; }
    /// <summary>Folders smaller than this were left out.</summary>
    public long MinimumSize { get; set; }
    public string Root { get; set; } = "";
    public Dictionary<string, long> Sizes { get; set; } = new(StringComparer.OrdinalIgnoreCase);
}

/// <summary>A folder that has grown fast.</summary>
public sealed record GrowthFlag(string Path, long OldSize, long NewSize, DateTime Since)
{
    public long Growth => NewSize - OldSize;
}

/// <summary>What counts as "growing quickly": 1 GB and 20% in a week, by default.</summary>
public sealed record GrowthRule(TimeSpan Window, long MinimumGrowth = 1_000_000_000, double MinimumRatio = 0.2)
{
    public static GrowthRule Default => new(TimeSpan.FromDays(7));
}

/// <summary>
/// A light record of folder sizes between scans, kept small on purpose:
/// only folders a few levels deep and above a size floor. One history per
/// drive, so C: and Z: never get mixed up.
/// </summary>
public sealed class GrowthHistory
{
    public List<SizeSnapshot> Snapshots { get; set; } = new();
    public int MaximumSnapshots { get; set; } = 60;

    /// <summary>Adds today's sizes. Snapshots under an hour apart replace each other.</summary>
    public void Record(Node root, DateTime date, int depth = 4, long minimumSize = 100_000_000)
    {
        var snapshot = new SizeSnapshot { Date = date, Depth = depth, MinimumSize = minimumSize, Root = root.Path };
        Collect(root, 0, depth, minimumSize, snapshot.Sizes);
        if (Snapshots.Count > 0 && date - Snapshots[^1].Date < TimeSpan.FromHours(1))
            Snapshots[^1] = snapshot;
        else
            Snapshots.Add(snapshot);
        if (Snapshots.Count > MaximumSnapshots) Snapshots.RemoveRange(0, Snapshots.Count - MaximumSnapshots);
    }

    static void Collect(Node node, int level, int depth, long minimumSize, Dictionary<string, long> sizes)
    {
        if (!node.IsFolder || node.Allocated < minimumSize) return;
        sizes[node.Path] = node.Allocated;
        if (level >= depth) return;
        foreach (var child in node.Children)
            if (child.IsFolder) Collect(child, level + 1, depth, minimumSize, sizes);
    }

    /// <summary>
    /// Folders that grew past the rule between the oldest snapshot inside the
    /// window and the latest one. A parent is left out when one of its flagged
    /// folders explains most of its growth.
    /// </summary>
    public List<GrowthFlag> Flags(GrowthRule rule, DateTime now)
    {
        if (Snapshots.Count == 0) return new();
        var latest = Snapshots[^1];
        var start = now - rule.Window;
        var @base = Snapshots.FirstOrDefault(s => s.Date >= start && s.Date < latest.Date);
        if (@base == null) return new();
        var found = new List<GrowthFlag>();
        foreach (var (path, newSize) in latest.Sizes)
        {
            long oldSize;
            if (@base.Sizes.TryGetValue(path, out var recorded)) oldSize = recorded;
            else if (WasCoveredButSmall(path, @base)) oldSize = 0;
            else continue;
            var growth = newSize - oldSize;
            if (growth < rule.MinimumGrowth) continue;
            if (oldSize != 0 && (double)growth / oldSize < rule.MinimumRatio) continue;
            found.Add(new GrowthFlag(path, oldSize, newSize, @base.Date));
        }
        return KeepDeepest(found);
    }

    /// <summary>True when the older snapshot would have held this folder had it been big enough.</summary>
    static bool WasCoveredButSmall(string path, SizeSnapshot snapshot)
    {
        if (!snapshot.Sizes.ContainsKey(PathText.Parent(path))) return false;
        var root = snapshot.Root.Length > 0 ? snapshot.Root : snapshot.Sizes.Keys.MinBy(k => k.Length) ?? path;
        return PathText.PartsBelow(path, root).Length <= snapshot.Depth;
    }

    static List<GrowthFlag> KeepDeepest(List<GrowthFlag> flags)
    {
        var kept = flags.Where(parent =>
        {
            var explained = flags.Where(f => PathText.IsInside(f.Path, parent.Path))
                                 .Select(f => f.Growth).DefaultIfEmpty(0).Max();
            return explained < 0.8 * parent.Growth;
        });
        return kept.OrderByDescending(f => f.Growth).ThenBy(f => f.Path, StringComparer.Ordinal).ToList();
    }
}
