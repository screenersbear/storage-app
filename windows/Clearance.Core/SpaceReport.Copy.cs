namespace Clearance.Core;

/// <summary>The report's sections, in order.</summary>
public enum ReportSection { TopLevel, BiggestFolders, BiggestFiles, Duplicates, Growth }

/// <summary>
/// One section of the report as plain text, for the clipboard: a short
/// header, then each item with its size on one line and its full path under it.
/// </summary>
public sealed partial class SpaceReport
{
    public static string Title(ReportSection section) => section switch
    {
        ReportSection.TopLevel => "Top level",
        ReportSection.BiggestFolders => "Biggest folders",
        ReportSection.BiggestFiles => "Biggest files",
        ReportSection.Duplicates => "Duplicates",
        _ => "Growing fast",
    };

    public string CopyText(ReportSection section)
    {
        var header = $"{Title(section)} in {ScanRoot} (Clearance, {Day(MadeAt)})";
        var lines = new List<string>();
        void Entries(List<Entry> list)
        {
            for (var i = 0; i < list.Count; i++)
            {
                lines.Add($"{i + 1}. {list[i].Name}, {SizeFormat.Text(list[i].Bytes)}");
                lines.Add($"   {list[i].Path}");
            }
        }
        switch (section)
        {
            case ReportSection.TopLevel: Entries(TopLevel); break;
            case ReportSection.BiggestFolders: Entries(BiggestFolders); break;
            case ReportSection.BiggestFiles: Entries(BiggestFiles); break;
            case ReportSection.Duplicates:
                if (Duplicates.Count > 0) header += $": {SizeFormat.Text(DuplicateWaste)} in extra copies";
                for (var i = 0; i < Duplicates.Count; i++)
                {
                    var set = Duplicates[i];
                    lines.Add($"{i + 1}. {PathText.Name(set.Paths.FirstOrDefault() ?? "")}, {set.Paths.Count} copies of " +
                              $"{SizeFormat.Text(set.AllocatedEach)} each, {SizeFormat.Text(set.Wasted)} extra");
                    lines.AddRange(set.Paths.Select(p => "   " + p));
                }
                break;
            case ReportSection.Growth:
                for (var i = 0; i < Growth.Count; i++)
                {
                    var flag = Growth[i];
                    lines.Add($"{i + 1}. {PathText.Name(flag.Path)}, {SizeFormat.Growth(flag.Growth)} since {Day(flag.Since)} (now {SizeFormat.Text(flag.NewSize)})");
                    lines.Add($"   {flag.Path}");
                }
                break;
        }
        if (lines.Count == 0)
            lines.Add(section is ReportSection.Duplicates or ReportSection.Growth ? "None found." : "Nothing here.");
        return string.Join("\r\n", new[] { header, "" }.Concat(lines)) + "\r\n";
    }
}
