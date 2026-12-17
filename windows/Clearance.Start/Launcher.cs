using System.Diagnostics;
using System.IO.Compression;
using System.Net.Http;

namespace Clearance.Start;

/// <summary>
/// What the Start menu, the desktop and sign-in open. It keeps Clearance up
/// to date, then opens it:
///   1. Clearance already open? It's brought to the front, and that's all.
///   2. A newer version on GitHub? It's fetched into versions\&lt;id&gt; and used
///      from now on; the two newest are kept. No internet: the one here opens.
///   3. Clearance opens.
///
///   Clearance.Start.exe [--background]     open (or bring up) Clearance
///   Clearance.Start.exe --install          first install: fetch the newest version, don't open
///   Clearance.Start.exe --after-quit ...   used by Clearance to update itself while in the tray
/// </summary>
static class Launcher
{
    const int Keep = 2;
    static readonly string Here = Path.GetDirectoryName(Environment.ProcessPath ?? AppContext.BaseDirectory)!;
    static readonly string Data = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Clearance");

    static string Feed =>
        Environment.GetEnvironmentVariable("CLEARANCE_FEED") is { Length: > 0 } feed ? feed.TrimEnd('/', '\\') + (feed.StartsWith("http", StringComparison.OrdinalIgnoreCase) ? "/" : "\\")
        : "https://github.com/screenersbear/storage-app/releases/download/windows-latest/";

    [STAThread]
    static int Main(string[] args)
    {
        var install = args.Contains("--install");
        var passOn = args.Where(a => a is not ("--install" or "--after-quit")).ToArray();
        Tidy();
        if (args.Contains("--after-quit")) WaitForQuit();
        else if (!install && IsRunning()) return Open(Current(), passOn);

        var current = Current();
        var latest = Latest(TimeSpan.FromSeconds(install ? 60 : 5));
        if (latest != null && (latest != current || !File.Exists(AppExe(current))))
        {
            var ok = passOn.Contains("--background") || install
                ? Fetch(latest)
                : Splash.While("Updating Clearance\u2026", () => Fetch(latest));
            if (ok) current = latest;
        }
        if (!File.Exists(AppExe(current)))
        {
            Log("no version to open");
            if (install) { Console.Error.WriteLine("Clearance couldn't be fetched."); return 1; }
            MessageBox.Show("Clearance couldn't be fetched from GitHub. Check the internet connection and open it again.", "Clearance");
            return 1;
        }
        return install ? 0 : Open(current, passOn);
    }

    static string Current() => Read(Path.Combine(Here, "current.txt"));
    static string AppExe(string id) => Path.Combine(Here, "versions", id, "Clearance.exe");

    static bool IsRunning()
    {
        try { using var m = Mutex.OpenExisting("Local\\Clearance.App"); return true; }
        catch (Exception) { return false; }
    }

    static void WaitForQuit()
    {
        var end = DateTime.Now.AddSeconds(30);
        while (IsRunning() && DateTime.Now < end) Thread.Sleep(250);
    }

    static int Open(string id, string[] args)
    {
        var exe = AppExe(id);
        if (!File.Exists(exe)) return 1;
        var start = new ProcessStartInfo(exe) { UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(exe)! };
        foreach (var arg in args) start.ArgumentList.Add(arg);
        Process.Start(start);
        return 0;
    }

    /// <summary>The newest version's id, waiting a few seconds at most on a slow network.</summary>
    static string? Latest(TimeSpan wait)
    {
        try
        {
            var text = Feed.StartsWith("http", StringComparison.OrdinalIgnoreCase)
                ? Client(wait).GetStringAsync(Feed + "version.txt").GetAwaiter().GetResult()
                : File.ReadAllText(Feed + "version.txt");
            text = text.Trim();
            return text.Length is > 6 and < 80 && text.All(char.IsLetterOrDigit) ? text : null;
        }
        catch (Exception e) { Log("couldn't check for a new version: " + e.Message); return null; }
    }

    static HttpClient Client(TimeSpan wait)
    {
        var client = new HttpClient { Timeout = wait };
        client.DefaultRequestHeaders.UserAgent.ParseAdd("clearance-windows");
        return client;
    }

    /// <summary>Fetches a version into versions\&lt;id&gt;. Half-fetched versions are never used.</summary>
    static bool Fetch(string id)
    {
        var versions = Path.Combine(Here, "versions");
        var partial = Path.Combine(versions, id + ".partial");
        var zip = Path.Combine(Path.GetTempPath(), $"clearance-{id}.zip");
        try
        {
            Directory.CreateDirectory(versions);
            if (Feed.StartsWith("http", StringComparison.OrdinalIgnoreCase))
            {
                using var answer = Client(TimeSpan.FromMinutes(5)).GetStreamAsync(Feed + "Clearance-windows.zip").GetAwaiter().GetResult();
                using var file = File.Create(zip);
                answer.CopyTo(file);
            }
            else File.Copy(Feed + "Clearance-windows.zip", zip, true);
            if (Directory.Exists(partial)) Directory.Delete(partial, true);
            ZipFile.ExtractToDirectory(zip, partial);
            if (!File.Exists(Path.Combine(partial, "Clearance.exe"))) throw new InvalidDataException("the download has no Clearance.exe");
            var target = Path.Combine(versions, id);
            if (Directory.Exists(target)) Directory.Delete(target, true);
            Directory.Move(partial, target);
            File.WriteAllText(Path.Combine(Here, "current.txt"), id);
            ReplaceSelf(Path.Combine(target, "Clearance.Start.exe"));
            Prune(versions, id);
            Log("now on " + id);
            return true;
        }
        catch (Exception e)
        {
            Log($"couldn't fetch {id}: {e.Message}");
            try { if (Directory.Exists(partial)) Directory.Delete(partial, true); } catch (Exception) { }
            return false;
        }
        finally { try { File.Delete(zip); } catch (Exception) { } }
    }

    /// <summary>A running program can be renamed but not overwritten, so the old launcher steps aside.</summary>
    static void ReplaceSelf(string fresh)
    {
        var self = Environment.ProcessPath;
        if (self == null || !File.Exists(fresh)) return;
        if (File.Exists(self) && new FileInfo(self).Length == new FileInfo(fresh).Length &&
            File.ReadAllBytes(self).AsSpan().SequenceEqual(File.ReadAllBytes(fresh))) return;
        var old = self + ".old";
        if (File.Exists(old)) File.Delete(old);
        File.Move(self, old);
        File.Copy(fresh, self);
    }

    static void Prune(string versions, string current)
    {
        var keep = Directory.GetDirectories(versions)
            .Where(d => !d.EndsWith(".partial", StringComparison.Ordinal))
            .OrderByDescending(d => PathIs(d, current)).ThenByDescending(Directory.GetCreationTimeUtc)
            .Skip(Keep);
        foreach (var dir in keep) { try { Directory.Delete(dir, true); } catch (Exception) { } }
    }

    static bool PathIs(string dir, string id) => Path.GetFileName(dir) == id;

    static void Tidy()
    {
        try { var old = (Environment.ProcessPath ?? "") + ".old"; if (File.Exists(old)) File.Delete(old); } catch (Exception) { }
    }

    static string Read(string path)
    {
        try { return File.ReadAllText(path).Trim(); } catch (Exception) { return ""; }
    }

    static void Log(string words)
    {
        try
        {
            Directory.CreateDirectory(Data);
            File.AppendAllText(Path.Combine(Data, "update.log"), $"{DateTime.Now:yyyy-MM-dd HH:mm:ss}  {words}\r\n");
        }
        catch (Exception) { }
    }
}
