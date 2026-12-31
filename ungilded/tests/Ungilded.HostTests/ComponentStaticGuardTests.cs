using System.Runtime.CompilerServices;
using System.Text.Json;
using System.Text.RegularExpressions;

namespace Ungilded.HostTests;

/// <summary>
/// Five guards that read files only. The homestead's food has names. Every value a scene or resource gives a script must still have an export to land in,
/// because Godot drops the others without an error. No class, static tables aside, may grow past <see cref="MostLines"/> over all its
/// partial files: a partial class passes the rule for one file while all its parts share the same private state. And the components of a
/// field know neither the segment that holds them nor the frame, because the segment calls each of them in one order. And
/// a spike of the sewer finds its start through SewerStart, because the first Field beat of the Prologue is the ward's.
/// </summary>
[TestFixture]
public class ComponentStaticGuardTests
{
    private const int MostLines = 1000;

    /// <summary>Classes that were over the limit when the guard was written, with a ceiling for each. Lower a ceiling
    /// when its class shrinks. Do not raise one: split the class (engineering/field-segment.md shows how).</summary>
    private static readonly Dictionary<string, int> Oversized = new()
    {

        ["FreeplayDirector"] = 3000,
        ["FreeplaySession"] = 2500,
        ["BillboardSpriteAnimator"] = 2400,
        ["CombatSession"] = 2400,
        ["OrbitCameraRig"] = 2300,
        ["CombatScene"] = 2200,
        ["GodotPresenter3D"] = 1900,
        ["SewerDressing"] = 1900,
        ["UnitVisual3D"] = 1800,
        ["PrologueDirector"] = 1600,
        ["CutawayMap"] = 1600,
        ["TerrainCutaway"] = 1500,
        ["PlayerTurnController"] = 1400,
        ["ActionBar"] = 1400,
        ["OverrunPlan"] = 1200,
    };

    [Test]
    public void SceneValues_AllHaveAnExport()
    {
        string root = UngildedRoot();
        var scripts = ReadScripts(root);
        var lost = new List<string>();
        foreach (string folder in new[] { "scenes", "assets" }.Where(name => Directory.Exists(Path.Combine(root, name))))
            foreach (string path in Directory.EnumerateFiles(Path.Combine(root, folder), "*.t*", SearchOption.AllDirectories))
                if (path.EndsWith(".tscn") || path.EndsWith(".tres")) lost.AddRange(LostValues(root, path, scripts));
        Assert.That(lost, Is.Empty, "These values have no [Export] of that name, so Godot drops them:\n" + string.Join("\n", lost));
    }

    [Test]
    public void Classes_StayUnderTheirCeiling()
    {
        var sizes = ReadScripts(UngildedRoot()).Values.Where(c => !c.Dev && !c.Static).ToDictionary(c => c.Name, c => c.Lines);
        var over = sizes.Where(c => c.Value > Oversized.GetValueOrDefault(c.Key, MostLines))
            .Select(c => $"{c.Key}: {c.Value} lines, at most {Oversized.GetValueOrDefault(c.Key, MostLines)}").ToList();
        Assert.That(over, Is.Empty, "Split the class into components:\n" + string.Join("\n", over));
        var done = Oversized.Keys.Where(name => sizes.GetValueOrDefault(name) <= MostLines).ToList();
        Assert.That(done, Is.Empty, "Under the limit now, so take it off the list: " + string.Join(", ", done));
    }

    [Test]
    public void Food_IsAllNamedInTheStash()
    {
        string folder = Path.Combine(UngildedRoot(), "assets", "homestead");
        using var farm = JsonDocument.Parse(File.ReadAllText(Path.Combine(folder, "farm.json")));
        using var trips = JsonDocument.Parse(File.ReadAllText(Path.Combine(folder, "trips.json")));
        var named = trips.RootElement.GetProperty("stash").EnumerateArray().SelectMany(group => group.GetProperty("items").EnumerateArray())
            .Select(item => item.GetProperty("id").GetString()).ToHashSet();
        var lost = farm.RootElement.GetProperty("energy").GetProperty("food").EnumerateObject().Select(food => food.Name).Where(id => !named.Contains(id)).ToList();
        Assert.That(lost, Is.Empty, "Food in farm.json that trips.json does not name: " + string.Join(", ", lost));
    }

    [Test]
    public void FieldComponents_DoNotKnowTheSegment()
    {
        string folder = Path.Combine(UngildedRoot(), "scripts", "world", "field");
        var known = new List<string>();
        foreach (string path in Directory.EnumerateFiles(folder, "*.cs"))
        {
            string code = Regex.Replace(File.ReadAllText(path), @"//[^\n]*|""(?:\\.|[^""\\\n])*""", "");
            foreach (Match use in Regex.Matches(code, @"\bFieldSegment\b|\b_(?:Physics)?Process\("))
                known.Add($"{Path.GetFileName(path)}: {use.Value.TrimEnd('(')}");
        }
        Assert.That(known, Is.Empty, "Raise an event that FieldSegment.Wiring.cs answers, or add a step the segment calls (engineering/field-segment.md):\n" + string.Join("\n", known));
    }

