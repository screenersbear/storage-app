namespace Clearance.App;

/// <summary>What Clearance remembers between runs. Kept in %LOCALAPPDATA%\Clearance\data\settings.json.</summary>
sealed class Settings
{
    /// <summary>The folder or drive scanned last; the window opens straight onto it.</summary>
    public string? LastRoot { get; set; }
    public bool NotificationsOn { get; set; } = true;
    /// <summary>How often the quiet background check runs.</summary>
    public double CheckEveryHours { get; set; } = 4;
    /// <summary>Files smaller than this are left out of the duplicate search.</summary>
    public long DuplicateMinimumMB { get; set; } = 50;
    /// <summary>True once the "still in the tray" note has been shown.</summary>
    public bool ToldAboutTray { get; set; }
}

/// <summary>The duplicate results kept between runs, per scanned folder.</summary>
sealed class SavedDuplicates
{
    public List<DuplicateSet> Sets { get; set; } = new();
    public DateTime? RanAt { get; set; }
}

/// <summary>Where the app's files live, and its own version.</summary>
static class Places
{
    /// <summary>The installed app folder (Developer\clearance), where the launcher keeps its versions.</summary>
    public static string AppFolder
    {
        get
        {
            var here = AppContext.BaseDirectory.TrimEnd('\\', '/');
            var parent = Path.GetDirectoryName(here);
            // versions\<id>\Clearance.exe: the app folder is two levels up.
            if (parent != null && Path.GetFileName(parent).Equals("versions", StringComparison.OrdinalIgnoreCase))
                return Path.GetDirectoryName(parent) ?? here;
            return here;
        }
    }

    /// <summary>The launcher that keeps Clearance up to date, if this copy was installed.</summary>
    public static string Launcher => Path.Combine(AppFolder, "Clearance.Start.exe");

    /// <summary>The version id written by the build (the commit it was made from).</summary>
    public static string Version
    {
        get
        {
            try { return File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "version.txt")).Trim(); }
            catch (Exception) { return "dev"; }
        }
    }
}
