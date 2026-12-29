using Godot;
using Ungilded.Combat;
using Ungilded.Story.Cutscene;
using Ungilded.Terrain;
using Ungilded.UI;

namespace Ungilded.World;

/// <summary>
/// The party leader on a field screen: walks from the walk actions, camera-relative on the ground
/// plane, and draws as the hero billboard. Y comes from <see cref="Ground"/> every physics frame, not
/// from gravity, so ramps need no step logic.
///
/// The cutaway lowers the walls of the terrain collider to stubs <see cref="CutawayMap.StubUnits"/>
/// high, so the capsule alone does not stop the body at a wall. A move whose leading edge would land
/// more than <see cref="MaxStepHeight"/> above or below the current floor is dropped per axis, so the
/// body slides along a wall and stops at a channel's edge.
///
/// The camera yaw that turns the input is read every physics frame, so a drag orbit mid-walk steers
/// the party with the view. A tweened turn (a rotate snap, a room turn) that starts while a key is
/// held latches the axes from before it, so the turn does not bend the path. The latch ends when the
/// keys are up, when the pressed keys change, or when a drag orbit starts.
/// </summary>
public partial class PartyWalker : CharacterBody3D, IFollowFacing
{
    [Export] public StringName HeroId { get; set; } = "player";

    /// <summary>Metres per second, the default pace.</summary>
    [Export] public float RunSpeed { get; set; } = 3.6f;

    /// <summary>Metres per second while <see cref="InputNames.Run"/> is held, when
    /// <see cref="HoldToWalk"/> is on.</summary>
    [Export] public float WalkSpeed { get; set; } = 1.6f;

    /// <summary>On: the party runs, and holding <see cref="InputNames.Run"/> walks. Off: the party
    /// walks, and holding it runs.</summary>
    [Export] public bool HoldToWalk { get; set; } = true;

    /// <summary>Degrees the walk input may swing from the input latched at a camera turn before the
    /// latch ends. Any change of keys swings 45 or more; a stick drifts by less.</summary>
    [Export] public float LatchConeDegrees { get; set; } = 30f;

    /// <summary>Metres per second at which the walk clip's feet keep pace with the ground. The clip
    /// plays faster or slower in proportion to the body's speed.</summary>
    [Export] public float ClipSpeed { get; set; } = 2f;

    [Export] public PackedScene? ActorScene { get; set; }

    /// <summary>The light round the party in a dark place, which has no lamp of its own to show for it.</summary>
    [Export] public Light3D[] PartyLights { get; set; } = System.Array.Empty<Light3D>();

    /// <summary>Largest floor change, metres, one move may cross: above a ramp's rise over the
    /// probe, below a field channel's 0.5 m drop, a pillar's 0.625 m and a wall's 2 m.</summary>
    [Export] public float MaxStepHeight { get; set; } = 0.2f;

    /// <summary>Half the side of the foot square whose corners are probed, metres.</summary>
    [Export] public float FootRadius { get; set; } = 0.25f;

    /// <summary>The floor the body stands on. Null keeps the current Y.</summary>
    public FieldGround? Ground
    {
        get => _ground;
        set
        {
            _ground = value;
            PassOutlined();
        }
    }

    private FieldGround? _ground;

    /// <summary>Input to use instead of the walk actions, in the same camera-relative terms
    /// (x screen right, y screen down). Lets a headless spike walk without the input map.</summary>
    internal Vector2? DebugMove { get; set; }

    /// <summary>Stands in for holding <see cref="InputNames.Run"/> while <see cref="DebugMove"/> is set.</summary>
    internal bool DebugRunHeld { get; set; }

    /// <summary>A direction on the ground plane the body walks at its run pace whatever the input, frozen or not, as it does
    /// down a road out of the map. Null for none.</summary>
    public Vector2? March { get; set; }

    /// <summary>The floor under a <see cref="March"/>, which may leave the map.</summary>
    public System.Func<Vector3, float>? MarchFloor { get; set; }

    /// <summary>While true the body ignores input and stands still.</summary>
    public bool Frozen
    {
        get => _frozen;
        set
        {
            if (value && !_frozen) KeepStride();
            _frozen = value;
            // A body that walks out its run stops by itself.
            if (value && Coasting) return;
            _coastLeft = 0f;
            if (!value) return;
            Velocity = Vector3.Zero;
            _held = false;
            _latched = false;
            SetMoving(false, 0f);
        }
    }

    /// <summary>While true the body stands where it is but still takes the walk keys the moment this ends.</summary>
    public bool Planted
    {
        get => _planted;
        set
        {
            if (value && !_planted) SetMoving(false, 0f);
            _planted = value;
        }
    }

    private bool _planted;

    public bool IsMoving { get; private set; }

    /// <summary>Ground speed made in the last physics frame, metres per second; 0 when still.</summary>
    public float Speed { get; private set; }

