using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media.Effects;

namespace Clearance.App;

/// <summary>
/// The panel beside the map: the folder you're in, its total, and its
/// contents biggest first. Click a row to pick it, double-click a folder to
/// open it, and the arrow shows it in File Explorer.
/// </summary>
sealed class FolderList : Border
{
    const int MaxRows = 200;
    readonly Model model;
    readonly Border scope;
    readonly TextBlock path, total, items;
    readonly StackPanel rows = new();
    readonly ScrollViewer scroller;
    readonly Dictionary<Node, ListRow> rowFor = new();
    Node? shownFolder;
    long shownTotal = -1;

    public FolderList(Model model)
    {
        this.model = model;
        Background = Theme.PanelFill; BorderBrush = Theme.Faint; BorderThickness = new Thickness(1.2);
        CornerRadius = new CornerRadius(Theme.Corner); ClipToBounds = true;
        scope = Ui.Pill("Everything scanned");
        path = Ui.Text("", 16, Theme.Text, System.Windows.FontWeights.SemiBold);
        path.Margin = new Thickness(0, 12, 0, 0);
        total = Ui.Display("", 42, Theme.Phosphor);
        total.Effect = new DropShadowEffect { Color = Theme.PhosphorColor, BlurRadius = 12, ShadowDepth = 0, Opacity = 0.35 };
        items = Ui.Mono("", 12);
        var top = Ui.Column(scope, path, total, items);
        top.Margin = new Thickness(18, 18, 18, 10);
        scroller = new ScrollViewer { Content = rows, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, Margin = new Thickness(8, 0, 6, 10) };
        var grid = new Grid();
        grid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        grid.RowDefinitions.Add(new RowDefinition());
        grid.Children.Add(top);
        Grid.SetRow(scroller, 1);
        grid.Children.Add(scroller);
        Child = grid;
    }

    public FrameworkElement? RowOf(Node node) => rowFor.TryGetValue(node, out var row) ? row : null;

    public void Update()
    {
        var focus = model.Focus;
        if (focus == null) { rows.Children.Clear(); rowFor.Clear(); shownFolder = null; return; }
        var isRoot = focus == model.Tree;
        ((System.Windows.Controls.TextBlock)scope.Child).Text = string.Join("\u2009", (isRoot ? "EVERYTHING SCANNED" : "INSIDE THIS FOLDER").ToCharArray());
        path.Text = focus == model.Tree ? (PathText.Name(focus.Path) is { Length: > 0 } n ? n : focus.Path) : focus.Name;
        path.ToolTip = focus.Path;
        total.Inlines.Clear();
        total.Inlines.Add(new System.Windows.Documents.Run(SizeFormat.Text(focus.Allocated)));
        total.Inlines.Add(new System.Windows.Documents.Run(" used") { FontSize = 20, Foreground = Theme.Text });
        items.Text = SizeFormat.Items(focus.ItemCount) + (isRoot && model.Unreadable > 0 ? $"  \u00b7  {model.Unreadable} folders Windows wouldn't let it read" : "");
        if (focus != shownFolder || focus.Allocated != shownTotal) Rebuild(focus);
        foreach (var (node, row) in rowFor) row.Lit = node == model.Picked;
    }

    void Rebuild(Node focus)
    {
        shownFolder = focus; shownTotal = focus.Allocated;
        rows.Children.Clear(); rowFor.Clear();
        var children = focus.ChildrenBySize();
        var biggest = Math.Max(children.FirstOrDefault()?.Allocated ?? 1, 1);
        foreach (var child in children.Take(MaxRows))
        {
            var row = new ListRow(model, child, (double)child.Allocated / biggest);
            rowFor[child] = row;
            rows.Children.Add(row);
        }
        if (children.Count > MaxRows)
            rows.Children.Add(Ui.Mono($"and {children.Count - MaxRows} more, each smaller", 12).With(new Thickness(14, 8, 0, 8)));
        scroller.ScrollToTop();
    }
}

/// <summary>One row in the folder list.</summary>
sealed class ListRow : Grid
{
    readonly Model model;
    readonly Node node;
    readonly System.Windows.Shapes.Ellipse dot;
    bool lit;

    public ListRow(Model model, Node node, double share)
    {
        this.model = model; this.node = node;
        Margin = new Thickness(0, 1, 6, 1);
        Background = Theme.Clear;
        Cursor = Cursors.Hand;
        ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(24) });
        ColumnDefinitions.Add(new ColumnDefinition());
        ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
        dot = new System.Windows.Shapes.Ellipse { Width = 11, Height = 11, Stroke = Theme.Phosphor, StrokeThickness = 1.4, Margin = new Thickness(8, 0, 0, 0) };
        Children.Add(dot);
        var name = Ui.Text(node.Kind == NodeKind.SmallFiles ? $"Smaller files ({SizeFormat.Items(node.ItemCount)})" : node.Name,
                           14, Theme.Text, FontWeights.SemiBold);
        var column = Ui.Column(name, Ui.Bar(share, 150).With(new Thickness(0, 5, 0, 0)));
        column.Margin = new Thickness(6, 9, 12, 9);
        SetColumn(column, 1); Children.Add(column);
        var size = Ui.Mono(SizeFormat.Text(node.Allocated), 13, Theme.Text, FontWeights.SemiBold);
        size.Margin = new Thickness(0, 0, 12, 0);
        SetColumn(size, 2); Children.Add(size);
        if (node.Kind != NodeKind.SmallFiles)
        {
            var reveal = new RingButton(Ui.Icons.Reveal, $"Show {node.Name} in File Explorer", () =>
            {
                Native.Reveal(node.Path);
                model.Flash($"Showing {node.Name} in File Explorer");
            }, 30, showTitle: false) { VerticalAlignment = VerticalAlignment.Center };
            SetColumn(reveal, 3); Children.Add(reveal);
        }
        MouseEnter += (_, _) => Paint();
        MouseLeave += (_, _) => Paint();
        MouseLeftButtonDown += (_, e) =>
        {
            if (e.ClickCount >= 2) { if (node.IsFolder && node.Children.Count > 0) model.Open(node); else if (node.Kind == NodeKind.File) Native.Open(node.Path); }
            else if (model.Picked != node) model.Pick(node);
            e.Handled = true;
        };
        MouseRightButtonUp += (_, e) =>
        {
            if (node.Kind == NodeKind.SmallFiles) return;
            if (model.Picked != node) model.Pick(node);
            TileMenu.Show(model, node, this);
            e.Handled = true;
        };
        System.Windows.Automation.AutomationProperties.SetName(this, node.Name);
    }

    public bool Lit { set { if (lit == value) return; lit = value; Paint(); } }

    void Paint()
    {
        Background = lit ? Theme.LitTile : IsMouseOver ? Theme.GlowSoft : Theme.Clear;
        dot.Fill = lit ? Theme.Phosphor : Theme.Clear;
    }

    protected override System.Windows.Automation.Peers.AutomationPeer OnCreateAutomationPeer() =>
        new ClickPeer(this, () => model.Pick(node));
}
