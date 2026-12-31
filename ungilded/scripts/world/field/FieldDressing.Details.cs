using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>What the props of a <see cref="FieldSegment"/>'s <see cref="Details"/> do to the ground: their
/// <see cref="BarePatch"/> markers keep grass away, and the tiles under their static bodies are closed to roamers.</summary>
public partial class FieldDressing
{
    /// <summary>Metres a prop may reach into a tile before it counts as on it.</summary>
    private const float TileGrace = 0.05f;

    /// <summary>Global tiles under the solid props of the floor's details.</summary>
    private readonly HashSet<PF2eVec> _solid = new();

    internal bool IsSolid(PF2eVec global) => _solid.Contains(global);

    /// <summary>The global tiles the bare patches of the floor's details touch. The ground is drawn before the details stand
    /// on it, so this reads each scene on its own.</summary>
    private List<PF2eVec> BarePatchTiles()
    {
        var tiles = new List<PF2eVec>();
        foreach (var (id, scene) in Details)
        {
            if (scene == null || !_floor.Plan.Screens.TryGetValue(id, out var def)) continue;
            var root = scene.Instantiate<Node3D>();
            foreach (var patch in Below<BarePatch>(root))
            {
                var area = new Aabb(new Vector3(-patch.Size.X, 0f, -patch.Size.Y) * 0.5f, new Vector3(patch.Size.X, 0f, patch.Size.Y));
                tiles.AddRange(TilesUnder(PlaceUnder(root, patch) * area, def.Origin).Select(t => _floor.Plan.Global(id, t))
                    .Where(t => _floor.Plan.RoomAt(t) == id));
            }
            root.Free();
        }
        return tiles;
    }

    /// <summary>Close the tiles under the solid props of <paramref name="details"/> to roamers. A prop on a tile the party
    /// must reach or a monster stands on is an error in the log.</summary>
    private void BlockTiles(string screen, Node3D details)
    {
        var kept = KeptClear(screen);
        foreach (var body in Below<StaticBody3D>(details))
        {
            if ((body.CollisionLayer & 1) == 0) continue;
            var under = new HashSet<PF2eVec>();
            foreach (var shape in body.GetChildren().OfType<CollisionShape3D>())
                if (shape.Shape is { } solid && !shape.Disabled)
                    under.UnionWith(TilesUnder(PlaceUnder(details, shape) * solid.GetDebugMesh().GetAabb(), _floor.Plan.Screens[screen].Origin));
            foreach (var tile in under)
            {
                if (kept.TryGetValue(tile, out var what))
                    GD.PushError($"[Details] {screen}: {details.GetPathTo(body)} blocks tile ({tile.x}, {tile.y}), {what}.");
                _solid.Add(_floor.Plan.Global(screen, tile));
            }
        }
    }

    /// <summary>The map's own tiles no prop may stand on, each with the reason.</summary>
    private Dictionary<PF2eVec, string> KeptClear(string screen)
    {
        var def = _floor.Plan.Screens[screen];
        var offset = _floor.Plan.Offsets[screen];
        var kept = new Dictionary<PF2eVec, string>();
        foreach (var exit in def.Exits)
        {
            var step = SegmentLayout.EdgeStep(def, exit.Tile);
            int side = step != null && OpenAir.Is(def.BiomeId) ? RoadExitTiles / 2 : 0;
            for (int i = -side; i <= side; i++)
                kept[step is { x: not 0 } ? new PF2eVec(exit.Tile.x, exit.Tile.y + i) : new PF2eVec(exit.Tile.x + i, exit.Tile.y)] = $"exit {exit.Id}";
            var landing = _floor.Plan.ArrivalTile(screen, exit.Id).Tile;
            kept[new PF2eVec(landing.x - offset.x, landing.y - offset.y)] = $"where the party lands from exit {exit.Id}";
        }
        foreach (var spot in def.Spots.Where(s => s.Kind == StorySpotKind.Chest))
            foreach (var tile in RoamerGround.SpotTiles(spot)) kept[tile] = $"chest {spot.Id}";
        foreach (var roamer in def.Roamers) kept[roamer.Tile] = $"the place of monster {roamer.Id}";
        return kept;
    }

    /// <summary>The map's own tiles under an area given in the details' metres.</summary>
    private static IEnumerable<PF2eVec> TilesUnder(Aabb area, PF2eVec origin)
    {
        for (int y = Mathf.FloorToInt(area.Position.Z + TileGrace); y < area.End.Z - TileGrace; y++)
            for (int x = Mathf.FloorToInt(area.Position.X + TileGrace); x < area.End.X - TileGrace; x++)
                yield return new PF2eVec(x - origin.x, y - origin.y);
    }

    /// <summary>Where <paramref name="node"/> stands in the map, from the transforms down from <paramref name="root"/>.</summary>
    private static Transform3D PlaceUnder(Node3D root, Node3D node)
    {
        var place = node.Transform;
        for (var up = node.GetParent(); up != null && node != root; up = up.GetParent())
        {
            if (up is Node3D holder) place = holder.Transform * place;
            if (up == root) break;
        }
        return place;
    }

    internal static IEnumerable<T> Below<T>(Node node) where T : Node
    {
        if (node is T found) yield return found;
        foreach (var child in node.GetChildren())
            foreach (var deeper in Below<T>(child)) yield return deeper;
    }
}