    /// <summary>Share of the run pace: 0 at rest, 1 at <see cref="RunSpeed"/>.</summary>
    public float Pace => RunSpeed > 0f ? Mathf.Clamp(Speed / RunSpeed, 0f, 1f) : 0f;

    /// <summary>Last move direction on the ground plane (x along world X, y along world Z).</summary>
    public Vector2 Facing { get; private set; } = Vector2.Down;

    /// <summary>The billboard's clip rate, for spikes.</summary>
    internal float AnimationRate => _actor?.Sprite.AnimationSpeed ?? 0f;

    /// <summary>The hero billboard, or null when <see cref="ActorScene"/> is not assigned.</summary>
    public CutsceneActor? Actor => _actor;

    /// <summary>Turn to <paramref name="facing"/> where the body stands, as a dialogue's stage cue does.</summary>
    public void Face(Vector2 facing)
    {
        if (facing == Vector2.Zero) return;
        Facing = facing.Normalized();
        _actor?.Face(Facing);
    }

    private CutsceneActor? _actor;
    private OrbitCameraRig? _rig;
    private bool _frozen;
    private bool _held;
    private int _turnSerial;
    private int _orbitSerial;
    private bool _latched;
    private Vector2 _latchedInput;
    private Vector3 _axisForward = Vector3.Forward;
    private Vector3 _axisRight = Vector3.Right;

    public override void _Ready()
    {
        if (ActorScene != null) _actor = PartyActor.Attach(this, ActorScene, HeroId, Facing);
        else GD.PushError($"[PartyWalker] {Name}: ActorScene is not assigned.");
    }

    /// <summary>Turn the body's collider on or off, as during a fight on the field.</summary>
    public void SetCollisionEnabled(bool enabled) => GetNode<CollisionShape3D>("%Body").Disabled = !enabled;

    public bool CollisionEnabled => !GetNode<CollisionShape3D>("%Body").Disabled;

    /// <summary>Put the body at <paramref name="position"/> on the floor there, stopped.</summary>
    public void Teleport(Vector3 position)
    {
        Velocity = Vector3.Zero;
        _coastLeft = 0f;
        _trail.Clear();
        GlobalPosition = Ground == null ? position : position with { Y = Ground.HeightAt(position) };
        SetMoving(false, 0f);
    }

    public override void _PhysicsProcess(double delta)
    {
        _actor?.Wade(Ground?.IsShallows(GlobalPosition) == true, (float)delta);
        if (March is { } way)
        {
            Stride(way, (float)delta);
            return;
        }
        if (Coasting) CoastStep((float)delta);
        if (Frozen) return;
        var direction = Planted ? Vector3.Zero : MoveDirection();
        bool held = DebugMove != null ? DebugRunHeld : Input.IsActionPressed(InputNames.Run);
        float speed = held == HoldToWalk || LightTilt ? WalkSpeed : RunSpeed;
        var before = GlobalPosition;
        Velocity = direction * speed;
        var wanted = Velocity;
        var after = Step(before, (float)delta);
        Velocity = wanted;
        GlobalPosition = after = WorkFree(before, after, (float)delta);

        bool moving = direction != Vector3.Zero;
        if (moving)
        {
            Facing = new Vector2(direction.X, direction.Z);
            _actor?.Face(Facing);
        }
        SetMoving(moving, moving ? speed : 0f);
        // The ground speed actually made, so a body pushing into a wall counts as still.
        Speed = new Vector2(after.X - before.X, after.Z - before.Z).Length() / (float)delta;
    }

    /// <summary>The stick is pushed only part of the way.</summary>
    private static bool LightTilt => Devices.InputDevice.PadActive
        && Input.GetVector(InputNames.WalkLeft, InputNames.WalkRight, InputNames.WalkUp, InputNames.WalkDown).Length() < FullTilt;

    private const float FullTilt = 0.6f;

    private void Stride(Vector2 way, float delta)
    {
        var to = GlobalPosition + new Vector3(way.X, 0f, way.Y) * RunSpeed * delta;
        GlobalPosition = MarchFloor == null ? to : to with { Y = MarchFloor(to) };
        Face(way);
        SetMoving(true, RunSpeed);
    }

    private void SetMoving(bool moving, float speed)
    {
        IsMoving = moving;
        Speed = speed;
        if (_actor == null) return;
        _actor.Sprite.SetPace(moving, speed, ClipSpeed);
    }

