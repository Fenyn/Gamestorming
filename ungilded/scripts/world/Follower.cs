using System.Collections.Generic;
using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>
/// A party member who trails <see cref="Target"/> along the path it walked. The target's position is
/// recorded as a crumb each time it has moved <see cref="CrumbSpacing"/>; the follower walks the crumbs
/// in order at the target's speed and stops while its path distance to the target is
/// <see cref="Gap"/> or less, or while the target stands still. The path is walked on the ground
/// plane, so a step in the floor costs no distance.
/// </summary>
public partial class Follower : Node3D
{
    [Export] public Node3D? Target { get; set; }

    /// <summary>Path distance, metres, the follower keeps behind the target.</summary>
    [Export] public float Gap { get; set; } = 1.6f;

    /// <summary>Largest floor change, metres, between two samples on the line
    /// <see cref="PlaceBehind(Vector3, Vector2)"/> tests: the walker's step.</summary>
    [Export] public float PlaceStepHeight { get; set; } = 0.2f;

    /// <summary>Metres the follower must move in one frame to turn to its move direction, so the
    /// last slack-limited nudges as the leader stops do not flip its facing.</summary>
    [Export] public float FacingMinStep { get; set; } = 0.015f;

    /// <summary>Degrees the move direction must turn from the current facing before the follower
    /// turns, so a path that wavers does not flip the sprite every frame.</summary>
    [Export] public float FacingTurnDegrees { get; set; } = 30f;

    /// <summary>Metres the target moves between two recorded crumbs.</summary>
    [Export] public float CrumbSpacing { get; set; } = 0.25f;

    [Export] public StringName HeroId { get; set; } = "friend";

    [Export] public PackedScene? ActorScene { get; set; }

    /// <summary>Target travel per physics frame, metres, under which the target counts as still.</summary>
    [Export] public float StillDistance { get; set; } = 0.001f;

    /// <summary>Metres per second at which the walk clip's feet keep pace with the ground.</summary>
    [Export] public float ClipSpeed { get; set; } = 2f;

    /// <summary>Metres someone who is put down somewhere keeps from furniture.</summary>
    public const float PlaceRoom = 0.25f;

    /// <summary>The floor the follower stands on. Null keeps the current Y.</summary>
    public FieldGround? Ground { get; set; }

    /// <summary>True for a place someone else stands on, which <see cref="PlaceBehind(Vector3, Vector2)"/> then leaves for the next.</summary>
    public System.Func<Vector3, bool>? Taken { get; set; }

    /// <summary>While true the follower stands still and records no path.</summary>
    public bool Frozen
    {
        get => _frozen;
        set
        {
            if (value && !_frozen) _stride = (Engine.GetProcessFrames(), IsMoving ? _speed : 0f, _actor?.Sprite.DrawnFrame ?? 0);
            _frozen = value;
            if (value) SetMoving(false, 0f);
            else if (Target != null) _targetLast = Plane(Target.GlobalPosition);
        }
    }

    /// <summary>Go on after a stop in this same frame, at the same step.</summary>
    public void Resume()
    {
        Frozen = false;
        if (_stride.Frame != Engine.GetProcessFrames() || _stride.Speed <= 0f) return;
        SetMoving(true, _stride.Speed);
        _actor?.Sprite.WalkFrom(_stride.Picture);
    }

    private (ulong Frame, float Speed, int Picture) _stride;
    private float _speed;

    public bool IsMoving { get; private set; }

    /// <summary>Last move direction on the ground plane (x along world X, y along world Z).</summary>
    public Vector2 Facing { get; private set; } = Vector2.Down;

    private readonly List<Vector2> _crumbs = new();
    private Vector2 _targetLast;
    private Vector2 _leadHeading;
    private bool _frozen;
    private CutsceneActor? _actor;

    public override void _Ready()
    {
        if (ActorScene != null) _actor = PartyActor.Attach(this, ActorScene, HeroId, Facing);
        else GD.PushError($"[Follower] {Name}: ActorScene is not assigned.");
        if (Target != null) _targetLast = Plane(Target.GlobalPosition);
    }

    /// <summary>The hero billboard, or null when <see cref="ActorScene"/> is not assigned.</summary>
    public CutsceneActor? Actor => _actor;

    /// <summary>Turn to <paramref name="facing"/> where it stands, as a dialogue's stage cue does.</summary>
    public void Face(Vector2 facing)
    {
        if (facing == Vector2.Zero) return;
        Facing = facing.Normalized();
        _actor?.Face(Facing);
    }

    /// <summary>Put the follower at <paramref name="position"/>, stopped, with no recorded path.</summary>
    public void Teleport(Vector3 position)
    {
        if (TakePost()) return;
        _crumbs.Clear();
        _leadHeading = Vector2.Zero;
        GlobalPosition = Ground == null ? position : position with { Y = Ground.HeightAt(position) };
        if (Target != null) _targetLast = Plane(Target.GlobalPosition);
        SetMoving(false, 0f);
    }

    /// <summary>Stand behind <paramref name="leader"/> along its current facing; see
    /// <see cref="PlaceBehind(Vector3, Vector2)"/>.</summary>
    public void PlaceBehind(PartyWalker leader) => PlaceBehind(leader.GlobalPosition, leader.Facing);

