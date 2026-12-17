using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Interop;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

namespace Clearance.App;

/// <summary>
/// The window: header, tabs, the page for the tab, and the info bar. Closing
/// it keeps Clearance in the tray, where the quiet checks go on running.
/// </summary>
sealed class MainWindow : Window
{
    readonly Model model;
    readonly HeaderBar header;
    readonly WaveView wave = new();
    readonly PillButton[] tabs;
    readonly TextBlock status;
    public readonly MapPage MapPage;
    readonly DuplicatesView duplicates;
    readonly GrowthView growth;
    readonly ReportView report;
    readonly ScanningView scanning;
    readonly InfoBar info;
    public bool Quitting;
    public event Action? HiddenToTray;

    public MainWindow(Model model)
    {
        this.model = model;
        Title = "Clearance";
        // Fits smaller screens: never bigger than the space beside the taskbar.
        var room = SystemParameters.WorkArea;
        Width = Math.Min(1180, room.Width - 24); Height = Math.Min(800, room.Height - 24);
        MinWidth = Math.Min(980, Width); MinHeight = Math.Min(660, Height);
        Background = Theme.Ground;
        WindowStartupLocation = WindowStartupLocation.CenterScreen;
        UseLayoutRounding = true;
        try { Icon = BitmapFrame.Create(new Uri("pack://application:,,,/Assets/clearance.ico")); } catch (Exception) { }
        System.Windows.Media.TextOptions.SetTextFormattingMode(this, System.Windows.Media.TextFormattingMode.Ideal);

        header = new HeaderBar(model);
        tabs = new[]
        {
            new PillButton("Map", () => Go(Tab.Map)), new PillButton("Duplicates", () => Go(Tab.Duplicates)),
            new PillButton("Growing", () => Go(Tab.Growing)), new PillButton("Report", () => Go(Tab.Report)),
        };
        var tabRow = new StackPanel { Orientation = Orientation.Horizontal };
        foreach (var tab in tabs) tabRow.Children.Add(tab.With(new Thickness(0, 0, 12, 0)));
        status = Ui.Mono("", 12);
        status.HorizontalAlignment = HorizontalAlignment.Right;
        status.VerticalAlignment = VerticalAlignment.Center;
        status.Margin = new Thickness(12, 0, 2, 0);
        status.TextAlignment = TextAlignment.Right;
        var tabLine = new Grid();
        tabLine.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        tabLine.ColumnDefinitions.Add(new ColumnDefinition());
        tabLine.Children.Add(tabRow);
        Grid.SetColumn(status, 1);
        tabLine.Children.Add(status);

        MapPage = new MapPage(model);
        duplicates = new DuplicatesView(model);
        growth = new GrowthView(model);
        report = new ReportView(model);
        scanning = new ScanningView(model);
        var pages = new PageHost();
        foreach (UIElement page in new UIElement[] { MapPage, duplicates, growth, report, scanning }) pages.Children.Add(page);
        info = new InfoBar(model);

        // Stacked in order: header and tabs at the top, the info bar at the bottom, and the
        // page takes what's left. A DockPanel measures the bars first, so the page is always
        // given the room it really has and the info bar is never pushed off a short window.
        var stack = new DockPanel { Margin = new Thickness(22, 16, 22, 18), LastChildFill = true };
        DockPanel.SetDock(header, Dock.Top); stack.Children.Add(header);
        tabLine.Margin = new Thickness(0, 16, 0, 14);
        DockPanel.SetDock(tabLine, Dock.Top); stack.Children.Add(tabLine);
        info.Margin = new Thickness(0, 14, 0, 0);
        DockPanel.SetDock(info, Dock.Bottom); stack.Children.Add(info);
        stack.Children.Add(pages);
        wave.Width = 760; wave.Height = 200;
        wave.HorizontalAlignment = HorizontalAlignment.Right; wave.VerticalAlignment = VerticalAlignment.Top;
        var layout = new Grid();
        layout.Children.Add(wave);
        layout.Children.Add(stack);
        Content = layout;

        model.Changed += Update;
        SourceInitialized += (_, _) => Native.DarkTitleBar(new WindowInteropHelper(this).Handle);
        Activated += (_, _) => wave.Run(true);
        Deactivated += (_, _) => wave.Run(false);
        Closing += (_, e) =>
        {
            if (Quitting) return;
            e.Cancel = true;
            Hide();
            wave.Run(false);
            HiddenToTray?.Invoke();
        };
        KeyDown += Keys;
        var clock = new DispatcherTimer { Interval = TimeSpan.FromSeconds(15) };
        clock.Tick += (_, _) => ShowStatus();
        clock.Start();
        Update();
    }