    [Test]
    public void Spikes_DoNotTakeTheFirstFieldBeat()
    {
        string folder = Path.Combine(UngildedRoot(), "scripts", "dev");
        var first = Directory.EnumerateFiles(folder, "*.cs", SearchOption.AllDirectories)
            .Where(path => Regex.IsMatch(File.ReadAllText(path), @"\((\w+) => \1\.Kind == BeatKind\.Field\)")).Select(Path.GetFileName).ToList();
        Assert.That(first, Is.Empty, "The first Field beat opens the lower ward. Use SewerStart.FieldBeat:\n" + string.Join("\n", first));
    }

    private sealed class ScriptClass
    {
        public string Name = "";
        public string Base = "";
        public int Lines;
        public bool Dev = true, Static, OwnList;
        public readonly HashSet<string> Exports = new();
    }

    private static readonly Regex Declaration = new(@"^(?:public |internal |sealed |abstract |static |partial )*class (\w+)[^\n:{]*(?::\s*([\w.]+))?", RegexOptions.Multiline);
    private static readonly Regex Export = new(@"\[(?:Godot\.)?Export(?:\([^\]]*\))?\](?:\s*\[[^\]]*\])*\s*(?:(?:public|private|protected|internal|new|virtual|override|readonly)\s+)*[\w.?\[\]]+(?:<[^;={]*?>)?(?:\[\])*\??\s+([\w, ]+?)\s*(?:[;={]|=>)");

    /// <summary>The classes under scripts/, each over all its files, by name.</summary>
    private static Dictionary<string, ScriptClass> ReadScripts(string root)
    {
        var classes = new Dictionary<string, ScriptClass>();
        foreach (string path in Directory.EnumerateFiles(Path.Combine(root, "scripts"), "*.cs", SearchOption.AllDirectories))
        {
            string text = File.ReadAllText(path);
            string code = Regex.Replace(text, @"^\s*//[^\n]*", "", RegexOptions.Multiline);
            var found = Declaration.Matches(code);
            for (int i = 0; i < found.Count; i++)
            {
                string name = found[i].Groups[1].Value;
                if (!classes.TryGetValue(name, out var made)) classes[name] = made = new ScriptClass { Name = name };
                if (found[i].Groups[2].Success && made.Base.Length == 0) made.Base = found[i].Groups[2].Value.Split('.')[^1];
                string body = code[found[i].Index..(i + 1 < found.Count ? found[i + 1].Index : code.Length)];
                foreach (Match export in Export.Matches(body))
                    foreach (string one in export.Groups[1].Value.Split(',')) made.Exports.Add(one.Trim());
                made.Static |= found[i].Value.Contains("static ");
                made.OwnList |= body.Contains("_GetPropertyList");
                made.Dev &= path.Replace('\\', '/').Contains("/scripts/dev/");
                made.Lines += found.Count == 1 ? text.Count(c => c == '\n') : body.Count(c => c == '\n');
            }
        }
        return classes;
    }

    /// <summary>The values in one file that no export of their script takes. An engine property starts with a small letter.</summary>
    private static IEnumerable<string> LostValues(string root, string path, Dictionary<string, ScriptClass> scripts)
    {
        string text = File.ReadAllText(path);
        var classOf = new Dictionary<string, string>();
        foreach (Match file in Regex.Matches(text, @"^\[ext_resource [^\]]*path=""res://(scripts/[^""]+)\.cs""[^\]]* id=""([^""]+)""", RegexOptions.Multiline))
            classOf[file.Groups[2].Value] = Path.GetFileName(file.Groups[1].Value);
        if (classOf.Count == 0) yield break;
        foreach (string section in Regex.Split(text, @"^(?=\[)", RegexOptions.Multiline))
        {
            var script = Regex.Match(section, @"^script = ExtResource\(""([^""]+)""\)", RegexOptions.Multiline);
            if (!script.Success || !classOf.TryGetValue(script.Groups[1].Value, out string? name) || !scripts.ContainsKey(name)) continue;
            var exports = new HashSet<string>();
            bool ownList = false;
            for (string? next = name; next != null && scripts.TryGetValue(next, out var part); next = part.Base)
            {
                exports.UnionWith(part.Exports);
                ownList |= part.OwnList;
            }
            if (ownList) continue;
            foreach (Match value in Regex.Matches(section, @"^([A-Z_]\w*) = ", RegexOptions.Multiline))
                if (!exports.Contains(value.Groups[1].Value))
                    yield return $"{Path.GetRelativePath(root, path).Replace('\\', '/')}: {name}.{value.Groups[1].Value}";
        }
    }

    private static string UngildedRoot([CallerFilePath] string source = "")
        => Path.GetFullPath(Path.Combine(Path.GetDirectoryName(source)!, "..", ".."));
}
