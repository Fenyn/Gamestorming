using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading.Tasks;
using Godot;
using PF2e.Data;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Rule light on the boards. Starts each Prologue board and a generated sewer and forest board in
/// the combat scene and prints each board's light map: <c>B</c> bright, <c>d</c> dim, <c>.</c>
/// darkness, <c>#</c> not walkable, a capital letter for a hero, a lower-case one for an enemy.
/// Checks that a Prologue board lights every unit's start tile and every anchor and mark brightly
/// from its fixtures alone (carried lights put out), that the sewer is dark where no light
/// reaches, and that the forest is bright in daylight. Rendered, saves <c>light_prologue_eN.png</c>
/// and <c>light_sewer.png</c>; set UNGILDED_SHOT_DIRECTORY to keep them out of <c>dev_shots</c>.
/// </summary>
public partial class BoardLightingSpike : SpikeBase
{
    [Export] public PackedScene? CombatScene { get; set; }
    [Export] public int CombatSeed { get; set; } = 7;
    [Export] public int MapSeed { get; set; } = 20260804;
    [Export] public float TurnWaitSeconds { get; set; } = 30f;
    [Export] public float SettleSeconds { get; set; } = 2f;
    [Export] public float PollSeconds { get; set; } = 0.1f;
    [Export] public Vector2I ShotSize { get; set; } = new(1600, 900);

    protected override string Banner => "==================== BOARD LIGHTING SPIKE ====================";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        if (CombatScene == null) { AbortFail("[BoardLighting] CombatScene not assigned."); return; }

        for (int n = 1; n <= 4; n++)
        {
            var battle = PrologueMaps.Encounter(n);
            var scene = await Start(battle.BuildSetup(CombatSeed), battle.Id, lanternOnly: true);
            if (scene?.Session is not { } session) continue;
            using var entered = session.Runtime!.Enter();
            Check($"{battle.Id} sets no ambient light of its own", battle.BuildSetup().AmbientLight == null);
            Check($"{battle.Id} is dark where no light reaches", session.Lighting?.Ambient == LightLevel.Darkness);
            var fixtures = FixtureLevels(session);
            PrintTorchNotes(scene, battle.Id);
            Print(battle.Id + " fixtures only", session, fixtures);
            Print(battle.Id + " with carried lights", session, null);
            foreach (var unit in session.Team1.Concat(session.Team2))
                Check($"{battle.Id} {unit.Name} starts in bright light", fixtures(unit.GridPosition) == LightLevel.BrightLight);
            Check($"{battle.Id} adds no lamp to its torches and lantern", scene.RuleViews!.Lights!.LampCount == 0);
            foreach (var (name, tile) in battle.Anchors)
                Check($"{battle.Id} anchor {name} {tile} is bright", fixtures(tile) == LightLevel.BrightLight);
            if (!Headless) await Capture($"light_prologue_e{n}.png", session);
            End(scene);
        }

        var sewer = HarnessEncounter.Build(data, 2, true, HarnessEncounter.SewerBiome, MapSeed, CombatSeed);
        if (sewer != null && await Start(sewer, "sewer") is { Session: { } sewerSession } sewerScene)
        {
            using var entered = sewerSession.Runtime!.Enter();
            PrintTorchNotes(sewerScene, "sewer");
            Check("the generated sewer is dark where no light reaches", sewerSession.Lighting?.Ambient == LightLevel.Darkness);
            Check("the generated sewer has no placed lights", sewerSession.Lighting?.Sources.All(s => s.Carrier != null) == true);
            await CheckLamps(sewerScene, sewerSession);
            if (!Headless) await Capture("light_sewer.png", sewerSession);
            End(sewerScene);
        }

