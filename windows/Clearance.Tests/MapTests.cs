using Clearance.Core;

namespace Clearance.Tests;

static class MapTests
{
    [Test] static void TilesFillTheMapInProportion()
    {
        var items = new[] { ("a", 60.0), ("b", 30.0), ("c", 10.0) };
        var tiles = Treemap.Layout(items, new MapRect(0, 0, 200, 100));
        Check.Equal(3, tiles.Count);
        Check.Near(20000, tiles.Sum(t => t.Rect.Area), 0.01, "total area");
        Check.Near(12000, tiles.First(t => t.Id == "a").Rect.Area, 0.01, "a's area");
        foreach (var t in tiles)
            Check.True(t.Rect.X >= -0.001 && t.Rect.Y >= -0.001 && t.Rect.X + t.Rect.Width <= 200.001 && t.Rect.Y + t.Rect.Height <= 100.001, "inside bounds");
    }

    [Test] static void EmptyItemsAreLeftOut()
    {
        Check.Equal(0, Treemap.Layout(new[] { ("a", 0.0) }, new MapRect(0, 0, 10, 10)).Count);
        Check.Equal(1, Treemap.Layout(new[] { ("a", 0.0), ("b", 2.0) }, new MapRect(0, 0, 10, 10)).Count);
    }

    [Test] static void SliversFoldIntoEverythingElse()
    {
        var items = Enumerable.Range(0, 100).Select(i => (i.ToString(), i == 0 ? 10_000.0 : 1.0));
        var limited = Treemap.Limit(items, 60, 0.002, "rest");
        Check.Equal(2, limited.Count);
        Check.Equal("rest", limited[1].Id);
        Check.Near(99, limited[1].Value, 0.001);
    }

    [Test] static void BiggerFoldersGetMoreContours()
    {
        Check.Equal(8, Treemap.ContourCount(100, 100));
        Check.Equal(2, Treemap.ContourCount(0, 100));
        Check.True(Treemap.ContourCount(25, 100) < Treemap.ContourCount(81, 100), "more for bigger");
    }
}
