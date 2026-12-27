using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>The body against solid things: it slides along the furniture of a room on its outlines, and whatever it is caught in, a
/// walk key brings it back to open floor.</summary>
public partial class PartyWalker
{
    /// <summary>Metres the body keeps from furniture, the radius of its capsule.</summary>
    public const float BodyRadius = 0.3f;

    /// <summary>Seconds of a held key without a step before the body looks whether it can move at all.</summary>
    private const float CaughtSeconds = 0.25f;

    /// <summary>Metres between two remembered places, how many it remembers, and the length of a try in one direction.</summary>
    private const float TrailStep = 0.2f, TryMetres = 0.1f;
    private const int TrailLength = 12, TryWays = 8;

    /// <summary>The nearest floor to a place that is clear and joined to the ways out of the room.</summary>
    public System.Func<Vector3, Vector3>? OpenFloor { get; set; }

    private readonly List<Vector3> _trail = new();
    private readonly List<StaticBody3D> _passed = new();
    private float _pushing;

    /// <summary>Leave the colliders to <see cref="FieldGround.Slide"/> that it knows the outlines of.</summary>
    private void PassOutlined()
    {
        foreach (var body in _passed.Where(IsInstanceValid)) RemoveCollisionExceptionWith(body);
        _passed.Clear();
        _trail.Clear();
        if (_ground == null) return;
        _passed.AddRange(_ground.OutlinedBodies);
        foreach (var body in _passed) AddCollisionExceptionWith(body);
    }

    /// <summary>One frame of <see cref="CharacterBody3D.Velocity"/> against everything solid and the floor.</summary>
    private Vector3 Step(Vector3 before, float delta)
    {
        MoveAndSlide();
        var after = GlobalPosition;
        if (Ground != null)
        {
            after = KeepFooting(before, Ground.Slide(before, after, BodyRadius));
            after.Y = Ground.HeightAt(after);
        }
        return after;
    }

    /// <summary>Remember open floor, and walk a body that a key cannot move back onto it.</summary>
    private Vector3 WorkFree(Vector3 before, Vector3 after, float delta)
    {
        if (Ground == null || Velocity == Vector3.Zero) return after;
        if (Level(after - before).Length() > Velocity.Length() * delta * 0.2f)
        {
            _pushing = 0f;
            if (Ground.Clearance(after) >= BodyRadius - 0.01f && (_trail.Count == 0 || Level(after - _trail[^1]).Length() >= TrailStep))
            {
                _trail.Add(after);
                if (_trail.Count > TrailLength) _trail.RemoveAt(0);
            }
            return after;
        }
        bool inside = Ground.Clearance(before) < BodyRadius - 0.01f;
        if (!inside)
        {
            _pushing += delta;
            if (_pushing < CaughtSeconds || CanMove(before)) return after;
        }
        var to = inside && OpenFloor != null ? OpenFloor(before) : _trail.Count > 0 ? _trail[^1] : OpenFloor?.Invoke(before) ?? before;
        var back = before.MoveToward(to with { Y = before.Y }, Velocity.Length() * delta);
        if (_trail.Count > 0 && Level(back - _trail[^1]).Length() < 0.02f) _trail.RemoveAt(_trail.Count - 1);
        return back with { Y = Ground.HeightAt(back) };
    }

    /// <summary>True when at least one direction is open from here.</summary>
    private bool CanMove(Vector3 from)
    {
        for (int i = 0; i < TryWays; i++)
        {
            var step = Vector3.Right.Rotated(Vector3.Up, Mathf.Tau * i / TryWays) * TryMetres;
            if (!TestMove(GlobalTransform with { Origin = from }, step) && Ground!.Clearance(from + step) >= BodyRadius - 0.01f && CanStand(from, from + step)) return true;
        }
        return false;
    }

    private static Vector3 Level(Vector3 way) => way with { Y = 0f };
}
