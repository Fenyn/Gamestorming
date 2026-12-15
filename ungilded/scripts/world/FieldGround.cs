using Godot;
using PF2e.MapGen;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The floor a walking body stands on: a stage's height map and layout, and the world tile its
/// tile (0, 0) sits on. A field segment's stage stands at its plan origin; a lone screen's stage at
/// its painted origin. Empty tiles and tiles off the layout are void: there is no floor there.
/// </summary>
public sealed class FieldGround
{
    private readonly TerrainHeightMap _heights;
    private readonly MapLayout? _layout;

    /// <param name="heights">The stage's height map.</param>
    /// <param name="layout">The stage's layout, for the void test. Null treats every tile as floor.</param>
    /// <param name="origin">World tile of the layout's tile (0, 0).</param>
    public FieldGround(TerrainHeightMap heights, MapLayout? layout = null, Vector2I origin = default)
    {
        _heights = heights;
        _layout = layout;
        Origin = origin;
    }

    /// <summary>World tile of the layout's tile (0, 0).</summary>
    public Vector2I Origin { get; }

    /// <summary>World Y of the terrain surface at <paramref name="world"/>'s XZ, on the tile's
    /// triangles, so a ramp rises smoothly and a channel drops at its edge. 0 over void.</summary>
    public float HeightAt(Vector3 world)
    {
        var tile = Tile(world);
        return _heights.SampleY(tile, world.X - Origin.X - tile.x, world.Z - Origin.Y - tile.y);
    }

    /// <summary>The floor height at <paramref name="world"/>, or false over void.</summary>
    public bool TryHeightAt(Vector3 world, out float height)
    {
        height = HeightAt(world);
        if (_layout == null) return true;
        var tile = Tile(world);
        return _layout.IsInBounds(tile.x, tile.y) && _layout.GetTile(tile.x, tile.y) != TileRole.Empty;
    }

    /// <summary>The layout tile under <paramref name="world"/>.</summary>
    private PF2eVec Tile(Vector3 world)
    {
        var tile = GridSpace.WorldToGrid(world);
        return new PF2eVec(tile.x - Origin.X, tile.y - Origin.Y);
    }
}
