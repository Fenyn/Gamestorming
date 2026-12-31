using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Autoload;
using Ungilded.UI;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Checks the first field segment (<c>scenes/world/field.tscn</c>): authored placement and its seam
/// checks, the auto-placement fallback, the merged layout, the lit room following a stand-in leader
/// body, a Cross spot, and the jump through s2's exit C to s3 and back. Rendered, it saves the
/// segment from the rig's framing with s1 lit and again with s2 lit.
/// </summary>
public partial class FieldSegmentSpike : SpikeBase
{
    [Export] public PackedScene? FieldScene { get; set; }
    [Export] public string ShotDirectory { get; set; } = "";
    [Export] public Vector2I ShotSize { get; set; } = new(1600, 900);
    [Export] public float SettleSeconds { get; set; } = 2f;

    /// <summary>Longest wait, seconds, for a jump's fade dip to finish.</summary>
    [Export] public float JumpTimeoutSeconds { get; set; } = 3f;

    /// <summary>Physics frames the areas get to see a moved body.</summary>
    [Export] public int PhysicsSettleFrames { get; set; } = 3;

    /// <summary>Stand-in leader body: a capsule like the walker's.</summary>
    [Export] public float LeaderRadius { get; set; } = 0.3f;
    [Export] public float LeaderHeight { get; set; } = 1.6f;

    private const string S1 = "s1_drop_tunnel";
    private const string S2 = "s2_ribbed_tunnel";
    private const string S3 = "s3_lower_walkway";

    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (FieldScene == null)
        {
            Check("spike scene wires FieldScene", false);
            return;
        }
        if (!Headless) GetWindow().SetFlag(Window.Flags.NoFocus, true);

