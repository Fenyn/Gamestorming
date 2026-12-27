using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.World;

/// <summary>On their path they go a little to one side of someone of the party who is in their way, where there is room, and back again.
/// Where there is none they walk on through.</summary>
public partial class WardPerson
{
    /// <summary>Metres ahead at which they see someone, and behind them at which they have passed.</summary>
    private const float SeesAhead = 1.7f, HasPassed = 0.4f;

    /// <summary>Metres from the line of their path within which someone is in the way.</summary>
    private const float InWay = 0.5f;

    /// <summary>Metres before a point where they stay at which they are back on their path.</summary>
    private const float BackBefore = 1.4f;

    /// <summary>Half their own width, which has to fit as well.</summary>
    private const float HalfBody = 0.3f;

    /// <summary>Metres per second to the side, and how quickly that starts and stops.</summary>
    private const float AsideSpeed = 0.6f, AsideEase = 7f;

    private Func<IEnumerable<Vector3>>? _party;
    private Func<Vector3, Vector3, bool>? _room;
    private Vector2 _aside, _asideGoal;

    /// <summary>What they are off their path now. <paramref name="next"/> is the same after this step toward <paramref name="goal"/>.</summary>
    private Vector3 Aside(Vector3 goal, float delta, out Vector3 next)
    {
        next = Vector3.Zero;
        if (_pose != null || _path.Length == 0 || OnWay)
        {
            _aside = _asideGoal = Vector2.Zero;
            return next;
        }
        var was = Flat3(_aside);
        _asideGoal = _asideGoal.MoveToward(SideRound(GlobalPosition - was, goal), AsideSpeed * delta);
        _aside = _aside.Lerp(_asideGoal, 1f - Mathf.Exp(-AsideEase * delta));
        next = Flat3(_aside);
        return was;
    }

    private Vector2 SideRound(Vector3 line, Vector3 goal)
    {
        var left = Plane(goal) - Plane(line);
        if (_party == null || _room == null || StepsAside <= 0f || _stays[_next] && left.Length() < BackBefore) return Vector2.Zero;
        var way = left.Normalized();
        var side = way.Orthogonal();
        foreach (var member in _party())
        {
            var to = Plane(member) - Plane(line);
            float ahead = to.Dot(way), beside = to.Dot(side);
            if (ahead < -HasPassed || ahead > SeesAhead || Mathf.Abs(beside) > InWay) continue;
            // Already on one side of them, they stay on it.
            float sign = _asideGoal.Dot(side) is var kept && Mathf.Abs(kept) > 0.05f ? Mathf.Sign(kept) : beside > 0f ? -1f : 1f;
            var off = side * sign * StepsAside;
            var edge = line + Flat3(off + side * sign * HalfBody);
            return _room(line, edge) && _room(edge, edge + Flat3(way * Mathf.Min(SeesAhead, left.Length()))) ? off : Vector2.Zero;
        }
        return Vector2.Zero;
    }

    private static Vector3 Flat3(Vector2 plane) => new(plane.X, 0f, plane.Y);
}
