using Clearance.Core;

namespace Clearance.Tests;

static class AppFilesTests
{
    const string Home = @"C:\Users\him";

    static AppFiles Files(params string[] markers) =>
        new(Home, p => markers.Contains(p, StringComparer.OrdinalIgnoreCase));

    [Test] static void FilesThatAppsLoadAreNotSpareCopies()
    {
        foreach (var path in new[]
        {
            @"C:\Windows\System32\big.bin", @"C:\Program Files\Editor\presets.dat", @"c:\program files (x86)\Sync\sync.exe",
            @"C:\ProgramData\Tool\cache.bin", @"D:\$Recycle.Bin\S-1\old.zip", @"D:\XboxGames\Game\data.pak",
            Home + @"\AppData\Local\App\resources.pak", @"D:\SteamLibrary\steamapps\common\Game\data.pak",
            Home + @"\Documents\site\node_modules\tool\big.bin", @"K:\py\Lib\site-packages\cv2\data.xml",
            Home + @"\.nuget\packages\a\1.0\a.nupkg", Home + @"\Videos\CacheClip\audio\a.pfl",
            @"D:\Tools\Portable\avcodec.DLL", Home + @"\Downloads\unpacked\tool.node",
        })
            Check.True(Files().BelongsToAnApp(path), path + " belongs to an app");
    }

    [Test] static void HisOwnFilesStillCount()
    {
        foreach (var path in new[]
        {
            Home + @"\Downloads\Installers\Resolve.exe", Home + @"\Downloads\IMG_1 (2).JPG", Home + @"\Documents\Windows\notes.pdf",
            Home + @"\My Drive\Photos\one.jpg", @"K:\2025\Session\one.cr3", @"K:\one.cr3", @"D:\Program notes\a.pdf",
            @"\\nas\Photos\one.raw",
        })
            Check.True(!Files().BelongsToAnApp(path), path + " is his own");
    }

    [Test] static void ProjectsAndUnpackedAppsAreLeftAlone()
    {
        var files = Files(Home + @"\Developer\game\.git", @"D:\Tools\Electron\icudtl.dat", Home + @"\.git", @"C:\Users\.git", @"K:\.git");
        Check.True(files.BelongsToAnApp(Home + @"\Developer\game\assets\music.mp3"), "inside a project");
        Check.True(files.BelongsToAnApp(@"D:\Tools\Electron\resources\app.asar"), "inside an unpacked app");
        Check.True(!files.BelongsToAnApp(Home + @"\Developer\game renders\music.mp3"), "beside a project");
        Check.True(!files.BelongsToAnApp(Home + @"\Downloads\a.zip"), "a marker in the home folder hides nothing");
        Check.True(!files.BelongsToAnApp(@"K:\2025\one.cr3"), "a marker at the top of a drive hides nothing");
    }

    [Test] static void SetsKeepOnlyHisOwnFilesAndNeedTwo()
    {
        const string library = @"C:\Program Files\A\lib.bin";
        var kept = Files().Own(new[]
        {
            new DuplicateSet("apps", 9, 9, new() { library, @"C:\Program Files\B\lib.bin" }),
            new DuplicateSet("one of his", 9, 9, new() { library, Home + @"\Downloads\lib.bin" }),
            new DuplicateSet("two of his", 9, 9, new() { library, Home + @"\Downloads\b.zip", Home + @"\Documents\a.zip" }),
        });
        Check.Equal("two of his", kept.Single().Key);
        Check.Equal(Home + @"\Downloads\b.zip", kept[0].Paths[0], "same order");
        Check.Equal(9L, kept[0].Wasted);
    }

    [Test] static void TheSearchOnlyComparesHisOwnFiles()
    {
        var own = Files().Own(new[]
        {
            new DuplicateCandidate(@"C:\Program Files\A\lib.bin", 9, 9), new DuplicateCandidate(@"K:\2025\one.cr3", 9, 9),
        });
        Check.Equal(@"K:\2025\one.cr3", own.Single().Path);
    }
}