        var field = FieldScene.Instantiate<FieldSegment>();
        AddChild(field);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);

        CheckPlacement(field.Floor.Plan);
        CheckFloors(field);
        CheckAuthoring(field);
        CheckWorldOrigins(field);
        CheckBackWall(field);
        Check($"start room is {S1} (got {field.Floor.ActiveScreen})", field.Floor.ActiveScreen == S1);
        await CheckPartyWalk(field);

        // A stand-in leader takes over from the walker, which stays in s2, and lights s1 again.
        var leader = Leader(field.Party.PartyLayers);
        AddChild(leader);
        field.Party.Leader = leader;
        await MoveTo(leader, field.Party.Arrival(S1, field.StartExit).At);
        await WaitSeconds(field.Rooms.RoomFadeSeconds);
        Check($"stand-in leader in {S1} lights it (got {field.Floor.ActiveScreen})", field.Floor.ActiveScreen == S1);
        if (!Headless) await OverviewShot(field, "field_segment_overview.png");

        var rooms = new List<(string From, string To)>();
        var spots = new List<(string Screen, string Spot, StorySpotKind Kind, string Beat)>();
        field.ActiveRoomChanged += (from, to) => rooms.Add((from, to));
        field.SpotTriggered += (screen, spot, kind, beat) => spots.Add((screen, spot, kind, beat));

        await MoveTo(leader, field.Party.Arrival(S2, "A").At);
        Check($"leader in {S2} lights it (got {field.Floor.ActiveScreen})", field.Floor.ActiveScreen == S2);
        Check($"ActiveRoomChanged fired {S1} -> {S2} ({string.Join(", ", rooms)})", rooms.Contains((S1, S2)));
        await WaitSeconds(field.Rooms.RoomFadeSeconds);
        var rect = field.Floor.RoomRects[S2];
        var expected = new Vector4(rect.Position.X, rect.Position.Y, rect.End.X, rect.End.Y);
        Check($"look_board_rect ends at {S2}'s rect {expected} (got {field.Rooms.LitRect})", field.Rooms.LitRect.IsEqualApprox(expected));
        if (!Headless) await OverviewShot(field, "field_segment_s2_active.png", lightAll: false);

        var cross = field.Floor.Plan.Screens[S2].Spots.First(s => s.Kind == StorySpotKind.Cross);
        await MoveTo(leader, field.Floor.TileCentre(S2, cross.Tile));
        Check($"{S2}'s Cross spot {cross.Id} fired ({string.Join(", ", spots)})",
            spots.Any(s => s.Screen == S2 && s.Spot == cross.Id && s.Kind == StorySpotKind.Cross && s.Beat == cross.BeatId));
        await CheckExamine(field, leader, spots);

        var enter = field.Floor.Plan.Screens[S1].Spots.First(s => s.Kind == StorySpotKind.Enter);
        if (!field.State.PlayedSpots.Contains((S1, enter.Id)))
            await MoveTo(leader, field.Floor.TileCentre(S1, enter.Tile));
        Check($"{S1}'s Enter spot {enter.Id} has played before the climb", field.State.PlayedSpots.Contains((S1, enter.Id)));
        await CheckHold(field, leader);
        await CheckSameFloorJump(field, leader);
        await Climb(field, leader, S2, "C", S3, "A");
        if (!Headless) await Shot("field_floor_s3.png");
        await Climb(field, leader, S3, "A", S2, "C");
        await CheckFullRoute(field);

        field.QueueFree();
        leader.QueueFree();
    }

    private void CheckPlacement(FloorPlan plan)
    {
        Check($"no screen auto-placed ({string.Join("; ", plan.AutoPlaced)})", plan.AutoPlaced.Count == 0);

        var b = plan.ExitTile(S1, "B");
        var a = plan.ExitTile(S2, "A");
        Check($"{S2}:A ({a.x}, {a.y}) is one tile north of {S1}:B", a.x == b.x && a.y == b.y - 1);
        Check($"{S2} lies north of {S1}", plan.Rooms[S2].Y + plan.Rooms[S2].Height <= plan.Rooms[S1].Y);

        int minX = plan.Rooms.Values.Min(r => r.X), minY = plan.Rooms.Values.Min(r => r.Y);
        int width = plan.Rooms.Values.Max(r => r.X + r.Width) - minX;
        int height = plan.Rooms.Values.Max(r => r.Y + r.Height) - minY;
        Check($"merged layout {plan.Layout.Width}x{plan.Layout.Height} equals the bounding box {width}x{height}",
            plan.Layout.Width == width && plan.Layout.Height == height);

        int painted = plan.Screens.Values.Sum(Painted);
        int merged = Painted(plan.Layout);
        Check($"merged layout keeps every painted tile ({merged} of {painted}), so none overlap", merged == painted);

        Check($"{S2}:C -> {S3}:A is a climb",
            plan.Links.Any(l => l is { FromScreen: S2, FromExit: "C", ToScreen: S3, Kind: SegmentLinkKind.Climb }));
        Check($"{S1}:B -> {S2}:A is a seam",
            plan.Links.Any(l => l is { FromScreen: S1, FromExit: "B", ToScreen: S2, Kind: SegmentLinkKind.Seam }));
        Check($"{S2}:B -> {S4}:A is a seam",
            plan.Links.Any(l => l is { FromScreen: S2, FromExit: "B", ToScreen: S4, Kind: SegmentLinkKind.Seam }));
        Check($"floor {plan.Floor} has no pending exit ({string.Join("; ", plan.Pending)})", plan.Pending.Count == 0);
    }

    /// <summary>s3 is a floor below s2 with its ladder under s2's, and the climb is checked.</summary>
    private void CheckFloors(FieldSegment field)
    {
        var world = field.World;
        Check($"{S1} and {S2} are on floor 0, {S3} on floor {world.FloorOf[S3]}",
            world.FloorOf[S1] == 0 && world.FloorOf[S2] == 0 && world.FloorOf[S3] < 0);
        Check($"the start floor is {S1}'s ({field.CurrentFloor})", field.CurrentFloor == world.FloorOf[S1]);
        var top = world.PlanOf(S2).ExitTile(S2, "C");
        var foot = world.PlanOf(S3).ExitTile(S3, "A");
        Check($"{S2}:C {top} and {S3}:A {foot} share x and y", top == foot);
        bool paired = world.Climbs.All(c => world.Climbs.Any(r =>
            r.FromScreen == c.ToScreen && r.FromExit == c.ToExit && r.ToScreen == c.FromScreen && r.ToExit == c.FromExit));
        Check($"every climb runs both ways ({string.Join(", ", world.Climbs.Select(c => $"{c.FromScreen}:{c.FromExit}"))})",
            paired && world.Climbs.Count > 0);

        var moved = Authored(field);
        moved[S3] = new PF2eVec(moved[S3].x + 1, moved[S3].y);
        string message = Throws(() => WorldPlan.Build(field.Definitions, moved, field.StartScreen));
        Check($"a climb whose tiles do not share x and y throws naming both ({message})",
            message.Contains($"{S2}:C") && message.Contains($"{S3}:A"));
    }

    /// <summary>A wrong authored offset throws naming both exits; with no offsets the fallback
    /// places each floor's screens and warns per screen.</summary>
    private void CheckAuthoring(FieldSegment field)
    {
        var wrong = Authored(field);
        wrong[S2] = new PF2eVec(wrong[S2].x + 1, wrong[S2].y);
        string message = Throws(() => WorldPlan.Build(field.Definitions, wrong, field.StartScreen));
        Check($"a wrong offset throws naming both exits ({message})",
            message.Contains($"{S1}:B") && message.Contains($"{S2}:A") && message.Contains("gap"));

        var auto = WorldPlan.Build(field.Definitions, new Dictionary<string, PF2eVec>(), field.StartScreen);
        var ground = auto.Floors[0];
        bool seamSame = ground.Offsets[S2].x - ground.Offsets[S1].x == field.Floor.Plan.Offsets[S2].x - field.Floor.Plan.Offsets[S1].x
            && ground.Offsets[S2].y - ground.Offsets[S1].y == field.Floor.Plan.Offsets[S2].y - field.Floor.Plan.Offsets[S1].y;
        Check($"auto-placement puts {S2} across the seam as authored ({seamSame})", seamSame);
        var lines = auto.Floors.Values.SelectMany(plan => plan.AutoPlaced).ToList();
        Check($"auto-placement warns once per screen ({string.Join("; ", lines)})",
            lines.Count == field.Definitions.Count && lines.All(line => line.StartsWith("SEGMENT AUTO-PLACED")));
    }

    private static Dictionary<string, PF2eVec> Authored(FieldSegment field) =>
        field.World.Floors.Values.SelectMany(plan => plan.Offsets).ToDictionary(pair => pair.Key, pair => pair.Value);

    private static string Throws(Action action)
    {
        try
        {
            action();
        }
        catch (InvalidOperationException e)
        {
            return e.Message;
        }
        return "";
    }

    /// <summary>Wait out a jump's or a climb's fade dip.</summary>
    private async Task WaitMove(FieldSegment field)
    {
        double waited = 0;
        while (field.Jumping && waited < JumpTimeoutSeconds)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            waited += GetProcessDeltaTime();
        }
    }

    private static PF2eVec GridSpaceTile(Node3D node) => Ungilded.Terrain.GridSpace.WorldToGrid(node.GlobalPosition);

    /// <summary>Every Examine spot of the segment: standing on it shows the key cue and plays
    /// nothing; interact plays it once; the cue hides after.</summary>
    private async Task CheckExamine(FieldSegment field, Node3D leader,
        List<(string Screen, string Spot, StorySpotKind Kind, string Beat)> spots)
    {
        var examine = field.Floor.Plan.Screens
            .SelectMany(pair => pair.Value.Spots.Where(s => s.Kind is StorySpotKind.Examine or StorySpotKind.Chest)
                .Select(s => (Screen: pair.Key, Spot: s)))
            .ToList();
        if (examine.Count == 0)
        {
            GD.Print("  [info] no Examine spot painted yet");
            return;
        }
        foreach (var (screen, spot) in examine)
        {
            await MoveTo(leader, field.Floor.TileCentre(screen, spot.Tile));
            bool played = spots.Any(s => s.Screen == screen && s.Spot == spot.Id);
            Check($"{screen} Examine spot {spot.Id}: the cue shows and nothing plays on contact",
                field.Cue.CueOver is StorySpot { Id: var over } && over == spot.Id && !played);
            await Interact();
            Check($"{screen} {spot.Kind} spot {spot.Id}: interact plays {spot.BeatId}",
                spots.Count(s => s.Screen == screen && s.Spot == spot.Id && s.Kind == spot.Kind) == 1);
            await WaitSeconds(field.Cue.CueFlashSeconds);
            Check($"{screen} {spot.Kind} spot {spot.Id}: the cue hides once it has played", field.Cue.CueOver == null);
        }
    }

    /// <summary>Press and release the interact action, as the player would.</summary>
    private async Task Interact()
    {
        // A capture before this leaves one slow frame, long enough to run a whole climb.
        for (int i = 0; i < 2; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Input.ActionPress(InputNames.Interact);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        Input.ActionRelease(InputNames.Interact);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>Press and release the key bound to the interact action through the input pipeline,
    /// as a keyboard would, so anything that eats the event shows up.</summary>
    private async Task PressInteractKey()
    {
        var key = InputMap.ActionGetEvents(InputNames.Interact).OfType<InputEventKey>().FirstOrDefault();
        Check($"the interact action has a key ({key?.AsTextKeycode() ?? "none"})", key != null);
        if (key == null) return;
        foreach (bool pressed in new[] { true, false })
        {
            var e = (InputEventKey)key.Duplicate();
            e.Pressed = pressed;
            Input.ParseInputEvent(e);
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
    }

    private async Task MoveTo(Node3D leader, Vector3 position)
    {
        leader.GlobalPosition = position;
        await WaitPhysics();
    }

    private async Task WaitPhysics()
    {
        for (int i = 0; i < PhysicsSettleFrames; i++)
            await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    private CharacterBody3D Leader(uint layers)
    {
        var body = new CharacterBody3D { Name = "Leader", CollisionLayer = layers, CollisionMask = 0 };
        body.AddChild(new CollisionShape3D
        {
            Shape = new CapsuleShape3D { Radius = LeaderRadius, Height = LeaderHeight },
            Position = new Vector3(0f, LeaderHeight * 0.5f, 0f),
        });
        return body;
    }

    private async Task Shot(string file)
    {
        await WaitSeconds(SettleSeconds);
        Check($"{file} saved", SaveViewportCapture(ShotDirectory.PathJoin(file), ShotSize) == Error.Ok);
    }

    private static int Painted(ScreenDefinition screen) => Painted(screen.Layout);

    private static int Painted(MapLayout layout) => layout.Tiles.Count(tile => tile != TileRole.Empty);
}
