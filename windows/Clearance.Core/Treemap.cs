namespace Clearance.Core;

/// <summary>A plain rectangle, so the layout maths works without any UI framework.</summary>
public readonly record struct MapRect(double X, double Y, double Width, double Height)
{
    public double Area => Width * Height;
    public double ShortSide => Math.Min(Width, Height);
    public bool Contains(double x, double y) => x >= X && y >= Y && x < X + Width && y < Y + Height;
}

/// <summary>One tile of the map: which item, and where it sits.</summary>
public readonly record struct MapTile<TId>(TId Id, MapRect Rect);

/// <summary>
/// Squarified treemap layout (Bruls, Huizing and van Wijk): tiles keep close
/// to square, so sizes are easy to compare by eye.
/// </summary>
public static class Treemap
{
    /// <summary>Lays out items (any order) inside bounds. Items with no size are left out.</summary>
    public static List<MapTile<TId>> Layout<TId>(IEnumerable<(TId Id, double Value)> items, MapRect bounds)
    {
        var positive = items.Where(i => i.Value > 0).OrderByDescending(i => i.Value).ToList();
        var total = positive.Sum(i => i.Value);
        var tiles = new List<MapTile<TId>>();
        if (total <= 0 || bounds.Area <= 0) return tiles;
        var scale = bounds.Area / total;
        var scaled = positive.Select(i => (i.Id, Area: i.Value * scale)).ToList();

        var free = bounds;
        var row = new List<(TId Id, double Area)>();
        var index = 0;
        while (index < scaled.Count)
        {
            var item = scaled[index];
            var side = free.ShortSide;
            var withItem = new List<(TId Id, double Area)>(row) { item };
            if (row.Count == 0 || Worst(withItem, side) <= Worst(row, side))
            {
                row.Add(item);
                index++;
            }
            else
            {
                Place(row, ref free, tiles);
                row.Clear();
            }
        }
        if (row.Count > 0) Place(row, ref free, tiles);
        return tiles;
    }

    /// <summary>The worst width-to-height ratio in a row laid along a side.</summary>
    static double Worst<TId>(List<(TId Id, double Area)> row, double side)
    {
        var sum = row.Sum(r => r.Area);
        if (sum <= 0 || side <= 0) return double.PositiveInfinity;
        var largest = row.Max(r => r.Area);
        var smallest = row.Min(r => r.Area);
        var sq = side * side;
        return Math.Max(sq * largest / (sum * sum), sum * sum / (sq * smallest));
    }

    /// <summary>Places a finished row along the short side and shrinks the free space.</summary>
    static void Place<TId>(List<(TId Id, double Area)> row, ref MapRect free, List<MapTile<TId>> tiles)
    {
        var sum = row.Sum(r => r.Area);
        if (sum <= 0) return;
        if (free.Width >= free.Height)
        {
            var columnWidth = free.Height > 0 ? sum / free.Height : 0;
            var y = free.Y;
            foreach (var item in row)
            {
                var height = columnWidth > 0 ? item.Area / columnWidth : 0;
                tiles.Add(new MapTile<TId>(item.Id, new MapRect(free.X, y, columnWidth, height)));
                y += height;
            }
            free = new MapRect(free.X + columnWidth, free.Y, Math.Max(free.Width - columnWidth, 0), free.Height);
        }
        else
        {
            var rowHeight = free.Width > 0 ? sum / free.Width : 0;
            var x = free.X;
            foreach (var item in row)
            {
                var width = rowHeight > 0 ? item.Area / rowHeight : 0;
                tiles.Add(new MapTile<TId>(item.Id, new MapRect(x, free.Y, width, rowHeight)));
                x += width;
            }
            free = new MapRect(free.X, free.Y + rowHeight, free.Width, Math.Max(free.Height - rowHeight, 0));
        }
    }

    /// <summary>
    /// Keeps the biggest items and folds the rest into one "everything else"
    /// entry, so the map never fills with slivers too thin to see.
    /// </summary>
    public static List<(TId Id, double Value)> Limit<TId>(IEnumerable<(TId Id, double Value)> items,
                                                          int maxCount, double minShare, TId other)
    {
        var sorted = items.Where(i => i.Value > 0).OrderByDescending(i => i.Value).ToList();
        var total = sorted.Sum(i => i.Value);
        var kept = new List<(TId Id, double Value)>();
        if (total <= 0) return kept;
        var rest = 0.0;
        foreach (var item in sorted)
        {
            if (kept.Count < maxCount && item.Value / total >= minShare) kept.Add(item);
            else rest += item.Value;
        }
        if (rest > 0) kept.Add((other, rest));
        return kept;
    }

    /// <summary>How many contour lines a folder tile gets: bigger folders get more, 2 to 8.</summary>
    public static int ContourCount(long size, long largest)
    {
        var share = largest > 0 ? (double)size / largest : 0;
        return (int)Math.Round(2 + 6 * Math.Sqrt(Math.Clamp(share, 0, 1)), MidpointRounding.AwayFromZero);
    }
}
