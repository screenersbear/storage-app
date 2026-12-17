using System.Globalization;

namespace Clearance.Core;

/// <summary>Every line of the report as CSV, for a spreadsheet.</summary>
public sealed partial class SpaceReport
{
    public string Csv()
    {
        var us = CultureInfo.InvariantCulture;
        var rows = new List<string[]> { new[] { "Section", "Name", "Path", "Bytes on disk", "Size", "Share of scan (%)", "Items" } };
        void Add(string section, IEnumerable<Entry> entries)
        {
            foreach (var e in entries)
                rows.Add(new[] { section, e.Name, e.Path, e.Bytes.ToString(us), SizeFormat.Text(e.Bytes),
                                 (e.Share * 100).ToString("0.0", us), e.IsFolder ? e.Items.ToString(us) : "" });
        }
        rows.Add(new[] { "Scanned", ScanRoot, ScanRoot, ScannedTotal.ToString(us), SizeFormat.Text(ScannedTotal), "100.0", ItemCount.ToString(us) });
        if (Capacity != null)
            rows.Add(new[] { "Free space", "Disk", "", Capacity.Free.ToString(us), SizeFormat.Text(Capacity.Free), "", "" });
        Add("Top level", TopLevel);
        Add("Biggest folder", BiggestFolders);
        Add("Biggest file", BiggestFiles);
        foreach (var set in Duplicates)
            for (var i = 0; i < set.Paths.Count; i++)
                rows.Add(new[] { "Duplicate copy", PathText.Name(set.Paths[i]), set.Paths[i], set.AllocatedEach.ToString(us),
                                 SizeFormat.Text(set.AllocatedEach), "", i == 0 ? "first" : "extra" });
        foreach (var flag in Growth)
            rows.Add(new[] { "Growing", PathText.Name(flag.Path), flag.Path, flag.Growth.ToString(us), SizeFormat.Text(flag.Growth) + " more", "", "" });
        return string.Join("\r\n", rows.Select(r => string.Join(",", r.Select(CsvField)))) + "\r\n";
    }

    /// <summary>Quotes a field when needed, and keeps spreadsheets from reading a name as a formula.</summary>
    public static string CsvField(string text)
    {
        var safe = text;
        if (safe.Length > 0 && "=+-@".Contains(safe[0]) && !double.TryParse(safe, NumberStyles.Float, CultureInfo.InvariantCulture, out _))
            safe = "'" + safe;
        if (safe.IndexOfAny(new[] { ',', '"', '\n', '\r' }) >= 0) return "\"" + safe.Replace("\"", "\"\"") + "\"";
        return safe;
    }
}
