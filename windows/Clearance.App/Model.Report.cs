using System.Windows;

namespace Clearance.App;

/// <summary>The Report tab's numbers, and saving or copying them.</summary>
sealed partial class Model
{
    SpaceReport? report;

    public SpaceReport? Report
    {
        get
        {
            if (Tree == null) return null;
            return report ??= SpaceReport.Make(Tree, ScannedAt, Drive?.Status, Duplicates, Growth, Unreadable, DateTime.Now);
        }
    }

    public void Copy(ReportSection section)
    {
        if (Report is not { } r) return;
        try
        {
            Clipboard.SetText(r.CopyText(section));
            Flash($"Copied {SpaceReport.Title(section).ToLowerInvariant()}");
        }
        catch (Exception) { Flash("Windows didn't let Clearance use the clipboard just now. Try again", problem: true); }
    }

    public void Export(bool pdf, string? to = null)
    {
        if (Report is not { } r) { Flash("Scan something first", problem: true); return; }
        var path = to;
        if (path == null)
        {
            var dialog = new Microsoft.Win32.SaveFileDialog
            {
                FileName = SpaceReport.FileName(DateTime.Now) + (pdf ? ".pdf" : ".csv"),
                Filter = pdf ? "PDF document|*.pdf" : "Spreadsheet (CSV)|*.csv",
                InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),
            };
            if (dialog.ShowDialog(Owner) != true) { Flash("Not saved"); return; }
            path = dialog.FileName;
        }
        try
        {
            if (pdf) File.WriteAllBytes(path, ReportPdf.Make(r));
            else File.WriteAllText(path, r.Csv(), new System.Text.UTF8Encoding(true));
            Flash($"Saved {Path.GetFileName(path)}");
            if (to == null) Native.Reveal(path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Flash($"Couldn't save there: {e.Message}", problem: true);
        }
    }

    /// <summary>The Growing tab saved as a Markdown file, made to be handed to Claude.</summary>
    public void ExportGrowth(string? to = null)
    {
        if (history.Snapshots.Count == 0) { Flash("Nothing recorded yet: growth is noted after each scan", problem: true); return; }
        var path = to;
        if (path == null)
        {
            var dialog = new Microsoft.Win32.SaveFileDialog
            {
                FileName = GrowthExport.FileName(DateTime.Now) + ".md",
                Filter = "Markdown (for Claude)|*.md",
                InitialDirectory = Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments),
            };
            if (dialog.ShowDialog(Owner) != true) { Flash("Not saved"); return; }
            path = dialog.FileName;
        }
        try
        {
            File.WriteAllText(path, GrowthExport.Markdown(history, Growth), new System.Text.UTF8Encoding(false));
            Flash($"Saved {Path.GetFileName(path)}");
            if (to == null) Native.Reveal(path);
        }
        catch (Exception e) when (e is IOException or UnauthorizedAccessException)
        {
            Flash($"Couldn't save there: {e.Message}", problem: true);
        }
    }
}
