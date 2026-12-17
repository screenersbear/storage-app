using System.Text;
using Clearance.Core;

namespace Clearance.Tests;

static class ReportTests
{
    static SpaceReport Sample()
    {
        var root = new Node(@"C:\Users\him", NodeKind.Folder);
        var photos = new Node("Photos", NodeKind.Folder);
        photos.AddChild(new Node("set.zip", NodeKind.File) { Size = 180_000_000, Allocated = 180_000_000 });
        photos.RecomputeTotals();
        var video = new Node("=Video", NodeKind.Folder);
        video.AddChild(new Node("Smaller files", NodeKind.SmallFiles) { Size = 50_000_000, Allocated = 50_000_000, ItemCount = 3 });
        video.RecomputeTotals();
        root.AddChild(photos); root.AddChild(video); root.RecomputeTotals();
        var dupes = new[] { new DuplicateSet("k", 180_000_000, 180_000_000, new() { @"C:\Users\him\Photos\set.zip", @"C:\Users\him\Downloads\set - Copy.zip" }) };
        var growth = new[] { new GrowthFlag(@"C:\Users\him\Photos", 0, 2_000_000_000, new DateTime(2026, 12, 10)) };
        return SpaceReport.Make(root, new DateTime(2026, 12, 17, 9, 0, 0), CapacityStatus.Evaluate(500_000_000_000, 47_000_000_000),
                                dupes, growth, 0, new DateTime(2026, 12, 17, 9, 5, 0));
    }

    [Test] static void CsvHasHeaderRowsAndFormulaGuard()
    {
        var csv = Sample().Csv();
        Check.True(csv.StartsWith("Section,Name,Path,Bytes on disk,Size,Share of scan (%),Items\r\n"), "header");
        Check.True(csv.Contains("Top level,Photos,"), "top level row");
        Check.True(csv.Contains("'=Video"), "formula guard");
        Check.True(csv.Contains("Duplicate copy,set - Copy.zip"), "duplicate row");
        Check.Equal("\"a,b\"", SpaceReport.CsvField("a,b"));
        Check.Equal("-12", SpaceReport.CsvField("-12"));
    }

    [Test] static void CopyTextListsNamesSizesAndPaths()
    {
        var text = Sample().CopyText(ReportSection.BiggestFiles);
        Check.True(text.StartsWith(@"Biggest files in C:\Users\him (Clearance, 2026-12-17)"), "header: " + text);
        Check.True(text.Contains("1. set.zip, 180 MB\r\n   C:\\Users\\him\\Photos\\set.zip"), "item and path");
        var dupes = Sample().CopyText(ReportSection.Duplicates);
        Check.True(dupes.Contains("2 copies of 180 MB each, 180 MB extra"), "duplicates line");
        Check.True(Sample().CopyText(ReportSection.Growth).Contains("+2 GB since 2026-12-10"), "growth line");
    }

    [Test] static void PagesNeverEndOnATitle()
    {
        var items = Sample().PrintItems();
        var pages = SpaceReport.Paginate(items, 100, 1000);
        Check.True(pages.All(p => p[^1] is not PrintItem.Section || p == pages[^1]), "no page ends on a title");
        Check.Equal(items.Count, pages.Sum(p => p.Count), "every line placed");
    }

    [Test] static void PdfIsAValidLetterDocument()
    {
        var bytes = ReportPdf.Make(Sample());
        var text = Encoding.Latin1.GetString(bytes);
        Check.True(text.StartsWith("%PDF-1.4"), "PDF header");
        Check.True(text.TrimEnd().EndsWith("%%EOF"), "PDF end");
        Check.True(text.Contains("/MediaBox [0 0 612 792]"), "Letter pages");
        Check.True(text.Contains("(set.zip) Tj"), "a file name is on the page");
        Check.True(text.Contains("Page 1 of 1"), "footer");
        var xref = int.Parse(text[(text.LastIndexOf("startxref") + 10)..].Split('\n')[0]);
        Check.True(text[xref..].StartsWith("xref"), "the cross-reference table is where it says");
    }

    [Test] static void TextIsCutToFit()
    {
        var cut = PdfFonts.FitMiddle(@"C:\Users\him\Pictures\2026\Shoots\Final selects\set.zip", PdfFont.Mono, 8, 120);
        Check.True(cut.Contains("...") && cut.EndsWith("set.zip"), cut);
        Check.True(PdfFonts.Width(cut, PdfFont.Mono, 8) <= 120, "fits");
    }
}
