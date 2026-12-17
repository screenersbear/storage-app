using System.Windows;

namespace Clearance.App;

/// <summary>
/// Starts Clearance: one copy at a time (opening it again brings the window
/// forward), the tray icon, the quiet checks and the window.
///
///   Clearance.exe                         open the window
///   Clearance.exe --background            start in the tray (sign-in, after an update)
///   Clearance.exe clearance://...         from App Hub: same as opening
/// The build's test run adds: --scan-root, --pick, --shots-to, --export-report-to, --exit-after.
/// </summary>
static class Program
{
    const string ShowSignal = "Local\\Clearance.Show";

    [STAThread]
    static int Main(string[] args)
    {
        AppDomain.CurrentDomain.UnhandledException += (_, e) => Crash(e.ExceptionObject as Exception);
        try { return Run(args); }
        catch (Exception e) { Crash(e); throw; }
    }

    /// <summary>Writes what went wrong to %LOCALAPPDATA%\Clearance\crash.log, so the next fix knows where to look.</summary>
    static void Crash(Exception? e)
    {
        try
        {
            var folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Clearance");
            Directory.CreateDirectory(folder);
            File.AppendAllText(Path.Combine(folder, "crash.log"), $"{DateTime.Now:yyyy-MM-dd HH:mm:ss}  {Places.Version}\r\n{e}\r\n\r\n");
        }
        catch (Exception) { }
    }

    static int Run(string[] args)
    {
        var options = CiOptions.Parse(args);
        var name = options.IsTestRun ? "Local\\Clearance.App.Test" : "Local\\Clearance.App";
        using var single = new Mutex(true, name, out var first);
        if (!first)
        {
            try { using var show = EventWaitHandle.OpenExisting(ShowSignal); show.Set(); } catch (Exception) { }
            return 0;
        }
        using var signal = new EventWaitHandle(false, EventResetMode.AutoReset, options.IsTestRun ? ShowSignal + ".Test" : ShowSignal);

        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        app.DispatcherUnhandledException += (_, e) =>
        {
            // A slip in one view shouldn't close the app (and the tray's checks with it): note it and carry on.
            Crash(e.Exception);
            e.Handled = true;
        };
        Styles.Load(app);
        var model = Model.Shared;
        var window = new MainWindow(model);
        model.Owner = window;
        model.Start(options.ScanRoot);
        using var tray = new Tray(model, window);
        model.StartChecks();
        Updater.Start(window, tray);

        var listener = new Thread(() =>
        {
            while (signal.WaitOne()) app.Dispatcher.BeginInvoke(window.Bring);
        }) { IsBackground = true, Name = "Show signal" };
        listener.Start();

        if (!options.Background) window.Show();
        if (options.IsTestRun) _ = new CiDriver(model, window, tray, options).Run();
        app.Run();
        return 0;
    }
}
