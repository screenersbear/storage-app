using System.Windows;
using System.Windows.Threading;

namespace Clearance.App;

enum Phase { Empty, Scanning, Ready }
enum Tab { Map, Duplicates, Growing, Report }

/// <summary>
/// Everything the window shows, in one place: the scanned tree, where you
/// are in it, what's picked, and the duplicate and growth results. Views
/// redraw when Changed fires. Work that takes time runs off the window's
/// thread and reports back here.
/// </summary>
sealed partial class Model
{
    public static readonly Model Shared = new();

    public event Action? Changed;
    public event Action<string, string>? Alert;   // (title, words) for the tray's notifications

    readonly Store store = Store.Default();
    public Settings Settings { get; private set; } = new();
    Dispatcher dispatcher = Dispatcher.CurrentDispatcher;

    public List<DriveSpot> DriveList { get; private set; } = new();
    public string? Root { get; private set; }
    public Node? Tree { get; private set; }
    public DateTime? ScannedAt { get; private set; }
    public int Unreadable { get; private set; }
    public Phase Phase { get; private set; } = Phase.Empty;
    public bool Refreshing { get; private set; }
    public ScanProgress? Progress { get; private set; }
    public Node? Focus { get; private set; }
    public Node? Picked { get; private set; }
    public Tab Tab { get; private set; } = Tab.Map;
    public string? FlashText { get; private set; }
    public bool FlashProblem { get; private set; }
    public DriveSpot? Drive { get; private set; }
    public ProtectionRules Rules { get; private set; } = new("", "", Array.Empty<string>());

    CancellationTokenSource? scanStop;
    DispatcherTimer? flashTimer;

    public void Start(string? scanRoot)
    {
        dispatcher = Dispatcher.CurrentDispatcher;
        Settings = store.Load<Settings>("settings.json");
        alerts = store.Load<AlertMemory>("alerts.json");
        DriveList = Drives.List();
        var root = scanRoot ?? Settings.LastRoot ?? DriveList.FirstOrDefault(d => !d.IsNetwork)?.Root
                   ?? Path.GetPathRoot(Environment.SystemDirectory) ?? @"C:\";
        if (scanRoot != null) { Use(root); Scan(); return; }
        Use(root);
        var saved = TreeCache.Read(store.PathFor(TreeFile));
        if (saved != null && Directory.Exists(root))
        {
            Tree = saved.Root; Focus = Tree; ScannedAt = saved.ScannedAt; Unreadable = saved.Unreadable;
            Phase = Phase.Ready;
            AfterTree();
            if (DateTime.Now - saved.ScannedAt > TimeSpan.FromHours(Settings.CheckEveryHours)) Scan(quiet: true);
        }
        else if (Directory.Exists(root)) Scan();
        Notify();
    }

    string Key => Store.KeyFor(Root ?? "");
    string TreeFile => $"tree-{Key}.bin";

    /// <summary>Points the app at a folder or drive: its saved history and duplicates load too.</summary>
    void Use(string root)
    {
        Root = PathText.Clean(root);
        Drive = Drives.For(Root);
        var home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        var systemDrive = Path.GetPathRoot(Environment.SystemDirectory) ?? @"C:\";
        Rules = new ProtectionRules(Root, home, ProtectionRules.WindowsTrees(systemDrive,
            Environment.GetFolderPath(Environment.SpecialFolder.Windows), home, Places.AppFolder));
        history = store.Load<GrowthHistory>($"growth-{Key}.json");
        LoadDuplicates();
    }

    public void SaveSettings() => store.Save("settings.json", Settings);

    /// <summary>Switches to another drive or folder: opens its last map, or scans it.</summary>
    public void Choose(string root)
    {
        if (Phase == Phase.Scanning) StopScan();
        Tree = null; Focus = null; Picked = null; ScannedAt = null; Phase = Phase.Empty;
        Use(root);
        Settings.LastRoot = Root; SaveSettings();
        var saved = TreeCache.Read(store.PathFor(TreeFile));
        if (saved != null)
        {
            Tree = saved.Root; Focus = Tree; ScannedAt = saved.ScannedAt; Unreadable = saved.Unreadable;
            Phase = Phase.Ready; AfterTree(); Notify();
            Scan(quiet: true);
        }
        else Scan();
    }

