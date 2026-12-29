using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>Stands the pieces and lamps of a <see cref="RoomDressing"/> on the ground of a room, one draw for each model.</summary>
public partial class RoomScenery : Node3D
{
    /// <summary>Metres above the floor from which a piece against a wall hangs on it.</summary>
    private const float HangsFrom = 0.12f;

    /// <summary>Metres behind a hung piece at which its wall is looked for.</summary>
    private const float WallReach = 0.3f;

    private readonly List<(RoomPieces Pieces, Node3D Drawn, IReadOnlyList<Transform3D> Places)> _changing = new();

    /// <param name="layout">The skirt, its board <paramref name="margin"/> tiles in.</param>
    /// <param name="used">The finds that are used up.</param>
    /// <param name="cutaway">Hides what hangs on a wall while the wall is cut.</param>
    public static RoomScenery Build(RoomDressing dressing, MapLayout layout, TerrainHeightMap heights, int margin, IReadOnlyCollection<string> used, TerrainCutaway? cutaway)
    {
        var root = new RoomScenery { Name = "RoomScenery" };
        foreach (var pieces in dressing.Pieces)
        {
            var all = layout.Mirrored ? pieces.MirroredPlaces : pieces.Places;
            var places = new List<Transform3D>();
            foreach (var place in all)
                if (WallBehind(pieces.Mesh, place, layout, margin) is { } wall && cutaway != null) root.Hang(pieces, place with { Origin = Grounded(place.Origin, heights, margin) }, wall, cutaway, used);
                else places.Add(place);
            if (places.Count == 0) continue;
            var grounded = places.Select(place => place with { Origin = Grounded(place.Origin, heights, margin) }).ToList();
            var drawn = pieces.Draw(grounded);
            root.AddChild(drawn);
            if (pieces.Find.Length == 0) continue;
            root._changing.Add((pieces, drawn, grounded));
            drawn.Visible = used.Contains(pieces.Find) == pieces.After;
        }
        foreach (var lamp in dressing.Lamps)
            root.AddChild(new OmniLight3D
            {
                Position = Grounded(layout.Mirrored ? lamp.MirroredPlace : lamp.Place, heights, margin),
                LightColor = lamp.Color,
                LightEnergy = lamp.Energy,
                OmniRange = lamp.Range,
            });
        return root;
    }

    /// <summary>The wall tile, in the skirt, that a piece hangs on, or null for a piece that stands on the floor or on another piece.</summary>
    private static PF2eVec? WallBehind(Mesh mesh, Transform3D place, MapLayout layout, int margin)
    {
        if ((place * mesh.GetAabb()).Position.Y < HangsFrom) return null;
        var behind = place.Origin - place.Basis.Z.Normalized() * WallReach;
        var tile = new PF2eVec(Mathf.FloorToInt(behind.X) + margin, Mathf.FloorToInt(behind.Z) + margin);
        return layout.IsInBounds(tile.x, tile.y) && layout.GetTile(tile.x, tile.y) == TileRole.Wall ? tile : null;
    }

    private void Hang(RoomPieces pieces, Transform3D at, PF2eVec wall, TerrainCutaway cutaway, IReadOnlyCollection<string> used)
    {
        var holder = new Node3D();
        var drawn = new MeshInstance3D { Mesh = pieces.Mesh, MaterialOverride = pieces.Paint, Transform = at, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
        holder.AddChild(drawn);
        AddChild(holder);
        cutaway.Track(holder, wall.x, wall.y);
        if (pieces.Find.Length == 0) return;
        _changing.Add((pieces, drawn, new[] { at }));
        drawn.Visible = used.Contains(pieces.Find) == pieces.After;
    }

    /// <summary>Show a find as used up.</summary>
    public void Use(string find)
    {
        foreach (var (pieces, drawn, _) in _changing.Where(c => c.Pieces.Find == find)) drawn.Visible = pieces.After;
    }

    /// <summary>Stop drawing a find that is not used up, and give its pieces and where each stands, for something that draws them itself.</summary>
    public IReadOnlyList<(RoomPieces Pieces, Transform3D At)> Lift(string find)
    {
        var lifted = new List<(RoomPieces, Transform3D)>();
        foreach (var (pieces, drawn, places) in _changing.Where(c => c.Pieces.Find == find && !c.Pieces.After && c.Drawn.Visible))
        {
            drawn.Visible = false;
            lifted.AddRange(places.Select(place => (pieces, GlobalTransform * place)));
        }
        return lifted;
    }

    public GeometryInstance3D? Shown(string find) =>
        _changing.Where(c => c.Pieces.Find == find && c.Drawn.Visible).Select(c => c.Drawn).OfType<GeometryInstance3D>().FirstOrDefault();

    internal static Vector3 Grounded(Vector3 place, TerrainHeightMap heights, int margin)
    {
        var tile = new PF2eVec(Mathf.FloorToInt(place.X), Mathf.FloorToInt(place.Z));
        return place with { Y = place.Y + heights.SampleY(new PF2eVec(tile.x + margin, tile.y + margin), place.X - tile.x, place.Z - tile.y) };
    }
}
