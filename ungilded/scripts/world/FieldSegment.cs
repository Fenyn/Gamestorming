using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Story;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// A field: several screens on one or more floors (contract: <c>engineering/screens.md</c>,
/// "Segments" and "Floors"). <see cref="WorldPlan"/> places every floor; the segment builds one floor
/// at a time. That floor's screen scenes are hosted under %Rooms without their own stages, and %Stage
/// builds the floor's merged layout once, with the gaps between rooms filled with rock
/// (<see cref="SegmentVoidFill"/>). Global tile (x, y) spans world x..x+1, z..z+1 on every floor, so
/// %Stage stands at the floor's origin. A climb to another floor frees this floor and builds that one
/// (<see cref="FloorTransition"/>). The room that holds the leader's tile is lit.
/// Each system of the field is a component below this node (FieldSegment.Wiring.cs). This class holds what takes
/// several of them: the frame, the moves, parking, and what an exit or a spot does.
/// </summary>
public partial class FieldSegment : Node3D
{
    [Export] public PackedScene[] Screens { get; set; } = Array.Empty<PackedScene>();

    /// <summary>Global tile of each screen's layout tile (0, 0), index for index with
    /// <see cref="Screens"/>. A screen past the end of this list is auto-placed with a warning. Each
    /// screen's floor comes from its own <see cref="ScreenScene.Floor"/>.</summary>
    [Export] public Godot.Collections.Array<Vector2I> Offsets { get; set; } = new();

    /// <summary>The wall a climb's ladder leans on, by "screen:exit": 0 north, 1 east, 2 south, 3 west. A
    /// climb not named takes the first wall beside it.</summary>
    [Export] public Godot.Collections.Dictionary<string, int> ClimbWalls { get; set; } = new();

    [Export] public string StartScreen { get; set; } = "";

    [Export] public string StartExit { get; set; } = "";

    /// <summary>Seconds the fade takes to go down, and again to come up, on a jump or a climb.</summary>
    [Export] public float JumpDipSeconds { get; set; } = 0.25f;

    public TerrainStage Stage => GetNode<TerrainStage>("%Stage");

    public OrbitCameraRig Camera => GetNode<OrbitCameraRig>("%Camera");

    /// <summary>Parent of the current floor's screen nodes.</summary>
    public Node3D RoomLayer => GetNode<Node3D>("%Rooms");

    internal FadeOverlay Fade => GetNode<FadeOverlay>("%Fade");

    /// <summary>The run's field state: played spots and used exits. The host hands in the run's
    /// instance before the segment enters the tree; on its own the segment keeps its own.</summary>
    public WorldState State { get => _inputs.State; set => _inputs.State = value; }

    /// <summary>Every floor of the field, set in <see cref="_Ready"/>.</summary>
    public WorldPlan World => _builder.World;

    /// <summary>The floor that is built.</summary>
    public int CurrentFloor => Floor.Plan.Floor;

    /// <summary>Every screen's definition, in <see cref="Screens"/> order.</summary>
    public IReadOnlyList<ScreenDefinition> Definitions => _definitions;

    /// <summary>Set before the segment enters the tree to have the host run <see cref="Building"/>, as the intro
    /// does behind its pages. Until it is done the field has no party and answers nothing.</summary>
    public bool BuildsLater { get; set; }

    /// <summary>The build that <see cref="_Ready"/> starts: the start floor with the party on it.</summary>
    public StagedWork Building { get; private set; } = null!;

    public override void _Ready()
    {
        WireComponents();
        Building = new StagedWork(BuildSteps());
        if (!BuildsLater) Building.Finish();
    }

    private IEnumerable<Func<bool>?> BuildSteps()
    {
        foreach (var scene in Screens)
        {
            _builder.ReadScreen(scene);
            yield return null;
        }
        _builder.PlanWorld(StartScreen);
        foreach (var plan in World.Floors.Values)
        {
            foreach (var line in plan.AutoPlaced) GD.PushWarning(line);
            foreach (var line in plan.Pending) GD.Print($"[FieldSegment] floor {plan.Floor}: {line}");
        }

        Cue.AddCue();
        Rules.PassThrough(StartScreen, StartExit);
        yield return null;
        foreach (var step in _builder.FloorSteps(World.FloorOf[StartScreen])) yield return step;
        SetActiveRoom(StartScreen, false);
        yield return null;
        foreach (var step in Party.SpawnParty(StartScreen, StartExit)) yield return step;
        Rooms.FollowParty(StartScreen);
        if (Party.Leader == null) FrameWhole();
        if (GetTree().CurrentScene == this)
            GD.PushWarning("[FieldSegment] the field runs with no host: roamers chase and touch, but no fight runs and no beat plays. Run the title's Prologue or scenes/dev/field_play.tscn for those.");
    }

    /// <summary>Stop following and frame the whole floor.</summary>
    public void FrameWhole()
    {
        var layout = Floor.Plan.Layout;
        Camera.Unfollow();
        Camera.FrameBoard(GridSpace.BoardCenter(layout.Width, layout.Height, Stage.HeightMap) + Stage.Position,
            layout.Width, layout.Height);
    }

    public override void _Process(double delta)
    {
        Party.KeepOpenLantern();
        Actors.KeepRuns();
        Actors.KeepPictureWaits(delta);
        KeepFeet(delta);
        Rooms.PassDay(delta);
        Cue.KeepMarks(delta, Talk.Talking);
        if (Party.Leader == null) return;
        People.KeepTints();
        if (!_hold.Moving) Framing.LookAtTalk();
        if (_hold.Moving)
        {
            // Behind the black after a door, so that nothing fades once the picture is back.
            Overhead.FadeOverhead(delta);
            Overhead.KeepHouses();
            return;
        }
        Stage.Cutaway?.SetFigures(Party.Figures().Concat(Roamers.PackFigures()), Party.Figures().Count());
        Dressing.KeepPartyInView();
        Overhead.FadeOverhead(delta);
        Overhead.KeepHouses();
        var room = Floor.Plan.RoomAt(GridSpace.WorldToGrid(Party.Leader.GlobalPosition));
        if (room != null && room != Floor.ActiveScreen) SetActiveRoom(room, true);
        else if (!Cutaway.ShowsEveryRoom) Cutaway.CutForSight(arrive: false, delta);
        Cutaway.LiftCovers(delta);
        ReportNearRoamer();
        Water.DrainSeenFloods();
        if (!Blocked) Cue.CueStanding();
    }

    /// <summary>The field's party HP rows, or null in a field scene without them.</summary>
    public FieldPartyHp? PartyHp => GetNodeOrNull<FieldPartyHp>("%PartyHp");

    /// <summary>Tell the party HP rows whether a roamer of the lit room stands within their preview distance of the leader.</summary>
    private void ReportNearRoamer()
    {
        if (PartyHp is not { } rows || Party.Leader == null) return;
        var at = Party.Leader.GlobalPosition;
        float reach = rows.PreviewMetres;
        rows.SetNearRoamer(!Held && Roamers.Standing.Any(r => IsInstanceValid(r) && r.ScreenId == Floor.ActiveScreen
            && new Vector2(r.GlobalPosition.X - at.X, r.GlobalPosition.Z - at.Z).Length() <= reach));
    }
}
