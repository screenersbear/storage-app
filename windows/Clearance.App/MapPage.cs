using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;

namespace Clearance.App;

/// <summary>
/// The Map tab: the size map on the left, the folder's list on the right,
/// and a dashed line joining a picked tile to its row.
/// </summary>
sealed class MapPage : Grid
{
    readonly Model model;
    public readonly MapView Map;
    readonly FolderList list;
    readonly Connector connector = new();
    readonly TextBlock where;

    public MapPage(Model model)
    {
        this.model = model;
        Map = new MapView(model);
        list = new FolderList(model);
        ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1.7, GridUnitType.Star) });
        ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(Theme.Gap) });
        ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star), MinWidth = 300 });

        var heading = new Grid { Margin = new Thickness(16, 14, 16, 8) };
        where = Ui.Label("Size map");
        heading.Children.Add(where);
        var hint = Ui.Label("Bigger = more contours");
        hint.HorizontalAlignment = HorizontalAlignment.Right;
        heading.Children.Add(hint);
        var mapGrid = new Grid();
        mapGrid.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
        mapGrid.RowDefinitions.Add(new RowDefinition());
        mapGrid.Children.Add(heading);
        var mapHolder = new Border { Child = Map, Margin = new Thickness(10, 0, 10, 10) };
        SetRow(mapHolder, 1);
        mapGrid.Children.Add(mapHolder);
        var mapPanel = Ui.Panel(mapGrid);
        Children.Add(mapPanel);
        SetColumn(list, 2);
        Children.Add(list);
        SetColumnSpan(connector, 3);
        Children.Add(connector);
        LayoutUpdated += (_, _) => PlaceConnector();
    }

    public void Update()
    {
        var focus = model.Focus;
        var depth = focus == null || model.Tree == null ? 0 : focus.Depth - model.Tree.Depth;
        where.Text = string.Join("\u2009", (depth == 0 ? "SIZE MAP" : $"SIZE MAP  \u203a  {focus!.Name.ToUpperInvariant()}").ToCharArray());
        Map.Refresh();
        list.Update();
    }

    void PlaceConnector()
    {
        Point? from = null, to = null;
        if (model.Picked is { } node && Map.RectOf(node) is { } rect && list.RowOf(node) is { IsVisible: true } row)
        {
            var a = Map.TranslatePoint(new Point(rect.Right - 4, rect.Top + rect.Height / 2), this);
            var b = row.TranslatePoint(new Point(2, row.ActualHeight / 2), this);
            var listTop = list.TranslatePoint(new Point(0, 0), this).Y;
            if (b.Y > listTop + 150 && b.Y < listTop + list.ActualHeight - 8) { from = a; to = b; }
        }
        connector.Set(from, to);
    }

    /// <summary>The dashed line from a picked tile to its row. It draws itself in when the pick changes.</summary>
    sealed class Connector : FrameworkElement
    {
        Point? from, to;
        double drawn = 1;
        DateTime started;

        public Connector() { IsHitTestVisible = false; }

        public void Set(Point? a, Point? b)
        {
            var changed = a.HasValue != from.HasValue || (b.HasValue && to.HasValue && Math.Abs(b.Value.Y - to.Value.Y) > 30);
            if (a == from && b == to) return;
            from = a; to = b;
            if (changed && a != null && Theme.MotionOn)
            {
                drawn = 0; started = DateTime.Now;
                CompositionTarget.Rendering -= Step; CompositionTarget.Rendering += Step;
            }
            InvalidateVisual();
        }

        void Step(object? sender, EventArgs e)
        {
            drawn = Math.Min((DateTime.Now - started).TotalSeconds / 0.5, 1);
            InvalidateVisual();
            if (drawn >= 1) CompositionTarget.Rendering -= Step;
        }

        protected override void OnRender(DrawingContext dc)
        {
            if (from is not { } a || to is not { } b) return;
            var mid = (a.X + b.X) / 2;
            var geometry = new PathGeometry(new[] { new PathFigure(a, new PathSegment[]
            {
                new BezierSegment(new Point(mid, a.Y), new Point(mid, b.Y), b, true),
            }, false) });
            var length = Math.Abs(b.X - a.X) + Math.Abs(b.Y - a.Y);
            var pen = new Pen(Theme.Phosphor, 1.3) { DashStyle = new DashStyle(new[] { 3.0, 3.0 }, 0), DashCap = PenLineCap.Round };
            if (drawn < 1)
            {
                // Draw-in: a single dash as long as the shown part, then a gap.
                var shown = Math.Max(length * drawn / 1.3, 0.01);
                pen = new Pen(Theme.Phosphor, 1.3) { DashStyle = new DashStyle(new[] { shown, 2000.0 }, 0) };
            }
            dc.DrawGeometry(null, pen, geometry);
            dc.DrawEllipse(Theme.Phosphor, null, a, 2.6, 2.6);
            if (drawn >= 1) dc.DrawEllipse(Theme.Phosphor, null, b, 2.6, 2.6);
        }
    }
}
