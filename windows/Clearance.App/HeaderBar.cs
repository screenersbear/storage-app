using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// The top of the window: the mark and wordmark, the drive or folder being
/// looked at (click to switch to another drive, Z: included), and the free
/// space with its ring gauge.
/// </summary>
sealed class HeaderBar : Grid
{
    readonly Model model;
    readonly MenuPill place;
    readonly Border levelPill;
    readonly TextBlock levelText;
    readonly TextBlock free;
    readonly TextBlock ofTotal;
    readonly RingGauge gauge = new(60);
    double lastFraction = -1;

    public HeaderBar(Model model)
    {
        this.model = model;
        ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
        ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });

        var word = Ui.Display("clearance", 31, Theme.Text, FontWeights.Normal);
        word.Margin = new Thickness(12, -4, 22, 0);
        word.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 10, ShadowDepth = 0, Opacity = 0.25 };
        place = new MenuPill(ShowPlaces);
        System.Windows.Automation.AutomationProperties.SetName(place, "Choose drive");
        var left = Ui.Row(new ClearMark(5, 36), word, place);
        Children.Add(left);

        levelText = Ui.Label("Low space", Theme.OnPhosphor);
        levelPill = new Border
        {
            Child = levelText, Background = Theme.Phosphor, CornerRadius = new CornerRadius(20),
            Padding = new Thickness(13, 4, 13, 5), Margin = new Thickness(0, 0, 16, 0), VerticalAlignment = VerticalAlignment.Center,
        };
        free = Ui.Display("", 30, Theme.Phosphor);
        free.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 12, ShadowDepth = 0, Opacity = 0.4 };
        ofTotal = Ui.Mono("", 11.5);
        ofTotal.HorizontalAlignment = HorizontalAlignment.Right;
        ofTotal.Margin = new Thickness(0, -2, 2, 0);
        var numbers = new StackPanel { VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 14, 0) };
        numbers.Children.Add(free);
        numbers.Children.Add(ofTotal);
        var right = Ui.Row(levelPill, numbers, gauge);
        SetColumn(right, 2);
        Children.Add(right);
    }

    public void Update()
    {
        var root = model.Root ?? "";
        place.Text = (PathText.IsRoot(root) ? root.TrimEnd('\\') + (model.Drive?.Label is { Length: > 0 } l ? "  " + l : "") : PathText.Name(root));
        place.ToolTip = root;
        if (model.Drive is { } drive)
        {
            var status = drive.Status;
            free.Inlines.Clear();
            free.Inlines.Add(new System.Windows.Documents.Run(SizeFormat.Text(drive.Free)));
            free.Inlines.Add(new System.Windows.Documents.Run(" free") { FontSize = 18, Foreground = Theme.Text });
            ofTotal.Text = $"of {SizeFormat.Text(drive.Total)} on {drive.Letter}";
            levelPill.Visibility = status.Level == CapacityLevel.Fine ? Visibility.Collapsed : Visibility.Visible;
            levelText.Text = string.Join("\u2009", (status.Level == CapacityLevel.Critical ? "ALMOST FULL" : "LOW SPACE").ToCharArray());
            if (Math.Abs(status.UsedFraction - lastFraction) > 0.0005) { lastFraction = status.UsedFraction; gauge.Show(status.UsedFraction); }
            gauge.ToolTip = $"{SizeFormat.Percent(status.UsedFraction)} of {drive.Letter} used";
        }
        else
        {
            free.Text = "";
            ofTotal.Text = model.Root == null ? "" : "drive not reachable";
            levelPill.Visibility = Visibility.Collapsed;
        }
    }

    /// <summary>The drive list: every ready drive with its free space, then "Choose a folder".</summary>
    void ShowPlaces()
    {
        var menu = new ContextMenu { PlacementTarget = place, Placement = System.Windows.Controls.Primitives.PlacementMode.Bottom, VerticalOffset = 6 };
        foreach (var drive in Drives.List())
        {
            var row = new Grid { MinWidth = 300 };
            row.ColumnDefinitions.Add(new ColumnDefinition());
            row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
            var name = new TextBlock { Text = drive.Title + (drive.IsNetwork ? "  (network)" : "") };
            var room = new TextBlock { Text = $"{SizeFormat.Text(drive.Free)} free", FontFamily = Theme.Mono, FontSize = 12, Margin = new Thickness(20, 0, 0, 0) };
            SetColumn(room, 1);
            row.Children.Add(name); row.Children.Add(room);
            var item = new MenuItem { Header = row };
            var root = drive.Root;
            item.Click += (_, _) => { model.Flash($"Opening {root.TrimEnd('\\')}"); model.Choose(root); };
            menu.Items.Add(item);
        }
        menu.Items.Add(new Separator());
        var pick = new MenuItem { Header = "Choose a folder\u2026" };
        pick.Click += (_, _) => ChooseFolder();
        menu.Items.Add(pick);
        menu.IsOpen = true;
    }

    void ChooseFolder()
    {
        var dialog = new Microsoft.Win32.OpenFolderDialog { Title = "Choose a folder to scan", InitialDirectory = model.Root ?? "" };
        if (dialog.ShowDialog(model.Owner) == true) model.Choose(dialog.FolderName);
        else model.Flash("Kept the same place");
    }
}
