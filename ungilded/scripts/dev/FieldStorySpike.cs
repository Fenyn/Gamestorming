using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Look;
using Ungilded.Story;
using Ungilded.Tutorial.Encounters;
using Ungilded.Terrain;
using Ungilded.UI;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// The Prologue's Field beat on the real field with the real encounter runner behind
/// <see cref="QuickWinRunner"/> (real Prepare and Release, a won Run with no turns). Starts the
/// director at the Prologue's Field beat, presses E on the shut street ladder and checks the Field
/// beat's shut line plays and the field stays, walks the party to s1's spot and checks that Scene 1's first
/// line opens over the field with the party held and the camera framed, advances the box with the
/// story input and checks the party and camera are free again. Then walks to s2's cross spot,
/// advances Scene 2, and checks the fight (field parked, walker collider off, one
/// environment), then the resume (party on its parked tile, one environment and it is the field's,
/// the field's sprite tint, the lit rect on the party's room, collider on). Last it starts a new
/// director at Encounter 1 and checks the run's WorldState marks the earlier spots played and the
/// fight spot plays nothing again. Rendered, it saves <c>field_story_scene1.png</c> and
/// <c>field_story_resumed.png</c>. Before all this it checks the intro's hand-off into the field
/// (FieldStorySpike.Intro.cs).
/// </summary>
public partial class FieldStorySpike : SpikeBase
{
    [Export] public PackedScene? PrologueScene { get; set; }

    /// <summary>The way out of the field the party stands next to at the start.</summary>
    [Export] public string LeaveScreen { get; set; } = "s1_drop_tunnel";
    [Export] public string LeaveExit { get; set; } = "A";

    [Export] public string BanterScreen { get; set; } = "s1_drop_tunnel";
    [Export] public string BanterSpot { get; set; } = "1";
    [Export] public string FightScreen { get; set; } = "s2_ribbed_tunnel";
    [Export] public string FightSpot { get; set; } = "1";

    /// <summary>The encounter the fight spot plays.</summary>
    [Export] public int Encounter { get; set; } = 1;

    [Export] public string ShotDirectory { get; set; } = "";

    /// <summary>Fade length for the run, so the spike stays quick. The rendered run keeps the
    /// director's own fades.</summary>
    [Export] public float QuickFadeSeconds { get; set; } = 0.05f;

    /// <summary>Longest walk to one route corner.</summary>
    [Export] public float CornerSeconds { get; set; } = 15f;

    /// <summary>Longest wait for the director to reach a state.</summary>
    [Export] public float WaitTimeoutSeconds { get; set; } = 30f;

    /// <summary>Seconds the first line types and the field settles before the capture.</summary>
    [Export] public float ShotHoldSeconds { get; set; } = 2.5f;

    /// <summary>Farthest the follower may stand from the walker after a resume, metres.</summary>
    [Export] public float FollowerReachMetres { get; set; } = 2f;

    /// <summary>Nearest the follower may stand, metres: closer, its sprite hides behind the walker's.</summary>
    [Export] public float FollowerMinMetres { get; set; } = 0.3f;

    /// <summary>Frames between story input presses, so each press lands on its own frame.</summary>
    [Export] public int PressGapFrames { get; set; } = 2;

    protected override string Banner => "==================== FIELD STORY SPIKE ====================";

