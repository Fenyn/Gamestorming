using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Content;
using Ungilded.Story;
using Ungilded.Terrain;
using Ungilded.Tutorial.Encounters;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Roamers on the field and their fights. Starts the Prologue director at the first beat on s7
/// (the floor −1 roamers are alive), advances the lines, then
/// checks: every roam line of the floor's screens stands a roamer on floor of its own room; roamers
/// wander and stay on their floor, in their room and within range; they stand still while the party
/// is held; a party member in reach draws a chase that ends in a touch; the touch parks the field,
/// runs prepare, run and release of the rolled fight on the real runner (a sewer board with the two
/// heroes and the rolled pack), builds the field again on the parked tile and takes the roamer away
/// for the run; a startled roamer touches nothing until its startle runs out. Then a lost roamer
/// fight, a floor change and a story fight keep the beaten roamers (FieldRoamSpike.Respawn.cs), and
/// real fights check the safety net (FieldRoamSpike.Safety.cs). Rendered, it saves the roamer board
/// and the field with a roamer in view.
/// </summary>
public partial class FieldRoamSpike : SpikeBase
{
    [Export] public PackedScene? PrologueScene { get; set; }
    [Export] public string ShotDirectory { get; set; } = "";
    [Export] public float QuickFadeSeconds { get; set; } = 0.05f;
    [Export] public float WaitTimeoutSeconds { get; set; } = 30f;

    /// <summary>Seconds the roamers get to wander for the floor check.</summary>
    [Export] public float WanderSeconds { get; set; } = 4f;

    /// <summary>Seconds the party is held for the still check.</summary>
    [Export] public float HoldSeconds { get; set; } = 1f;

    /// <summary>Metres from a roamer the party stands to draw its chase, under its notice distance.</summary>
    [Export] public float ChaseFromMetres { get; set; } = 3f;

    /// <summary>Frames between story input presses.</summary>
    [Export] public int PressGapFrames { get; set; } = 2;

    /// <summary>The screen the field opens on. It has no roamer and no pack.</summary>
    [Export] public string OpeningScreen { get; set; } = "s7_cistern";

    /// <summary>The screen whose roamer the alert and chase checks use.</summary>
    [Export] public string RoamScreen { get; set; } = "s5_collector_walk";

    /// <summary>The screen whose roamer the HP preview and startle checks use.</summary>
    [Export] public string StartleScreen { get; set; } = "s3_lower_walkway";

    [Export] public string BoardShotFile { get; set; } = "field_roam_board.png";
    [Export] public string FieldShotFile { get; set; } = "field_roam_s5.png";

    protected override string Banner => "==================== FIELD ROAM SPIKE ====================";

    private PrologueDirector _director = null!;
    private PrologueEncounterRunner _real = null!;
    private QuickWinRunner _runner = null!;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        if (PrologueScene == null)
        {
            AbortFail("[FieldRoam] PrologueScene is not assigned.");
            return;
        }
        if (SafetyOnly)
        {
            await CheckSafetyNet();
            await CheckPrologueBarks();
            return;
        }
        _director = PrologueScene.Instantiate<PrologueDirector>();
        _director.AutoStart = false;
        _director.TitleScenePath = "";
        if (Headless)
        {
            _director.BoardRevealSeconds = QuickFadeSeconds;
            _director.BlackoutSeconds = QuickFadeSeconds;
        }
        AddChild(_director);
        if (_director.Runner is not PrologueEncounterRunner real)
        {
            Check("the Prologue uses the real encounter runner", false);
            return;
        }
        _real = real;
        _runner = new QuickWinRunner(real);
        _director.Runner = _runner;

        var beats = _director.Beats.ToList();
        int opening = beats.FindIndex(b => b.StartScreen == OpeningScreen);
        Check($"the Prologue has a beat on {OpeningScreen} (beat {opening})", opening >= 0);
        if (opening < 0) return;
        var run = _director.RunAsync(opening);
        await Until(() => _director.LiveField is FieldStage);
        if (_director.LiveField is not FieldStage { Segment: var field } || field.Party.Walker is not { } walker || field.Party.Companion is not { } follower)
        {
            Check($"the start on {OpeningScreen} opens the field with a walker and a follower", false);
            return;
        }
        await AdvanceLines();
        await Until(() => !walker.Frozen && _director.Fade.IsClear);
        Check($"the party is free on {field.Floor.ActiveScreen} after the lines", !walker.Frozen && field.Floor.ActiveScreen == OpeningScreen);
        if (RimOptionsOnly)
        {
            await CaptureRimOptions(field, walker, follower);
            return;
        }

