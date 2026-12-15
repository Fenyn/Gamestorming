using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// s1's chest alcove: two tiles wide, one deep, opening north onto the corridor off the walkway. Its
/// back wall stands while the party is on the walkway, so the chest stays out of sight from the
/// south-west, and the bay opens while a party member stands behind that wall, in the corridor or
/// in the alcove: whole, the way the camera would cut a room, so from the south-west the back wall
/// drops and the east wall stands, and from the south-east both drop. From there no full-height
/// wall may hide either member at any of the checked yaws, and the wall stands again once the
/// party has left. Walking past the mouth, the two back wall tiles move together, down once and up
/// once.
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

        var chests = field.Plan.Screens[S1].Spots.Where(s => s.Kind == StorySpotKind.Chest).ToList();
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
        var (ex, ey) = Skirt(skirt, field, east);
        foreach (int quadrant in SouthQuadrants)
            Check($"seen from quadrant {quadrant}, the alcove's back wall at {back} and {backWest} stands in the static map",
                !map.IsCut(bx, by, quadrant) && !map.IsCut(wx, wy, quadrant));

        // The party on the walkway, level with the alcove.
        var rig = field.Camera;
        float pitch = rig.Pitch;
        var chestGlobal = field.Plan.Global(S1, chest);
        var level = _s1Route.OrderBy(t => Mathf.Abs(t.y - chestGlobal.y)).First();
        var away = _s1Route[Mathf.Max(0, _s1Route.IndexOf(level) - 1)];
        await Stand(walker, follower, FieldRoute.Centre(level), FieldRoute.Centre(away));
        rig.SetOrbit(AlcoveYaw, pitch);
        await WaitSeconds(CameraSettleSeconds);
        await FollowCut();
        Check($"with the party on the walkway at {level}, the alcove's back wall is drawn standing (yaw {AlcoveYaw:0})",
            !cutaway.CutsNow(bx, by) && !cutaway.CutsNow(wx, wy));
        SightCheck(field, walker, follower, $"party on the walkway at {level}, yaw {AlcoveYaw:0}");
        if (!Headless) await Shot(AlcoveHiddenShotFile);

        // In the corridor behind the wall, with the camera straight past the back wall, where it
        // would hide the walker's legs; then in the alcove itself.
        float behind = YawToward(chest, back);
        await Stand(walker, follower, Centre(field, mouth), Centre(field, mouthWest));
        rig.SetOrbit(behind, pitch);
        await FollowCut();
        Check($"with the party in the corridor at {mouth}, the alcove's back wall is down at its stub (yaw {behind:0})",
            Mathf.IsEqualApprox(cutaway.LimitNow(bx, by) ?? -1f, map.StubTop(bx, by) * field.Stage.HeightMap.HeightScale));
        SightCheck(field, walker, follower, $"party in the corridor at {mouth}, yaw {behind:0}");
        rig.SetOrbit(AlcoveYaw, pitch);

        await Stand(walker, follower, Centre(field, chest), Centre(field, mate));
        foreach (float yaw in AlcoveSightYaws)
        {
            rig.SetOrbit(yaw, pitch);
            await FollowCut();
            SightCheck(field, walker, follower, $"party in the alcove, yaw {yaw:0}");
        }
        rig.SetOrbit(AlcoveYaw, pitch);
        await FollowCut();
        Check($"with the party in the alcove, both back wall tiles drop (yaw {AlcoveYaw:0})", cutaway.CutsNow(bx, by) && cutaway.CutsNow(wx, wy));
        Check($"the bay opens as the camera would cut a room: its east wall {east}, facing the camera, stands (yaw {AlcoveYaw:0})",
            !cutaway.CutsNow(ex, ey));
        if (!Headless) await Shot(AlcoveOpenShotFile);
        rig.SetOrbit(AlcoveEastYaw, pitch);
        await FollowCut();
        Check($"from the south-east the whole bay opens: back wall and east wall {east} down (yaw {AlcoveEastYaw:0})",
            cutaway.CutsNow(bx, by) && cutaway.CutsNow(wx, wy) && cutaway.CutsNow(ex, ey));
        if (!Headless) await Shot(AlcoveEastShotFile);

        // Gone again: the wall stands once the hold has run out.
        rig.SetOrbit(AlcoveYaw, pitch);
        await Stand(walker, follower, FieldRoute.Centre(level), FieldRoute.Centre(away));
        await WaitSeconds(cutaway.RevealHoldSeconds);
        await FollowCut();
        Check("with the party back on the walkway, the back wall stands again after the hold",
            !cutaway.CutsNow(bx, by) && !cutaway.CutsNow(wx, wy));

        await CheckPass(field, walker, follower, cutaway, mouth, mouthWest, behind, (bx, by), (wx, wy));
        rig.SetOrbit(rig.InitialYawDegrees, pitch);
    }

    /// <summary>Walk the party along the corridor from the alcove mouth west, away from it, with
    /// the camera straight past the back wall, a step a frame, and count how the back wall's two
    /// tiles move: together, down once and up once.</summary>
    private async Task CheckPass(FieldSegment field, PartyWalker walker, Follower follower, Terrain.TerrainCutaway cutaway,
        PF2eVec from, PF2eVec to, float yaw, (int X, int Y) back, (int X, int Y) backWest)
    {
        var rig = field.Camera;
        rig.SetOrbit(yaw, rig.Pitch);
        var start = Centre(field, new PF2eVec(from.x, from.y));
        var end = Centre(field, new PF2eVec(to.x - 3, to.y));
        int split = 0, drops = 0, rises = 0;
        bool down = false;
        void Sample()
        {
            bool a = cutaway.CutsNow(back.X, back.Y), b = cutaway.CutsNow(backWest.X, backWest.Y);
            if (a != b) split++;
            if (a && b && !down) drops++;
            if (!a && !b && down) rises++;
            down = a && b;
        }
        for (float x = start.X; x >= end.X; x -= PassStep)
        {
            walker.Teleport(new Vector3(x, 0f, start.Y));
            follower.Teleport(new Vector3(Mathf.Min(x + 1f, start.X), 0f, start.Y));
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            Sample();
        }
        double waited = 0;
        while (waited < cutaway.RevealHoldSeconds * 2)
        {
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            waited += GetProcessDeltaTime();
            Sample();
        }
        Check($"walking the corridor past the alcove at yaw {yaw:0}, the back wall's two tiles move together ({split} frames apart)", split == 0);
        Check($"on the way past, the back wall drops once and rises once ({drops} drops, {rises} rises)", drops == 1 && rises == 1);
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
        var world = field.TileCentre(S1, screenTile);
        return new Vector2(world.X, world.Z);
    }

    /// <summary>An s1 screen tile in the skirt layout's coordinates.</summary>
    private static (int X, int Y) Skirt(Terrain.SkirtResult skirt, FieldSegment field, PF2eVec screenTile)
    {
        var merged = field.Plan.Merged(field.Plan.Global(S1, screenTile));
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
