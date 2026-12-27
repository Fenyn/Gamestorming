using System.Collections.Generic;
using Godot;

namespace Ungilded.World;

/// <summary>How a round body moves past the furniture of a room, worked out on the outlines. The physics engine let a capsule sink into
/// colliders that overlap each other, and then stopped it in every direction.</summary>
public sealed partial class FieldGround
{
    /// <summary>Metres between the places of the search over open floor, and the most places it looks at.</summary>
    private const float FloodStep = 0.15f;
    private const int FloodMost = 8000;

    /// <summary>Metres of floor height one step of the search may change.</summary>
    private const float FloodRise = 0.2f;

    /// <summary>Pushes out of outlines in one move. A corner between two pieces takes a few.</summary>
    private const int Pushes = 6;

    private const float Hair = 0.001f;

    /// <summary>The colliders whose shapes are all outlines here, so a body that uses <see cref="Slide"/> can pass them over.</summary>
    public List<StaticBody3D> OutlinedBodies { get; } = new();

    /// <summary>Where a body of <paramref name="radius"/> that wants to go from <paramref name="from"/> to <paramref name="to"/> ends:
    /// there, or pushed out along what it touches, or where it was. A body that already overlaps something may only go where it
    /// overlaps less; it gets <paramref name="from"/> back when that way leads farther in.</summary>
    public Vector3 Slide(Vector3 from, Vector3 to, float radius)
    {
        if (_furniture.Count == 0 || Clearance(to) >= radius) return to;
        float had = Clearance(from);
        if (had < radius - Hair * 5f) return had > 0f && Clearance(to) > had ? to : from;
        var at = to;
        for (int i = 0; i < Pushes; i++)
        {
            var (gap, away) = Nearest(new Vector2(at.X, at.Z));
            if (gap >= radius) return at;
            at += new Vector3(away.X, 0f, away.Y) * (radius - gap + Hair);
        }
        return Clearance(at) >= radius - Hair ? at : from;
    }

    /// <summary>Signed metres to the nearest outline and the way out of it.</summary>
    private (float Gap, Vector2 Away) Nearest(Vector2 at)
    {
        var nearest = (Gap: float.PositiveInfinity, Away: Vector2.Zero);
        foreach (var (outline, box) in _furniture)
        {
            if (!box.Grow(1f).HasPoint(at)) continue;
            var edge = outline[0];
            for (int i = 1; i < outline.Length; i++)
            {
                var point = Geometry2D.GetClosestPointToSegment(at, outline[i - 1], outline[i]);
                if (at.DistanceSquaredTo(point) < at.DistanceSquaredTo(edge)) edge = point;
            }
            bool inside = Geometry2D.IsPointInPolygon(at, outline);
            float gap = at.DistanceTo(edge) * (inside ? -1f : 1f);
            if (gap < nearest.Gap) nearest = (gap, (inside ? edge - at : at - edge).Normalized());
        }
        return nearest;
    }

    /// <summary>The nearest floor to <paramref name="world"/> that a body of <paramref name="radius"/> can walk to from
    /// <paramref name="door"/>, or <paramref name="world"/> itself where it is that already or no furniture stands near.</summary>
    public Vector3 OpenBeside(Vector3 world, Vector3 door, float radius)
    {
        if (_furniture.Count == 0 || Clearance(world) >= 1f) return world;
        var start = ClearBeside(door, radius);
        Vector3 At(Vector2I cell) => start + new Vector3(cell.X * FloodStep, 0f, cell.Y * FloodStep);
        var heights = new Dictionary<Vector2I, float> { [Vector2I.Zero] = HeightAt(start) };
        var queue = new Queue<Vector2I>(heights.Keys);
        var best = start;
        while (queue.Count > 0 && heights.Count < FloodMost)
        {
            var cell = queue.Dequeue();
            var here = At(cell);
            if (Flat(here, world) < Flat(best, world)) best = here with { Y = heights[cell] };
            foreach (var step in new[] { Vector2I.Up, Vector2I.Down, Vector2I.Left, Vector2I.Right })
            {
                var next = cell + step;
                if (heights.ContainsKey(next) || Clearance(At(next)) < radius || !TryHeightAt(At(next), out float height) || Mathf.Abs(height - heights[cell]) > FloodRise) continue;
                heights[next] = height;
                queue.Enqueue(next);
            }
        }
        return Clearance(world) >= radius && Flat(best, world) <= FloodStep ? world : best;
    }

    private static float Flat(Vector3 a, Vector3 b) => new Vector2(a.X - b.X, a.Z - b.Z).Length();
}
