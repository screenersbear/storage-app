using System.Globalization;

namespace Clearance.Core;

/// <summary>
/// A snapshot of what's taking up the most space, built from a scan tree and
/// what the app already knows (free space, duplicates, fast growth). The app
/// shows it on the Report tab and exports it as a PDF or CSV.
/// </summary>
public sealed partial class SpaceReport
{
    public sealed record Entry(string Name, string Path, long Bytes, long Items, double Share, bool IsFolder);

    public sealed record Limits(int TopLevel = 12, int Folders = 12, int Files = 20, int Duplicates = 8,
                                int Growth = 8, double WrapperShare = 0.6);

    public string ScanRoot { get; init; } = "";
    public DateTime? ScannedAt { get; init; }
    public DateTime MadeAt { get; init; }
    public long ScannedTotal { get; init; }
    public long ItemCount { get; init; }
    public CapacityStatus? Capacity { get; init; }
    /// <summary>What sits directly inside the scanned folder, biggest first.</summary>
    public List<Entry> TopLevel { get; init; } = new();
    /// <summary>The biggest folders at any depth, skipping ones that only wrap one bigger subfolder.</summary>
    public List<Entry> BiggestFolders { get; init; } = new();
    /// <summary>The biggest single files anywhere.</summary>
    public List<Entry> BiggestFiles { get; init; } = new();
    public List<DuplicateSet> Duplicates { get; init; } = new();
    public List<GrowthFlag> Growth { get; init; } = new();
    public int Unreadable { get; init; }

    public long DuplicateWaste => Duplicates.Sum(d => d.Wasted);

    public static SpaceReport Make(Node root, DateTime? scannedAt, CapacityStatus? capacity,
                                   IEnumerable<DuplicateSet>? duplicates = null, IEnumerable<GrowthFlag>? growth = null,
                                   int unreadable = 0, DateTime? now = null, Limits? limits = null)
    {
        var l = limits ?? new Limits();
        var total = Math.Max(root.Allocated, 0);
        Entry ToEntry(Node n) => new(
            n.Kind == NodeKind.SmallFiles ? "Smaller files" : n.Name, n.Path, n.Allocated,
            n.IsFolder || n.Kind == NodeKind.SmallFiles ? n.ItemCount : 0,
            total > 0 ? (double)n.Allocated / total : 0, n.IsFolder);

        var top = root.ChildrenBySize().Where(n => n.Allocated > 0).Take(l.TopLevel).Select(ToEntry).ToList();
        var folders = new List<Node>();
        var files = new List<Node>();
        var stack = new Stack<Node>(root.Children);
        while (stack.Count > 0)
        {
            var node = stack.Pop();
            if (node.Kind == NodeKind.Folder)
            {
                foreach (var child in node.Children) stack.Push(child);
                if (node.Allocated <= 0) continue;
                var biggestChild = node.Children.Where(c => c.IsFolder).Select(c => c.Allocated).DefaultIfEmpty(0).Max();
                if (biggestChild < node.Allocated * l.WrapperShare) Insert(node, folders, l.Folders);
            }
            else if (node.Kind == NodeKind.File && node.Allocated > 0)
            {
                Insert(node, files, l.Files);
            }
        }
        return new SpaceReport
        {
            ScanRoot = root.Path, ScannedAt = scannedAt, MadeAt = now ?? DateTime.Now,
            ScannedTotal = total, ItemCount = root.ItemCount, Capacity = capacity,
            TopLevel = top, BiggestFolders = folders.Select(ToEntry).ToList(), BiggestFiles = files.Select(ToEntry).ToList(),
            Duplicates = DuplicateFinder.Sort(duplicates ?? Enumerable.Empty<DuplicateSet>()).Take(l.Duplicates).ToList(),
            Growth = (growth ?? Enumerable.Empty<GrowthFlag>()).OrderByDescending(g => g.Growth)
                     .ThenBy(g => g.Path, StringComparer.Ordinal).Take(l.Growth).ToList(),
            Unreadable = unreadable,
        };
    }

    /// <summary>Keeps the list sorted biggest first and no longer than keep.</summary>
    static void Insert(Node node, List<Node> list, int keep)
    {
        if (keep <= 0) return;
        if (list.Count == keep && !Bigger(node, list[^1])) return;
        var index = list.FindIndex(n => Bigger(node, n));
        list.Insert(index < 0 ? list.Count : index, node);
        if (list.Count > keep) list.RemoveAt(list.Count - 1);
    }

    static bool Bigger(Node a, Node b) =>
        a.Allocated != b.Allocated ? a.Allocated > b.Allocated : string.CompareOrdinal(a.Path, b.Path) < 0;

    /// <summary>A file name like "Clearance report 2026-12-17".</summary>
    public static string FileName(DateTime date) => "Clearance report " + Day(date);

    /// <summary>"2026-12-17".</summary>
    public static string Day(DateTime date) => date.ToString("yyyy-MM-dd", CultureInfo.InvariantCulture);
}
