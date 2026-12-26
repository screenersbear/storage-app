using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// The Duplicates tab: files that are exact copies of each other (same size,
/// then same contents). The first copy in each set is the one kept; pick
/// the extras and move them to the Recycle Bin in one go.
/// </summary>
sealed class DuplicatesView : Grid
{
    readonly Model model;
    readonly TextBlock waste, summary;
    readonly RingButton find, stop, pickAll, unpickAll, trash;
    readonly StackPanel sets = new();
    readonly Dictionary<string, Border> toggles = new(StringComparer.OrdinalIgnoreCase);
    readonly List<(DuplicateSet Set, PillButton Pill)> setPills = new();
    List<DuplicateSet>? shown;
    bool wasSearching;

    public DuplicatesView(Model model)
    {
        this.model = model;
        RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        RowDefinitions.Add(new RowDefinition { Height = new GridLength(Theme.Gap) });
        RowDefinitions.Add(new RowDefinition());
        waste = Ui.Display("", 40, Theme.Phosphor);
        waste.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 12, ShadowDepth = 0, Opacity = 0.35 };
        summary = Ui.Mono("", 12);
        var words = Ui.Column(Ui.Label("Extra copies"), waste, summary);
        find = new RingButton(Ui.Icons.Find, "Find duplicates", () => model.FindDuplicates());
        stop = new RingButton(Ui.Icons.Stop, "Stop", model.StopDuplicates);
        pickAll = new RingButton(Ui.Icons.Pick, "Pick extras", model.PickAllExtraCopies);
        unpickAll = new RingButton(Ui.Icons.Unpick, "Unpick all", model.UnpickAllCopies);
        trash = new RingButton(Ui.Icons.Trash, "Recycle picked", model.TrashPickedCopies);
        var buttons = Ui.Row(find.With(new Thickness(0, 0, 18, 0)), stop.With(new Thickness(0, 0, 18, 0)),
                             pickAll.With(new Thickness(0, 0, 18, 0)),
                             unpickAll.With(new Thickness(0, 0, 18, 0)), trash);
        var top = new Grid { Margin = new Thickness(22, 16, 22, 16) };
        top.Children.Add(words);
        buttons.HorizontalAlignment = HorizontalAlignment.Right;
        top.Children.Add(buttons);
        Children.Add(Ui.Panel(top));
        var scroller = new ScrollViewer { Content = sets, VerticalScrollBarVisibility = ScrollBarVisibility.Auto };
        var listPanel = Ui.Panel(scroller, new Thickness(14, 10, 8, 10));
        SetRow(listPanel, 2);
        Children.Add(listPanel);
    }

    public void Update()
    {
        var searching = model.Searching;
        waste.Text = model.Duplicates.Count == 0 && model.LastDuplicateRun == null ? "Not checked" : SizeFormat.Text(model.DuplicateWaste);
        var minimum = $"files over {model.Settings.DuplicateMinimumMB} MB";
        summary.Text = searching
            ? (model.SearchProgress.Total == 0 ? "Gathering files\u2026" : $"Comparing {model.SearchProgress.Done} of {model.SearchProgress.Total} groups of same-size files")
            : model.LastDuplicateRun is { } ran
                ? $"{model.Duplicates.Count} set{(model.Duplicates.Count == 1 ? "" : "s")} of {minimum}  \u00b7  checked {Ui.Ago(ran)}" + (model.PickedCopies.Count > 0 ? $"  \u00b7  {model.PickedCopies.Count} picked, {SizeFormat.Text(model.PickedWaste)}" : "")
                : $"Clearance compares {minimum} by their contents, not their names. Files that apps load are left alone.";
        find.Visibility = searching ? Visibility.Collapsed : Visibility.Visible;
        stop.Visibility = searching ? Visibility.Visible : Visibility.Collapsed;
        find.IsEnabled = model.Phase == Phase.Ready;
        pickAll.IsEnabled = !searching && model.Duplicates.Count > 0;
        unpickAll.IsEnabled = !searching && model.PickedCopies.Count > 0;
        trash.IsEnabled = !searching && model.PickedCopies.Count > 0;
        if (!ReferenceEquals(shown, model.Duplicates) || wasSearching != searching) Rebuild();
        foreach (var (path, toggle) in toggles) Paint(toggle, model.PickedCopies.Contains(path));
        foreach (var (set, pill) in setPills) pill.Text = model.HasPicks(set) ? "Unpick" : "Pick extras";
    }

    void Rebuild()
    {
        shown = model.Duplicates; wasSearching = model.Searching;
        sets.Children.Clear(); toggles.Clear(); setPills.Clear();
        if (model.Duplicates.Count == 0)
        {
            var note = model.Searching ? "Looking\u2026 this runs in the background, so you can use the other tabs meanwhile."
                     : model.LastDuplicateRun == null ? "Press Find duplicates to look. It also runs by itself once a day while Clearance is in the tray."
                     : "No duplicates found. Nice and tidy.";
            sets.Children.Add(Ui.Text(note, 14, Theme.Muted).With(new Thickness(10, 14, 10, 14)));
            return;
        }
        foreach (var set in model.Duplicates.Take(150)) sets.Children.Add(SetBlock(set));
    }

    UIElement SetBlock(DuplicateSet set)
    {
        var name = Ui.Text(PathText.Name(set.Paths[0]), 15, Theme.Text, FontWeights.SemiBold);
        var facts = Ui.Mono($"{SizeFormat.Text(set.FileSize)} each  \u00b7  {set.Paths.Count} copies  \u00b7  {SizeFormat.Text(set.Wasted)} extra", 12);
        // One pill per set: picks the extras, or takes this set's picks back once any are picked.
        var pick = new PillButton("Pick extras", () => { if (model.HasPicks(set)) model.UnpickCopies(set); else model.PickExtraCopies(set); })
            { HorizontalAlignment = HorizontalAlignment.Right, VerticalAlignment = VerticalAlignment.Center, MinWidth = 120 };
        setPills.Add((set, pick));
        var head = new Grid { Margin = new Thickness(8, 8, 8, 6) };
        head.Children.Add(Ui.Row(Ui.Icon(Ui.Icons.File, Theme.Phosphor, 18).With(new Thickness(0, 0, 8, 0)), Ui.Column(name, facts)));
        head.Children.Add(pick);
        var column = Ui.Column(head);
        for (var i = 0; i < set.Paths.Count; i++) column.Children.Add(CopyRow(set.Paths[i], i == 0));
        column.Children.Add(Ui.Rule());
        return column;
    }

    UIElement CopyRow(string path, bool keeper)
    {
        var toggle = new Border { Width = 16, Height = 16, CornerRadius = new CornerRadius(8), BorderThickness = new Thickness(1.4), BorderBrush = Theme.Phosphor, Margin = new Thickness(10, 0, 10, 0), Cursor = Cursors.Hand };
        toggles[path] = toggle;
        var words = Ui.Mono(path, 12.5, Theme.Text);
        words.ToolTip = path;
        var row = new Grid { Margin = new Thickness(0, 2, 0, 2), Background = Theme.Clear };
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        row.ColumnDefinitions.Add(new ColumnDefinition());
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        row.Children.Add(toggle);
        Grid.SetColumn(words, 1); row.Children.Add(words);
        if (keeper)
        {
            var keep = Ui.Pill("Kept");
            keep.Margin = new Thickness(10, 0, 10, 0);
            keep.Padding = new Thickness(9, 1, 9, 2);
            Grid.SetColumn(keep, 2); row.Children.Add(keep);
        }
        var reveal = new RingButton(Ui.Icons.Reveal, "Show in File Explorer", () => { Native.Reveal(path); model.Flash($"Showing {PathText.Name(path)} in File Explorer"); }, 28, showTitle: false);
        Grid.SetColumn(reveal, 3); row.Children.Add(reveal);
        row.MouseEnter += (_, _) => row.Background = Theme.GlowSoft;
        row.MouseLeave += (_, _) => row.Background = Theme.Clear;
        row.MouseLeftButtonUp += (_, _) => model.TogglePick(path);
        row.Cursor = Cursors.Hand;
        System.Windows.Automation.AutomationProperties.SetName(row, path);
        return row;
    }

    static void Paint(Border toggle, bool on)
    {
        toggle.Background = on ? Theme.Phosphor : Theme.Clear;
        toggle.Child = on ? Ui.Icon("M5,10.5 L8.5,14 L15,6.5", Theme.OnPhosphor, 14, 2.2) : null;
    }
}