        var forest = HarnessEncounter.Build(data, 2, true, "forest", MapSeed, CombatSeed);
        if (forest != null && await Start(forest, "forest") is { Session: { } forestSession } forestScene)
        {
            Check("the forest is in daylight", forestSession.Lighting?.Ambient == LightLevel.BrightLight);
            End(forestScene);
        }
    }

    /// <summary>A light the rules gain or lose during a fight gains or loses its lamp.</summary>
    private async Task CheckLamps(CombatScene scene, CombatSession session)
    {
        var lamps = scene.RuleViews!.Lights!;
        var hero = session.Team1[0];
        int before = lamps.LampCount;
        int held = session.Team1.Concat(session.Team2).Sum(unit => PF2e.Utilities.CarriedLights.Held(unit).Count());
        Check($"the generated sewer draws a lamp for each held light ({held})", before == held);
        session.Run(() => PF2e.Spellcasting.Zones.Light.SpellLights.Create(hero, "light", "Light", 1, 20, hero.GridPosition, hero));
        await WaitSeconds(SettleSeconds);
        Check("the Light cantrip draws a lamp that reaches its dim radius", lamps.LampCount == before + 1 && lamps.Lamps.Any(lamp => Mathf.IsEqualApprox(lamp.Reach, BoardLightView.Metres(40, 1))));
        var levels = Count(session, session.LightAt);
        GD.Print($"[light] sewer by the cantrip's light: {levels[LightLevel.BrightLight]} bright, {levels[LightLevel.DimLight]} dim, {levels[LightLevel.Darkness]} dark");
        Check("carried light gives the generated sewer a bright pool, a dim ring and dark corners", levels.Values.All(squares => squares > 0));
        Print("sewer by the cantrip's light", session, null);
        session.Run(() => { foreach (var light in PF2e.Spellcasting.Zones.Light.SpellLights.Of(hero).ToList()) PF2e.Spellcasting.Zones.Light.SpellLights.End(light); });
        await WaitSeconds(SettleSeconds);
        Check("the lamp goes out with the cantrip", lamps.LampCount == before);
    }

    private async Task<CombatScene?> Start(CombatSetup setup, string label, bool lanternOnly = false)
    {
        var scene = CombatScene!.Instantiate<CombatScene>();
        AddChild(scene);
        scene.LanternOnly = lanternOnly;
        scene.StartEncounter(setup);
        for (float waited = 0; !scene.IsPlayerTurn && waited < TurnWaitSeconds; waited += PollSeconds)
            await WaitSeconds(PollSeconds);
        Check($"{label} reached a hero turn", scene.IsPlayerTurn);
        return scene;
    }

    private static void PrintTorchNotes(CombatScene scene, string label)
    {
        var look = scene.GetNode<Ungilded.Terrain.TerrainStage>("%TerrainStage").Look;
        if (look?.Dressing is not Ungilded.Props.SewerDressing dressing)
        {
            GD.Print($"[light] {label}: look {look?.Name ?? "none"} has no sewer dressing");
            return;
        }
        GD.Print($"[light] {label}: {dressing.Torches.Count} torches, {dressing.WallRuns.Count} wall runs, {dressing.Openings.Count} openings");
        foreach (var note in dressing.TorchNotes) GD.Print($"[light] {label} {note}");
    }

    private void End(CombatScene scene)
    {
        scene.EndHostedEncounter();
        scene.QueueFree();
    }

    /// <summary>Dolly of the whole-board capture.</summary>
    [Export] public float WideDolly { get; set; } = 1.4f;

    /// <summary>Saves the opening view as <paramref name="file"/>, then the whole board from above
    /// its centre as <c>*_wide.png</c>.</summary>
    private async Task Capture(string file, CombatSession session)
    {
        await WaitSeconds(SettleSeconds);
        Check($"{file} saved", SaveViewportCapture($"res://dev_shots/{file}", ShotSize) == Error.Ok);
        Node? node = GetViewport().GetCamera3D();
        while (node != null && node is not OrbitCameraRig) node = node.GetParent();
        if (node is not OrbitCameraRig rig || session.MapLayout is not { } layout) return;
        rig.FocusForInspection(new Vector3(layout.Width * 0.5f, 0f, layout.Height * 0.5f));
        rig.SetDolly(WideDolly);
        await WaitSeconds(rig.FocusSeconds + SettleSeconds);
        string wide = file.GetBaseName() + "_wide.png";
        Check($"{wide} saved", SaveViewportCapture($"res://dev_shots/{wide}", ShotSize) == Error.Ok);
    }

    /// <summary>A snapshot of the board's light with every carried light put out.</summary>
    private static System.Func<PF2eVec, LightLevel> FixtureLevels(CombatSession session)
    {
        var lighting = session.Lighting!;
        var carried = lighting.Sources.Where(s => s.Carrier != null && s.Lit).ToList();
        foreach (var source in carried) source.Lit = false;
        var levels = new Dictionary<PF2eVec, LightLevel>();
        var layout = session.MapLayout;
        int width = layout?.Width ?? 0, height = layout?.Height ?? 0;
        for (int y = 0; y < height; y++)
            for (int x = 0; x < width; x++)
                levels[new PF2eVec(x, y)] = lighting.LevelAt(new PF2eVec(x, y));
        foreach (var source in carried) source.Lit = true;
        return tile => levels.TryGetValue(tile, out var level) ? level : lighting.LevelAt(tile);
    }

    private static Dictionary<LightLevel, int> Count(CombatSession session, System.Func<PF2eVec, LightLevel> levels)
    {
        var counts = new Dictionary<LightLevel, int> { [LightLevel.BrightLight] = 0, [LightLevel.DimLight] = 0, [LightLevel.Darkness] = 0 };
        var layout = session.MapLayout!;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
                if (layout.IsWalkable(x, y)) counts[levels(new PF2eVec(x, y))]++;
        return counts;
    }

    private static void Print(string label, CombatSession session, System.Func<PF2eVec, LightLevel>? levels)
    {
        var layout = session.MapLayout;
        if (layout == null) return;
        levels ??= tile => session.LightAt(tile);
        var units = new Dictionary<PF2eVec, char>();
        foreach (var unit in session.Team1) units[unit.GridPosition] = char.ToUpperInvariant(unit.Name[0]);
        foreach (var unit in session.Team2) units[unit.GridPosition] = char.ToLowerInvariant(unit.Name[0]);
        var text = new StringBuilder($"[light] {label}\n");
        foreach (var source in session.Lighting?.Sources ?? System.Array.Empty<PF2e.Utilities.LightSource>())
            text.Append($"  {source.Name} at ({source.Position.x}, {source.Position.y}) {source.BrightRadiusFeet}/{source.DimRadiusFeet} ft{(source.Carrier != null ? " carried" : "")}\n");
        for (int y = 0; y < layout.Height; y++)
        {
            text.Append("  ");
            for (int x = 0; x < layout.Width; x++)
            {
                var tile = new PF2eVec(x, y);
                char level = levels(tile) switch { LightLevel.BrightLight => 'B', LightLevel.DimLight => 'd', _ => '.' };
                text.Append(units.TryGetValue(tile, out var u) ? u : layout.IsWalkable(x, y) ? level : '#');
            }
            text.Append('\n');
        }
        GD.Print(text.ToString());
    }
}