        CheckSpawns(field);
        Check($"{OpeningScreen} is empty: no roamer, no pack", field.Roamers.Standing.All(r => r.ScreenId != OpeningScreen)
            && field.Roamers.Packs.All(p => p.ScreenId != OpeningScreen));
        await CheckWander(field);
        await CheckHeld(field);
        await CheckAlert(field, walker, follower);
        WatchRoamerContact(field);
        await CheckChaseFight(field, walker, follower);
        await CheckHpAfterFight(field);
        await CheckRoamerLeadIn(field, walker);
        await CheckHpPreview(field, walker, follower);
        if (PolishOnly) return;
        await CheckStartle(field, walker, follower);

        Check("the director is still on the field after the roamer fights", !run.IsCompleted && _director.LiveField != null);
        await CheckNoRespawn(field, walker, follower, run);
        _director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

        await CheckFromLadder();
        await CheckFromTitle();
        await CheckSafetyNet();
        await CheckPrologueBarks();
    }

    /// <summary>Every roam line of the floor's screens is a roamer standing on floor of its room,
    /// within range of its home, facing a sprite.</summary>
    private void CheckSpawns(FieldSegment field)
    {
        int authored = field.Floor.Plan.Screens.Values.Sum(def => def.Roamers.Count);
        Check($"floor {field.CurrentFloor} stands {field.Roamers.Standing.Count} roamers for {authored} roam lines", field.Roamers.Standing.Count == authored && authored >= 3);
        foreach (var roamer in field.Roamers.Standing)
        {
            var tile = GridSpace.WorldToGrid(roamer.GlobalPosition);
            Check($"roamer {roamer.ScreenId}:{roamer.Id} ({roamer.Table}, range {roamer.Range}) stands on floor of its room at {tile}",
                field.Floor.Plan.IsFloor(tile) && field.Floor.Plan.RoomAt(tile) == roamer.ScreenId && tile == roamer.Home);
            Check($"roamer {roamer.ScreenId}:{roamer.Id} has a sprite", roamer.GetChildren().Any(c => c is Ungilded.Story.Cutscene.CutsceneActor));
            var roll = FieldEncounter.Roll(roamer.ScreenId, roamer.Id, roamer.Table, field.State.SeedFor(roamer.ScreenId, roamer.Id));
            Check($"roamer {roamer.ScreenId}:{roamer.Id} rolled its pack at spawn from its seed ({string.Join(", ", roamer.Fight?.Creatures ?? Array.Empty<string>())}) and shows its strongest ({roamer.FaceCreature})",
                roamer.Fight != null && roamer.Fight.Creatures.SequenceEqual(roll.Creatures) && roamer.Fight.Seed == roll.Seed
                && roamer.FaceCreature == RoamerTables.Strongest(roll.Creatures) && roll.Creatures.Contains(roamer.FaceCreature));
        }
        var tables = field.Roamers.Standing.Select(r => r.Table).Distinct().ToList();
        Check($"every roamer table is known ({string.Join(", ", tables)})", tables.All(t => RoamerTables.Names.Contains(t)));
        Check("a group's strongest is its highest level, then its most HP, then its most abilities",
            RoamerTables.Strongest(new[] { PrologueBestiary.SewerRatId, PrologueBestiary.ViciousSewerRatId }) == PrologueBestiary.ViciousSewerRatId
            && RoamerTables.Strongest(new[] { PrologueBestiary.SewerRatId, PrologueBestiary.DireSewerRatId }) == PrologueBestiary.DireSewerRatId
            && RoamerTables.Strongest(new[] { PrologueBestiary.SewerRatId, PrologueBestiary.SewerRatId }) == PrologueBestiary.SewerRatId);
    }

    /// <summary>Over <see cref="WanderSeconds"/>, every roamer stays on floor of its room within its
    /// range, and at least one of them moves.</summary>
    private async Task CheckWander(FieldSegment field)
    {
        var start = field.Roamers.Standing.ToDictionary(r => r, r => r.GlobalPosition);
        bool offFloor = false, outOfRoom = false, outOfRange = false;
        string offender = "";
        float moved = 0f;
        for (float waited = 0; waited < WanderSeconds; waited += (float)GetPhysicsProcessDeltaTime())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            foreach (var roamer in field.Roamers.Standing)
            {
                var at = GridSpace.WorldToGrid(roamer.GlobalPosition);
                if (!field.Floor.Plan.IsFloor(at)) { offFloor = true; offender = $"{roamer.ScreenId}:{roamer.Id} at {at}"; }
                if (field.Floor.Plan.RoomAt(at) != roamer.ScreenId) { outOfRoom = true; offender = $"{roamer.ScreenId}:{roamer.Id} at {at}"; }
                if (Math.Abs(at.x - roamer.Home.x) > roamer.Range || Math.Abs(at.y - roamer.Home.y) > roamer.Range)
                { outOfRange = true; offender = $"{roamer.ScreenId}:{roamer.Id} at {at}, home {roamer.Home}"; }
                moved = Mathf.Max(moved, Plane(roamer.GlobalPosition - start[roamer]).Length());
            }
        }
        Check($"over {WanderSeconds:0} s no roamer left its floor ({offender})", !offFloor);
        Check($"over {WanderSeconds:0} s no roamer left its room ({offender})", !outOfRoom);
        Check($"over {WanderSeconds:0} s no roamer went past its range ({offender})", !outOfRange);
        Check($"the roamers wander (farthest {moved:0.00} m from its start)", moved > 0.5f);
    }

    /// <summary>A held party holds the roamers too.</summary>
    private async Task CheckHeld(FieldSegment field)
    {
        field.Held = true;
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        var start = field.Roamers.Standing.ToDictionary(r => r, r => r.GlobalPosition);
        await WaitSeconds(HoldSeconds);
        float moved = field.Roamers.Standing.Max(r => Plane(r.GlobalPosition - start[r]).Length());
        field.Held = false;
        Check($"while the party is held no roamer moves (farthest {moved:0.000} m)", moved < 0.001f);
    }

    /// <summary>The party stands <see cref="ChaseFromMetres"/> from a roamer with a clear line: it
    /// chases, touches, and the fight runs on the real runner with the field parked.</summary>
    private async Task CheckChaseFight(FieldSegment field, PartyWalker walker, Follower follower)
    {
        var roamer = field.Roamers.Standing.FirstOrDefault(r => r.ScreenId == RoamScreen);
        Check($"{RoamScreen} has a roamer", roamer != null);
        if (roamer == null) return;
        string id = $"{roamer.ScreenId}:{roamer.Id}";
        var spawned = roamer.Fight;
        var stand = StandNear(roamer, ChaseFromMetres);
        Check($"a tile {ChaseFromMetres:0} m from roamer {id} on open floor exists ({stand})", stand != null);
        if (stand == null) return;

        FieldEncounter? fought = null;
        field.RoamerTouched += e => fought ??= e;
        bool chased = false;
        PF2eVec? parkedAt = null;
        bool suspended = false;
        int partyOnBoard = 0, packOnBoard = 0, enemiesExpected = -1;
        bool currentIsZero = false, fieldPrepared = false;
        string biome = "";
        _runner.DuringFieldRun = async e =>
        {
            await WatchFightReveal();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            var session = _real.Scene?.Session;
            partyOnBoard = session?.Team1.Count ?? 0;
            packOnBoard = session?.Team2.Count ?? 0;
            enemiesExpected = e.Creatures.Count;
            currentIsZero = _real.CurrentEncounter == PrologueEncounterRunner.FieldIndex;
            fieldPrepared = _real.CurrentFieldFight?.Id == e.Id;
            biome = session?.MapLayout?.Name ?? "";
            if (!Headless) await Shot(BoardShotFile);
        };
        void Watch()
        {
            if (roamer.Chasing) chased = true;
            if (field.Suspended && !suspended)
            {
                suspended = true;
                parkedAt = GridSpace.WorldToGrid(walker.GlobalPosition);
            }
        }
        GetTree().ProcessFrame += Watch;

        Stand(walker, follower, stand.Value, roamer.GlobalPosition);
        if (!Headless)
        {
            await WaitSeconds(0.3f);
            await Shot(FieldShotFile);
        }
        string release = $"release field {id}";
        await Until(() => _runner.Calls.Contains(release) && !field.Suspended && !walker.Frozen);
        GetTree().ProcessFrame -= Watch;

        Check($"roamer {id} chased the party", chased);
        Check($"roamer {id} touched the party and rolled a fight ({fought?.Id}: {string.Join(", ", fought?.Creatures ?? Array.Empty<string>())})", fought?.Id == id);
        Check($"the fight is the pack the roamer rolled at spawn, whose strongest it showed ({roamer.FaceCreature})",
            fought != null && spawned != null && fought.Creatures.SequenceEqual(spawned.Creatures) && fought.Seed == spawned.Seed
            && fought.Creatures.Contains(roamer.FaceCreature));
        var (min, max) = RoamerTables.GroupSizes(roamer.Table);
        Check($"the rolled pack has {min} to {max} creatures of the {roamer.Table} table", fought != null && fought.Creatures.Count >= min && fought.Creatures.Count <= max);
        Check($"the runner prepared, ran and released the fight ({string.Join(", ", _runner.Calls)})",
            _runner.Calls.SequenceEqual(new[] { $"prepare field {id}", $"run field {id}", release }));
        Check($"the board held the two heroes and the pack ({partyOnBoard} and {packOnBoard} of {enemiesExpected}) on a sewer layout ({biome})",
            partyOnBoard == 2 && packOnBoard == enemiesExpected && biome.StartsWith("Sewer", StringComparison.OrdinalIgnoreCase));
        Check("the real runner reports the field fight as prepared and its encounter as 0", fieldPrepared && currentIsZero);
        Check("the field was parked for the fight and built again", suspended && !field.Suspended && field.Visible);
        var at = GridSpace.WorldToGrid(walker.GlobalPosition);
        Check($"the party stands on the tile it was parked on ({at}, parked {parkedAt})", parkedAt is { } parked && at == parked);
        Check($"roamer {id} is gone from the floor and beaten for the run",
            !field.Roamers.Standing.Any(r => r.ScreenId == roamer.ScreenId && r.Id == roamer.Id) && field.State.BeatenRoamers.Contains((roamer.ScreenId, roamer.Id)));
        Check("the party is free after the fight", !walker.Frozen && field.Roamers.PendingFight == null);
    }

    /// <summary>A startled roamer under the party touches nothing until its startle runs out, then it does.</summary>
    private async Task CheckStartle(FieldSegment field, PartyWalker walker, Follower follower)
    {
        var roamer = field.Roamers.Standing.FirstOrDefault(r => r.ScreenId == StartleScreen);
        Check($"{StartleScreen} has a roamer", roamer != null);
        if (roamer == null) return;
        string id = $"{roamer.ScreenId}:{roamer.Id}";
        int callsBefore = _runner.Calls.Count;
        FieldEncounter? fought = null;
        field.RoamerTouched += e => fought ??= e;
        roamer.Startle();
        var under = roamer.GlobalPosition;
        Stand(walker, follower, new Vector2(under.X, under.Z), under + Vector3.Forward);
        await WaitSeconds(Mathf.Min(1f, roamer.StartleSeconds * 0.4f));
        Check($"a startled roamer under the party touches nothing for a moment ({roamer.StartleLeft:0.0} s of startle left)", fought == null && roamer.StartleLeft > 0f);
        string release = $"release field {id}";
        await Until(() => _runner.Calls.Contains(release) && !field.Suspended && !walker.Frozen);
        Check($"once the startle ran out the roamer touched the party and its fight ran ({string.Join(", ", _runner.Calls.Skip(callsBefore))})",
            fought?.Id == id && _runner.Calls.Skip(callsBefore).SequenceEqual(new[] { $"prepare field {id}", $"run field {id}", release }));
        Check($"{StartleScreen} has no roamer left; the other screens keep theirs ({field.Roamers.Standing.Count})",
            !field.Roamers.Standing.Any(r => r.ScreenId == StartleScreen) && field.Roamers.Standing.Count >= 1);
    }

    /// <summary>A tile about <paramref name="metres"/> from the roamer along a line of tiles it may walk
    /// and see across (its own <see cref="FieldRoamer.IsOpen"/>, so no exit, landing or spot), as a world
    /// point on the ground plane. Straight along the grid when it can, else the open tile nearest that
    /// distance with a clear line, for a roamer standing where walls crowd it.</summary>
    private static Vector2? StandNear(FieldRoamer roamer, float metres)
    {
        var from = roamer.GlobalPosition;
        int steps = Mathf.RoundToInt(metres);
        foreach (var dir in new[] { new PF2eVec(0, 1), new PF2eVec(0, -1), new PF2eVec(1, 0), new PF2eVec(-1, 0) })
        {
            var origin = GridSpace.WorldToGrid(from);
            bool clear = true;
            for (int i = 1; i <= steps && clear; i++)
            {
                var tile = new PF2eVec(origin.x + dir.x * i, origin.y + dir.y * i);
                clear = roamer.IsOpen?.Invoke(tile) ?? false;
            }
            if (clear) return new Vector2(origin.x + dir.x * steps + 0.5f, origin.y + dir.y * steps + 0.5f);
        }
        var at = new Vector2(from.X, from.Z);
        Vector2? best = null;
        for (int dy = -steps - 1; dy <= steps + 1; dy++)
            for (int dx = -steps - 1; dx <= steps + 1; dx++)
            {
                var centre = new Vector2(Mathf.Floor(at.X) + dx + 0.5f, Mathf.Floor(at.Y) + dy + 0.5f);
                float off = Mathf.Abs(centre.DistanceTo(at) - metres);
                if (off > StandSlackMetres || best is { } b && off >= Mathf.Abs(b.DistanceTo(at) - metres)) continue;
                if (ClearLine(roamer, at, centre)) best = centre;
            }
        return best;
    }

    /// <summary>How far from the asked distance <see cref="StandNear"/> may stand the party.</summary>
    private const float StandSlackMetres = 1f;

    private static bool ClearLine(FieldRoamer roamer, Vector2 from, Vector2 to)
    {
        const float step = 0.2f;
        int count = Mathf.CeilToInt(from.DistanceTo(to) / step);
        var home = GridSpace.WorldToGrid(new Vector3(from.X, 0f, from.Y));
        for (int i = 1; i <= count; i++)
        {
            var p = from.Lerp(to, i / (float)count);
            var tile = GridSpace.WorldToGrid(new Vector3(p.X, 0f, p.Y));
            if (tile != home && roamer.IsOpen?.Invoke(tile) != true) return false;
        }
        return true;
    }

    private static void Stand(PartyWalker walker, Follower follower, Vector2 lead, Vector3 facingToward)
    {
        var at = new Vector3(lead.X, 0f, lead.Y);
        walker.Teleport(at);
        var away = new Vector2(at.X - facingToward.X, at.Z - facingToward.Z).Normalized();
        follower.PlaceBehind(at, -away);
    }

    private async Task AdvanceLines()
    {
        for (float waited = 0; waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
        {
            if (_director.Dialogue.IsShowing)
            {
                GetViewport().PushInput(new InputEventAction { Action = StoryInput.Advance, Pressed = true });
                GetViewport().PushInput(new InputEventAction { Action = StoryInput.Advance, Pressed = false });
                for (int i = 0; i < PressGapFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
                continue;
            }
            if (_director.LiveField is FieldStage { Segment.Party.Walker: { Frozen: false } } && _director.Fade.IsClear) return;
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private async Task Shot(string file)
    {
        if (ShotDirectory.Length == 0) return;
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        var error = SaveViewportCapture($"{ShotDirectory}/{file}");
        Check($"saved {file}", error == Error.Ok);
    }

    private async Task Until(Func<bool> condition)
    {
        for (float waited = 0; !condition() && waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private static Vector2 Plane(Vector3 v) => new(v.X, v.Z);
}
