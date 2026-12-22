using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Runs the world plan through <see cref="WorldPlan"/> before the screens are joined in a field.
/// Reads the plan table of <see cref="PlanDocument"/> (the table headed "| Screen | Size | World
/// offset | Floor |", one row per screen), takes every painted screen whose file starts
/// "s&lt;n&gt;_", and places them all at their plan offsets and floors. A seam that does not meet, a
/// floor level that differs across a seam, two screens that overlap, a climb whose tiles differ, a
/// spot over an arrival tile, a picture on another floor than its row, a field scene whose
/// Offsets differ from the table, or a roamer off its rules (ScreenPlanSpike.Roamers.cs) fail the
/// spike; screens not painted yet are listed as pending.
/// </summary>
public partial class ScreenPlanSpike : SpikeBase
{
    [Export(PropertyHint.File, "*.md")] public string PlanDocument { get; set; } = "";

    [Export(PropertyHint.Dir)] public string ScreensDirectory { get; set; } = "";

    /// <summary>The field whose Offsets must match the plan, index for index with its Screens.</summary>
    [Export] public PackedScene? FieldScene { get; set; }

    /// <summary>The field scene's start screen and exit, where the route the spot check walks begins.</summary>
    private (string Screen, string Exit)? _fieldStart;

    /// <summary>The start of the plan table's header row.</summary>
    private const string TableHeader = "| Screen | Size | World offset | Floor |";

    private static readonly Regex ScreenNumber = new(@"^S(\d+)\b");
    private static readonly Regex Offset = new(@"^\(([-−]?\d+),\s*([-−]?\d+)\)$");

    protected override async Task RunSpikeAsync(DataManager data)
    {
        var plan = ReadPlan();
        Check($"plan rows read from {PlanDocument} ({plan.Count})", plan.Count > 0);
        if (plan.Count == 0) return;
        CheckFieldOffsets(plan);

        var definitions = new List<ScreenDefinition>();
        var offsets = new Dictionary<string, PF2eVec>();
        string? start = null;
        foreach (var (number, offset, floor) in plan)
        {
            var path = ScreenPath(number);
            if (path == null)
            {
                GD.Print($"  [info] S{number} at ({offset.x}, {offset.y}) on floor {floor} is pending: no painted screen");
                continue;
            }
            var screen = GD.Load<PackedScene>(path).Instantiate<ScreenScene>();
            screen.BuildsOwnStage = false;
            AddChild(screen);
            var def = GridMapLayoutReader.Read(screen);
            Check($"S{number} {def.Layout.Name} is on the plan's floor {floor} (picture says {def.Floor})", def.Floor == floor);
            definitions.Add(def);
            offsets[def.Layout.Name] = offset;
            start ??= def.Layout.Name;
            RemoveChild(screen);
            screen.QueueFree();
        }
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        if (start == null)
        {
            Check("at least one plan screen is painted", false);
            return;
        }

        try
        {
            var world = WorldPlan.Build(definitions, offsets, start);
            if (_fieldStart is var (startScreen, startExit) && world.FloorOf.ContainsKey(startScreen))
            {
                CheckRouteCuts(world, startScreen, startExit);
                CheckGatesOpen(world, startScreen, startExit);
                CheckViciousAfterDebut(world, startScreen, startExit);
            }
            else Check("the field scene's start screen is on the plan", false);
            CheckRoamers(world);
            Check($"plan places {definitions.Count} painted screens on {world.Floors.Count} floors with no overlap, "
                + "every seam meeting and every climb on one x and y", true);
            foreach (var floorPlan in world.Floors.Values.OrderBy(p => p.Floor))
            {
                GD.Print($"  [info] floor {floorPlan.Floor}: {string.Join(", ", floorPlan.Screens.Keys)}");
                foreach (var line in floorPlan.Pending) GD.Print($"  [info] {line}");
            }
            foreach (var climb in world.Climbs)
                GD.Print($"  [info] LINK FLOOR {climb.FromScreen}:{climb.FromExit} -> {climb.ToScreen}:{climb.ToExit}");
            if (Failures == 0) GD.Print("SCREEN PLAN: PASS");
        }
        catch (InvalidOperationException e)
        {
            Check($"plan places the painted screens: {e.Message}", false);
            GD.Print($"SCREEN PLAN: FAIL {e.Message}");
        }
    }

    /// <summary>The rows of the plan table, from its header to the first line that is not a table
    /// row. A row whose cells do not parse fails a check rather than dropping out.</summary>
    private List<(int Number, PF2eVec Offset, int Floor)> ReadPlan()
    {
        var rows = new List<(int, PF2eVec, int)>();
        using var file = FileAccess.Open(PlanDocument, FileAccess.ModeFlags.Read);
        if (file == null) return rows;
        bool inTable = false;
        while (!file.EofReached())
        {
            string line = file.GetLine().Trim();
            if (!inTable)
            {
                inTable = line.StartsWith(TableHeader);
                continue;
            }
            if (!line.StartsWith('|')) break;
            if (line.StartsWith("|---")) continue;
            var cells = line.Split('|').Select(c => c.Trim()).ToArray();
            var name = ScreenNumber.Match(cells[1]);
            var offset = Offset.Match(cells[3]);
            bool ok = name.Success && offset.Success && int.TryParse(cells[4].Replace('−', '-'), out int floor);
            Check($"plan row '{cells[1]}' reads (offset '{cells[3]}', floor '{cells[4]}')", ok);
            if (!ok) continue;
            rows.Add((int.Parse(name.Groups[1].Value),
                new PF2eVec(Number(offset.Groups[1].Value), Number(offset.Groups[2].Value)), int.Parse(cells[4].Replace('−', '-'))));
        }
        return rows;
    }

    /// <summary>The field scene's Offsets, index for index with its Screens, equal the plan's.</summary>
    private void CheckFieldOffsets(List<(int Number, PF2eVec Offset, int Floor)> plan)
    {
        if (FieldScene == null)
        {
            Check("spike scene wires FieldScene", false);
            return;
        }
        var field = FieldScene.Instantiate<FieldSegment>();
        int wrong = 0;
        for (int i = 0; i < field.Screens.Length; i++)
        {
            string file = field.Screens[i].ResourcePath.GetFile();
            var row = plan.FirstOrDefault(r => file.StartsWith($"s{r.Number}_"));
            var offset = i < field.Offsets.Count ? field.Offsets[i] : new Vector2I(int.MinValue, int.MinValue);
            if (row.Number == 0 || offset.X != row.Offset.x || offset.Y != row.Offset.y)
            {
                wrong++;
                GD.Print($"  [info] field.tscn {file} at {offset}, plan says ({row.Offset.x}, {row.Offset.y})");
            }
        }
        Check($"field.tscn's {field.Screens.Length} offsets match the plan ({wrong} differ)", wrong == 0 && field.Screens.Length > 0);
        _fieldStart = (field.StartScreen, field.StartExit);
        field.Free();
    }

    private static int Number(string text) => int.Parse(text.Replace('−', '-'));

    private string? ScreenPath(int number)
    {
        string prefix = $"s{number}_";
        return DirAccess.GetFilesAt(ScreensDirectory)
            .Where(name => name.StartsWith(prefix) && name.EndsWith(".tscn"))
            .Select(name => ScreensDirectory.PathJoin(name))
            .FirstOrDefault();
    }
}
