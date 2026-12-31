using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// The real-party leg, on routes found from the painted screens (<see cref="FieldRoute"/>): the
/// walker and follower field.tscn spawns stand one tile in from s1's start exit, and pressing
/// interact there does nothing. The walker pushes into the first wall beside its route, then walks
/// to s1's seam exit and on into s2, its floor height following the ground the whole way. Then the
/// void: no floor between rooms, and the walker stops at s2's pending edge exit. Rendered, it saves
/// the party at the seam from the following rig.
/// </summary>
public partial class FieldSegmentSpike
{
    [Export] public float WallApproachSeconds { get; set; } = 1.5f;
    [Export] public float WallPushSeconds { get; set; } = 1f;
    [Export] public float WallTolerance { get; set; } = 0.05f;
    [Export] public float HeightTolerance { get; set; } = 0.05f;

    /// <summary>Seconds the walker pushes out of s2's pending edge exit toward the void.</summary>
    [Export] public float VoidPushSeconds { get; set; } = 1f;

    [Export] public float FollowerReach { get; set; } = 1.5f;
    [Export] public float WalkToSeconds { get; set; } = 20f;
    [Export] public float PartySettleSeconds { get; set; } = 1f;
    [Export] public string SeamShotFile { get; set; } = "field_walk_seam.png";

    /// <summary>Farthest the lantern's room light may stand from the Friend, metres.</summary>
    [Export] public float LanternReachMetres { get; set; } = 2f;

    private static readonly PF2eVec[] Sides = FloorPlan.Sides;

    /// <summary>The s1 tiles the walker walked, for the cutaway check to stand on.</summary>
    private List<PF2eVec> _s1Route = new();

    private async Task CheckPartyWalk(FieldSegment field)
    {
        var walker = field.Party.Walker;
        var follower = field.Party.Companion;
        Check("field.tscn spawns the walker as leader and the follower",
            walker != null && follower != null && field.Party.Leader == walker && follower.Target == walker);
        if (walker == null || follower == null) return;
        Check("the rig follows the walker", field.Camera.Following);

        var (start, _) = field.Party.Arrival(S1, field.StartExit);
        var exitTile = field.Floor.Plan.ExitTile(S1, field.StartExit);
        var at = Tile(walker.GlobalPosition);
        float floor = field.Floor.Ground.HeightAt(start);
        Check($"walker spawns one tile in from {S1}:{field.StartExit} {exitTile} on {at}",
            at != exitTile && Mathf.Abs(at.x - exitTile.x) + Mathf.Abs(at.y - exitTile.y) == 1);
        Check($"walker stands on the floor there (y {walker.GlobalPosition.Y:0.000}, floor {floor:0.000})",
            Mathf.IsEqualApprox(walker.GlobalPosition.Y, floor));
        bool left = false;
        field.SegmentLeft += _ => left = true;
        await Interact();
        Check("interact at the spawn does nothing", !left && !field.Jumping);

        // The way out stays shut until the host opens it: no cue, and E does nothing.
        Check($"the way out of the field is shut at the start (LeaveOpen {field.LeaveOpen})", !field.LeaveOpen);
        Check($"walker reaches {S1}:{field.StartExit}",
            await PartyDrive.WalkTo(this, walker, FieldRoute.Centre(exitTile), WalkToSeconds));
        Check($"no cue shows over the shut way out {S1}:{field.StartExit}", field.Cue.CueOver == null);
        await Interact();
        Check($"E on the shut way out {S1}:{field.StartExit} does nothing", !left && !field.Jumping);
        Check("walker walks back to the spawn",
            await PartyDrive.WalkTo(this, walker, new Vector2(start.X, start.Z), WalkToSeconds));

        var rooms = new List<(string From, string To)>();
        field.ActiveRoomChanged += (from, to) => rooms.Add((from, to));

        var seam = field.Floor.Plan.ExitTile(S1, "B");
        var inS2 = Tile(field.Party.Arrival(S2, "A").At);
        var route = FieldRoute.Find(field, at, inS2, walker.MaxStepHeight);
        bool crosses = route.Zip(route.Skip(1)).Any(p => field.Floor.Plan.RoomAt(p.First) == S1 && field.Floor.Plan.RoomAt(p.Second) == S2);
        Check($"a route joins the spawn {at} to {S2} {inS2} across the {S1}:B seam ({route.Count} tiles)", crosses);
        if (route.Count == 0) return;
        _s1Route = route.Where(t => field.Floor.Plan.RoomAt(t) == S1).ToList();

        await CheckWall(field, walker, route);

        float expectedDrop = floor - field.Floor.Ground.HeightAt(TileWorld(seam));
        float worst = 0f;
        foreach (var corner in FieldRoute.Corners(route))
        {
            Check($"walker reaches {corner}", await PartyDrive.WalkTo(this, walker, FieldRoute.Centre(corner), WalkToSeconds));
            worst = Mathf.Max(worst, Mathf.Abs(walker.GlobalPosition.Y - field.Floor.Ground.HeightAt(walker.GlobalPosition)));
        }
        Check($"walker stands on the floor at every corner (worst {worst:0.000} m off)", worst <= HeightTolerance);
        float drop = floor - walker.GlobalPosition.Y;
        Check($"from the spawn to the seam the floor drops {expectedDrop:0.000} m and the walker with it ({drop:0.000})",
            Mathf.Abs(drop - expectedDrop) <= HeightTolerance);

        Check($"crossing the seam fires ActiveRoomChanged {S1} -> {S2} ({string.Join(", ", rooms)})",
            rooms.Contains((S1, S2)) && field.Floor.ActiveScreen == S2);
        await WaitSeconds(PartySettleSeconds);
        float gap = walker.GlobalPosition.DistanceTo(follower.GlobalPosition);
        Check($"follower within {FollowerReach} m ({gap:0.00})", gap <= FollowerReach);
        float yaw = field.Floor.Plan.Screens[S2].StartYaw;
        Check($"entering {S2} turns the camera to its start yaw {yaw} (got {field.Camera.Yaw:0.0})",
            Mathf.Abs(Mathf.Wrap(field.Camera.Yaw - yaw, -180f, 180f)) < 0.5f);
        CheckLanternLight(field, follower);
        if (!Headless) await Shot(SeamShotFile);

        await CheckVoid(field, walker);
        await CheckCutaway(field, walker, follower);
        await CheckAlcove(field, walker, follower);
    }

