using System.Windows.Threading;

namespace Clearance.App;

/// <summary>
/// The quiet checks: free space on every drive, folders that grew fast, and
/// new duplicate copies. They run every few hours while Clearance sits in the
/// tray, at low priority, and tell you through a notification, at most once
/// every few days for the same thing.
/// </summary>
sealed partial class Model
{
    GrowthHistory history = new();
    AlertMemory alerts = new();
    DispatcherTimer? checkTimer, spaceTimer;

    public List<GrowthFlag> Growth { get; private set; } = new();
    public IReadOnlyList<SizeSnapshot> Snapshots => history.Snapshots;

    public void StartChecks()
    {
        checkTimer = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromHours(Math.Max(Settings.CheckEveryHours, 1)) };
        checkTimer.Tick += (_, _) => RunCheck();
        checkTimer.Start();
        // Free space changes all the time and is cheap to read, so it's looked at more often.
        spaceTimer = new DispatcherTimer(DispatcherPriority.Background) { Interval = TimeSpan.FromMinutes(20) };
        spaceTimer.Tick += (_, _) => CheckSpace();
        spaceTimer.Start();
        CheckSpace();
    }

    /// <summary>A quiet rescan of the current folder; the growth and duplicate checks follow it.</summary>
    public void RunCheck(bool announce = false)
    {
        if (Phase != Phase.Ready || Root == null)
        {
            if (announce) Flash("Scan something first", problem: true);
            return;
        }
        if (announce) Flash("Checking for changes");
        Scan(quiet: true);
    }

    /// <summary>Runs after every finished scan.</summary>
    void CheckAfterScan()
    {
        var now = DateTime.Now;
        foreach (var flag in Growth.Take(3))
        {
            if (!alerts.ShouldSend(AlertMemory.GrowthKey(flag), now)) continue;
            SendAlert($"{PathText.Name(flag.Path)} grew {SizeFormat.Growth(flag.Growth)}",
                      $"It's {SizeFormat.Text(flag.NewSize)} now. Open Clearance to see what's in it.");
        }
        CheckSpace();
        if (LastDuplicateRun is not { } ran || now - ran > TimeSpan.FromDays(1)) FindDuplicates(quiet: true);
        alerts.Prune(now);
        store.Save("alerts.json", alerts);
    }

    /// <summary>Low space on any drive, the mapped NAS drive included.</summary>
    void CheckSpace()
    {
        DriveList = Drives.List();
        if (Root != null) Drive = Drives.For(Root);
        var now = DateTime.Now;
        foreach (var drive in DriveList)
        {
            var status = drive.Status;
            if (status.Level == CapacityLevel.Fine) continue;
            if (!alerts.ShouldSend(AlertMemory.CapacityKey(drive.Letter, status.Level), now)) continue;
            var title = status.Level == CapacityLevel.Critical ? $"{drive.Letter} is almost full" : $"{drive.Letter} is getting low on space";
            SendAlert(title, $"{SizeFormat.Text(drive.Free)} free of {SizeFormat.Text(drive.Total)}. Open Clearance to find what's taking it.");
        }
        store.Save("alerts.json", alerts);
        Notify();
    }

    void NotifyNewDuplicates(List<DuplicateSet> found)
    {
        var now = DateTime.Now;
        var fresh = found.Where(s => s.Wasted >= 1_000_000_000 && alerts.ShouldSend(AlertMemory.DuplicateKey(s), now)).ToList();
        if (fresh.Count == 0) return;
        var waste = fresh.Sum(s => s.Wasted);
        SendAlert(fresh.Count == 1 ? "Found an extra copy" : $"Found {fresh.Count} sets of extra copies",
                  $"{SizeFormat.Text(waste)} could be freed. Open Clearance to look them over.");
        store.Save("alerts.json", alerts);
    }

    /// <summary>When growth can first be judged: a week after the oldest scan.</summary>
    public DateTime? GrowthReadyOn =>
        history.Snapshots.Count == 0 ? null : history.Snapshots[0].Date + GrowthRule.Default.Window;
}
