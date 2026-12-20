namespace Clearance.App;

/// <summary>The duplicate search: files with the same size, then the same content.</summary>
sealed partial class Model
{
    public List<DuplicateSet> Duplicates { get; private set; } = new();
    public DateTime? LastDuplicateRun { get; private set; }
    public bool Searching { get; private set; }
    public (int Done, int Total) SearchProgress { get; private set; }
    /// <summary>Copies picked to go to the Recycle Bin.</summary>
    public HashSet<string> PickedCopies { get; } = new(StringComparer.OrdinalIgnoreCase);
    CancellationTokenSource? duplicateStop;
    /// <summary>Files that apps load are never offered as spare copies.</summary>
    readonly AppFiles appFiles = new(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile));

    public long DuplicateWaste => Duplicates.Sum(d => d.Wasted);

    public void FindDuplicates(bool quiet = false)
    {
        if (Tree == null || Searching) return;
        var candidates = DuplicateFinder.Candidates(Tree, Settings.DuplicateMinimumMB * 1_000_000);
        duplicateStop = new CancellationTokenSource();
        var token = duplicateStop.Token;
        Searching = true; SearchProgress = (0, 0);
        if (!quiet) Flash("Looking for duplicates");
        Notify();
        var lastShown = DateTime.MinValue;
        Task.Run(() =>
        {
            Thread.CurrentThread.Priority = ThreadPriority.BelowNormal;
            var sets = DuplicateFinder.Find(appFiles.Own(candidates), (done, total) =>
            {
                if (DateTime.Now - lastShown < TimeSpan.FromMilliseconds(150)) return;
                lastShown = DateTime.Now;
                dispatcher.BeginInvoke(() => { SearchProgress = (done, total); Notify(); });
            }, token);
            dispatcher.BeginInvoke(() =>
            {
                Searching = false;
                if (token.IsCancellationRequested) { Flash("Duplicate search stopped"); Notify(); return; }
                Duplicates = sets; LastDuplicateRun = DateTime.Now;
                PickedCopies.RemoveWhere(p => !sets.Any(s => s.Paths.Contains(p, StringComparer.OrdinalIgnoreCase)));
                SaveDuplicates();
                report = null;
                if (!quiet) Flash(sets.Count == 0 ? "No duplicates found" : $"Found {sets.Count} {(sets.Count == 1 ? "set" : "sets")}, {SizeFormat.Text(DuplicateWaste)} in extra copies");
                NotifyNewDuplicates(sets);
                Notify();
            });
        });
    }

    public void StopDuplicates() => duplicateStop?.Cancel();

    /// <summary>Picks every copy but the first in a set (the first is the one kept).</summary>
    public void PickExtraCopies(DuplicateSet set)
    {
        foreach (var path in set.Paths.Skip(1)) PickedCopies.Add(path);
        Flash($"Picked {set.Paths.Count - 1} extra {(set.Paths.Count == 2 ? "copy" : "copies")}");
    }

    public void PickAllExtraCopies()
    {
        foreach (var set in Duplicates) foreach (var path in set.Paths.Skip(1)) PickedCopies.Add(path);
        Flash($"Picked {PickedCopies.Count} extra copies, {SizeFormat.Text(PickedWaste)}");
    }

    /// <summary>Takes back the picks in one set.</summary>
    public void UnpickCopies(DuplicateSet set)
    {
        var count = set.Paths.Count(PickedCopies.Remove);
        Flash(count == 0 ? "Nothing picked in that set" : $"Unpicked {count} {(count == 1 ? "copy" : "copies")}");
    }

    /// <summary>Takes back every pick.</summary>
    public void UnpickAllCopies()
    {
        var count = PickedCopies.Count;
        PickedCopies.Clear();
        Flash(count == 0 ? "Nothing picked" : $"Unpicked all {count} {(count == 1 ? "copy" : "copies")}");
    }

    public bool HasPicks(DuplicateSet set) => set.Paths.Any(PickedCopies.Contains);

    public void TogglePick(string path)
    {
        if (!PickedCopies.Remove(path)) PickedCopies.Add(path);
        Notify();
    }

    public long PickedWaste => Duplicates.Sum(s => s.AllocatedEach * s.Paths.Count(p => PickedCopies.Contains(p)));

    void SaveDuplicates() =>
        store.Save($"duplicates-{Key}.json", new SavedDuplicates { Sets = Duplicates, RanAt = LastDuplicateRun });

    void LoadDuplicates()
    {
        var saved = store.Load<SavedDuplicates>($"duplicates-{Key}.json");
        // Again through the app-file rule: lists saved before it still hold files that apps load.
        Duplicates = appFiles.Own(saved.Sets)
            .Select(s => s with { Paths = s.Paths.Where(File.Exists).ToList() })
            .Where(s => s.Paths.Count > 1).ToList();
        LastDuplicateRun = saved.RanAt;
        PickedCopies.Clear();
    }
}
