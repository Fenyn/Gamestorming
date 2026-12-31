using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// s1's chest alcove: two tiles wide, one deep, opening north onto the corridor off the walkway. Its
/// floor stays out of view while the party is on the walkway, so nothing gives the chest away, and
/// comes into view while the party stands in it. No full-height wall may hide either member in the
/// corridor behind its back wall or in the alcove, at any of the checked yaws. Walking past the
/// mouth, each tile of its floor opens and closes no more than once.
/// </summary>
public partial class FieldSegmentSpike
{
    /// <summary>Yaw with the camera south-west of the party, degrees: the alcove's back wall lies that way.</summary>
    [Export] public float AlcoveYaw { get; set; } = 315f;

    /// <summary>Yaw with the camera south-east of the party, degrees: the alcove's east wall faces away from it.</summary>
    [Export] public float AlcoveEastYaw { get; set; } = 45f;

    /// <summary>Yaws the party in the alcove is checked visible from, degrees.</summary>
    [Export] public float[] AlcoveSightYaws { get; set; } = { 315f, 0f, 45f, 90f };

    /// <summary>Tiles the party moves between frames while it walks past the alcove mouth.</summary>
    [Export] public float PassStep { get; set; } = 0.1f;

    [Export] public string AlcoveHiddenShotFile { get; set; } = "field_alcove_hidden.png";
    [Export] public string AlcoveOpenShotFile { get; set; } = "field_alcove_open.png";
    [Export] public string AlcoveEastShotFile { get; set; } = "field_alcove_east.png";

    private async Task CheckAlcove(FieldSegment field, PartyWalker walker, Follower follower)
    {
        if (field.Stage.Cutaway is not { Map: { } map } cutaway || field.Stage.Skirt is not { } skirt) return;
        int capped = 0;
        for (int y = 0; y < map.Height; y++)
            for (int x = 0; x < map.Width; x++)
                if (map.CanReveal(x, y) && !map.IsDeep(x, y)) capped++;
        Check($"every wall the camera or the party can take down has a stub cap ({cutaway.CapTiles} caps, {capped} such walls)",
            cutaway.CapTiles == capped);

        var chests = field.Floor.Plan.Screens[S1].Spots.Where(s => s.Kind == StorySpotKind.Chest).ToList();
        if (chests.Count != 1 || _s1Route.Count == 0)
        {
            GD.Print($"  [info] {S1} has {chests.Count} chest spots; the alcove check is skipped");
            return;
        }
        var chest = chests[0].Tile;
        var mate = new PF2eVec(chest.x - 1, chest.y);
        var mouth = new PF2eVec(chest.x, chest.y - 1);
        var mouthWest = new PF2eVec(mate.x, mate.y - 1);
        var back = new PF2eVec(chest.x, chest.y + 1);
        var backWest = new PF2eVec(mate.x, mate.y + 1);
        var east = new PF2eVec(chest.x + 1, chest.y);
        bool shaped = IsOpen(skirt, field, chest) && IsOpen(skirt, field, mate) && IsOpen(skirt, field, mouth)
            && IsOpen(skirt, field, mouthWest) && IsWall(skirt, field, back) && IsWall(skirt, field, backWest)
            && IsWall(skirt, field, east) && IsWall(skirt, field, new PF2eVec(mate.x - 1, mate.y));
        Check($"{S1}'s chest {chest} sits in a two-wide alcove opening north, walled to the south, east and west", shaped);
        if (!shaped) return;

        var (bx, by) = Skirt(skirt, field, back);
        var (wx, wy) = Skirt(skirt, field, backWest);
        var floor = new[] { Skirt(skirt, field, chest), Skirt(skirt, field, mate) };
        foreach (int quadrant in SouthQuadrants)
            Check($"seen from quadrant {quadrant}, the alcove's back wall at {back} and {backWest} stands in the static map",
                !map.IsCut(bx, by, quadrant) && !map.IsCut(wx, wy, quadrant));

        // The party on the walkway, level with the alcove.
        var rig = field.Camera;
        float pitch = rig.Pitch;
        var chestGlobal = field.Floor.Plan.Global(S1, chest);
        var level = _s1Route.OrderBy(t => Mathf.Abs(t.y - chestGlobal.y)).First();
        var away = _s1Route[Mathf.Max(0, _s1Route.IndexOf(level) - 1)];
        await Stand(walker, follower, FieldRoute.Centre(level), FieldRoute.Centre(away));
        rig.SetOrbit(AlcoveYaw, pitch);
        await WaitSeconds(CameraSettleSeconds);
        await FollowCut();
        Check($"with the party on the walkway at {level}, the alcove's floor is out of view", !floor.Any(t => cutaway.InView(t.X, t.Y)));
        SightCheck(field, walker, follower, $"party on the walkway at {level}, yaw {AlcoveYaw:0}");
        if (!Headless) await Shot(AlcoveHiddenShotFile);

        // In the corridor behind the wall, with the camera straight past the back wall, where it
        // would hide the walker's legs; then in the alcove itself.
        float behind = YawToward(chest, back);
        await Stand(walker, follower, Centre(field, mouth), Centre(field, mouthWest));
        rig.SetOrbit(behind, pitch);
        await WaitSeconds(cutaway.OpenSeconds);
        await FollowCut();
        SightCheck(field, walker, follower, $"party in the corridor at {mouth}, yaw {behind:0}");
        rig.SetOrbit(AlcoveYaw, pitch);

        await Stand(walker, follower, Centre(field, chest), Centre(field, mate));
        await WaitSeconds(cutaway.OpenSeconds);
        Check("with the party in the alcove, its floor is in view", floor.All(t => cutaway.InView(t.X, t.Y)));
        foreach (float yaw in AlcoveSightYaws)
        {
            rig.SetOrbit(yaw, pitch);
            await FollowCut();
            SightCheck(field, walker, follower, $"party in the alcove, yaw {yaw:0}");
        }
        rig.SetOrbit(AlcoveYaw, pitch);
        await FollowCut();
        if (!Headless) await Shot(AlcoveOpenShotFile);
        rig.SetOrbit(AlcoveEastYaw, pitch);
        await FollowCut();
        if (!Headless) await Shot(AlcoveEastShotFile);

        rig.SetOrbit(AlcoveYaw, pitch);
        await Stand(walker, follower, FieldRoute.Centre(level), FieldRoute.Centre(away));
        await WaitSeconds(cutaway.PartyHoldSeconds);
        await FollowCut();
        Check("with the party back on the walkway, the alcove's floor is out of view again", !floor.Any(t => cutaway.InView(t.X, t.Y)));

        await CheckPass(field, walker, follower, cutaway, mouth, mouthWest, behind, floor);
        rig.SetOrbit(rig.InitialYawDegrees, pitch);
    }

