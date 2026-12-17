using System.Diagnostics;
using System.Net.Http;
using System.Windows;
using System.Windows.Threading;

namespace Clearance.App;

/// <summary>
/// Keeps a long-running Clearance current: a few times a day it asks GitHub
/// for the newest version, and when there is one and the window is closed
/// (so nothing is interrupted) it hands over to the launcher, which fetches
/// it and reopens Clearance in the tray. Opening Clearance from the Start
/// menu always checks too.
/// </summary>
static class Updater
{
    public static string Feed =>
        Environment.GetEnvironmentVariable("CLEARANCE_FEED") is { Length: > 0 } feed ? feed
        : "https://github.com/screenersbear/storage-app/releases/download/windows-latest/";

    public static void Start(MainWindow window, Tray tray)
    {
        if (!File.Exists(Places.Launcher) || Places.Version == "dev") return;
        var timer = new DispatcherTimer { Interval = TimeSpan.FromHours(6) };
        timer.Tick += async (_, _) =>
        {
            if (window.IsVisible) return;
            var latest = await Latest();
            if (latest == null || latest == Places.Version) return;
            try
            {
                Process.Start(new ProcessStartInfo(Places.Launcher, "--background --after-quit") { UseShellExecute = false });
                tray.Quit();
            }
            catch (Exception) { }
        };
        timer.Start();
    }

    static async Task<string?> Latest()
    {
        try
        {
            if (!Feed.StartsWith("http", StringComparison.OrdinalIgnoreCase))
                return (await File.ReadAllTextAsync(Path.Combine(Feed, "version.txt"))).Trim();
            using var client = new HttpClient { Timeout = TimeSpan.FromSeconds(20) };
            client.DefaultRequestHeaders.UserAgent.ParseAdd("clearance-windows");
            var text = (await client.GetStringAsync(Feed + "version.txt")).Trim();
            return text.Length is > 6 and < 80 ? text : null;
        }
        catch (Exception) { return null; }
    }
}