    void Go(Tab tab)
    {
        model.Show(tab);
    }

    public void Bring()
    {
        Show();
        if (WindowState == WindowState.Minimized) WindowState = WindowState.Normal;
        Activate();
        Topmost = true; Topmost = false;   // to the front once, then back to normal
        Focus();
    }

    void Update()
    {
        header.Update();
        var ready = model.Phase == Phase.Ready;
        for (var i = 0; i < tabs.Length; i++) { tabs[i].IsOn = (int)model.Tab == i; tabs[i].IsEnabled = ready; }
        tabs[1].Text = model.Duplicates.Count > 0 ? $"Duplicates {model.Duplicates.Count}" : "Duplicates";
        tabs[2].Text = model.Growth.Count > 0 ? $"Growing {model.Growth.Count}" : "Growing";
        System.Windows.Automation.AutomationProperties.SetName(tabs[1], "Duplicates");
        System.Windows.Automation.AutomationProperties.SetName(tabs[2], "Growing");
        scanning.Visibility = ready ? Visibility.Collapsed : Visibility.Visible;
        MapPage.Visibility = ready && model.Tab == Tab.Map ? Visibility.Visible : Visibility.Hidden;
        duplicates.Visibility = ready && model.Tab == Tab.Duplicates ? Visibility.Visible : Visibility.Collapsed;
        growth.Visibility = ready && model.Tab == Tab.Growing ? Visibility.Visible : Visibility.Collapsed;
        report.Visibility = ready && model.Tab == Tab.Report ? Visibility.Visible : Visibility.Collapsed;
        if (!ready) scanning.Update();
        else switch (model.Tab)
        {
            case Tab.Map: MapPage.Update(); break;
            case Tab.Duplicates: duplicates.Update(); break;
            case Tab.Growing: growth.Update(); break;
            default: report.Update(); break;
        }
        // The path bar belongs to the map: on the other tabs it would show a path picked
        // somewhere else, with Recycle still live, so it steps aside and gives them the room.
        info.Visibility = !ready || model.Tab == Tab.Map ? Visibility.Visible : Visibility.Collapsed;
        info.Update();
        ShowStatus();
    }

    void ShowStatus()
    {
        if (model.FlashText is { } flash)
        {
            status.Text = flash;
            status.Foreground = model.FlashProblem ? Theme.Pale : Theme.Phosphor;
            status.FontWeight = FontWeights.SemiBold;
            return;
        }
        status.Foreground = Theme.Muted;
        status.FontWeight = FontWeights.Normal;
        status.Text = model.Refreshing ? "checking for changes\u2026"
                    : model.Searching ? "looking for duplicates\u2026"
                    : model.ScannedAt is { } at ? "scanned " + Ui.Ago(at) : "";
    }

    void Keys(object sender, KeyEventArgs e)
    {
        var ctrl = Keyboard.Modifiers.HasFlag(ModifierKeys.Control);
        var shift = Keyboard.Modifiers.HasFlag(ModifierKeys.Shift);
        if (ctrl && e.Key is >= Key.D1 and <= Key.D4 && model.Phase == Phase.Ready) { Go((Tab)(e.Key - Key.D1)); e.Handled = true; }
        else if (ctrl && e.Key == Key.E) { model.Export(pdf: !shift); e.Handled = true; }
        else if (e.Key == Key.F5) { model.Scan(); e.Handled = true; }
        else if (model.Tab != Tab.Map || model.Phase != Phase.Ready) return;
        else if (e.Key == Key.Back) { model.Up(); e.Handled = true; }
        else if (e.Key == Key.Enter && model.Picked is { } picked) { model.Open(picked); e.Handled = true; }
        else if (e.Key == Key.Delete && model.Picked != null) { model.TrashShown(); e.Handled = true; }
        else if (e.Key == Key.Escape) { model.Pick(null); e.Handled = true; }
    }
}

/// <summary>
/// Holds the pages. It takes whatever room is left after the header and the
/// info bar and never asks for more, so a tall page scrolls or clips inside
/// itself instead of growing the window's layout.
/// </summary>
sealed class PageHost : Grid
{
    public PageHost() { ClipToBounds = true; }

    protected override Size MeasureOverride(Size constraint)
    {
        base.MeasureOverride(constraint);
        return new Size(0, 0);
    }

}
