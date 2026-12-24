namespace Clearance.Core;

/// <summary>
/// Tells files he keeps (photos, downloads, documents) from files that an app, a tool or a code project loads.
/// Two apps often hold the same library byte for byte. Those aren't spare copies: each app only looks in its own
/// place, so taking one away breaks that app. The duplicate search leaves all of them out, and a copy inside an
/// app never counts as "the copy that stays" either, because the app can drop it at any time.
/// </summary>
public sealed class AppFiles
{
    static HashSet<string> Names(params string[] names) => new(names, StringComparer.OrdinalIgnoreCase);

    /// <summary>Folders at the top of a drive that belong to Windows and its apps from top to bottom.</summary>
    static readonly HashSet<string> TopFolders = Names("Windows", "Windows.old", "Program Files", "Program Files (x86)",
        "ProgramData", "$Recycle.Bin", "System Volume Information", "Recovery", "XboxGames");

    /// <summary>Folders that apps and tools fill and read by name, wherever they sit.</summary>
    static readonly HashSet<string> AppFolders = Names("AppData", "WindowsApps", "steamapps", "node_modules",
        "site-packages", "CacheClip");

    /// <summary>Kinds of file only a program loads, wherever they sit.</summary>
    static readonly HashSet<string> ProgramParts = Names(".dll", ".dylib", ".node", ".pyd", ".so");

    /// <summary>What marks a folder as a code project, a Python setup, or an app that was installed or unpacked there.</summary>
    static readonly string[] Markers = { ".git", "pyvenv.cfg", "unins000.exe", "icudtl.dat", "UnityPlayer.dll" };

    readonly string home;
    readonly Func<string, bool> exists;

    public AppFiles(string home, Func<string, bool>? exists = null)
    {
        this.home = PathText.Clean(home);
        this.exists = exists ?? Path.Exists;
    }

    /// <summary>Only his own files, for the duplicate search to compare.</summary>
    public List<DuplicateCandidate> Own(IEnumerable<DuplicateCandidate> files)
    {
        var known = new Dictionary<string, bool>(StringComparer.OrdinalIgnoreCase);
        return files.Where(f => !BelongsToAnApp(f.Path, known)).ToList();
    }

    /// <summary>Sets with only his own files left in them. A set needs two of those to be worth showing.</summary>
    public List<DuplicateSet> Own(IEnumerable<DuplicateSet> sets)
    {
        var known = new Dictionary<string, bool>(StringComparer.OrdinalIgnoreCase);
        return sets.Select(s => s with { Paths = s.Paths.Where(p => !BelongsToAnApp(p, known)).ToList() })
                   .Where(s => s.Paths.Count > 1).ToList();
    }

    public bool BelongsToAnApp(string path) => BelongsToAnApp(path, new(StringComparer.OrdinalIgnoreCase));

    bool BelongsToAnApp(string path, Dictionary<string, bool> known)
    {
        if (ProgramParts.Contains(Path.GetExtension(PathText.Name(path)))) return true;
        var folder = PathText.Parent(path);
        var parts = folder.Split('\\', '/').Where(p => p.Length > 0 && !p.EndsWith(':')).ToList();
        if (parts.Count > 0 && TopFolders.Contains(parts[0])) return true;
        // Tools also keep their things in folders that start with a dot.
        if (parts.Any(p => p.StartsWith('.') || AppFolders.Contains(p))) return true;
        return HasMarker(folder, known);
    }

    /// <summary>
    /// True when the folder, or one above it, holds a marker. Stops at the home folder and the drive, so a marker
    /// left there doesn't hide everything. known remembers folders already looked at.
    /// </summary>
    bool HasMarker(string folder, Dictionary<string, bool> known)
    {
        if (PathText.IsRoot(folder) || PathText.Same(folder, home) || PathText.IsInside(home, folder)) return false;
        if (PathText.Same(PathText.Parent(folder), folder)) return false;
        if (known.TryGetValue(folder, out var answer)) return answer;
        answer = Markers.Any(m => exists(PathText.Join(folder, m))) || HasMarker(PathText.Parent(folder), known);
        known[folder] = answer;
        return answer;
    }
}
