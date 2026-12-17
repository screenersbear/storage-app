using System.Globalization;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// The Growing tab: folders that grew by at least 1 GB (and a fifth of their
/// size) over the last week, comparing scans Clearance keeps.
/// </summary>
sealed class GrowthView : Grid
{
    readonly Model model;
    readonly TextBlock headline, summary;
    readonly RingButton export;
    readonly StackPanel rows = new();
    List<GrowthFlag>? shown;

    public GrowthView(Model model)
    {
        this.model = model;
        RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        RowDefinitions.Add(new RowDefinition { Height = new GridLength(Theme.Gap) });
        RowDefinitions.Add(new RowDefinition());
        headline = Ui.Display("", 40, Theme.Phosphor);
        headline.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 12, ShadowDepth = 0, Opacity = 0.35 };
        summary = Ui.Mono("", 12);
        var check = new RingButton(Ui.Icons.Rescan, "Check now", () => model.RunCheck(announce: true));
        export = new RingButton(Ui.Icons.Export, "Export for Claude", () => model.ExportGrowth());
        var buttons = Ui.Row(check.With(new Thickness(0, 0, 18, 0)), export);
        buttons.HorizontalAlignment = HorizontalAlignment.Right;
        var top = new Grid { Margin = new Thickness(22, 16, 22, 16) };
        top.Children.Add(Ui.Column(Ui.Label("Growing fast"), headline, summary));
        top.Children.Add(buttons);
        Children.Add(Ui.Panel(top));
        var panel = Ui.Panel(new ScrollViewer { Content = rows, VerticalScrollBarVisibility = ScrollBarVisibility.Auto }, new Thickness(14, 10, 8, 10));
        SetRow(panel, 2);
        Children.Add(panel);
    }

    static string Day(DateTime date) => date.ToString("MMM d", CultureInfo.InvariantCulture);

    public void Update()
    {
        var flags = model.Growth;
        var snaps = model.Snapshots;
        headline.Text = flags.Count == 0 ? "Nothing fast" : flags.Count == 1 ? "1 folder" : $"{flags.Count} folders";
        summary.Text = snaps.Count == 0 ? "No scans kept yet."
            : flags.Count == 0 && model.GrowthReadyOn is { } ready && ready > DateTime.Now
                ? $"Clearance compares scans a week apart. First scan kept {Day(snaps[0].Date)}, so it can tell you from {Day(ready)}."
                : $"Grew 1 GB or more (and a fifth of their size) this week  \u00b7  {snaps.Count} scans kept";
        export.IsEnabled = snaps.Count > 0;
        if (ReferenceEquals(flags, shown)) return;
        shown = flags;
        rows.Children.Clear();
        if (flags.Count == 0)
        {
            rows.Children.Add(Ui.Text("No folder grew fast. Clearance checks every few hours while it sits in the tray, and sends a notification when one does.",
                                      14, Theme.Muted).With(new Thickness(10, 14, 10, 14)));
            ((TextBlock)rows.Children[0]).TextWrapping = TextWrapping.Wrap;
            return;
        }
        var biggest = Math.Max(flags.Max(f => f.Growth), 1);
        foreach (var flag in flags) rows.Children.Add(Row(flag, (double)flag.Growth / biggest));
    }

    UIElement Row(GrowthFlag flag, double share)
    {
        var grid = new Grid();
        grid.ColumnDefinitions.Add(new ColumnDefinition());
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var name = Ui.Text(PathText.Name(flag.Path), 15, Theme.Text, FontWeights.SemiBold);
        var path = Ui.Mono(flag.Path, 12);
        path.ToolTip = flag.Path;
        grid.Children.Add(Ui.Column(name, path, Ui.Bar(share, 200).With(new Thickness(0, 6, 0, 0))));
        var growth = Ui.Display(SizeFormat.Growth(flag.Growth), 22, Theme.Phosphor);
        growth.HorizontalAlignment = HorizontalAlignment.Right;
        var from = Ui.Mono($"{SizeFormat.Text(flag.OldSize)} \u2192 {SizeFormat.Text(flag.NewSize)} since {Day(flag.Since)}", 12);
        var numbers = Ui.Column(growth, from);
        numbers.Margin = new Thickness(16, 0, 16, 0);
        Grid.SetColumn(numbers, 1); grid.Children.Add(numbers);
        var open = new RingButton(Ui.Icons.Folder, "Open in the map", () =>
        {
            if (model.Tree?.Find(flag.Path) is { } node) { model.Open(node.Parent ?? node); model.Pick(node); model.Show(Tab.Map); }
            else { Native.Reveal(flag.Path); model.Flash("Not in the current scan, so it's shown in File Explorer"); }
        }, 32, showTitle: false) { VerticalAlignment = VerticalAlignment.Center };
        Grid.SetColumn(open, 2); grid.Children.Add(open);
        // The hover glow gets its own rounded inset, so the name never sits on the glow's edge.
        var card = new Border { Child = grid, Padding = new Thickness(12, 8, 8, 8), Margin = new Thickness(2, 2, 2, 2),
                                CornerRadius = new CornerRadius(10), Background = Theme.Clear };
        card.MouseEnter += (_, _) => card.Background = Theme.GlowSoft;
        card.MouseLeave += (_, _) => card.Background = Theme.Clear;
        return Ui.Column(card, Ui.Rule());
    }
}
