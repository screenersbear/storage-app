using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// The Report tab: what takes the most space right now, ready to save as a
/// printable PDF or a CSV, with a Copy button on each section.
/// </summary>
sealed class ReportView : Grid
{
    readonly Model model;
    readonly TextBlock used, facts, free, freeNote, copies, copiesNote, growing, growingNote;
    readonly StackPanel left = new(), right = new();
    SpaceReport? shown;

    public ReportView(Model model)
    {
        this.model = model;
        RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        RowDefinitions.Add(new RowDefinition());

        used = Ui.Display("", 38, Theme.Phosphor);
        used.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 12, ShadowDepth = 0, Opacity = 0.35 };
        facts = Ui.Mono("", 12);
        facts.TextTrimming = TextTrimming.None; facts.TextWrapping = TextWrapping.Wrap;
        (free, freeNote) = (Ui.Display("", 22), Ui.Mono("", 11.5));
        (copies, copiesNote) = (Ui.Display("", 22), Ui.Mono("", 11.5));
        (growing, growingNote) = (Ui.Display("", 22), Ui.Mono("", 11.5));
        var readouts = Ui.Row(Readout("Free", free, freeNote), Readout("Extra copies", copies, copiesNote), Readout("Growing", growing, growingNote));
        var pdf = new RingButton(Ui.Icons.Pdf, "Export PDF", () => model.Export(pdf: true));
        var csv = new RingButton(Ui.Icons.Table, "Export CSV", () => model.Export(pdf: false));
        var top = new Grid { Margin = new Thickness(22, 16, 22, 14) };
        top.ColumnDefinitions.Add(new ColumnDefinition());
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        top.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        top.Children.Add(Ui.Column(Ui.Label("Space report"), used, facts));
        SetColumn(readouts, 1); top.Children.Add(readouts);
        var buttons = Ui.Row(pdf.With(new Thickness(18, 0, 16, 0)), csv);
        SetColumn(buttons, 2); top.Children.Add(buttons);

        var columns = new Grid { Margin = new Thickness(18, 4, 10, 10) };
        columns.ColumnDefinitions.Add(new ColumnDefinition());
        columns.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(24) });
        columns.ColumnDefinitions.Add(new ColumnDefinition());
        columns.Children.Add(left);
        SetColumn(right, 2); columns.Children.Add(right);
        var body = new Grid();
        body.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        body.RowDefinitions.Add(new RowDefinition());
        body.Children.Add(top);
        var rule = new Border { Height = 1, Background = Theme.Faint, VerticalAlignment = VerticalAlignment.Bottom };
        body.Children.Add(rule);
        var scroller = new ScrollViewer { Content = columns, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Margin = new Thickness(0, 0, 6, 0) };
        SetRow(scroller, 1); body.Children.Add(scroller);
        var panel = Ui.Panel(body);
        SetRowSpan(panel, 2);
        Children.Add(panel);
    }

    static StackPanel Readout(string label, TextBlock value, TextBlock note)
    {
        var column = Ui.Column(Ui.Label(label), value, note);
        column.Margin = new Thickness(26, 0, 0, 0);
        column.VerticalAlignment = VerticalAlignment.Center;
        return column;
    }

    public void Update()
    {
        var report = model.Report;
        if (report == null || ReferenceEquals(report, shown)) return;
        shown = report;
        used.Inlines.Clear();
        used.Inlines.Add(new System.Windows.Documents.Run(SizeFormat.Text(report.ScannedTotal)));
        used.Inlines.Add(new System.Windows.Documents.Run(" used") { Foreground = Theme.Phosphor });
        facts.Text = $"{report.ScanRoot}  \u00b7  {SizeFormat.Items(report.ItemCount)}  \u00b7  scanned {Ui.Ago(report.ScannedAt)}";
        free.Text = report.Capacity is { } c ? SizeFormat.Text(c.Free) : "\u2013";
        freeNote.Text = report.Capacity is { } c2 ? $"of {SizeFormat.Text(c2.Total)}" : "";
        copies.Text = model.LastDuplicateRun == null ? "\u2013" : SizeFormat.Text(report.DuplicateWaste);
        copiesNote.Text = model.LastDuplicateRun == null ? "not checked yet" : $"{report.Duplicates.Count} set{(report.Duplicates.Count == 1 ? "" : "s")}";
        growing.Text = report.Growth.Count.ToString(System.Globalization.CultureInfo.InvariantCulture);
        growingNote.Text = report.Growth.Count == 0 ? "nothing fast" : report.Growth.Count == 1 ? "folder this week" : "folders this week";

        left.Children.Clear(); right.Children.Clear();
        left.Children.Add(new ReportSectionView(model, ReportSection.TopLevel, $"Inside {report.ScanRoot}", report));
        left.Children.Add(new ReportSectionView(model, ReportSection.BiggestFolders, "Folders holding files directly", report));
        left.Children.Add(new ReportSectionView(model, ReportSection.Growth, "Grew fast this week", report));
        right.Children.Add(new ReportSectionView(model, ReportSection.BiggestFiles, "Single files anywhere", report));
        right.Children.Add(new ReportSectionView(model, ReportSection.Duplicates, "Extra copies of the same file", report));
    }
}