    private PrologueDirector _director = null!;

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);
        else GetWindow().Size = FrameViewport;
        if (PrologueScene == null)
        {
            AbortFail("[FieldStory] PrologueScene is not assigned.");
            return;
        }

        await CheckIntro();
        if (IntroOnly) return;

        _director = PrologueScene.Instantiate<PrologueDirector>();
        _director.AutoStart = false;
        _director.TitleScenePath = "";
        if (Headless)
        {
            _director.BoardRevealSeconds = QuickFadeSeconds;
            _director.BlackoutSeconds = QuickFadeSeconds;
        }
        AddChild(_director);
        Check("the Prologue uses the real encounter runner", _director.Runner is PrologueEncounterRunner);
        _encounterRunner = _director.Runner as PrologueEncounterRunner;
        var runner = new QuickWinRunner(_director.Runner);
        _director.Runner = runner;
        int fieldBeat = SewerStart.FieldBeat(_director);
        Check($"the Prologue has a Field beat (beat {fieldBeat})", fieldBeat >= 0);
        if (fieldBeat < 0) return;
        var run = _director.RunAsync(fieldBeat);

        await Until(() => _director.LiveField is FieldStage { Segment.Party.Walker.Frozen: false } && _director.Fade.IsClear);
        if (_director.LiveField is not FieldStage { Segment: var field } || field.Party.Walker is not { } walker)
        {
            Check("the Field beat opens the field with a walker", false);
            return;
        }
        Check("the field shows with the party free", !walker.Frozen);

        await CheckShutLeave(field, walker, _director.Beats[fieldBeat].ShutSequence);
        await CheckBanter(field, walker);
        await CheckPackWaits(field, walker);
        await CheckFight(field, walker, runner);
        CheckPackFought(field, walker);
        await CheckResumed(field, walker);

        walker.DebugMove = Vector2.Zero;
        Check("the director is still on the field after the fight spot", !run.IsCompleted && _director.LiveField != null);
        Check("the way out stays shut before the field-ending beat", !field.LeaveOpen);
        _director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

        await CheckJumpStart();
    }

    /// <summary>E on the street ladder at the start: the way out is shut, the Field beat's shut lines
    /// play over the field, and the field stays.</summary>
    private async Task CheckShutLeave(FieldSegment field, PartyWalker walker, DialogueSequence? shut)
    {
        Check("the Field beat has lines for a shut way out", shut is { Lines.Count: > 0 });
        if (shut == null) return;
        var exitTile = field.Floor.Plan.ExitTile(LeaveScreen, LeaveExit);
        await Drive(field, walker, exitTile, () => false);
        await WaitPhysics();
        Check($"the key cue shows over the shut way out {LeaveScreen}:{LeaveExit}",
            field.Cue.CueOver is ScreenExit { Id: var over } && over == LeaveExit);
        Input.ActionPress(InputNames.Interact);
        await WaitPhysics();
        Input.ActionRelease(InputNames.Interact);
        await Until(() => _director.Dialogue.CurrentLine != null);
        Check($"E on {LeaveScreen}:{LeaveExit} plays the shut line (\"{Quote(_director.Dialogue.CurrentLine)}\")",
            _director.Dialogue.CurrentLine == shut.Lines[0]);
        CheckBars("the shut ladder's line", false);
        Check("the party is held while the shut line shows", walker.Frozen);
        int presses = await PressUntilClosed(shut);
        await Until(() => !walker.Frozen);
        Check($"the shut line closes ({presses} presses) and the party is free on the field",
            !_director.Dialogue.IsShowing && !walker.Frozen && _director.LiveField != null && !field.LeaveOpen);
    }

    /// <summary>The first Dialogue beat a story spot plays, by the spot's beat id.</summary>
    private DialogueSequence? SequenceFor(FieldSegment field, string screen, string id)
    {
        if (Spot(field, screen, id) is not { } spot) return null;
        return _director.Beats.FirstOrDefault(b => b.Kind == BeatKind.Dialogue && b.Trigger == spot.BeatId)?.Sequence;
    }

    private async Task CheckBanter(FieldSegment field, PartyWalker walker)
    {
        var spot = SpotTile(field, BanterScreen, BanterSpot);
        var banter = SequenceFor(field, BanterScreen, BanterSpot);
        Check($"{BanterScreen} has spot {BanterSpot} and a dialogue beat it plays ({banter?.Id})", spot != null && banter != null);
        if (spot is not { } tile || banter == null) return;
        await Drive(field, walker, tile, () => _director.Dialogue.CurrentLine != null);
        await Until(() => _director.Dialogue.CurrentLine != null);
        var line = _director.Dialogue.CurrentLine;
        Check($"the dialogue box opens with {banter.Id}'s first line (\"{Quote(line)}\")", line == banter.Lines[0]);
        Check("the party is held while the box shows", walker.Frozen && field.Party.Companion?.Frozen != false);
        Check("the line shows over the field, not over black", _director.Fade.IsClear && _director.LiveSet == null);
        Check("the camera frames the party for the dialogue", field.Camera.DialogueFramed);
        CheckBars($"{banter.Id}'s first line", true);
        if (!Headless)
        {
            await WaitSeconds(ShotHoldSeconds);
            SaveViewportCapture(ShotDirectory.PathJoin("field_story_scene1.png"));
        }

        int presses = await PressUntilClosed(banter);
        Check($"the story input closes the box ({presses} presses for {banter.Lines.Count} lines, {Pages(banter)} pages)",
            !_director.Dialogue.IsShowing);
        await Until(() => !walker.Frozen);
        Check("the party is free after the last line", !walker.Frozen);
        Check("the camera is the player's again after the last line", !field.Camera.DialogueFramed);
        CheckBars($"after {banter.Id}'s last line", false);
        CheckBanterCues(field, walker);
    }

    private async Task CheckFight(FieldSegment field, PartyWalker walker, QuickWinRunner runner)
    {
        bool colliderOffInFight = false, fieldParkedInFight = false;
        int environmentsInFight = 0;
        runner.DuringRun = async _ =>
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            colliderOffInFight = !walker.CollisionEnabled;
            fieldParkedInFight = field.Suspended && !field.Visible;
            environmentsInFight = ActiveEnvironments().Count;
            await CheckStoryOpening();
            await CheckCombatCameraOverField(field);
        };
        var spot = Spot(field, FightScreen, FightSpot);
        Check($"{FightScreen} has spot {FightSpot}", spot != null);
        if (spot == null) return;
        var tile = GridSpace.WorldToGrid(spot.GlobalPosition);
        var area = SpotArea(spot);
        PF2eVec? firedAt = null;
        void OnSpot(string screen, string id, StorySpotKind kind, string beat)
        {
            if (screen == FightScreen && id == FightSpot) firedAt = GridSpace.WorldToGrid(walker.GlobalPosition);
        }
        field.SpotTriggered += OnSpot;
        bool suspended = false;
        PF2eVec? parkedAt = null;
        void Watch()
        {
            if (!field.Suspended || suspended) return;
            suspended = true;
            parkedAt = GridSpace.WorldToGrid(walker.GlobalPosition);
        }
        GetTree().ProcessFrame += Watch;

        await Drive(field, walker, tile, () => firedAt != null);
        await CheckPackStepOut(field, walker, runner);
        string release = $"release {Encounter}";
        for (float waited = 0; waited < WaitTimeoutSeconds && !(runner.Calls.Contains(release) && !walker.Frozen && !field.Suspended); waited += (float)GetProcessDeltaTime())
        {
            if (_director.Dialogue.IsShowing) _director.Dialogue.Advance();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        GetTree().ProcessFrame -= Watch;
        field.SpotTriggered -= OnSpot;

        Check($"{FightScreen}:{FightSpot} fired (party at {firedAt})", firedAt != null);
        Check($"the real runner prepared, ran and released Encounter {Encounter} ({string.Join(", ", runner.Calls)})",
            runner.Calls.SequenceEqual(new[] { $"prepare {Encounter}", $"run {Encounter}", release }));
        Check($"during the fight the field is parked, the walker's collider is off and one environment is active ({environmentsInFight})",
            fieldParkedInFight && colliderOffInFight && environmentsInFight == 1);
        Check("the field was parked for the fight and built again", suspended && !field.Suspended && field.Visible);
        Check("the field camera is current again", field.Camera.Camera.Current);
        var at = GridSpace.WorldToGrid(walker.GlobalPosition);
        // The spot fires as the leader's capsule touches its box, so the leader's centre may stand on
        // the tile next to the area.
        Check($"the party stands on the tile it was parked on, at the spot ({at}, parked {parkedAt}, fired at {firedAt}, spot area {area})",
            parkedAt is { } parked && at == parked && TilesFrom(area, at) <= 1);
        Check("the party is free after the fight's lines", !walker.Frozen && !_director.Dialogue.IsShowing);
    }

    /// <summary>After the fight and its lines: the field's look is the one live look and the lit room
    /// is the party's.</summary>
    private async Task CheckResumed(FieldSegment field, PartyWalker walker)
    {
        var environments = ActiveEnvironments();
        var look = field.Stage.Look;
        Check($"one WorldEnvironment is active after the resume, the field's ({environments.Count})",
            environments.Count == 1 && look != null && environments[0] == look.Environment);
        Check("the field's look sets the sprite tint", look != null && look.Visible && LookScene.ActiveSpriteTint == look.SpriteTint);
        var tile = GridSpace.WorldToGrid(walker.GlobalPosition);
        string? room = field.Floor.Plan.RoomAt(tile);
        // The shader global reads back as zero at run time, so the check reads the value the segment
        // last wrote to it.
        var lit = field.Rooms.LitRect;
        bool litOnRoom = room != null && field.Floor.RoomRects.TryGetValue(room, out var rect)
            && lit.IsEqualApprox(new Vector4(rect.Position.X, rect.Position.Y, rect.End.X, rect.End.Y));
        Check($"the lit rect is on the party's room ({room}, active {field.Floor.ActiveScreen}, {lit})",
            room == field.Floor.ActiveScreen && litOnRoom);
        Check("the walker's collider is on again", walker.CollisionEnabled);
        var follower = field.Party.Companion;
        float gap = follower == null ? float.MaxValue : follower.GlobalPosition.DistanceTo(walker.GlobalPosition);
        Check($"the follower is back beside the walker ({gap:0.00} m, visible {follower?.IsVisibleInTree()})",
            follower != null && follower.IsVisibleInTree() && gap >= FollowerMinMetres && gap <= FollowerReachMetres);
        if (Headless) return;
        await WaitSeconds(ShotHoldSeconds);
        SaveViewportCapture(ShotDirectory.PathJoin("field_story_resumed.png"));
    }

    /// <summary>A start at the fight's encounter: the jumped-to spot and the ones before it count as
    /// played, the fight plays at once, and walking over the spot plays nothing again.</summary>
    private async Task CheckJumpStart()
    {
        var director = PrologueScene!.Instantiate<PrologueDirector>();
        director.AutoStart = false;
        director.TitleScenePath = "";
        if (Headless)
        {
            director.BoardRevealSeconds = QuickFadeSeconds;
            director.BlackoutSeconds = QuickFadeSeconds;
        }
        AddChild(director);
        _director = director;
        var runner = new QuickWinRunner(director.Runner);
        director.Runner = runner;
        int start = director.Beats.ToList().FindIndex(b => b.Kind == BeatKind.Encounter && b.Encounter == Encounter);
        _ = director.RunAsync(start);
        string release = $"release {Encounter}";
        for (float waited = 0; waited < WaitTimeoutSeconds
            && !(runner.Calls.Contains(release) && director.LiveField is FieldStage { Segment.Party.Walker.Frozen: false }); waited += (float)GetProcessDeltaTime())
        {
            if (director.Dialogue.IsShowing) director.Dialogue.Advance();
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        if (director.LiveField is not FieldStage { Segment: var field } || field.Party.Walker is not { } walker)
        {
            Check($"a start at beat {start} opens the field with a walker", false);
            return;
        }
        Check($"a start at beat {start} plays Encounter {Encounter} at once ({string.Join(", ", runner.Calls)})",
            runner.Calls.SequenceEqual(new[] { $"prepare {Encounter}", $"run {Encounter}", release }));
        Check($"the run's WorldState counts {BanterScreen}:{BanterSpot} and {FightScreen}:{FightSpot} as played",
            field.State == director.World && director.World.PlayedSpots.Contains((BanterScreen, BanterSpot))
            && director.World.PlayedSpots.Contains((FightScreen, FightSpot)));
        Check("the way out stays shut before the field-ending beat", !field.LeaveOpen);

        if (SpotTile(field, FightScreen, FightSpot) is { } tile)
        {
            int beats = 0;
            director.BeatStarted += (_, _) => beats++;
            await Drive(field, walker, tile, () => false);
            await WaitSeconds(QuickFadeSeconds);
            Check($"walking over {FightScreen}:{FightSpot} again plays no beat ({beats})",
                beats == 0 && runner.Calls.Count == 3 && !director.Dialogue.IsShowing);
        }
        else Check($"{FightScreen} has spot {FightSpot}", false);
        walker.DebugMove = Vector2.Zero;
        director.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>Every WorldEnvironment in the tree with an environment set.</summary>
    private System.Collections.Generic.List<WorldEnvironment> ActiveEnvironments() =>
        GetTree().Root.FindChildren("*", nameof(WorldEnvironment), true, false)
            .OfType<WorldEnvironment>().Where(e => e.Environment != null).ToList();

    /// <summary>The global tile at the centre of a spot, or null when the screen has no such spot.</summary>
    private static PF2eVec? SpotTile(FieldSegment field, string screen, string id) =>
        Spot(field, screen, id) is { } spot ? GridSpace.WorldToGrid(spot.GlobalPosition) : null;

    /// <summary>The global tiles a spot covers. The node stands at the centre of its area.</summary>
    private static Rect2I SpotArea(StorySpot spot)
    {
        var corner = spot.GlobalPosition - new Vector3(spot.Size.X, 0f, spot.Size.Y) / 2f;
        var tile = GridSpace.WorldToGrid(corner + new Vector3(TileInset, 0f, TileInset));
        return new Rect2I(tile.x, tile.y, spot.Size.X, spot.Size.Y);
    }

    /// <summary>Metres in from an area's corner, so the corner reads as its own tile.</summary>
    private const float TileInset = 0.25f;

    private static StorySpot? Spot(FieldSegment field, string screen, string id) =>
        field.Floor.Screens.TryGetValue(screen, out var node)
            ? node.Spots.GetChildren().OfType<StorySpot>().FirstOrDefault(s => s.Id == id)
            : null;

    /// <summary>Tiles between <paramref name="tile"/> and the nearest tile of <paramref name="area"/>
    /// (Chebyshev).</summary>
    private static int TilesFrom(Rect2I area, PF2eVec tile) => Math.Max(
        Math.Max(area.Position.X - tile.x, tile.x - (area.End.X - 1)),
        Math.Max(Math.Max(area.Position.Y - tile.y, tile.y - (area.End.Y - 1)), 0));

    /// <summary>Walk the route from the party's tile to <paramref name="to"/> until
    /// <paramref name="done"/>; the party stops there and the input is let go.</summary>
    private async Task Drive(FieldSegment field, PartyWalker walker, PF2eVec to, Func<bool> done)
    {
        var from = GridSpace.WorldToGrid(walker.GlobalPosition);
        var route = FieldRoute.Find(field, from, to, walker.MaxStepHeight);
        Check($"a route joins {from} to {to} ({route.Count} tiles)", route.Count > 0);
        float arrive = Mathf.Max(walker.RunSpeed, walker.WalkSpeed) / Engine.PhysicsTicksPerSecond;
        int frames = Mathf.RoundToInt(CornerSeconds * Engine.PhysicsTicksPerSecond);
        foreach (var corner in FieldRoute.Corners(route))
        {
            var point = FieldRoute.Centre(corner);
            for (int i = 0; i < frames && !done(); i++)
            {
                var offset = point - new Vector2(walker.GlobalPosition.X, walker.GlobalPosition.Z);
                if (offset.Length() <= arrive) break;
                walker.DebugMove = PartyDrive.ToInput(walker, new Vector3(offset.X, 0f, offset.Y).Normalized());
                await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
            }
            if (done()) break;
        }
        walker.DebugMove = Vector2.Zero;
        await Until(done);
    }

    /// <summary>Press the story advance action until the dialogue box closes. Returns the presses.</summary>
    /// <summary>Press the story advance action until the box that plays <paramref name="sequence"/>
    /// closes, at most twice per page (finish the typing, then advance) plus one for a press that
    /// lands between lines. Returns the presses.</summary>
    private async Task<int> PressUntilClosed(DialogueSequence sequence)
    {
        int presses = 0, cap = PressesPerPage * Pages(sequence) + 1;
        for (float waited = 0; _director.Dialogue.IsShowing && presses < cap && waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
        {
            GetViewport().PushInput(new InputEventAction { Action = StoryInput.Advance, Pressed = true });
            GetViewport().PushInput(new InputEventAction { Action = StoryInput.Advance, Pressed = false });
            presses++;
            for (int i = 0; i < PressGapFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        return presses;
    }

    /// <summary>Presses a page needs: one to finish its typing, one to advance.</summary>
    private const int PressesPerPage = 2;

    /// <summary>Pages the box shows for <paramref name="sequence"/>: one per paragraph of each line.</summary>
    private static int Pages(DialogueSequence sequence) =>
        sequence.Lines.Sum(l => l.Text.Split(ParagraphBreak, StringSplitOptions.RemoveEmptyEntries).Length);

    private const string ParagraphBreak = "\n\n";

    private async Task WaitPhysics()
    {
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
    }

    private async Task Until(Func<bool> condition)
    {
        for (float waited = 0; !condition() && waited < WaitTimeoutSeconds; waited += (float)GetProcessDeltaTime())
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private static string Quote(DialogueLine? line) => line == null ? "" : line.Text.Length <= QuoteLength ? line.Text : line.Text[..QuoteLength] + "...";

    private const int QuoteLength = 40;
}
