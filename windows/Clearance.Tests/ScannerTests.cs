using Clearance.Core;

namespace Clearance.Tests;

static class ScannerTests
{
    [Test] static void ScanAddsUpSizesAndBundlesSmallFiles()
    {
        using var disk = new TestDisk();
        disk.File("Photos/big.raw", 3_000_000);
        disk.File("Photos/a.txt", 100);
        disk.File("Photos/b.txt", 200);
        disk.File("Music/song.mp3", 1_500_000);
        var result = new Scanner(new ScanOptions(disk.Root, ClusterSize: 0)).Scan();
        var root = result.Root;
        Check.Equal(4_500_300L, root.Size, "total size");
        var photos = root.Child("Photos")!;
        Check.Equal(2, photos.Children.Count, "big file plus one bundle");
        Check.Equal(NodeKind.SmallFiles, photos.Children.First(c => c.Kind != NodeKind.File).Kind);
        Check.Equal(3L, photos.ItemCount, "items in Photos");
        Check.Equal(6L, root.ItemCount, "two folders and four files");
        Check.True(root.Find(Path.Combine(disk.Root, "Photos", "big.raw")) != null, "find by path");
        Check.Equal(0, result.UnreadableFolders);
    }

    [Test] static void ClustersRoundUpSizeOnDisk()
    {
        using var disk = new TestDisk();
        disk.File("x.txt", 10);
        var root = new Scanner(new ScanOptions(disk.Root, ClusterSize: 4096)).Scan().Root;
        Check.Equal(10L, root.Size);
        Check.Equal(4096L, root.Allocated);
    }

    [Test] static void ScanStopsWhenCancelled()
    {
        using var disk = new TestDisk();
        disk.File("a/b/c.txt", 10);
        using var stop = new CancellationTokenSource();
        stop.Cancel();
        var result = new Scanner(new ScanOptions(disk.Root)).Scan(null, stop.Token);
        Check.True(result.WasCancelled, "reports the stop");
    }

    [Test] static void ReportPicksBiggestAndSkipsWrappers()
    {
        using var disk = new TestDisk();
        disk.File("Wrapper/Inner/huge.bin", 5_000_000);
        disk.File("Other/mid.bin", 2_000_000);
        var root = new Scanner(new ScanOptions(disk.Root, ClusterSize: 0)).Scan().Root;
        var report = SpaceReport.Make(root, DateTime.Now, null);
        Check.Equal("Wrapper", report.TopLevel[0].Name);
        Check.True(report.BiggestFolders.All(f => f.Name != "Wrapper"), "a wrapper folder is left out");
        Check.Equal("Inner", report.BiggestFolders[0].Name);
        Check.Equal("huge.bin", report.BiggestFiles[0].Name);
    }
}
