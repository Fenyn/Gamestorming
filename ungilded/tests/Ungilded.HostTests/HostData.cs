using System.Reflection;
using Ungilded.Data;

namespace Ungilded.HostTests;

/// <summary>
/// Loads the pf2e packs once for the tests that build pregens. PF2E_TEST_DATA works as in the
/// Core tests: unset uses Pf2eCoreRoot/Data/pf2e-source/packs/pf2e, a path uses that folder, and
/// "optional" skips data tests when the folder is missing.
/// </summary>
public static class HostData
{
    public const string EnvironmentVariable = "PF2E_TEST_DATA";
    public const string OptionalValue = "optional";

    private static readonly object Gate = new();
    private static bool _loaded;

    public static string PacksRoot { get; }
    public static bool Required { get; }

    static HostData()
    {
        string? setting = Environment.GetEnvironmentVariable(EnvironmentVariable)?.Trim();
        Required = !string.Equals(setting, OptionalValue, StringComparison.OrdinalIgnoreCase);
        PacksRoot = Path.GetFullPath(Required && !string.IsNullOrEmpty(setting) ? setting : DefaultRoot());
    }

    public static void EnsureLoaded()
    {
        if (!Directory.Exists(Path.Combine(PacksRoot, "conditions")))
        {
            string message = $"Required test data not found: {PacksRoot}. Set {EnvironmentVariable} to the pf2e packs "
                + $"folder, or set {EnvironmentVariable}={OptionalValue} to skip data tests.";
            if (Required) Assert.Fail(message);
            Assert.Ignore(message);
        }

        lock (Gate)
        {
            if (_loaded) return;
            var loader = new PackLoader(PacksRoot);
            loader.LoadAll();
            IndexFeats();
            Assert.That(loader.EquipmentCount, Is.GreaterThan(0), "pack load produced no equipment");
            _loaded = true;
        }
    }

    /// <summary>The project's entries from books newer than the pack.</summary>
    public static string OwnEntries { get; } = Metadata("OwnEntries");

    public static void IndexFeats() => FeatLookup.Index(PacksRoot, OwnEntries);

    private static string DefaultRoot() => Metadata("Pf2eTestDataDefault");

    private static string Metadata(string key) =>
        typeof(HostData).Assembly.GetCustomAttributes<AssemblyMetadataAttribute>()
            .FirstOrDefault(a => a.Key == key)?.Value
        ?? throw new InvalidOperationException($"{key} assembly metadata is missing.");
}
