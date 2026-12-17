using System.Windows;
using System.Windows.Controls;

namespace Clearance.App;

/// <summary>One section of the report: its title, a Copy button, and its rows.</summary>
sealed class ReportSectionView : StackPanel
{
    readonly Model model;

    public ReportSectionView(Model model, ReportSection section, string note, SpaceReport report)
    {
        this.model = model;
        Margin = new Thickness(0, 14, 0, 8);
        var head = new Grid { Margin = new Thickness(0, 0, 0, 8) };
        var noteText = Ui.Mono(note, 12);
        noteText.Margin = new Thickness(10, 0, 70, 0);
        head.Children.Add(Ui.Row(Ui.Pill(SpaceReport.Title(section)), noteText));
        PillButton? copy = null;
        copy = new PillButton("Copy", () =>
        {
            model.Copy(section);
            copy!.Text = "Copied";
            var timer = new System.Windows.Threading.DispatcherTimer { Interval = TimeSpan.FromSeconds(1.6) };
            timer.Tick += (_, _) => { timer.Stop(); copy.Text = "Copy"; };
            timer.Start();
        }) { HorizontalAlignment = HorizontalAlignment.Right, Padding = new Thickness(12, 4, 12, 5) };
        System.Windows.Automation.AutomationProperties.SetName(copy, "Copy " + SpaceReport.Title(section));
        head.Children.Add(copy);
        Children.Add(head);

        switch (section)
        {
            case ReportSection.TopLevel: Entries(report.TopLevel); break;
            case ReportSection.BiggestFolders: Entries(report.BiggestFolders); break;
            case ReportSection.BiggestFiles: Entries(report.BiggestFiles); break;
            case ReportSection.Duplicates:
                if (report.Duplicates.Count == 0) Nothing(model.LastDuplicateRun == null ? "Not checked yet: use Find duplicates" : "No duplicates found");
                var rank = 1;
                foreach (var set in report.Duplicates)
                    Add(rank++, set.Paths[0], PathText.Name(set.Paths[0]), $"{set.Paths.Count} copies, {SizeFormat.Text(set.FileSize)} each",
                        SizeFormat.Text(set.Wasted), "extra", false, 0);
                break;
            default:
                if (report.Growth.Count == 0) Nothing("Nothing grew fast");
                rank = 1;
                foreach (var flag in report.Growth)
                    Add(rank++, flag.Path, PathText.Name(flag.Path), flag.Path, SizeFormat.Growth(flag.Growth),
                        $"now {SizeFormat.Text(flag.NewSize)}", true, 0);
                break;
        }
    }

    void Entries(List<SpaceReport.Entry> entries)
    {
        if (entries.Count == 0) Nothing("Nothing here");
        for (var i = 0; i < entries.Count; i++)
        {
            var e = entries[i];
            Add(i + 1, e.Path, e.Name, e.Path, SizeFormat.Text(e.Bytes), SizeFormat.Percent(e.Share), e.IsFolder, e.Share);
        }
    }

    void Nothing(string words) => Children.Add(Ui.Text(words, 13, Theme.Muted).With(new Thickness(4, 4, 0, 8)));

    /// <summary>A row: rank, icon, name and path on the left; size and share on the right; Map and Reveal buttons.</summary>
    void Add(int rank, string path, string name, string detail, string size, string sub, bool folder, double share)
    {
        var grid = new Grid { Margin = new Thickness(0, 6, 0, 6) };
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(30) });
        grid.ColumnDefinitions.Add(new ColumnDefinition());
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        var number = Ui.Mono(rank.ToString("00", System.Globalization.CultureInfo.InvariantCulture), 11, Theme.Dim);
        grid.Children.Add(number);
        var title = Ui.Row(Ui.Icon(folder ? Ui.Icons.Folder : Ui.Icons.File, Theme.Phosphor, 16).With(new Thickness(0, 0, 6, 0)),
                           Ui.Text(name, 14, Theme.Text, FontWeights.SemiBold));
        var where = Ui.Mono(Middle(detail, 52), 11.5);
        where.ToolTip = detail;
        var words = Ui.Column(title, where);
        if (share > 0) words.Children.Add(Ui.Bar(share, 90).With(new Thickness(0, 5, 0, 0)));
        Grid.SetColumn(words, 1); grid.Children.Add(words);
        var big = Ui.Display(size, 18);
        big.HorizontalAlignment = HorizontalAlignment.Right;
        var small = Ui.Mono(sub, 11);
        small.HorizontalAlignment = HorizontalAlignment.Right;
        var numbers = Ui.Column(big, small);
        numbers.Margin = new Thickness(10, 0, 12, 0);
        Grid.SetColumn(numbers, 2); grid.Children.Add(numbers);
        var map = new RingButton(Ui.Icons.Pick, "Show in the map", () => ShowInMap(path), 30, showTitle: false);
        var reveal = new RingButton(Ui.Icons.Reveal, "Show in File Explorer", () => { Native.Reveal(path); model.Flash($"Showing {name} in File Explorer"); }, 30, showTitle: false);
        var buttons = Ui.Row(map.With(new Thickness(0, 0, 6, 0)), reveal);
        Grid.SetColumn(buttons, 3); grid.Children.Add(buttons);
        Children.Add(grid);
        Children.Add(new Border { Height = 1, Background = Theme.Faint });
    }

    void ShowInMap(string path)
    {
        if (model.Tree?.Find(path) is not { } node) { model.Flash("That isn't in the current scan any more", problem: true); return; }
        model.Open(node.Parent ?? node);
        model.Pick(node);
        model.Show(Tab.Map);
        model.Flash($"Showing {node.Name} in the map");
    }

    /// <summary>Shortens a long path in the middle, keeping the drive and the name.</summary>
    static string Middle(string text, int max)
    {
        if (text.Length <= max) return text;
        var keep = (max - 1) / 2;
        return text[..keep] + "\u2026" + text[^(max - 1 - keep)..];
    }
}
