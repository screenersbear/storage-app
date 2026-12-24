using Clearance.Core;

namespace Clearance.Tests;

static class DuplicateTests
{
    [Test] static void SameContentIsFoundAndOriginalComesFirst()
    {
        using var disk = new TestDisk();
        var a = disk.File("Shoots/set.zip", 2_000_000, 1);
        var b = disk.File("Downloads/set - Copy.zip", 2_000_000, 1);
        disk.File("Other/same-size-different.zip", 2_000_000, 2);
        var root = new Scanner(new ScanOptions(disk.Root, ClusterSize: 0)).Scan().Root;
        var sets = DuplicateFinder.Find(DuplicateFinder.Candidates(root, 1_000_000));
        Check.Equal(1, sets.Count, "one set");
        Check.Equal(a, sets[0].Paths[0], "the original first");
        Check.Equal(b, sets[0].Paths[1]);
        Check.Equal(2_000_000L, sets[0].Wasted);
    }

    [Test] static void CopyNamesSortAfterOriginals()
    {
        var order = DuplicateFinder.KeeperFirst(new[] { @"C:\a\photo (2).jpg", @"C:\a\photo - Copy.jpg", @"C:\a\b\photo.jpg" });
        Check.Equal(@"C:\a\b\photo.jpg", order[0]);
    }

    [Test] static void StoppedSearchFindsNothingMore()
    {
        using var disk = new TestDisk();
        disk.File("a.bin", 2_000_000);
        disk.File("b.bin", 2_000_000);
        var root = new Scanner(new ScanOptions(disk.Root)).Scan().Root;
        using var stop = new CancellationTokenSource();
        stop.Cancel();
        Check.Equal(0, DuplicateFinder.Find(DuplicateFinder.Candidates(root, 1), null, stop.Token).Count);
    }
}
