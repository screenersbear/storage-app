namespace Clearance.Core;

/// <summary>One line of the printed report. Heights are in points.</summary>
public abstract record PrintItem
{
    public sealed record Section(string Title, string Note) : PrintItem;
    public sealed record Line(int Rank, SpaceReport.Entry Entry) : PrintItem;
    public sealed record Duplicate(DuplicateSet Set) : PrintItem;
    public sealed record Grow(GrowthFlag Flag) : PrintItem;
    public sealed record Nothing(string Text) : PrintItem;

    public double Height => this switch
    {
        Section => 40,
        Line or Grow => 27,
        // A line for the file, then one small line per copy (up to four).
        Duplicate d => 22 + 9 * Math.Min(d.Set.Paths.Count, 4),
        _ => 24,
    };
}

/// <summary>The printed report as a list of lines, and how they fall onto pages.</summary>
public sealed partial class SpaceReport
{
    public List<PrintItem> PrintItems()
    {
        var items = new List<PrintItem>();
        void List(string title, string note, List<Entry> entries, string empty)
        {
            items.Add(new PrintItem.Section(title, note));
            if (entries.Count == 0) { items.Add(new PrintItem.Nothing(empty)); return; }
            for (var i = 0; i < entries.Count; i++) items.Add(new PrintItem.Line(i + 1, entries[i]));
        }
        List("Top level", $"What sits directly inside {ScanRoot}", TopLevel, "Nothing here.");
        List("Biggest folders", "At any depth. A folder that only wraps one bigger folder is left out.", BiggestFolders, "No folders.");
        List("Biggest files", "Single files anywhere in the scan", BiggestFiles, "No files.");
        items.Add(new PrintItem.Section("Duplicates",
            Duplicates.Count == 0 ? "Files with the same content" : $"{SizeFormat.Text(DuplicateWaste)} in extra copies"));
        if (Duplicates.Count == 0) items.Add(new PrintItem.Nothing("None found yet. Run Find on the Duplicates tab."));
        else items.AddRange(Duplicates.Select(d => new PrintItem.Duplicate(d)));
        items.Add(new PrintItem.Section("Growing fast", "Up a gigabyte or more this week"));
        if (Growth.Count == 0) items.Add(new PrintItem.Nothing("Nothing is ballooning."));
        else items.AddRange(Growth.Select(g => new PrintItem.Grow(g)));
        return items;
    }

    /// <summary>
    /// Splits lines onto pages: the first page has less room (it carries the
    /// summary). A section title never ends a page on its own.
    /// </summary>
    public static List<List<PrintItem>> Paginate(List<PrintItem> items, double firstPage, double otherPages)
    {
        var pages = new List<List<PrintItem>> { new() };
        var room = firstPage;
        for (var i = 0; i < items.Count; i++)
        {
            var item = items[i];
            var needed = item.Height;
            if (item is PrintItem.Section && i + 1 < items.Count) needed += items[i + 1].Height;
            if (needed > room && pages[^1].Count > 0) { pages.Add(new()); room = otherPages; }
            pages[^1].Add(item);
            room -= item.Height;
        }
        return pages;
    }
}
