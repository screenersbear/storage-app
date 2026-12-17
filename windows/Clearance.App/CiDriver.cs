using System.Text;
using System.Windows;
using System.Windows.Media;
using System.Windows.Media.Imaging;

namespace Clearance.App;

/// <summary>What the build's test run asks for on the command line.</summary>
sealed record CiOptions(string? ScanRoot, string? Pick, string? ShotsTo, string? ExportTo, bool ExitAfter, bool Background)
{
    public bool IsTestRun => ShotsTo != null || ExportTo != null;

    public static CiOptions Parse(string[] args)
    {
        string? Value(string flag)
        {
            var i = Array.IndexOf(args, flag);
            return i >= 0 && i + 1 < args.Length ? args[i + 1] : null;
        }
        return new CiOptions(Value("--scan-root"), Value("--pick"), Value("--shots-to"), Value("--export-report-to"),
                             args.Contains("--exit-after"), args.Contains("--background"));
    }
}

/// <summary>
/// The build's own walk through the app on GitHub's Windows machine: scan a
/// sample folder, find duplicates, open each tab, ask to move something to
/// the Recycle Bin (and say no), export the report, and save a picture of
/// each step plus a plain-text account of what the window showed.
/// </summary>
sealed class CiDriver
{
    readonly Model model;
    readonly MainWindow window;
    readonly Tray tray;
    readonly CiOptions options;
    readonly StringBuilder notes = new();

    public CiDriver(Model model, MainWindow window, Tray tray, CiOptions options)
    {
        this.model = model; this.window = window; this.tray = tray; this.options = options;
    }

    public async Task Run()
    {
        try
        {
            // The pictures are taken at the window's usual size, whatever the test machine's screen is.
            window.MinWidth = 0; window.MinHeight = 0; window.Width = 1180; window.Height = 800;
            await Until(() => model.Phase == Phase.Ready, 600);
            Note($"scanned {model.Root}: {SizeFormat.Text(model.Tree?.Allocated ?? 0)} used, {model.Tree?.ItemCount} items, {model.Unreadable} unreadable");
            Note($"free: {model.Drive?.Status.Summary}");
            model.FindDuplicates();
            await Task.Delay(300);
            await Until(() => !model.Searching, 300);
            Note($"duplicates: {model.Duplicates.Count} sets, {SizeFormat.Text(model.DuplicateWaste)} extra");

            await Shot("1-map", Tab.Map);
            if (options.Pick != null && model.Tree?.Find(options.Pick) is { } node)
            {
                model.Open(node.Parent ?? node);
                model.Pick(node);
                await Shot("2-map-picked", Tab.Map);
                Note($"picked {node.Path}; info bar shows it; protected={model.IsProtected(node)}");
                ConfirmDialog.Shown = dialog => dialog.ContentRendered += async (_, _) =>
                {
                    await Task.Delay(400);
                    Save(dialog.Content as FrameworkElement, "3-recycle-question");
                    Note($"recycle question: {dialog.Title}");
                    dialog.Close();   // the test always says no: nothing is moved
                };
                model.TrashShown();
                ConfirmDialog.Shown = null;
                await Shot("4-after-saying-keep", Tab.Map);
                Note($"after Keep, still there: {File.Exists(node.Path) || Directory.Exists(node.Path)}; flash: {model.FlashText}");
            }
            if (model.Duplicates.FirstOrDefault() is { } set) model.PickExtraCopies(set);
            await Shot("5-duplicates", Tab.Duplicates);
            await Shot("6-growing", Tab.Growing);
            await Shot("7-report", Tab.Report);
            if (options.ExportTo != null)
            {
                Directory.CreateDirectory(options.ExportTo);
                model.Export(pdf: true, Path.Combine(options.ExportTo, "report.pdf"));
                model.Export(pdf: false, Path.Combine(options.ExportTo, "report.csv"));
                model.Copy(ReportSection.BiggestFiles);
                Note($"copied biggest files:\n{System.Windows.Clipboard.GetText()}");
            }
            model.Show(Tab.Map);
        }
        catch (Exception e) { Note("FAILED: " + e); }
        if (options.ShotsTo != null) File.WriteAllText(Path.Combine(options.ShotsTo, "what-the-app-showed.txt"), notes.ToString());
        if (options.ExitAfter) tray.Quit();
    }

    void Note(string line) => notes.AppendLine(line);

    static async Task Until(Func<bool> done, int seconds)
    {
        var end = DateTime.Now.AddSeconds(seconds);
        while (!done() && DateTime.Now < end) await Task.Delay(200);
        if (!done()) throw new TimeoutException("waited too long");
    }

    async Task Shot(string name, Tab tab)
    {
        model.Show(tab);
        await Task.Delay(1800);   // let the ring sweep and the bloom finish
        Save(window.Content as FrameworkElement, name, window);
        Note($"{name}: tab {tab}, status line '{model.FlashText ?? "scanned " + Ui.Ago(model.ScannedAt)}'");
    }

    void Save(FrameworkElement? element, string name, Window? background = null)
    {
        if (element == null || options.ShotsTo == null) return;
        Directory.CreateDirectory(options.ShotsTo);
        var dpi = VisualTreeHelper.GetDpi(element);
        var width = (int)Math.Ceiling(element.ActualWidth * dpi.DpiScaleX);
        var height = (int)Math.Ceiling(element.ActualHeight * dpi.DpiScaleY);
        var bitmap = new RenderTargetBitmap(width, height, dpi.PixelsPerInchX, dpi.PixelsPerInchY, PixelFormats.Pbgra32);
        var visual = new DrawingVisual();
        using (var dc = visual.RenderOpen())
        {
            var size = new Size(element.ActualWidth, element.ActualHeight);
            if (background != null) dc.DrawRectangle(Theme.Ground, null, new Rect(size));
            dc.DrawRectangle(new VisualBrush(element), null, new Rect(size));
        }
        bitmap.Render(visual);
        var encoder = new PngBitmapEncoder();
        encoder.Frames.Add(BitmapFrame.Create(bitmap));
        using var file = File.Create(Path.Combine(options.ShotsTo, name + ".png"));
        encoder.Save(file);
    }
}