    public void Scan(bool quiet = false)
    {
        if (Root == null || Phase == Phase.Scanning || Refreshing) return;
        if (!Directory.Exists(Root)) { Flash($"{Root} can't be reached right now", problem: true); return; }
        scanStop = new CancellationTokenSource();
        var token = scanStop.Token;
        var root = Root;
        if (quiet && Tree != null) Refreshing = true;
        else { Phase = Phase.Scanning; Progress = new ScanProgress(0, 0, root); }
        Notify();
        var options = new ScanOptions(root, ClusterSize: Native.ClusterSize(Path.GetPathRoot(root) ?? root));
        var lastShown = DateTime.MinValue;
        Task.Run(() =>
        {
            Thread.CurrentThread.Priority = quiet ? ThreadPriority.BelowNormal : ThreadPriority.Normal;
            var result = new Scanner(options).Scan(p =>
            {
                if (quiet || DateTime.Now - lastShown < TimeSpan.FromMilliseconds(120)) return;
                lastShown = DateTime.Now;
                dispatcher.BeginInvoke(() => { Progress = p; Notify(); });
            }, token);
            dispatcher.BeginInvoke(() => Finish(root, result, quiet));
        });
    }

    void Finish(string root, ScanResult result, bool quiet)
    {
        Refreshing = false;
        if (!PathText.Same(root, Root ?? "")) return;   // switched elsewhere meanwhile
        if (result.WasCancelled)
        {
            Phase = Tree != null ? Phase.Ready : Phase.Empty;
            Flash("Scan stopped");
            Notify();
            return;
        }
        var focusPath = Focus?.Path; var pickedPath = Picked?.Path;
        Tree = result.Root; ScannedAt = result.FinishedAt; Unreadable = result.UnreadableFolders;
        Focus = (focusPath != null ? Tree.Find(focusPath) : null) ?? Tree;
        Picked = pickedPath != null ? Tree.Find(pickedPath) : null;
        Phase = Phase.Ready; Progress = null;
        Settings.LastRoot = root; SaveSettings();
        TreeCache.Write(store.PathFor(TreeFile), Tree, result.FinishedAt, result.UnreadableFolders);
        history.Record(Tree, result.FinishedAt);
        store.Save($"growth-{Key}.json", history);
        AfterTree();
        if (!quiet) Flash($"Scanned {SizeFormat.Text(Tree.Allocated)} in {Seconds(result.Duration)}");
        CheckAfterScan();
        Notify();
    }

    static string Seconds(TimeSpan span) => span.TotalSeconds < 10 ? $"{span.TotalSeconds:0.0} seconds" : $"{span.TotalSeconds:0} seconds";

    public void StopScan()
    {
        scanStop?.Cancel();
        StopDuplicates();
    }

    /// <summary>Called after the tree changes: refreshes free space, growth and the drives list.</summary>
    void AfterTree()
    {
        Drive = Root != null ? Drives.For(Root) : null;
        DriveList = Drives.List();
        Growth = history.Flags(GrowthRule.Default, DateTime.Now);
        report = null;
    }

    // Moving around the map

    public void Open(Node node)
    {
        if (!node.IsFolder || node.Children.Count == 0) { Pick(node); return; }
        Focus = node; Picked = null; Notify();
    }

    public void Up()
    {
        if (Focus?.Parent is { } parent) { Picked = Focus; Focus = parent; Notify(); }
    }

    public void Pick(Node? node)
    {
        Picked = node == Picked ? null : node;
        Notify();
    }

    public void Show(Tab tab)
    {
        Tab = tab;
        if (tab == Tab.Report) report = null;
        Notify();
    }

    /// <summary>What the info bar describes: the picked item, or the folder you're in.</summary>
    public Node? Shown => Picked ?? Focus;

    public bool IsProtected(Node node) =>
        node.Kind == NodeKind.SmallFiles || Rules.IsProtected(node.Path);

    /// <summary>A short message under the header that fades after a few seconds. Every action gets one.</summary>
    public void Flash(string text, bool problem = false)
    {
        FlashText = text; FlashProblem = problem;
        flashTimer?.Stop();
        flashTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(problem ? 6 : 3.5) };
        flashTimer.Tick += (_, _) => { flashTimer?.Stop(); FlashText = null; Notify(); };
        flashTimer.Start();
        Notify();
    }

    public void Notify()
    {
        if (dispatcher.CheckAccess()) Changed?.Invoke();
        else dispatcher.BeginInvoke(() => Changed?.Invoke());
    }

    void SendAlert(string title, string words)
    {
        if (!Settings.NotificationsOn) return;
        dispatcher.BeginInvoke(() => Alert?.Invoke(title, words));
    }

    public Window? Owner { get; set; }
}
