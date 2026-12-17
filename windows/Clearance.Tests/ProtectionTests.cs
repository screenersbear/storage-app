using Clearance.Core;

namespace Clearance.Tests;

static class ProtectionTests
{
    static ProtectionRules Rules() => new(@"C:\", @"C:\Users\him",
        ProtectionRules.WindowsTrees(@"C:\", @"C:\Windows", @"C:\Users\him", @"C:\Users\him\AppData\Local\Clearance"));

    [Test] static void SystemAndHomeAreOffLimits()
    {
        var rules = Rules();
        foreach (var path in new[] { @"C:\", @"C:\Windows", @"C:\Windows\System32\drivers", @"C:\Users", @"C:\Users\him",
                                     @"C:\Program Files\App", @"C:\Users\him\Downloads", @"C:\Users\him\AppData\Local",
                                     @"C:\pagefile.sys", @"C:\ProgramData", @"C:\Users\him\AppData\Local\Clearance\app" })
            Check.True(rules.IsProtected(path), path + " should be protected");
    }

    [Test] static void ThingsInsideHisFoldersCanGo()
    {
        var rules = Rules();
        foreach (var path in new[] { @"C:\Users\him\Downloads\old.zip", @"C:\Users\him\Videos\2019", @"C:\Users\him\Developer\scratch",
                                     @"C:\Users\him\AppData\Local\Temp\x", @"C:\Games\Old" })
            Check.True(!rules.IsProtected(path), path + " should be allowed");
    }

    [Test] static void PlansDropProtectedAndNestedItems()
    {
        var plan = TrashPlan.Make(new[]
        {
            new TrashPlan.Item(@"C:\Users\him\Videos\2019", 5_000, 10),
            new TrashPlan.Item(@"C:\Users\him\Videos\2019\clip.mp4", 1_000),
            new TrashPlan.Item(@"C:\Windows\Temp", 9_000),
            new TrashPlan.Item(@"C:\Users\him\Downloads\a.zip", 2_000),
        }, Rules());
        Check.Equal(2, plan.Paths.Count, "two left");
        Check.Equal(7_000L, plan.TotalAllocated);
        Check.Equal(@"C:\Windows\Temp", plan.ProtectedPaths.Single());
    }

    [Test] static void TheSmallFilesBundleCantGo()
    {
        Check.True(TrashPlan.ItemFor(new Node("Smaller files", NodeKind.SmallFiles)) == null, "no item");
    }
}
