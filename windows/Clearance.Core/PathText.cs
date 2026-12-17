namespace Clearance.Core;

/// <summary>
/// Path helpers that work on Windows paths (C:\Users\him) and on the
/// forward-slash paths the tests use on Linux. Windows compares paths
/// without caring about case, so these do too.
/// </summary>
public static class PathText
{
    static readonly char[] Separators = { '\\', '/' };

    public static StringComparison Compare => StringComparison.OrdinalIgnoreCase;

    public static bool IsSeparator(char c) => c == '\\' || c == '/';

    /// <summary>The separator a path already uses ('\' unless it only has '/').</summary>
    public static char SeparatorOf(string path) =>
        path.Contains('\\') || !path.Contains('/') ? '\\' : '/';

    /// <summary>Drops trailing separators, except on a root like "C:\" or "/".</summary>
    public static string Clean(string path)
    {
        var result = path;
        while (result.Length > 1 && IsSeparator(result[^1]) && !IsRoot(result)) result = result[..^1];
        return result;
    }

    /// <summary>"C:\", "Z:\" or "/".</summary>
    public static bool IsRoot(string path) =>
        path == "/" || path == "\\" ||
        (path.Length == 3 && path[1] == ':' && IsSeparator(path[2])) ||
        (path.Length == 2 && path[1] == ':');

    public static string Join(string folder, string name)
    {
        if (folder.Length > 0 && IsSeparator(folder[^1])) return folder + name;
        return folder + SeparatorOf(folder) + name;
    }

    /// <summary>The last part of a path; a drive root keeps its own name.</summary>
    public static string Name(string path)
    {
        var clean = Clean(path);
        if (IsRoot(clean)) return clean;
        var cut = clean.LastIndexOfAny(Separators);
        return cut < 0 ? clean : clean[(cut + 1)..];
    }

    /// <summary>The folder holding a path. A root's parent is itself.</summary>
    public static string Parent(string path)
    {
        var clean = Clean(path);
        if (IsRoot(clean)) return clean;
        var cut = clean.LastIndexOfAny(Separators);
        if (cut < 0) return clean;
        var parent = clean[..cut];
        if (parent.Length == 0) return clean[..1];          // "/x" -> "/"
        if (parent.Length == 2 && parent[1] == ':') return parent + clean[cut]; // "C:\x" -> "C:\"
        return parent;
    }

    /// <summary>True when the two name the same place.</summary>
    public static bool Same(string a, string b) => string.Equals(Clean(a), Clean(b), Compare);

    /// <summary>True when <paramref name="path"/> sits somewhere below <paramref name="ancestor"/>.</summary>
    public static bool IsInside(string path, string ancestor)
    {
        var a = Clean(ancestor);
        var p = Clean(path);
        if (Same(a, p)) return false;
        var prefix = IsSeparator(a[^1]) ? a : a + SeparatorOf(a);
        return p.StartsWith(prefix, Compare) ||
               p.Replace('/', '\\').StartsWith(prefix.Replace('/', '\\'), Compare);
    }

    /// <summary>The parts below a root, so "C:\a\b" under "C:\" is [a, b].</summary>
    public static string[] PartsBelow(string path, string root)
    {
        var rest = Clean(path)[Clean(root).Length..];
        return rest.Split(Separators, StringSplitOptions.RemoveEmptyEntries);
    }

    /// <summary>The name without its extension, lower case.</summary>
    public static string Stem(string path)
    {
        var name = Name(path);
        var dot = name.LastIndexOf('.');
        return (dot > 0 ? name[..dot] : name).ToLowerInvariant();
    }
}
