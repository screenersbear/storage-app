using System.Diagnostics;

namespace Clearance.Core;

/// <summary>Where a scan starts and how it sizes things.</summary>
public sealed record ScanOptions(
    string Root,
    /// <summary>Files at least this big get their own node; smaller ones are bundled.</summary>
    long FileNodeMinimum = 1_000_000,
    /// <summary>How many folders to read at the same time near the top.</summary>
    int Parallelism = 4,
    /// <summary>The drive's cluster size, to work out size on disk. 0 means "same as size".</summary>
    long ClusterSize = 4096);

/// <summary>Live numbers while a scan runs.</summary>
public sealed record ScanProgress(long Items, long Bytes, string CurrentPath);

/// <summary>What a finished scan hands back.</summary>
public sealed record ScanResult(Node Root, int UnreadableFolders, DateTime FinishedAt, TimeSpan Duration, bool WasCancelled);

/// <summary>
/// Walks a folder tree and builds a Node tree with sizes rolled up.
/// Junctions and folder links are never followed (so nothing counts twice
/// and the scan stays on its drive). Files that live only in the cloud,
/// like OneDrive placeholders, count their size but take no space on disk.
/// </summary>
public sealed class Scanner
{
    // FileAttributes that mark a cloud-only file. RecallOnOpen and
    // RecallOnDataAccess aren't in the .NET enum, so they're spelled out.
    const FileAttributes RecallOnOpen = (FileAttributes)0x40000;
    const FileAttributes RecallOnDataAccess = (FileAttributes)0x400000;

    static readonly EnumerationOptions OneLevel = new()
    {
        IgnoreInaccessible = false,
        AttributesToSkip = 0,
        RecurseSubdirectories = false,
        ReturnSpecialDirectories = false,
    };

    readonly ScanOptions options;
    readonly object gate = new();
    long items, bytes;
    int unreadable;
    long lastReport;
    Action<ScanProgress>? progress;
    CancellationToken token;

    public Scanner(ScanOptions options) { this.options = options; }

    /// <summary>Scans the whole root. Calls progress now and then from any thread.</summary>
    public ScanResult Scan(Action<ScanProgress>? progress = null, CancellationToken token = default)
    {
        var clock = Stopwatch.StartNew();
        this.progress = progress;
        this.token = token;
        items = bytes = 0; unreadable = 0; lastReport = 0;
        var info = new DirectoryInfo(options.Root);
        if (!info.Exists) throw new DirectoryNotFoundException(options.Root);
        var root = new Node(options.Root, NodeKind.Folder) { Modified = info.LastWriteTime };
        Fill(root, options.Root, parallelLevels: 3);
        progress?.Invoke(new ScanProgress(items, bytes, options.Root));
        return new ScanResult(root, unreadable, DateTime.Now, clock.Elapsed, token.IsCancellationRequested);
    }

    /// <summary>Scans one folder from scratch, for refreshing part of a tree.</summary>
    public Node ScanFolder(string path, CancellationToken token = default)
    {
        this.token = token;
        var node = new Node(PathText.Name(path), NodeKind.Folder);
        try { node.Modified = Directory.GetLastWriteTime(path); } catch (IOException) { }
        Fill(node, path, parallelLevels: 1);
        return node;
    }

    /// <summary>Space a file takes on disk, rounded up to whole clusters.</summary>
    public static long OnDisk(long length, FileAttributes attributes, long clusterSize)
    {
        if ((attributes & (FileAttributes.Offline | RecallOnOpen | RecallOnDataAccess)) != 0) return 0;
        if (clusterSize <= 0 || length <= 0) return Math.Max(length, 0);
        return (length + clusterSize - 1) / clusterSize * clusterSize;
    }

    void Fill(Node node, string path, int parallelLevels)
    {
        if (token.IsCancellationRequested) return;
        var children = new List<Node>();
        var folders = new List<(Node Node, string Path)>();
        long smallCount = 0, smallSize = 0, smallAllocated = 0, itemsHere = 0, bytesHere = 0;
        try
        {
            foreach (var entry in new DirectoryInfo(path).EnumerateFileSystemInfos("*", OneLevel))
            {
                var attributes = entry.Attributes;
                if ((attributes & FileAttributes.Directory) != 0)
                {
                    // A junction or folder link points somewhere already counted.
                    if ((attributes & FileAttributes.ReparsePoint) != 0) continue;
                    var folder = new Node(entry.Name, NodeKind.Folder) { Modified = entry.LastWriteTime };
                    children.Add(folder);
                    folders.Add((folder, entry.FullName));
                    continue;
                }
                itemsHere++;
                var length = entry is FileInfo file ? file.Length : 0;
                var allocated = OnDisk(length, attributes, options.ClusterSize);
                bytesHere += allocated;
                if (length >= options.FileNodeMinimum)
                {
                    children.Add(new Node(entry.Name, NodeKind.File)
                    {
                        Size = length, Allocated = allocated, Modified = entry.LastWriteTime,
                    });
                }
                else
                {
                    smallCount++; smallSize += length; smallAllocated += allocated;
                }
            }
        }
        catch (Exception e) when (e is UnauthorizedAccessException or IOException or System.Security.SecurityException)
        {
            node.IsReadable = false;
            Interlocked.Increment(ref unreadable);
        }
        if (smallCount > 0)
        {
            children.Add(new Node("Smaller files", NodeKind.SmallFiles)
            {
                ItemCount = smallCount, Size = smallSize, Allocated = smallAllocated,
            });
        }
        Count(itemsHere + folders.Count, bytesHere, path);

        if (parallelLevels > 0 && folders.Count > 1 && options.Parallelism > 1)
        {
            var settings = new ParallelOptions { MaxDegreeOfParallelism = options.Parallelism };
            Parallel.ForEach(folders, settings, f => Fill(f.Node, f.Path, parallelLevels - 1));
        }
        else
        {
            foreach (var f in folders) Fill(f.Node, f.Path, 0);
        }
        node.SetChildren(children);
        node.RecomputeTotals();
    }

    void Count(long newItems, long newBytes, string path)
    {
        ScanProgress? snapshot = null;
        lock (gate)
        {
            items += newItems;
            bytes += newBytes;
            var now = Environment.TickCount64;
            if (now - lastReport > 150) { lastReport = now; snapshot = new ScanProgress(items, bytes, path); }
        }
        if (snapshot != null) progress?.Invoke(snapshot);
    }
}