    /// <summary>Stand <see cref="Gap"/> behind <paramref name="leader"/> along <paramref name="facing"/>,
    /// facing the same way, with no recorded path. The line to the spot from the leader, sampled
    /// every <see cref="CrumbSpacing"/>, must be floor that changes by no more than
    /// <see cref="PlaceStepHeight"/> per sample, as the walker's step allows (a wall top or a channel
    /// bed fails, and so does a corridor past a wall; a ramp passes);
    /// failing that, the spot <see cref="Gap"/> to one side of the leader, then to the other. A spot
    /// that is <see cref="Taken"/> comes after the free ones. Failing all three, the leader's own spot.</summary>
    public void PlaceBehind(Vector3 leader, Vector2 facing)
    {
        if (TakePost()) return;
        var spot = leader;
        if (facing != Vector2.Zero)
        {
            var back = -facing.Normalized() * Gap;
            Vector3? shared = null, free = null;
            foreach (var offset in new[] { back, back.Orthogonal(), -back.Orthogonal() })
            {
                var candidate = leader + new Vector3(offset.X, 0f, offset.Y);
                if (Ground?.Clearance(candidate) < PlaceRoom || !FloorAlong(leader, candidate)) continue;
                if (Taken?.Invoke(candidate) == true) shared ??= candidate;
                else free ??= candidate;
            }
            spot = free ?? shared ?? leader;
        }
        Teleport(spot);
        if (facing == Vector2.Zero) return;
        Facing = facing.Normalized();
        _actor?.Face(Facing);
    }

    private bool FloorAlong(Vector3 from, Vector3 to)
    {
        if (Ground == null) return true;
        int steps = Mathf.Max(1, Mathf.CeilToInt(from.DistanceTo(to) / CrumbSpacing));
        float height = from.Y;
        for (int i = 1; i <= steps; i++)
        {
            var at = from.Lerp(to, (float)i / steps);
            if (!Ground.TryHeightAt(at, out float floor) || Mathf.Abs(floor - height) > PlaceStepHeight || Ground.Clearance(at) < 0f) return false;
            height = floor;
        }
        return true;
    }

    public override void _PhysicsProcess(double delta)
    {
        _actor?.Wade(Ground?.IsShallows(GlobalPosition) == true, (float)delta);
        if (Frozen) return;
        if (Target == null || !IsInstanceValid(Target)) { SetMoving(false, 0f); return; }
        var lead = Plane(Target.GlobalPosition);
        float travel = lead.DistanceTo(_targetLast);
        var here = Plane(GlobalPosition);
        RecordCorner(lead);
        _targetLast = lead;
        if (lead.DistanceTo(_crumbs.Count > 0 ? _crumbs[^1] : here) >= CrumbSpacing) _crumbs.Add(lead);
        if (Posted)
        {
            WalkToPost((float)delta);
            return;
        }

        float slack = PathLength(here, lead) - Gap;
        float stride = Stride(travel, slack, (float)delta);
        if (stride <= 0f) { SetMoving(false, 0f); return; }

        var to = Advance(here, stride, lead);
        var at = new Vector3(to.X, GlobalPosition.Y, to.Y);
        if (Ground != null) at.Y = Ground.HeightAt(at);
        GlobalPosition = at;

        var heading = (to - here).Normalized();
        if (here.DistanceTo(to) > FacingMinStep && TurnsFrom(Facing, heading))
        {
            Facing = heading;
            _actor?.Face(Facing);
        }
        SetMoving(true, here.DistanceTo(to) / (float)delta);
    }

    /// <summary>When the target's heading turns past <see cref="FacingTurnDegrees"/>, record the
    /// spot it turned at as a crumb, so the path holds the corner itself and not a cut across it.</summary>
    private void RecordCorner(Vector2 lead)
    {
        var step = lead - _targetLast;
        if (step.Length() < StillDistance) return;
        var heading = step.Normalized();
        if (_leadHeading != Vector2.Zero && TurnsFrom(_leadHeading, heading)
            && (_crumbs.Count == 0 || !_crumbs[^1].IsEqualApprox(_targetLast)))
            _crumbs.Add(_targetLast);
        _leadHeading = heading;
    }

    private bool TurnsFrom(Vector2 from, Vector2 to) =>
        from == Vector2.Zero || Mathf.RadToDeg(Mathf.Abs(from.AngleTo(to))) > FacingTurnDegrees;

    private static Vector2 Plane(Vector3 world) => new(world.X, world.Z);

    /// <summary>Distance from <paramref name="here"/> through the remaining crumbs to <paramref name="lead"/>.</summary>
    private float PathLength(Vector2 here, Vector2 lead)
    {
        float length = 0f;
        var at = here;
        foreach (var crumb in _crumbs)
        {
            length += at.DistanceTo(crumb);
            at = crumb;
        }
        return length + at.DistanceTo(lead);
    }

    /// <summary>Walk <paramref name="distance"/> along the crumbs from <paramref name="from"/>, dropping
    /// each crumb reached. Past the last crumb the path ends at <paramref name="lead"/>.</summary>
    private Vector2 Advance(Vector2 from, float distance, Vector2 lead)
    {
        var at = from;
        while (distance > 0f)
        {
            var next = _crumbs.Count > 0 ? _crumbs[0] : lead;
            float span = at.DistanceTo(next);
            if (span > distance) return at.MoveToward(next, distance);
            distance -= span;
            at = next;
            if (_crumbs.Count == 0) return at;
            _crumbs.RemoveAt(0);
        }
        return at;
    }

    private void SetMoving(bool moving, float speed)
    {
        IsMoving = moving;
        _speed = speed;
        if (_actor == null) return;
        _actor.Sprite.SetPace(moving, speed, ClipSpeed);
    }
}
