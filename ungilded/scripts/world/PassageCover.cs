using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Grid;
using PF2e.MapGen;
using Ungilded.Data;
using Ungilded.Terrain;

namespace Ungilded.World;

/// <summary>
/// The rock a passage lies under until a hero is in it. One slab over the passage's tiles, level with
/// the masonry round each: the wall top, or the stub while the cutaway has a wall beside it down. The
/// end at the passage's mouth is dark. The props under it hide with it. In the open room it is cut like a wall,
/// down to a second slab at the stubs.
/// </summary>
public partial class PassageCover : MeshInstance3D
{
    /// <summary>Metres the slab stands over the masonry and reaches across its edge, over the pale lip there.</summary>
    private const float Lift = 0.02f, Lap = 0.14f;

    private static readonly (int X, int Y, CardinalDirection Toward)[] Sides =
        { (0, -1, CardinalDirection.South), (1, 0, CardinalDirection.East), (0, 1, CardinalDirection.North), (-1, 0, CardinalDirection.West) };

    private readonly Dictionary<(int X, int Y), float> _tops = new();
    private HashSet<(int X, int Y)> _tiles = new();
    private IReadOnlyList<Node3D> _props = Array.Empty<Node3D>();
    private IReadOnlyList<(int X, int Y)> _passage = Array.Empty<(int X, int Y)>();
    private TerrainStage _stage = null!;
    private Material? _stone, _dark, _cutDark;

    /// <summary>The covered tiles, in the stage's skirt layout.</summary>
    public IReadOnlySet<(int X, int Y)> Tiles => _tiles;

    /// <param name="tiles">The tiles to cover, in the stage's skirt layout.</param>
    /// <param name="props">What stands on them.</param>
    /// <param name="passage">The whole passage, its open mouth with it: no wall is cut to show it while the cover is on.</param>
    public void Build(TerrainStage stage, string biome, IEnumerable<(int X, int Y)> tiles, IReadOnlyList<Node3D> props, IEnumerable<(int X, int Y)> passage)
    {
        (_stage, _tiles, _props, _passage) = (stage, tiles.ToHashSet(), props, passage.ToList());
        MapThemes.TryGet(biome, out var theme);
        var backdrop = BackdropThemes.Get(biome);
        _stone = MapMaterials.StoneTrim(theme, "passage_cover", backdrop.CutawayCapShade, always: true);
        _dark = MapMaterials.CutawayFloor(theme, backdrop.GroundPlaneColor, field: true);
        _cutDark = MapMaterials.StoneTrim(theme, "passage_dark", 0f, always: true);
        CastShadow = ShadowCastingSetting.Off;
        // After the cutaway has moved the walls this frame.
        ProcessPriority = 101;
        GlobalPosition = stage.Position + stage.MeshOrigin;
        SetCovered(true);
    }

    public void SetCovered(bool covered)
    {
        Visible = covered;
        foreach (var prop in _props) prop.Visible = !covered;
        if (_tiles.Count > 0) _stage.Cutaway?.Roof(_tiles, _tiles.Min(StubAt), covered, _passage);
        if (covered) Draw();
    }

    public override void _Process(double delta)
    {
        if (Visible) Draw();
    }

    /// <summary>Draw the slab again when a wall beside it has moved.</summary>
    private void Draw()
    {
        bool moved = false;
        foreach (var tile in _tiles)
        {
            float top = TopAt(tile);
            if (_tops.TryGetValue(tile, out float was) && Mathf.IsEqualApprox(was, top)) continue;
            _tops[tile] = top;
            moved = true;
        }
        if (!moved) return;
        var stone = new MeshBuffer(withUv: true, withColor: false);
        var dark = new MeshBuffer(withUv: true, withColor: false);
        foreach (var tile in _tiles) AddTile(stone, dark, tile);
        if (InOpenRoom)
            foreach (var tile in _tiles)
            {
                float stub = StubAt(tile);
                TerrainGeometry.AddQuad(stone, null, new Vector3(tile.X, stub, tile.Y), new Vector3(tile.X + 1, stub, tile.Y),
                    new Vector3(tile.X + 1, stub, tile.Y + 1), new Vector3(tile.X, stub, tile.Y + 1));
            }
        var mesh = new ArrayMesh();
        AddSurface(mesh, stone, _stone);
        AddSurface(mesh, dark, InOpenRoom ? _cutDark ?? _dark : _dark);
        Mesh = mesh;
    }

