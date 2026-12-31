using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Terrain;
using Ungilded.World;

namespace Ungilded.Dev;

/// <summary>
/// The wall cutaway on a segment stage that stands away from the world origin: the party stands
/// midway along the route it walked in s1, and from the follow camera's start yaw and every
/// <see cref="SightYawStep"/> round from it no full-height wall may stand between the camera and
/// either party member, as the shader draws it. The cut must also follow the camera's quadrant as
/// the orbit turns.
/// </summary>
public partial class FieldSegmentSpike
{
    /// <summary>Height above the floor the sight line starts from, metres: a hero's chest.</summary>
    [Export] public float SightHeight { get; set; } = 0.5f;

    /// <summary>Degrees between the yaws the torch flame count runs from.</summary>
    [Export] public float TorchYawStep { get; set; } = 90f;

    /// <summary>Degrees between the yaws the sight check runs from, all the way round.</summary>
    [Export] public float SightYawStep { get; set; } = 45f;

    /// <summary>Under this sine of the angle to an axis, the cut keeps its side (TerrainCutaway's
    /// hysteresis), so only the sight check applies.</summary>
    [Export] public float AxisTolerance { get; set; } = 0.1f;

    [Export] public float CameraSettleSeconds { get; set; } = 1f;

    /// <summary>Process frames the cut gets to follow a new camera yaw.</summary>
    [Export] public int CutFollowFrames { get; set; } = 2;

    [Export] public string CutawayShotFile { get; set; } = "field_cutaway_check.png";

