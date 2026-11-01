using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>
/// Static grid &lt;-&gt; world math for the 2.5D board. Convention (shared by the procedural
/// battle-map pipeline, PF2e.MapGen → TerrainMeshBuilder): 1 tile = 1 m, grid tile (x, y) occupies world
/// x..x+1 on X and y..y+1 on Z, the floor walk surface is at world y = 0, and grid tile (0,0)'s
/// corner is the world origin. Pure math — holds no state.
///
/// <b>1 tile = 1 m is an invariant here, not a tunable.</b> The mesh builder, the scenery placers
/// and the tile decor all emit vertices at raw tile indices (x, x + 1), so a scale factor in this
/// class would be honoured by half the pipeline only. Rescale a board with a transform on the map
/// root instead.
///
/// Elevation arrives as OVERLOADS taking a <see cref="TerrainHeightMap"/> rather than as a mutable
/// static: the flat signatures below keep their exact meaning ("walk surface at y = 0") for the flat
/// board, and terrain-aware call sites take the height map explicitly. The parameter is deliberately
/// non-nullable — a flat board passes <see cref="TerrainHeightMap.Flat"/>, so both paths run the same
/// code and no call site ever has to invent a null check.
/// </summary>
public static class GridSpace
{
    /// <summary>Center of a grid tile in world space (units stand here).</summary>
    public static Vector3 GridToWorld(PF2eVec p) =>
        new(p.x + 0.5f, 0f, p.y + 0.5f);

    /// <summary>Center of a grid tile, standing on the terrain surface described by <paramref name="height"/>.</summary>
    public static Vector3 GridToWorld(PF2eVec p, TerrainHeightMap height) =>
        new(p.x + 0.5f, height.CenterY(p), p.y + 0.5f);

    /// <summary>Center of a creature's square footprint, measured from its grid anchor.</summary>
    public static Vector3 CreatureToWorld(PF2eVec anchor, int tileWidth, TerrainHeightMap height)
    {
        System.ArgumentOutOfRangeException.ThrowIfLessThan(tileWidth, 1);
        return new(anchor.x + tileWidth * 0.5f, height.FootprintCenterY(anchor, tileWidth),
            anchor.y + tileWidth * 0.5f);
    }

    /// <summary>Presentation-only foot position. Favor the centroid of the lowest occupied tiles.
    /// If that centroid lies over a raised island, choose the nearest low tile instead. Does not
    /// change the creature's grid anchor, occupied cells, facing or reach.</summary>
    public static Vector3 CreatureBodyToWorld(PF2eVec anchor, int tileWidth, TerrainHeightMap height)
    {
        var center = CreatureToWorld(anchor, tileWidth, height);
        Vector3 sum = Vector3.Zero;
        int count = 0;
        for (int y = 0; y < tileWidth; y++)
            for (int x = 0; x < tileWidth; x++)
            {
                var p = GridToWorld(new PF2eVec(anchor.x + x, anchor.y + y), height);
                if (!Mathf.IsEqualApprox(p.Y, center.Y)) continue;
                sum += p;
                count++;
            }
        var target = sum / count;
        if (Mathf.IsEqualApprox(height.CenterY(WorldToGrid(target)), center.Y)) return target;
        Vector3 best = center;
        float distance = float.PositiveInfinity;
        for (int y = 0; y < tileWidth; y++)
            for (int x = 0; x < tileWidth; x++)
            {
                var p = GridToWorld(new PF2eVec(anchor.x + x, anchor.y + y), height);
                if (!Mathf.IsEqualApprox(p.Y, center.Y) || p.DistanceSquaredTo(target) >= distance) continue;
                best = p;
                distance = p.DistanceSquaredTo(target);
            }
        return best;
    }

    /// <summary>Board center in world space, for the orbit camera pivot.</summary>
    public static Vector3 BoardCenter(int width, int height) =>
        new(width * 0.5f, 0f, height * 0.5f);

    /// <summary>
    /// Board center for the orbit camera pivot, raised to the mean walkable height so the camera
    /// orbits the ground the fight happens on rather than the y = 0 plane under a raised map.
    /// </summary>
    public static Vector3 BoardCenter(int width, int height, TerrainHeightMap heightMap) =>
        new(width * 0.5f, heightMap.MeanCenterY, height * 0.5f);

    /// <summary>Floor a world point onto its grid tile (no bounds check).</summary>
    public static PF2eVec WorldToGrid(Vector3 world) =>
        new(Mathf.FloorToInt(world.X), Mathf.FloorToInt(world.Z));

    /// <summary>The grid intersection nearest a world point. Corner (x, y) is the minimum corner of tile (x, y),
    /// at world (x, z = y).</summary>
    public static PF2eVec WorldToCorner(Vector3 world) =>
        new(Mathf.RoundToInt(world.X), Mathf.RoundToInt(world.Z));

    /// <summary>A grid intersection in world space, on the highest surface of the tiles that touch it.</summary>
    public static Vector3 CornerToWorld(PF2eVec corner, TerrainHeightMap height)
    {
        float y = float.NegativeInfinity;
        for (int dx = -1; dx <= 0; dx++)
            for (int dy = -1; dy <= 0; dy++)
                y = Mathf.Max(y, height.CenterY(new PF2eVec(corner.x + dx, corner.y + dy)));
        return new Vector3(corner.x, float.IsNegativeInfinity(y) ? 0f : y, corner.y);
    }

    /// <summary>Cast a screen ray onto the flat floor plane (y = 0). False if the ray never meets it.</summary>
    public static bool TryRayToFloor(Camera3D camera, Vector2 screenPos, out Vector3 hit)
    {
        hit = default;
        if (camera == null) return false;
        Vector3 origin = camera.ProjectRayOrigin(screenPos);
        Vector3 dir = camera.ProjectRayNormal(screenPos);
        if (Mathf.IsZeroApprox(dir.Y)) return false;
        float t = -origin.Y / dir.Y;
        if (t <= 0f) return false;
        hit = origin + dir * t;
        return true;
    }

    /// <summary>
    /// Cast a screen ray from <paramref name="camera"/> onto the flat floor plane (y = 0) and
    /// return the grid tile it lands on. False if the ray is parallel/above the plane or the hit
    /// falls outside the [0,width) x [0,height) tile bounds. Flat boards only — boards with terrain
    /// use GridInput3D's physics raycast against the terrain collider instead.
    /// </summary>
    public static bool TryRayToTile(Camera3D camera, Vector2 screenPos, int width, int height, out PF2eVec tile)
    {
        tile = default;
        if (camera == null) return false;

        Vector3 origin = camera.ProjectRayOrigin(screenPos);
        Vector3 dir = camera.ProjectRayNormal(screenPos);
        if (Mathf.IsZeroApprox(dir.Y)) return false;

        float t = -origin.Y / dir.Y;
        if (t <= 0f) return false;

        Vector3 hit = origin + dir * t;
        var cell = WorldToGrid(hit);
        if (cell.x < 0 || cell.y < 0 || cell.x >= width || cell.y >= height) return false;

        tile = cell;
        return true;
    }
}
