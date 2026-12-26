using Godot;

namespace Ungilded.Terrain;

/// <summary>What a pick ray meets while walls are cut. The terrain collider is built once, so it cannot
/// follow the cut: it holds a wall some view cuts at its stub, and a pillar at full height.</summary>
public partial class TerrainCutaway
{
    /// <summary>Metres past a tile's far edge a ray starts again from.</summary>
    private const float PastEdge = 0.001f;

    /// <summary>The nearest masonry the cut can lower, at the height it is drawn this frame: the distance
    /// along a world ray, or null when the ray clears it all or the cut is off.</summary>
    public float? MasonryDistance(Vector3 from, Vector3 direction)
    {
        if (_map == null) return null;
        var local = ToLayout(from);
        if (_openRoom)
            return _map.FirstDrawn((local.X, local.Y, local.Z), (direction.X, direction.Y, direction.Z), _heightScale,
                (x, y, far) => CutAt(x, y, from + direction * far, from) > 0.5f);
        return _map.FirstMasonry((local.X, local.Y, local.Z), (direction.X, direction.Y, direction.Z), _heightScale, CutsNow)?.Distance;
    }

    /// <summary>Metres along a world ray until it leaves the tile it is in at <paramref name="at"/>, when that
    /// tile is masonry the cut can lower. Null for any other tile: there the collider is what is drawn.</summary>
    public float? MasonryExit(Vector3 at, Vector3 direction)
    {
        var local = ToLayout(at);
        int x = Mathf.FloorToInt(local.X), y = Mathf.FloorToInt(local.Z);
        if (_map == null || !_map.CanReveal(x, y)) return null;
        float Edge(float position, int tile, float along) => along == 0f ? float.PositiveInfinity
            : (tile + (along > 0f ? 1 : 0) - position) / along;
        return Mathf.Min(Edge(local.X, x, direction.X), Edge(local.Z, y, direction.Z)) + PastEdge;
    }

    private Vector3 ToLayout(Vector3 world) => world - GlobalPosition - new Vector3(_origin.X, 0f, _origin.Y);
}