    private async Task CheckCutaway(FieldSegment field, PartyWalker walker, Follower follower)
    {
        var rig = field.Camera;
        Check($"the walk crossed {S1} ({_s1Route.Count} tiles)", _s1Route.Count >= 2);
        if (_s1Route.Count < 2) return;
        // The middle of the walked s1 route, with the follower one tile back along it.
        int middle = _s1Route.Count / 2;
        var stand = FieldRoute.Centre(_s1Route[middle]);
        var back = FieldRoute.Centre(_s1Route[middle - 1]);
        walker.Teleport(new Vector3(stand.X, 0f, stand.Y));
        follower.Teleport(new Vector3(back.X, 0f, back.Y));
        float start = rig.InitialYawDegrees, pitch = rig.Pitch;
        rig.SetOrbit(start, pitch);
        await WaitSeconds(CameraSettleSeconds);
        Check("the segment stage has a cutaway", field.Stage.Cutaway != null);
        SightCheck(field, walker, follower, $"yaw {start:0}");
        if (!Headless) await Shot(CutawayShotFile);

        for (float turn = SightYawStep; turn <= 360f; turn += SightYawStep)
        {
            float yaw = start + turn;
            rig.SetOrbit(yaw, pitch);
            for (int i = 0; i < CutFollowFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            var toward = rig.Camera.GlobalBasis.Z;
            if (Mathf.Abs(toward.X) > AxisTolerance && Mathf.Abs(toward.Z) > AxisTolerance)
            {
                int expected = CutawayMap.Quadrant(toward.X, toward.Z);
                int quadrant = field.Stage.Cutaway?.CameraQuadrant ?? -1;
                Check($"yaw {yaw:0}: the cut follows the camera to quadrant {expected} (got {quadrant})", quadrant == expected);
            }
            SightCheck(field, walker, follower, $"yaw {yaw:0}");
            CheckSurround(field, $"yaw {yaw:0}");
            if (Mathf.IsZeroApprox(Mathf.PosMod(turn, TorchYawStep))) CheckTorchFlames(field, $"yaw {yaw:0}");
        }
        rig.SetOrbit(start, pitch);
    }

    /// <summary>The ground bake and the cutaway rect are in world coordinates: the stage's world
    /// position plus the skirt's offset.</summary>
    private void CheckWorldOrigins(FieldSegment field)
    {
        var stage = field.Stage;
        int margin = stage.Skirt?.Margin ?? 0;
        var expected = new Vector2(stage.GlobalPosition.X - margin, stage.GlobalPosition.Z - margin);
        var baked = BakedOrigin(stage);
        Check($"ground bake origin is the stage's world origin {expected} (got {baked})", baked == expected);
        var rect = stage.Cutaway?.WorldRect ?? Vector4.Zero;
        Check($"cutaway rect starts at {expected} (got {rect})", new Vector2(rect.X, rect.Y) == expected);
    }

    /// <summary>The <c>board_origin</c> the baked ground material samples its atlas from, or null.</summary>
    private static Vector2? BakedOrigin(TerrainStage stage)
    {
        foreach (var view in stage.GetChildren())
        {
            if (view is not MapView3D) continue;
            foreach (var child in view.GetChildren())
            {
                if (child is not MeshInstance3D { Mesh: { } mesh }) continue;
                for (int s = 0; s < mesh.GetSurfaceCount(); s++)
                    if (mesh.SurfaceGetMaterial(s) is ShaderMaterial material
                        && material.GetShaderParameter(BakeOriginParameter).VariantType == Variant.Type.Vector2)
                        return material.GetShaderParameter(BakeOriginParameter).AsVector2();
            }
        }
        return null;
    }

    private static readonly StringName BakeOriginParameter = "board_origin";

    /// <summary>The halo masonry two tiles out from s2's north wall, in skirt tiles, which the cut
    /// may take down to its stub but never away, so the surround reads as rock.</summary>
    private static (int X, int Y) SurroundTile(FieldSegment field)
    {
        int margin = field.Stage.Skirt?.Margin ?? 0;
        var room = field.Floor.Plan.Rooms[S2];
        var wall = field.Floor.Plan.Merged(new PF2e.Vector2Int(room.X + room.Width / 2, room.Y));
        return (wall.x + margin, wall.y + margin - SurroundRings);
    }

    /// <summary>Rings out from a room wall the surround check looks.</summary>
    private const int SurroundRings = 2;

    private void CheckSurround(FieldSegment field, string label)
    {
        if (field.Stage.Cutaway is not { Map: { } map } cutaway || field.Stage.Skirt is not { } skirt) return;
        var (x, y) = SurroundTile(field);
        bool wall = skirt.Layout.GetTile(x, y) == PF2e.MapGen.TileRole.Wall;
        bool cut = map.IsCut(x, y, cutaway.CameraQuadrant);
        Check($"{label}: the halo wall {SurroundRings} out from {S2}'s north wall at skirt ({x}, {y}) "
            + $"{(cut ? "comes down to its stub" : "stands")}, never away", wall && !map.IsDeep(x, y));
    }

    /// <summary>Rows of s2's back wall and its pier niches, from the north edge.</summary>
    [Export] public int BackWallRows { get; set; } = 2;

    /// <summary>Seen from the south (camera quadrants 0 and 1), s2's back wall and the piers
    /// between its one-tile niches stand: niches that shallow do not cut the wall in front.</summary>
    private void CheckBackWall(FieldSegment field)
    {
        if (field.Stage.Cutaway?.Map is not { } map || field.Stage.Skirt is not { } skirt) return;
        var room = field.Floor.Plan.Rooms[S2];
        var cut = new List<string>();
        for (int row = 0; row < BackWallRows; row++)
            for (int col = 0; col < room.Width; col++)
            {
                var merged = field.Floor.Plan.Merged(new PF2e.Vector2Int(room.X + col, room.Y + row));
                int x = merged.x + skirt.Margin, y = merged.y + skirt.Margin;
                if (skirt.Layout.GetTile(x, y) != PF2e.MapGen.TileRole.Wall) continue;
                foreach (int quadrant in SouthQuadrants)
                    if (map.IsCut(x, y, quadrant)) cut.Add($"({col},{row})q{quadrant}");
            }
        Check($"seen from the south, {S2}'s back wall and piers stand ({cut.Count} cuts{(cut.Count > 0 ? ": " + string.Join(" ", cut.Take(12)) : "")})",
            cut.Count == 0);
    }

    /// <summary>Camera quadrants on the +Z (south) side.</summary>
    private static readonly int[] SouthQuadrants = { 0, 1 };

    /// <summary>Every torch light that burns has its flame on show: a light whose flame the cut hid
    /// would light a wall with no torch on it.</summary>
    private void CheckTorchFlames(FieldSegment field, string label)
    {
        int lit = 0;
        var bare = new List<string>();
        foreach (var (light, room) in field.Rooms.TorchRooms)
        {
            if (!IsInstanceValid(light) || !light.IsVisibleInTree() || light.LightEnergy <= 0f) continue;
            lit++;
            if (light.Glow != null && !light.Glow.IsVisibleInTree()) bare.Add($"{room} at {Tile(light.GlobalPosition)}");
        }
        GD.Print($"  [info] {label}: {lit} torch lights burn");
        Check($"{label}: no burning torch light has its flame hidden{(bare.Count > 0 ? " (" + string.Join(", ", bare) + ")" : "")}",
            bare.Count == 0);
    }

    private void SightCheck(FieldSegment field, PartyWalker walker, Follower follower, string label)
    {
        var camera = field.Camera.Camera.GlobalPosition;
        foreach (var (name, body) in new (string, Node3D)[] { ("walker", walker), ("follower", follower) })
        {
            var blocker = FieldSight.FirstBlocker(field.Stage, body.GlobalPosition + Vector3.Up * SightHeight, camera);
            Check($"{label}: no full-height wall hides the {name}{(blocker is { } w ? $" (wall at {w})" : "")}", blocker == null);
        }
    }
}
