using System.Windows;
using System.Windows.Controls;

namespace Clearance.App;

/// <summary>
/// The bar at the bottom: the full path of what's picked (or the folder
/// you're in), its sizes, and the four actions. Paths live here, never on
/// the map.
/// </summary>
sealed class InfoBar : Border
{
    readonly Model model;
    readonly TextBlock path, details;
    readonly RingButton up, reveal, trash, rescan;

    public InfoBar(Model model)
    {
        this.model = model;
        Background = Theme.PanelFill; BorderBrush = Theme.Faint; BorderThickness = new Thickness(1.2);
        CornerRadius = new CornerRadius(Theme.Corner);
        Padding = new Thickness(22, 12, 18, 10);
        path = Ui.Text("", 15, Theme.Text, FontWeights.SemiBold, Theme.Mono);
        path.TextTrimming = TextTrimming.CharacterEllipsis;
        details = Ui.Mono("", 12);
        details.Margin = new Thickness(0, 6, 0, 0);
        var words = Ui.Column(path, details);
        words.VerticalAlignment = VerticalAlignment.Center;

        up = new RingButton(Ui.Icons.Up, "Up", () => { model.Up(); model.Flash("Up one folder"); });
        reveal = new RingButton(Ui.Icons.Reveal, "Reveal", () =>
        {
            if (model.Shown is not { } node) return;
            Native.Reveal(node.Kind == NodeKind.SmallFiles ? node.Parent?.Path ?? node.Path : node.Path);
            model.Flash($"Showing {(node.Kind == NodeKind.SmallFiles ? "the folder" : node.Name)} in File Explorer");
        });
        trash = new RingButton(Ui.Icons.Trash, "Recycle", model.TrashShown);
        rescan = new RingButton(Ui.Icons.Rescan, "Rescan", () => model.Scan());
        var buttons = Ui.Row(up.With(new Thickness(0, 0, 18, 0)), reveal.With(new Thickness(0, 0, 18, 0)),
                             trash.With(new Thickness(0, 0, 18, 0)), rescan);
        var grid = new Grid();
        grid.ColumnDefinitions.Add(new ColumnDefinition());
        grid.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        grid.Children.Add(words);
        Grid.SetColumn(buttons, 1);
        grid.Children.Add(buttons);
        Child = grid;
        System.Windows.Automation.AutomationProperties.SetName(trash, "Move to Recycle Bin");
    }

    public void Update()
    {
        var node = model.Shown;
        if (model.Phase == Phase.Scanning)
        {
            path.Text = model.Root ?? "";
            details.Text = "scanning\u2026";
        }
        else if (node == null)
        {
            path.Text = model.Root ?? "Choose a drive to scan";
            details.Text = "";
        }
        else
        {
            path.Text = node.Kind == NodeKind.SmallFiles ? (node.Parent?.Path ?? "") + "  (smaller files)" : node.Path;
            var parts = new List<string> { $"{SizeFormat.Text(node.Allocated)} on disk" };
            if (Math.Abs(node.Size - node.Allocated) > node.Allocated / 20) parts.Add($"{SizeFormat.Text(node.Size)} in size");
            if (node.IsFolder || node.Kind == NodeKind.SmallFiles) parts.Add(SizeFormat.Items(node.ItemCount));
            else parts.Add("changed " + node.Modified.ToString("MMM d, yyyy", System.Globalization.CultureInfo.InvariantCulture));
            if (!node.IsReadable) parts.Add("some of it couldn't be read");
            if (model.IsProtected(node)) parts.Add("protected");
            if (Drives.IsNetwork(node.Path)) parts.Add("network drive: no Recycle Bin");
            details.Text = string.Join("  \u00b7  ", parts);
        }
        path.ToolTip = path.Text;
        up.IsEnabled = model.Phase == Phase.Ready && model.Focus?.Parent != null;
        reveal.IsEnabled = model.Phase == Phase.Ready && node != null;
        trash.IsEnabled = model.Phase == Phase.Ready && node != null && node != model.Tree && !model.IsProtected(node);
        rescan.IsEnabled = model.Root != null && model.Phase != Phase.Scanning && !model.Refreshing;
    }
}