    private static void AddSurface(ArrayMesh mesh, MeshBuffer buffer, Material? material)
    {
        if (buffer.IsEmpty) return;
        var surface = buffer.ToArrayMesh("passage_cover", material).SurfaceGetArrays(0);
        mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.Triangles, surface);
        mesh.SurfaceSetMaterial(mesh.GetSurfaceCount() - 1, material);
    }

    private void AddTile(MeshBuffer stone, MeshBuffer dark, (int X, int Y) tile)
    {
        float top = _tops[tile];
        // A lap only onto masonry as high as the slab: over a lower stub it would hang in the air.
        float Over(int dx, int dy)
        {
            var next = (tile.X + dx, tile.Y + dy);
            return !_tiles.Contains(next) && IsWall(next) && Mathf.IsEqualApprox(MasonryAt(next) + Lift, top) ? Lap : 0f;
        }
        float west = tile.X - Over(-1, 0), east = tile.X + 1 + Over(1, 0), north = tile.Y - Over(0, -1), south = tile.Y + 1 + Over(0, 1);
        TerrainGeometry.AddQuad(stone, null, new Vector3(west, top, north), new Vector3(east, top, north),
            new Vector3(east, top, south), new Vector3(west, top, south));
        foreach (var (dx, dy, toward) in Sides)
        {
            var next = (tile.X + dx, tile.Y + dy);
            float foot = _tiles.Contains(next) ? _tops[next] : IsWall(next) ? top : FloorAt(tile);
            if (foot >= top) continue;
            var (topLeft, topRight, bottomLeft, bottomRight) = LayoutQueries.GetEdgeWorldPositions(tile.X, tile.Y, toward, 0, 0, 0, 0, 1f);
            // A hair inside the tile, so the cut reads the slab's own tile and not the one beside it.
            var inside = new Vector3(-dx, 0f, -dy) * 0.01f;
            (topLeft, topRight, bottomLeft, bottomRight) = (topLeft + inside, topRight + inside, bottomLeft + inside, bottomRight + inside);
            TerrainGeometry.AddWallQuad(dark, null, topLeft with { Y = top }, topRight with { Y = top }, bottomRight with { Y = foot }, bottomLeft with { Y = foot });
        }
    }

    /// <summary>The lowest masonry round the tile, so the slab never stands over a wall the cutaway has down.</summary>
    private float TopAt((int X, int Y) tile)
    {
        float top = float.MaxValue;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
                if (IsWall((tile.X + dx, tile.Y + dy))) top = Mathf.Min(top, MasonryAt((tile.X + dx, tile.Y + dy)));
        return top + Lift;
    }

    private MapLayout Layout => _stage.Skirt!.Value.Layout;

    private bool IsWall((int X, int Y) tile) =>
        Layout.IsInBounds(tile.X, tile.Y) && Layout.GetTile(tile.X, tile.Y) is TileRole.Wall or TileRole.Empty;

    private float MasonryAt((int X, int Y) tile) => InOpenRoom ? FloorAt(tile) : _stage.Cutaway?.LimitNow(tile.X, tile.Y) ?? FloorAt(tile);

    private bool InOpenRoom => _stage.Cutaway is { OpenRoom: true };

    /// <summary>The lowest stub round the tile, metres, or its floor where no wall beside it can be cut.</summary>
    private float StubAt((int X, int Y) tile)
    {
        if (_stage.Cutaway?.Map is not { } map) return FloorAt(tile);
        var stubs = from dy in Enumerable.Range(-1, 3)
            from dx in Enumerable.Range(-1, 3)
            where map.CanReveal(tile.X + dx, tile.Y + dy)
            select map.StubTop(tile.X + dx, tile.Y + dy) * _stage.HeightMap.HeightScale;
        return stubs.DefaultIfEmpty(FloorAt(tile)).Min();
    }

    /// <summary>The ground of a tile, metres; of a wall tile its top.</summary>
    private float FloorAt((int X, int Y) tile) => Layout.GetCornerHeights(tile.X, tile.Y).NW * _stage.HeightMap.HeightScale;
}
