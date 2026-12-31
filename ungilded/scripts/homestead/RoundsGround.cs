using System.Collections.Generic;
using Godot;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Finds ways over the ground of the map the party is on, square by square, round whatever stands there now.</summary>
public sealed class RoundsGround
{
    /// <summary>What a square off the beaten ways costs, next to one on them.</summary>
    private const float WildCost = 1.35f;

    /// <summary>Half the width of a body, its height, and how far off the ground it starts to bump into things.</summary>
    private const float HalfBody = 0.28f, BodyHeight = 1f, BodyFrom = 0.2f;

    /// <summary>Metres between two looks at the ground along a line.</summary>
    private const float Look = 0.25f;

    /// <summary>Squares round a spot in which a free one is looked for.</summary>
    private const int FreeReach = 6;

    private static readonly Vector2I[] Steps = [new(1, 0), new(-1, 0), new(0, 1), new(0, -1), new(1, 1), new(1, -1), new(-1, 1), new(-1, -1)];

    private readonly FieldSegment _field;
    private readonly Dictionary<Vector2I, bool> _open = new();
    private readonly PhysicsShapeQueryParameters3D _body;

    public RoundsGround(FieldSegment field)
    {
        _field = field;
        _body = new() { Shape = new CylinderShape3D { Radius = HalfBody, Height = BodyHeight }, CollisionMask = field.Party.Walker!.CollisionMask };
    }

    public void Forget() => _open.Clear();

    public static Vector3 Middle(Vector2I square) => new(square.X + 0.5f, 0f, square.Y + 0.5f);

    public static Vector2I SquareOf(Vector3 at) => new(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z));

    /// <summary>Whether a body has room at a point.</summary>
    public bool HasRoom(Vector3 at)
    {
        if (!_field.Floor.Ground.TryHeightAt(at, out float height)) return false;
        _body.Transform = new Transform3D(Basis.Identity, at with { Y = height + BodyFrom + BodyHeight / 2f });
        return _field.GetWorld3D().DirectSpaceState.IntersectShape(_body, 1).Count == 0;
    }

    /// <summary>The point, or the middle of the nearest square with room that is not <paramref name="taken"/>.</summary>
    public Vector3 FreeBeside(Vector3 at, IReadOnlySet<Vector2I> taken)
    {
        var square = SquareOf(at);
        if (!taken.Contains(square) && HasRoom(at)) return at;
        Vector3? best = null;
        for (int y = -FreeReach; y <= FreeReach; y++)
            for (int x = -FreeReach; x <= FreeReach; x++)
            {
                var near = square + new Vector2I(x, y);
                var middle = Middle(near);
                if (best is { } found && Flat(middle - at) >= Flat(found - at) || taken.Contains(near) || !IsOpen(near)) continue;
                best = middle;
            }
        return best ?? at;
    }

    /// <summary>The way from one point to another. Where there is none it ends at the square nearest to the goal.</summary>
    public List<Vector3> Way(Vector3 from, Vector3 to)
    {
        Vector2I start = SquareOf(from), goal = SquareOf(to), nearest = start;
        var came = new Dictionary<Vector2I, Vector2I>();
        var cost = new Dictionary<Vector2I, float> { [start] = 0f };
        var todo = new PriorityQueue<Vector2I, float>();
        todo.Enqueue(start, 0f);
        while (todo.TryDequeue(out var at, out _))
        {
            if (Left(at, goal) < Left(nearest, goal)) nearest = at;
            if (at == goal) break;
            foreach (var step in Steps)
            {
                var next = at + step;
                if (next != goal && !IsOpen(next) || !CanStep(at, next)) continue;
                float far = cost[at] + (step.X != 0 && step.Y != 0 ? Mathf.Sqrt2 : 1f) * CostOf(next);
                if (cost.TryGetValue(next, out float known) && known <= far) continue;
                (cost[next], came[next]) = (far, at);
                todo.Enqueue(next, far + Left(next, goal));
            }
        }
        var squares = new List<Vector2I> { nearest };
        while (squares[^1] != start) squares.Add(came[squares[^1]]);
        squares.Reverse();
        var points = new List<Vector3> { from };
        for (int i = 1; i < squares.Count - 1; i++) points.Add(Middle(squares[i]));
        if (nearest == goal) points.Add(to);
        else if (squares.Count > 1) points.Add(Middle(nearest));
        return Straighten(points);
    }

    /// <summary>Leave out the points between two that a straight line joins at no greater cost.</summary>
    private List<Vector3> Straighten(List<Vector3> points)
    {
        var kept = new List<Vector3> { points[0] };
        int at = 0;
        while (at < points.Count - 1)
        {
            int next = at + 1;
            float along = LineCost(points[at], points[next]);
            for (int to = at + 2; to < points.Count; to++)
            {
                along += LineCost(points[to - 1], points[to]);
                if (!IsClear(points[at], points[to]) || LineCost(points[at], points[to]) > along + 0.01f) break;
                next = to;
            }
            kept.Add(points[next]);
            at = next;
        }
        return kept;
    }

    private bool IsClear(Vector3 from, Vector3 to)
    {
        var side = (to - from).Normalized().Cross(Vector3.Up) * HalfBody;
        int looks = Mathf.CeilToInt(Flat(to - from) / Look);
        float? height = null;
        for (int i = 0; i <= looks; i++)
        {
            var at = from.Lerp(to, i / (float)Mathf.Max(1, looks));
            if (!IsOpen(SquareOf(at + side)) || !IsOpen(SquareOf(at - side))) return false;
            float here = _field.Floor.Ground.HeightAt(at);
            if (height is { } before && Mathf.Abs(here - before) > _field.Party.Walker!.MaxStepHeight) return false;
            height = here;
        }
        return true;
    }

    private float LineCost(Vector3 from, Vector3 to)
    {
        int looks = Mathf.Max(1, Mathf.CeilToInt(Flat(to - from) / Look));
        float sum = 0f;
        for (int i = 0; i < looks; i++) sum += CostOf(SquareOf(from.Lerp(to, (i + 0.5f) / looks)));
        return sum / looks * Flat(to - from);
    }

    private bool CanStep(Vector2I from, Vector2I to)
    {
        var step = to - from;
        // No cutting of corners.
        if (step.X != 0 && step.Y != 0 && (!IsOpen(from + new Vector2I(step.X, 0)) || !IsOpen(from + new Vector2I(0, step.Y)))) return false;
        Vector3 one = Middle(from), other = Middle(to);
        float height = _field.Floor.Ground.HeightAt(one);
        for (int i = 1; i <= 4; i++)
        {
            float here = _field.Floor.Ground.HeightAt(one.Lerp(other, i / 4f));
            if (Mathf.Abs(here - height) > _field.Party.Walker!.MaxStepHeight) return false;
            height = here;
        }
        return true;
    }

    private bool IsOpen(Vector2I square) => _open.TryGetValue(square, out bool open) ? open : _open[square] = HasRoom(Middle(square));

    private float CostOf(Vector2I square) => _field.Floor.Ground.IsWay(Middle(square)) ? 1f : WildCost;

    private static float Left(Vector2I from, Vector2I to) => new Vector2(to.X - from.X, to.Y - from.Y).Length();

    private static float Flat(Vector3 way) => new Vector2(way.X, way.Z).Length();
}
