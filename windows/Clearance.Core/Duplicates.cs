using System.Text.RegularExpressions;

namespace Clearance.Core;

/// <summary>Files with the same content, found in more than one place.</summary>
public sealed record DuplicateSet(string Key, long FileSize, long AllocatedEach, List<string> Paths)
{
    /// <summary>Space freed by keeping only one copy.</summary>
    public long Wasted => AllocatedEach * Math.Max(Paths.Count - 1, 0);
}

/// <summary>A file that might have copies somewhere else.</summary>
public sealed record DuplicateCandidate(string Path, long Size, long Allocated);

/// <summary>
/// Finds duplicate files: same size first, then the same first and last
/// bytes, then the same full content.
/// </summary>
public static partial class DuplicateFinder
{
    /// <summary>Every file node of at least minimumSize bytes in a scan tree.</summary>
    public static List<DuplicateCandidate> Candidates(Node root, long minimumSize)
    {
        var result = new List<DuplicateCandidate>();
        root.ForEach(node =>
        {
            if (node.Kind == NodeKind.File && node.Size >= minimumSize && node.Allocated > 0)
                result.Add(new DuplicateCandidate(node.Path, node.Size, node.Allocated));
        });
        return result;
    }

    /// <summary>Groups files that share a size.</summary>
    public static List<List<DuplicateCandidate>> SizeGroups(IEnumerable<DuplicateCandidate> files) =>
        files.Where(f => f.Size > 0)
             .GroupBy(f => f.Size)
             .Select(g => g.GroupBy(f => f.Path, StringComparer.OrdinalIgnoreCase).Select(p => p.First())
                           .OrderBy(f => f.Path, StringComparer.Ordinal).ToList())
             .Where(g => g.Count > 1)
             .ToList();

    /// <summary>Runs the full search. progress gets (groups done, groups total).</summary>
    public static List<DuplicateSet> Find(IEnumerable<DuplicateCandidate> files,
                                          Action<int, int>? progress = null, CancellationToken token = default)
    {
        var groups = SizeGroups(files);
        var sets = new List<DuplicateSet>();
        for (var i = 0; i < groups.Count; i++)
        {
            if (token.IsCancellationRequested) break;
            progress?.Invoke(i, groups.Count);
            foreach (var (_, sampleGroup) in Split(groups[i], f => ContentHash.Sample(f.Path, f.Size)))
            {
                foreach (var (digest, match) in Split(sampleGroup, f => ContentHash.Full(f.Path, token)))
                {
                    var first = match[0];
                    sets.Add(new DuplicateSet(
                        $"{digest.High:x16}{digest.Low:x16}-{first.Size}",
                        first.Size,
                        match.Max(m => m.Allocated),
                        KeeperFirst(match.Select(m => m.Path))));
                }
            }
        }
        progress?.Invoke(groups.Count, groups.Count);
        return Sort(sets);
    }

    /// <summary>Biggest savings first.</summary>
    public static List<DuplicateSet> Sort(IEnumerable<DuplicateSet> sets) =>
        sets.OrderByDescending(s => s.Wasted).ThenBy(s => s.Key, StringComparer.Ordinal).ToList();

    /// <summary>
    /// Orders copies so the one that looks like the original comes first:
    /// names without "copy", "- Copy" or a trailing number, then shorter paths.
    /// </summary>
    public static List<string> KeeperFirst(IEnumerable<string> paths) =>
        paths.OrderBy(p => LooksLikeACopy(p) ? 1 : 0)
             .ThenBy(p => p.Length)
             .ThenBy(p => p, StringComparer.Ordinal)
             .ToList();

    static bool LooksLikeACopy(string path)
    {
        var name = PathText.Stem(path);
        if (name.EndsWith(" copy") || name.Contains(" copy ") || name.EndsWith("- copy")) return true;
        return CopyNumber().IsMatch(name);
    }

    [GeneratedRegex(@"(\(\d+\)| \d{1,2})$")]
    private static partial Regex CopyNumber();

    /// <summary>Splits a group by a fingerprint, keeping only sub-groups of two or more.</summary>
    static IEnumerable<(Digest Key, List<DuplicateCandidate> Files)> Split(List<DuplicateCandidate> group, Func<DuplicateCandidate, Digest?> fingerprint)
    {
        var buckets = new Dictionary<Digest, List<DuplicateCandidate>>();
        foreach (var file in group)
        {
            if (fingerprint(file) is not { } key) continue;
            if (!buckets.TryGetValue(key, out var list)) buckets[key] = list = new();
            list.Add(file);
        }
        return buckets.Where(b => b.Value.Count > 1)
                      .Select(b => (b.Key, b.Value.OrderBy(f => f.Path, StringComparer.Ordinal).ToList()));
    }
}
