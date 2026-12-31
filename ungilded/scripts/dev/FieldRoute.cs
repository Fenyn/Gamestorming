using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

/// <summary>
/// Walkable routes across a field segment, found from the painted layout so a spike follows a
/// repainted screen without new numbers. A tile is walkable floor (ground, bridge, sludge) with no chest or
/// solid prop on it, and two neighbours join when the floor on either side of their shared edge is within a step.
/// </summary>
public static class FieldRoute
{
    private static readonly PF2eVec[] Steps = { new(0, -1), new(1, 0), new(0, 1), new(-1, 0) };

    /// <summary>How far inside each tile the edge heights are read, metres.</summary>
    private const float EdgeInset = 0.05f;

    /// <summary>The global tiles from <paramref name="from"/> to <paramref name="to"/>, both included,
    /// or an empty list when no route joins them.</summary>
    public static List<PF2eVec> Find(FieldSegment field, PF2eVec from, PF2eVec to, float maxStep)
    {
        var plan = field.Floor.Plan;
        var chests = plan.Screens.SelectMany(s => s.Value.Spots.Where(spot => spot.Kind == StorySpotKind.Chest)
            .Select(spot => plan.Global(s.Key, spot.Tile))).Where(tile => tile != to).ToHashSet();
        var previous = new Dictionary<PF2eVec, PF2eVec> { [from] = from };
        var queue = new Queue<PF2eVec>();
        queue.Enqueue(from);
        while (queue.Count > 0)
        {
            var tile = queue.Dequeue();
            if (tile == to) break;
            foreach (var step in Steps)
            {
                var next = new PF2eVec(tile.x + step.x, tile.y + step.y);
                if (previous.ContainsKey(next) || !IsFloor(field, next) || chests.Contains(next) || field.Dressing.IsSolid(next) || !Joined(field, tile, step, maxStep)) continue;
                previous[next] = tile;
                queue.Enqueue(next);
            }
        }
        var route = new List<PF2eVec>();
        if (!previous.ContainsKey(to)) return route;
        for (var at = to; ; at = previous[at])
        {
            route.Insert(0, at);
            if (at == from) break;
        }
        return route;
    }

    /// <summary>The route's corners: the first and last tiles and every tile where it turns.</summary>
    public static List<PF2eVec> Corners(List<PF2eVec> route)
    {
        var corners = new List<PF2eVec>();
        for (int i = 0; i < route.Count; i++)
        {
            bool turn = i == 0 || i == route.Count - 1
                || route[i].x - route[i - 1].x != route[i + 1].x - route[i].x
                || route[i].y - route[i - 1].y != route[i + 1].y - route[i].y;
            if (turn) corners.Add(route[i]);
        }
        return corners;
    }

    public static bool IsFloor(FieldSegment field, PF2eVec global)
    {
        var merged = field.Floor.Plan.Merged(global);
        return field.Floor.Plan.Layout.GetTile(merged.x, merged.y) is TileRole.Ground or TileRole.Bridge or TileRole.DifficultTerrain;
    }

    /// <summary>True when the painted layout has no tile at <paramref name="global"/>.</summary>
    public static bool IsVoid(FieldSegment field, PF2eVec global)
    {
        var merged = field.Floor.Plan.Merged(global);
        return field.Floor.Plan.Layout.GetTile(merged.x, merged.y) == TileRole.Empty;
    }

    /// <summary>The centre of a global tile in world XZ.</summary>
    public static Vector2 Centre(PF2eVec global) => new(global.x + 0.5f, global.y + 0.5f);

    private static bool Joined(FieldSegment field, PF2eVec tile, PF2eVec step, float maxStep)
    {
        var edge = Centre(tile) + new Vector2(step.x, step.y) * 0.5f;
        var inset = new Vector2(step.x, step.y) * EdgeInset;
        float here = field.Floor.Ground.HeightAt(new Vector3(edge.X - inset.X, 0f, edge.Y - inset.Y));
        float there = field.Floor.Ground.HeightAt(new Vector3(edge.X + inset.X, 0f, edge.Y + inset.Y));
        return Mathf.Abs(here - there) <= maxStep;
    }
}