    /// <summary>Walk the party along the corridor from the alcove mouth west, away from it, with
    /// the camera straight past the back wall, a step a frame, and count how often each tile of the
    /// alcove's floor comes into view and goes.</summary>
    private async Task CheckPass(FieldSegment field, PartyWalker walker, Follower follower, Terrain.TerrainCutaway cutaway,
        PF2eVec from, PF2eVec to, float yaw, (int X, int Y)[] floor)
    {
        var rig = field.Camera;
        rig.SetOrbit(yaw, rig.Pitch);
        var start = Centre(field, new PF2eVec(from.x, from.y));
        var end = Centre(field, new PF2eVec(to.x - 3, to.y));
        var shown = new bool[floor.Length];
        int[] opens = new int[floor.Length], closes = new int[floor.Length];
        void Sample()
        {
            for (int i = 0; i < floor.Length; i++)
            {
                bool now = cutaway.InView(floor[i].X, floor[i].Y);
                if (now && !shown[i]) opens[i]++;
                if (!now && shown[i]) closes[i]++;
                shown[i] = now;
            }
        }
        for (float x = start.X; x >= end.X; x -= PassStep)
        {
            walker.Teleport(new Vector3(x, 0f, start.Y));
            follower.Teleport(new Vector3(Mathf.Min(x + 1f, start.X), 0f, start.Y));
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            Sample();
        }
        for (double waited = 0; waited < cutaway.PartyHoldSeconds * 2; waited += GetProcessDeltaTime())
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            Sample();
        }
        Check($"on the way past at yaw {yaw:0}, each tile of the alcove's floor opens and closes once at most and ends out of view ({string.Join(", ", opens)} opens, {string.Join(", ", closes)} closes)",
            opens.All(n => n <= 1) && closes.All(n => n <= 1) && !shown.Any(s => s));
    }

    private async Task Stand(PartyWalker walker, Follower follower, Vector2 lead, Vector2 behind)
    {
        walker.Teleport(new Vector3(lead.X, 0f, lead.Y));
        follower.Teleport(new Vector3(behind.X, 0f, behind.Y));
        await WaitPhysics();
    }

    /// <summary>Frames the cut gets to read the party's new place and the camera's new yaw.</summary>
    private async Task FollowCut()
    {
        for (int i = 0; i <= CutFollowFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }

    /// <summary>The rig yaw that puts the camera on <paramref name="to"/>'s side of
    /// <paramref name="from"/>: the rig's yaw 0 is a camera at +Z (south) of its pivot, 90 at +X.</summary>
    private static float YawToward(PF2eVec from, PF2eVec to) =>
        Mathf.RadToDeg(Mathf.Atan2(to.x - from.x, to.y - from.y));

    private static Vector2 Centre(FieldSegment field, PF2eVec screenTile)
    {
        var world = field.Floor.TileCentre(S1, screenTile);
        return new Vector2(world.X, world.Z);
    }

    /// <summary>An s1 screen tile in the skirt layout's coordinates.</summary>
    private static (int X, int Y) Skirt(Terrain.SkirtResult skirt, FieldSegment field, PF2eVec screenTile)
    {
        var merged = field.Floor.Plan.Merged(field.Floor.Plan.Global(S1, screenTile));
        return (merged.x + skirt.Margin, merged.y + skirt.Margin);
    }

    private static bool IsOpen(Terrain.SkirtResult skirt, FieldSegment field, PF2eVec screenTile)
    {
        var (x, y) = Skirt(skirt, field, screenTile);
        return skirt.Layout.IsInBounds(x, y) && skirt.Layout.GetTile(x, y) is not (TileRole.Wall or TileRole.Empty);
    }

    private static bool IsWall(Terrain.SkirtResult skirt, FieldSegment field, PF2eVec screenTile)
    {
        var (x, y) = Skirt(skirt, field, screenTile);
        return skirt.Layout.IsInBounds(x, y) && skirt.Layout.GetTile(x, y) == TileRole.Wall;
    }
}
