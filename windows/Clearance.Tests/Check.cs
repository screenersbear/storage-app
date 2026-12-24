using System.Reflection;

namespace Clearance.Tests;

/// <summary>Marks a method as one check.</summary>
[AttributeUsage(AttributeTargets.Method)]
sealed class TestAttribute : Attribute { }

/// <summary>Assertions that throw with a plain message.</summary>
static class Check
{
    public static void Equal<T>(T expected, T actual, string what = "")
    {
        if (!EqualityComparer<T>.Default.Equals(expected, actual))
            throw new Exception($"{what} expected <{expected}> but got <{actual}>");
    }

    public static void True(bool value, string what) { if (!value) throw new Exception(what); }

    public static void Near(double expected, double actual, double within, string what = "")
    {
        if (Math.Abs(expected - actual) > within) throw new Exception($"{what} expected ~{expected} but got {actual}");
    }
}

/// <summary>Runs every [Test] in this assembly and prints the result.</summary>
static class Runner
{
    static int Main()
    {
        var tests = typeof(Runner).Assembly.GetTypes()
            .SelectMany(t => t.GetMethods(BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic))
            .Where(m => m.GetCustomAttribute<TestAttribute>() != null)
            .OrderBy(m => m.DeclaringType!.Name).ThenBy(m => m.Name).ToList();
        var failed = 0;
        foreach (var test in tests)
        {
            try
            {
                test.Invoke(null, null);
                Console.WriteLine($"  pass  {test.DeclaringType!.Name}.{test.Name}");
            }
            catch (TargetInvocationException e)
            {
                failed++;
                Console.WriteLine($"  FAIL  {test.DeclaringType!.Name}.{test.Name}: {e.InnerException?.Message}");
            }
        }
        Console.WriteLine(failed == 0 ? $"All {tests.Count} checks passed." : $"{failed} of {tests.Count} checks failed.");
        return failed == 0 ? 0 : 1;
    }
}

/// <summary>A throwaway folder of files for scanner and duplicate checks.</summary>
sealed class TestDisk : IDisposable
{
    public string Root { get; } = Path.Combine(Path.GetTempPath(), "clearance-test-" + Guid.NewGuid().ToString("N")[..8]);

    public TestDisk() { Directory.CreateDirectory(Root); }

    public string File(string relative, int bytes, byte fill = 7)
    {
        var path = Path.Combine(Root, relative.Replace('/', Path.DirectorySeparatorChar));
        Directory.CreateDirectory(Path.GetDirectoryName(path)!);
        var data = new byte[bytes];
        Array.Fill(data, fill);
        System.IO.File.WriteAllBytes(path, data);
        return path;
    }

    public void Dispose() { try { Directory.Delete(Root, true); } catch (IOException) { } }
}
