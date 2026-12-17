namespace Clearance.Core;

/// <summary>
/// Decides which paths may never go to the Recycle Bin.
/// Off limits: the scan root and what sits directly in it (C:\Windows,
/// C:\Users, C:\Program Files...), the home folder and every folder above
/// it, the home folder's own known folders (Desktop, Documents, AppData...),
/// and whole system trees like C:\Windows and C:\Program Files. Things inside
/// Downloads or Documents can go; the folders themselves stay.
/// </summary>
public sealed class ProtectionRules
{
    /// <summary>Folders directly in the home folder that Windows and apps expect to stay.</summary>
    public static readonly string[] HomeKnownFolders =
    {
        "AppData", "Desktop", "Documents", "Downloads", "Pictures", "Music", "Videos",
        "OneDrive", "Favorites", "Contacts", "Links", "Saved Games", "Searches", "3D Objects", "Developer",
    };

    readonly string root;
    readonly string home;
    readonly List<string> trees;

    /// <param name="root">The folder or drive that was scanned.</param>
    /// <param name="home">The user's own folder, like C:\Users\him.</param>
    /// <param name="systemTrees">Folders that are off limits with everything inside them.</param>
    public ProtectionRules(string root, string home, IEnumerable<string> systemTrees)
    {
        this.root = PathText.Clean(root);
        this.home = PathText.Clean(home);
        trees = systemTrees.Select(PathText.Clean).ToList();
    }

    /// <summary>The usual system trees for a Windows install on a drive like "C:\".</summary>
    public static List<string> WindowsTrees(string systemDrive, string windowsFolder, string home, string? appFolder)
    {
        var drive = PathText.Clean(systemDrive);
        var list = new List<string>
        {
            windowsFolder,
            PathText.Join(drive, "Program Files"),
            PathText.Join(drive, "Program Files (x86)"),
            PathText.Join(PathText.Join(drive, "ProgramData"), "Microsoft"),
            PathText.Join(drive, "$Recycle.Bin"),
            PathText.Join(drive, "System Volume Information"),
            PathText.Join(drive, "Recovery"),
            PathText.Join(drive, "Boot"),
            PathText.Join(PathText.Join(home, "AppData"), PathText.Join("Local", "Microsoft")),
        };
        if (!string.IsNullOrEmpty(appFolder)) list.Add(appFolder);
        return list;
    }

    public bool IsProtected(string rawPath)
    {
        var path = PathText.Clean(rawPath);
        if (PathText.IsRoot(path)) return true;
        if (PathText.Same(path, root) || PathText.Same(PathText.Parent(path), root)) return true;
        if (PathText.Same(path, home) || PathText.IsInside(home, path)) return true;
        if (PathText.Same(PathText.Parent(path), home) &&
            HomeKnownFolders.Any(n => string.Equals(n, PathText.Name(path), PathText.Compare))) return true;
        var appData = PathText.Join(home, "AppData");
        if (PathText.Same(PathText.Parent(path), appData)) return true;   // Local, Roaming, LocalLow
        return trees.Any(t => PathText.Same(path, t) || PathText.IsInside(path, t) || PathText.IsInside(t, path));
    }
}

/// <summary>What a "Move to Recycle Bin" would do, worked out before anything moves.</summary>
public sealed record TrashPlan(List<string> Paths, long TotalAllocated, long ItemCount, List<string> ProtectedPaths)
{
    public bool IsEmpty => Paths.Count == 0;

    public sealed record Item(string Path, long Allocated, long ItemCount = 1);

    /// <summary>
    /// Builds a plan: drops protected paths, and drops anything already inside
    /// another picked folder so nothing is counted twice.
    /// </summary>
    public static TrashPlan Make(IEnumerable<Item> picked, ProtectionRules rules)
    {
        var unique = new Dictionary<string, Item>(StringComparer.OrdinalIgnoreCase);
        foreach (var item in picked) unique[PathText.Clean(item.Path)] = item with { Path = PathText.Clean(item.Path) };
        var blocked = unique.Keys.Where(rules.IsProtected).OrderBy(p => p, StringComparer.Ordinal).ToList();
        var allowed = unique.Values.Where(i => !rules.IsProtected(i.Path)).ToList();
        var tops = allowed.Where(i => !allowed.Any(o => o != i && PathText.IsInside(i.Path, o.Path)))
                          .OrderBy(i => i.Path, StringComparer.Ordinal).ToList();
        return new TrashPlan(tops.Select(i => i.Path).ToList(), tops.Sum(i => i.Allocated),
                             tops.Sum(i => i.ItemCount), blocked);
    }

    /// <summary>The bin item for a node. The bundle of small files stands for many files, so it can't go.</summary>
    public static Item? ItemFor(Node node) => node.Kind switch
    {
        NodeKind.Folder => new Item(node.Path, node.Allocated, node.ItemCount + 1),
        NodeKind.File => new Item(node.Path, node.Allocated, 1),
        _ => null,
    };
}