    /// <summary>Unit move direction on the ground plane from the input, turned by the camera yaw.
    /// The axes follow the camera frame by frame. A tweened turn that begins while a key is held
    /// latches the axes read the frame before, and they stay latched until the keys are up, the
    /// input swings past <see cref="LatchConeDegrees"/>, or a drag orbits the view. A press that
    /// starts during a turn follows the camera through it. The rig's serials, not its flags, tell a
    /// turn or a drag apart from the last tick, so a turn that replaces one in flight still counts.</summary>
    private Vector3 MoveDirection()
    {
        var input = DebugMove ?? Input.GetVector(InputNames.WalkLeft, InputNames.WalkRight, InputNames.WalkUp, InputNames.WalkDown);
        var rig = Rig;
        int turnSerial = rig?.TurnSerial ?? _turnSerial;
        int orbitSerial = rig?.OrbitSerial ?? _orbitSerial;
        bool turnBegan = rig?.Turning == true && turnSerial != _turnSerial;
        bool dragged = orbitSerial != _orbitSerial;
        _turnSerial = turnSerial;
        _orbitSerial = orbitSerial;
        if (input == Vector2.Zero)
        {
            _held = false;
            _latched = false;
            return Vector3.Zero;
        }
        if (_latched && (dragged || Swung(input))) _latched = false;
        if (_held && turnBegan && !dragged && !_latched)
        {
            _latched = true;
            _latchedInput = input;
        }
        if (!_latched) (_axisForward, _axisRight) = CameraAxes();
        _held = true;
        return (_axisRight * input.X - _axisForward * input.Y).Normalized();
    }

    /// <summary>The ground-plane axes the input turns by: the axes latched before a camera turn
    /// while a walk key is held, else the current camera's.</summary>
    public (Vector3 Forward, Vector3 Right) InputAxes => _latched ? (_axisForward, _axisRight) : CameraAxes();

    /// <summary>True while a walk key is held and the input yaw is latched through a camera turn.</summary>
    public bool InputLatched => _latched;

    /// <summary>The input has turned more than <see cref="LatchConeDegrees"/> from the latched one.</summary>
    private bool Swung(Vector2 input) =>
        input.Normalized().Dot(_latchedInput.Normalized()) < Mathf.Cos(Mathf.DegToRad(LatchConeDegrees));

    /// <summary>The orbit rig the current camera hangs from, if any.</summary>
    private OrbitCameraRig? Rig
    {
        get
        {
            if (GetViewport()?.GetCamera3D() is not { } camera) return null;
            if (_rig != null && IsInstanceValid(_rig) && _rig.IsAncestorOf(camera)) return _rig;
            Node? node = camera;
            while (node != null && node is not OrbitCameraRig) node = node.GetParent();
            return _rig = node as OrbitCameraRig;
        }
    }

    private (Vector3 Forward, Vector3 Right) CameraAxes()
    {
        if (GetViewport()?.GetCamera3D() is not { } camera) return (Vector3.Forward, Vector3.Right);
        return (Flat(-camera.GlobalBasis.Z, Vector3.Forward), Flat(camera.GlobalBasis.X, Vector3.Right));
    }

    private static Vector3 Flat(Vector3 axis, Vector3 fallback)
    {
        axis.Y = 0f;
        return axis.LengthSquared() > Mathf.Epsilon ? axis.Normalized() : fallback;
    }

    /// <summary>The first of the full move, its X part and its Z part whose floor is within reach;
    /// <paramref name="before"/> when none is.</summary>
    private Vector3 KeepFooting(Vector3 before, Vector3 after)
    {
        foreach (var candidate in new[] { after, after with { Z = before.Z }, after with { X = before.X } })
            if (CanStand(before, candidate) && (candidate == after || Ground!.Slide(before, candidate, BodyRadius) == candidate)) return candidate;
        return before;
    }

    /// <summary>True when the floor under <paramref name="to"/> and under the leading corners of its
    /// foot square (side 2 × <see cref="FootRadius"/>) is within a step of <paramref name="from"/>'s
    /// and none of it is void. Corners, not edge midpoints, so a wall corner cannot be clipped; only
    /// leading ones, so a body already touching a step can still move away from it.</summary>
    private bool CanStand(Vector3 from, Vector3 to)
    {
        var step = to - from;
        if (!Reachable(from.Y, from, to)) return false;
        float sx = Mathf.Sign(step.X), sz = Mathf.Sign(step.Z);
        foreach (float cx in new[] { -1f, 1f })
            foreach (float cz in new[] { -1f, 1f })
            {
                bool leading = (sx != 0f && cx == sx) || (sz != 0f && cz == sz);
                if (leading && !Reachable(from.Y, from, to + new Vector3(cx * FootRadius, 0f, cz * FootRadius))) return false;
            }
        return true;
    }

    private bool Reachable(float floor, Vector3 from, Vector3 point)
    {
        if (!Ground!.TryHeightAt(point, out float height)) return false;
        if (Mathf.Abs(height - floor) <= MaxStepHeight) return true;
        // A steep slope rises evenly over the probe. A ledge rises all in one half of it.
        return Ground.WalksSlopes && Ground.TryHeightAt((from + point) / 2f, out float middle)
            && Mathf.Abs(middle - floor) <= MaxStepHeight && Mathf.Abs(height - middle) <= MaxStepHeight;
    }
}
