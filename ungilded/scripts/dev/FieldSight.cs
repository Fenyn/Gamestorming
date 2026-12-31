using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;

namespace Ungilded.Dev;

/// <summary>
/// Whether the terrain as the GPU draws it hides a point from the camera, for a stage at any world
/// position. Walls are found in the stage's own layout; where a wall is cut is read the way
/// cutaway.gdshaderinc reads it (<see cref="TerrainCutaway.LimitAt"/>), through the world rect
/// <see cref="TerrainCutaway.WorldRect"/> wrote, so a rect that does not match the stage's world
/// position shows up as an uncut wall.
/// </summary>
public static class FieldSight
{
    private const float Step = 0.04f;
    private const float Reach = 16f;

    /// <summary>Null when the line from <paramref name="point"/> to <paramref name="camera"/> is
    /// clear; else the world tile of the first full-height wall that blocks it.</summary>
    public static Vector2I? FirstBlocker(TerrainStage stage, Vector3 point, Vector3 camera) =>
        Blockers(stage, point, camera).Where(b => !b.Low).Select(b => (Vector2I?)b.Tile).FirstOrDefault();

    /// <summary>The world tile of the first wall that is not cut where the line from <paramref name="point"/> to
    /// <paramref name="camera"/> meets it. A pillar does not count: it takes a hole over each figure behind it. Null too when
    /// masonry lower than its stub is in the way, like the bank under a higher floor: no cut would clear that line.</summary>
    public static Vector2I? FirstFullWall(TerrainStage stage, Vector3 point, Vector3 camera)
    {
        var blockers = Blockers(stage, point, camera).Where(b => !b.Low && !b.Pillar).ToList();
        return blockers.Any(b => b.Stub) ? null : blockers.Select(b => (Vector2I?)b.Tile).FirstOrDefault();
    }

    /// <summary>What the line from <paramref name="point"/> to <paramref name="camera"/> runs into, step by step.
    /// A cut wall blocks it with its stub.</summary>
    private static IEnumerable<(Vector2I Tile, bool Stub, bool Pillar, bool Low)> Blockers(TerrainStage stage, Vector3 point, Vector3 camera)
    {
        if (stage.Cutaway is not { } cutaway || cutaway.Map is not { } map || stage.Skirt is not { } skirt) yield break;
        var layout = skirt.Layout;
        float scale = stage.HeightMap.HeightScale;
        var stageAt = stage.GlobalPosition;
        var own = Tile(point);
        var direction = (camera - point).Normalized();
        float flat = new Vector2(direction.X, direction.Z).Length();
        for (float t = Step; t * flat < Reach; t += Step)
        {
            var p = point + direction * t;
            var world = Tile(p);
            if (world == own) continue;
            int sx = world.X - Mathf.RoundToInt(stageAt.X) + skirt.Margin;
            int sy = world.Y - Mathf.RoundToInt(stageAt.Z) + skirt.Margin;
            if (!layout.IsInBounds(sx, sy)) yield break;
            if (layout.GetTile(sx, sy) != TileRole.Wall) continue;
            float full = layout.GetCornerHeights(sx, sy).MaxHeight * scale;
            if (p.Y - stageAt.Y >= full) continue;
            float? cut = ShaderLimit(cutaway, map, p, camera);
            if (p.Y - stageAt.Y >= (cut ?? full)) continue;
            bool stub = cut != null || map.CanReveal(sx, sy) && p.Y - stageAt.Y < map.StubTop(sx, sy) * scale;
            yield return (world, stub, map.IsPillar(sx, sy), map.IsLowWall(sx, sy));
        }
    }

    /// <summary>The shader's read: the height the masonry under this world point, through the written
    /// rect, is cut to this frame (its stub), or null where it stands.</summary>
    private static float? ShaderLimit(TerrainCutaway cutaway, CutawayMap map, Vector3 world, Vector3 camera)
    {
        var rect = cutaway.WorldRect;
        int x = Mathf.FloorToInt(world.X - rect.X), y = Mathf.FloorToInt(world.Z - rect.Y);
        if (x < 0 || y < 0 || x >= map.Width || y >= map.Height) return null;
        return cutaway.LimitAt(x, y, world, camera);
    }

    private static Vector2I Tile(Vector3 world) => new(Mathf.FloorToInt(world.X), Mathf.FloorToInt(world.Z));
}
