using System;
using Godot;

namespace Ungilded.Fishing;

/// <summary>The lure in the water, in metres on the ground plane.</summary>
public sealed class Lure
{
    private readonly LureMove _move;
    private readonly Func<Vector2, bool> _open;

    /// <param name="open">True where there is water.</param>
    public Lure(LureData kind, LureMove move, Vector2 at, Func<Vector2, bool> open) => (Kind, _move, At, _open) = (kind, move, at, open);

    public LureData Kind { get; }
    public Vector2 At { get; private set; }

    /// <summary>From 0 at the surface to 1 at the bottom.</summary>
    public float Depth { get; private set; }

    /// <summary>Go on. False once it is in.</summary>
    /// <param name="to">Where it goes while it is reeled in.</param>
    /// <param name="side">The way it is steered, across the line.</param>
    public bool Step(float delta, Vector2 to, bool reeled, Vector2 side)
    {
        Depth = Mathf.Clamp(Depth + (reeled ? Kind.Reeled : Kind.Idle) * delta, 0f, 1f);
        var aside = At + side * _move.Steer * delta;
        if (_open(aside)) At = aside;
        if (!reeled) return true;
        var next = At + At.DirectionTo(to) * _move.Speed * delta;
        if (!_open(next) || next.DistanceTo(to) <= _move.Bank) return false;
        At = next;
        return true;
    }
}
