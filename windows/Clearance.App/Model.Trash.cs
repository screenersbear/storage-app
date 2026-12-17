namespace Clearance.App;

/// <summary>
/// Moving things to the Recycle Bin. Nothing is ever deleted for good: a
/// confirmation shows the total size first, protected folders are left out,
/// and network drives (which have no Recycle Bin) are never touched.
/// </summary>
sealed partial class Model
{
    /// <summary>The picked tile or row from the map, list or report.</summary>
    public void TrashShown()
    {
        if (Shown is not { } node) return;
        TrashNodes(new[] { node });
    }

    public void TrashNodes(IEnumerable<Node> nodes)
    {
        var items = nodes.Select(TrashPlan.ItemFor).OfType<TrashPlan.Item>().ToList();
        if (items.Count == 0) { Flash("The smaller files bundle stands for many files, so it can't be moved as one", problem: true); return; }
        Trash(items);
    }

    /// <summary>The extra copies picked on the Duplicates tab.</summary>
    public void TrashPickedCopies()
    {
        var items = new List<TrashPlan.Item>();
        foreach (var set in Duplicates)
            foreach (var path in set.Paths.Where(PickedCopies.Contains))
                items.Add(new TrashPlan.Item(path, set.AllocatedEach));
        if (items.Count == 0) { Flash("Pick the copies to move first", problem: true); return; }
        // Never every copy of a file: the first one in each set stays.
        foreach (var set in Duplicates.Where(s => s.Paths.All(PickedCopies.Contains)))
            items.RemoveAll(i => PathText.Same(i.Path, set.Paths[0]));
        Trash(items);
    }

    void Trash(List<TrashPlan.Item> items)
    {
        if (items.Any(i => Drives.IsNetwork(i.Path)))
        {
            var answer = ConfirmDialog.Ask(Owner, "Network drives have no Recycle Bin",
                "Anything removed from a network drive like this one is gone for good, so Clearance doesn't move things here. " +
                "Open the folder in File Explorer to manage it there, or use the NAS's own recycle bin if it has one.",
                "Open in Explorer", "Close", danger: false);
            if (answer) Native.Reveal(items[0].Path);
            else Flash("Nothing moved");
            return;
        }
        var plan = TrashPlan.Make(items, Rules);
        if (plan.IsEmpty)
        {
            Flash(plan.ProtectedPaths.Count == 1 ? $"{PathText.Name(plan.ProtectedPaths[0])} is protected: Windows or your user folder needs it"
                                                 : "Those are protected: Windows or your user folder needs them", problem: true);
            return;
        }
        var count = plan.Paths.Count;
        var title = count == 1 ? $"Move {PathText.Name(plan.Paths[0])} to the Recycle Bin?" : $"Move {count} items to the Recycle Bin?";
        var detail = $"{SizeFormat.Text(plan.TotalAllocated)} on disk" +
                     (plan.ItemCount > count ? $", {SizeFormat.Items(plan.ItemCount)}" : "") +
                     ". You can put it back from the Recycle Bin until you empty it." +
                     (plan.ProtectedPaths.Count > 0 ? $" {plan.ProtectedPaths.Count} protected item{(plan.ProtectedPaths.Count == 1 ? " stays" : "s stay")} where {(plan.ProtectedPaths.Count == 1 ? "it is" : "they are")}." : "");
        if (!ConfirmDialog.Ask(Owner, title, detail, "Move to Recycle Bin", "Keep", danger: true, total: SizeFormat.Text(plan.TotalAllocated)))
        {
            Flash("Nothing moved");
            return;
        }
        var owner = Owner != null ? new System.Windows.Interop.WindowInteropHelper(Owner).Handle : IntPtr.Zero;
        var allMoved = Native.Recycle(owner, plan.Paths);
        long freed = 0; var moved = 0;
        foreach (var path in plan.Paths)
        {
            if (File.Exists(path) || Directory.Exists(path)) continue;
            moved++;
            freed += items.Where(i => PathText.Same(i.Path, path)).Sum(i => i.Allocated);
            ForgetPath(path);
        }
        if (moved == 0) Flash("Nothing moved: Windows stopped it or the item is in use", problem: true);
        else if (!allMoved || moved < plan.Paths.Count) Flash($"Moved {moved} of {plan.Paths.Count} to the Recycle Bin ({SizeFormat.Text(freed)}); the rest are in use", problem: true);
        else Flash($"Moved {SizeFormat.Text(freed)} to the Recycle Bin");
        if (Tree != null && ScannedAt is { } at) TreeCache.Write(store.PathFor(TreeFile), Tree, at, Unreadable);
        SaveDuplicates();
        Drive = Root != null ? Drives.For(Root) : null;
        report = null;
        Notify();
    }

    /// <summary>Takes a moved item out of the tree and the duplicate lists.</summary>
    void ForgetPath(string path)
    {
        PickedCopies.Remove(path);
        Duplicates = Duplicates
            .Select(s => s with { Paths = s.Paths.Where(p => !PathText.Same(p, path)).ToList() })
            .Where(s => s.Paths.Count > 1).ToList();
        if (Tree?.Find(path) is not { } node || node.Parent is not { } parent) return;
        if (Picked != null && (Picked == node || PathText.IsInside(Picked.Path, path))) Picked = null;
        if (Focus != null && (Focus == node || PathText.IsInside(Focus.Path, path))) Focus = parent;
        parent.RemoveChild(node);
        parent.RecomputeTotalsUpward();
    }
}
