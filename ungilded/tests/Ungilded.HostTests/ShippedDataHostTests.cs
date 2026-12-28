using System.Collections;
using System.Reflection;
using System.Text;
using PF2e.Import;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>
/// The data folder that tools/release/pack_data.py writes loads as the full pack does. Set PF2E_SHIPPED_DATA to that folder.
/// </summary>
public class ShippedDataHostTests
{
    private static readonly HashSet<string> Texts = new() { "Description", "Img", "Publication", "Text" };
    private static readonly string? Shipped = Environment.GetEnvironmentVariable("PF2E_SHIPPED_DATA");

    [OneTimeSetUp]
    public void Load()
    {
        if (string.IsNullOrEmpty(Shipped)) Assert.Ignore("PF2E_SHIPPED_DATA is not set.");
        HostData.EnsureLoaded();
    }

    [Test]
    public void EveryShippedCreatureHasTheRulesOfItsPackEntry()
    {
        var pack = new PackLoader(HostData.PacksRoot);
        var own = new PackLoader(Shipped!);
        var wrong = new List<string>();
        int count = 0;
        foreach (string folder in new[] { "pathfinder-monster-core", "pathfinder-bestiary" })
            foreach (string file in Directory.EnumerateFiles(Path.Combine(Shipped!, folder), "*.json"))
            {
                string slug = Path.GetFileNameWithoutExtension(file);
                string expected = Dump(pack.LoadCreatureFile(folder, slug)), actual = Dump(own.LoadCreatureFile(folder, slug));
                count++;
                if (expected != actual) wrong.Add($"{slug}: {FirstDifference(expected, actual)}");
            }
        TestContext.Out.WriteLine($"{count} creatures compared");
        Assert.That(count, Is.GreaterThan(200));
        Assert.That(wrong, Is.Empty, string.Join("\n", wrong));
    }

    [Test]
    public void EveryFeatAndItemTheGameOffersShips()
    {
        var ids = FreeplayOptions.All.Select(option => option.Id).Distinct().ToArray();
        HostData.IndexFeats();
        var pack = ids.ToDictionary(id => id, FeatText);
        FeatLookup.Index(Shipped!);
        var own = ids.ToDictionary(id => id, FeatText);
        HostData.IndexFeats();
        Assert.That(pack.Values.Count(text => text != ""), Is.GreaterThan(100));
        Assert.That(ids.Where(id => pack[id] != own[id]), Is.Empty);

        var files = Directory.EnumerateFiles(Path.Combine(Shipped!, "equipment"), "*.json").Select(Path.GetFileNameWithoutExtension).ToHashSet();
        var offered = FreeplayEquipment.Blueprints.Select(b => b.Weapon).Concat(FreeplayEquipment.ArmorBlueprints.Select(a => a.Id));
        Assert.That(offered.Where(id => !files.Contains(id)), Is.Empty);
    }

    private static string FeatText(string id) => FeatLookup.Find(id) is { } feat
        ? $"{feat.ActionType} {feat.Actions} {string.Join(",", feat.Traits)} {feat.Frequency} {feat.Level}" : "";

    private static string FirstDifference(string a, string b)
    {
        int at = 0;
        while (at < Math.Min(a.Length, b.Length) && a[at] == b[at]) at++;
        int from = Math.Max(0, at - 60);
        return $"\"{a[from..Math.Min(a.Length, at + 60)]}\" became \"{b[from..Math.Min(b.Length, at + 60)]}\"".ReplaceLineEndings(" ");
    }

    private static string Dump(object value)
    {
        var text = new StringBuilder();
        Write(value, 0);
        return text.ToString();

        void Write(object? item, int depth)
        {
            if (item == null) { text.Append("null"); return; }
            var type = item.GetType();
            if (item is Delegate or Type || depth > 9) { text.Append(type.Name); return; }
            if (type.IsPrimitive || type.IsEnum || item is string or decimal) { text.Append(item); return; }
            text.Append(type.Name).Append('{');
            if (item is IEnumerable list)
                foreach (var entry in list) { Write(entry, depth + 1); text.Append(';'); }
            else
                for (var level = type; level != null && level != typeof(object); level = level.BaseType)
                    foreach (var field in level.GetFields(BindingFlags.Instance | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly)
                        .Where(f => !Texts.Any(name => f.Name == name || f.Name == $"<{name}>k__BackingField")).OrderBy(f => f.Name))
                    {
                        text.Append(field.Name).Append('=');
                        Write(field.GetValue(item), depth + 1);
                        text.Append(',');
                    }
            text.Append('}');
        }
    }
}
