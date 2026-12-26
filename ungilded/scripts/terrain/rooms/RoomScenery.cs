using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>Stands the pieces and lamps of a <see cref="RoomDressing"/> on the ground of a room, one draw for each model.</summary>
public partial class RoomScenery : Node3D
{
    private readonly List<(RoomPieces Pieces, Node3D Drawn)> _changing = new();

    /// <param name="layout">The skirt, its board <paramref name="margin"/> tiles in.</param>
    /// <param name="used">The finds that are used up.</param>
    public static RoomScenery Build(RoomDressing dressing, MapLayout layout, TerrainHeightMap heights, int margin, IReadOnlyCollection<string> used)
    {
        var root = new RoomScenery { Name = "RoomScenery" };
        foreach (var pieces in dressing.Pieces)
        {
            var places = layout.Mirrored ? pieces.MirroredPlaces : pieces.Places;
            if (places.Count == 0) continue;
            var multi = new MultiMesh { TransformFormat = MultiMesh.TransformFormatEnum.Transform3D, Mesh = pieces.Mesh, InstanceCount = places.Count };
            for (int i = 0; i < places.Count; i++) multi.SetInstanceTransform(i, places[i] with { Origin = Grounded(places[i].Origin, heights, margin) });
            var drawn = new MultiMeshInstance3D
            {
                Multimesh = multi,
                MaterialOverride = pieces.Paint,
                CastShadow = pieces.Shadow ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.Off,
            };
            root.AddChild(drawn);
            if (pieces.Find.Length == 0) continue;
            root._changing.Add((pieces, drawn));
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

    /// <summary>Show a find as used up.</summary>
    public void Use(string find)
    {
        foreach (var (pieces, drawn) in _changing.Where(c => c.Pieces.Find == find)) drawn.Visible = pieces.After;
    }

    private static Vector3 Grounded(Vector3 place, TerrainHeightMap heights, int margin)
    {
        var tile = new PF2eVec(Mathf.FloorToInt(place.X), Mathf.FloorToInt(place.Z));
        return place with { Y = place.Y + heights.SampleY(new PF2eVec(tile.x + margin, tile.y + margin), place.X - tile.x, place.Z - tile.y) };
    }
}