    /// <summary>Walk to the first route tile beside a wall and push into it.</summary>
    private async Task CheckWall(FieldSegment field, PartyWalker walker, List<PF2eVec> route)
    {
        foreach (var tile in route)
            foreach (var side in Sides)
            {
                var beside = new PF2eVec(tile.x + side.x, tile.y + side.y);
                if (FieldRoute.IsFloor(field, beside) || FieldRoute.IsVoid(field, beside)) continue;
                var direction = new Vector3(side.x, 0f, side.y);
                Check($"walker reaches {tile} beside the wall at {beside}",
                    await PartyDrive.WalkTo(this, walker, FieldRoute.Centre(tile), WalkToSeconds));
                await PartyDrive.Walk(this, walker, direction, WallApproachSeconds);
                var before = walker.GlobalPosition;
                await PartyDrive.Walk(this, walker, direction, WallPushSeconds);
                float moved = (walker.GlobalPosition - before).Dot(direction);
                Check($"the wall at {beside} stops the walker (moved {moved:0.000} m)", moved < WallTolerance);
                Check($"walker returns to {tile}", await PartyDrive.WalkTo(this, walker, FieldRoute.Centre(tile), WalkToSeconds));
                return;
            }
        Check("the route passes a wall", false);
    }

    /// <summary>No torch burns on the floor, and after the seam the Friend's lantern lights the room the
    /// party walked into, with shadows.</summary>
    private void CheckLanternLight(FieldSegment field, Follower follower)
    {
        Check($"no torch burns on the floor ({field.Rooms.TorchRooms.Count})", field.Rooms.TorchRooms.Count == 0);
        var light = follower.Actor?.Lantern.RoomLight;
        float away = light == null ? float.MaxValue : light.GlobalPosition.DistanceTo(follower.GlobalPosition);
        Check($"the Friend's lantern lights the room with shadows, {away:0.0} m from the Friend after the seam (energy {light?.LightEnergy ?? 0f:0.0}, range {light?.OmniRange ?? 0f:0.0} m)",
            light != null && light.IsVisibleInTree() && light.ShadowEnabled && light.LightEnergy > 0f && away <= LanternReachMetres);
    }

    /// <summary>The ground has no floor on an unpainted tile, and the walker stops at an edge exit
    /// whose screen is not in the segment.</summary>
    private async Task CheckVoid(FieldSegment field, PartyWalker walker)
    {
        var plan = field.Floor.Plan;
        var gap = Enumerable.Range(0, plan.Layout.Width * plan.Layout.Height)
            .Select(i => new PF2eVec(plan.Origin.x + i % plan.Layout.Width, plan.Origin.y + i / plan.Layout.Width))
            .FirstOrDefault(t => FieldRoute.IsVoid(field, t));
        bool floor = field.Floor.Ground.TryHeightAt(TileWorld(gap), out float height);
        Check($"no floor at the void tile {gap} (height {height:0.00})", !floor);

        var pending = plan.Screens[S2].Exits.FirstOrDefault(e => !e.LeavesField && !field.World.FloorOf.ContainsKey(e.TargetScreen));
        if (pending.Id == null || SegmentLayout.EdgeStep(plan.Screens[S2], pending.Tile) is not { } step)
        {
            GD.Print($"  [info] {S2} has no pending edge exit; the walk-into-void push is skipped");
            return;
        }
        var edge = plan.ExitTile(S2, pending.Id);
        walker.Teleport(TileWorld(edge));
        await PartyDrive.Walk(this, walker, new Vector3(step.x, 0f, step.y), VoidPushSeconds);
        var foot = walker.GlobalPosition + new Vector3(step.x, 0f, step.y) * walker.FootRadius;
        Check($"walker stops at {S2}:{pending.Id}'s edge over the void (foot on {Tile(foot)})",
            !FieldRoute.IsVoid(field, Tile(foot - new Vector3(step.x, 0f, step.y) * HeightTolerance)));
    }

    private static PF2eVec Tile(Vector3 world) => Ungilded.Terrain.GridSpace.WorldToGrid(world);

    private static Vector3 TileWorld(PF2eVec global) => new(global.x + 0.5f, 0f, global.y + 0.5f);
}
