using Clearance.Core;

namespace Clearance.Tests;

static class SmallPartsTests
{
    [Test] static void SizesReadLikeTheMacApp()
    {
        Check.Equal("0 bytes", SizeFormat.Text(0));
        Check.Equal("1 byte", SizeFormat.Text(1));
        Check.Equal("999 bytes", SizeFormat.Text(999));
        Check.Equal("1 KB", SizeFormat.Text(1000));
        Check.Equal("1.5 MB", SizeFormat.Text(1_500_000));
        Check.Equal("12.3 GB", SizeFormat.Text(12_340_000_000));
        Check.Equal("838 MB", SizeFormat.Text(838_000_000));
        Check.Equal("+4.2 GB", SizeFormat.Growth(4_200_000_000));
        Check.Equal("12,345 items", SizeFormat.Items(12345));
        Check.Equal("1 item", SizeFormat.Items(1));
    }

    [Test] static void WindowsPathsJoinAndSplit()
    {
        Check.Equal(@"C:\Users", PathText.Join(@"C:\", "Users"));
        Check.Equal(@"C:\Users\him", PathText.Join(@"C:\Users", "him"));
        Check.Equal(@"C:\", PathText.Parent(@"C:\Users"));
        Check.Equal(@"C:\Users", PathText.Parent(@"C:\Users\him\"));
        Check.Equal("him", PathText.Name(@"C:\Users\him"));
        Check.Equal(@"Z:\", PathText.Name(@"Z:\"));
        Check.True(PathText.IsInside(@"c:\users\him\x", @"C:\Users\Him"), "case is ignored");
        Check.True(!PathText.IsInside(@"C:\Users2", @"C:\Users"), "a longer name isn't inside");
        Check.True(PathText.IsInside(@"C:\Windows", @"C:\"), "everything is inside the drive");
        Check.Equal("b", PathText.PartsBelow(@"C:\a\b", @"C:\a")[0]);
    }

    [Test] static void CapacityWarnsWhenLow()
    {
        Check.Equal(CapacityLevel.Fine, CapacityStatus.Evaluate(1_000_000_000_000, 400_000_000_000).Level);
        Check.Equal(CapacityLevel.Low, CapacityStatus.Evaluate(1_000_000_000_000, 100_000_000_000).Level);
        Check.Equal(CapacityLevel.Low, CapacityStatus.Evaluate(100_000_000_000, 20_000_000_000).Level);
        Check.Equal(CapacityLevel.Critical, CapacityStatus.Evaluate(1_000_000_000_000, 9_000_000_000).Level);
        Check.Equal("84 GB free of 1 TB", CapacityStatus.Evaluate(1_000_000_000_000, 84_000_000_000).Summary);
    }

    [Test] static void AlertsStayQuietForThreeDays()
    {
        var memory = new AlertMemory();
        var now = new DateTime(2026, 12, 17, 9, 0, 0);
        Check.True(memory.ShouldSend("a", now), "first time sends");
        Check.True(!memory.ShouldSend("a", now.AddDays(1)), "second time is quiet");
        Check.True(memory.ShouldSend("a", now.AddDays(3.1)), "after three days it sends again");
    }

    [Test] static void CloudOnlyFilesTakeNoSpace()
    {
        Check.Equal(4096L, Scanner.OnDisk(10, FileAttributes.Normal, 4096));
        Check.Equal(8192L, Scanner.OnDisk(4097, FileAttributes.Archive, 4096));
        Check.Equal(0L, Scanner.OnDisk(5_000_000, (FileAttributes)0x400000, 4096));
        Check.Equal(0L, Scanner.OnDisk(5_000_000, FileAttributes.Offline, 4096));
        Check.Equal(123L, Scanner.OnDisk(123, FileAttributes.Normal, 0));
    }

    [Test] static void StoreSurvivesAMissingOrBrokenFile()
    {
        using var disk = new TestDisk();
        var store = new Store(disk.Root);
        Check.Equal(0, store.Load<AlertMemory>("alerts.json").Sent.Count);
        File.WriteAllText(store.PathFor("alerts.json"), "{not json");
        Check.Equal(0, store.Load<AlertMemory>("alerts.json").Sent.Count);
        var memory = new AlertMemory();
        memory.ShouldSend("x", DateTime.Now);
        store.Save("alerts.json", memory);
        Check.Equal(1, store.Load<AlertMemory>("alerts.json").Sent.Count);
        Check.Equal("Z", Store.KeyFor(@"Z:\"));
    }
}

static class TreeCacheTests
{
    [Test] static void SavedScanComesBackTheSame()
    {
        using var disk = new TestDisk();
        disk.File("a/b.bin", 2_000_000);
        disk.File("a/c.txt", 10);
        var root = new Scanner(new ScanOptions(disk.Root)).Scan().Root;
        var file = Path.Combine(disk.Root, "cache", "tree.bin");
        var when = new DateTime(2026, 12, 17, 10, 0, 0);
        TreeCache.Write(file, root, when, 2);
        var saved = TreeCache.Read(file)!;
        Check.Equal(when, saved.ScannedAt);
        Check.Equal(2, saved.Unreadable);
        Check.Equal(root.Allocated, saved.Root.Allocated);
        Check.Equal(root.ItemCount, saved.Root.ItemCount);
        Check.Equal("b.bin", saved.Root.Child("a")!.ChildrenBySize()[0].Name);
        File.WriteAllText(file, "junk");
        Check.True(TreeCache.Read(file) == null, "a broken cache is ignored");
    }
}
