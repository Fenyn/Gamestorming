using Godot;
using Ungilded.Devices;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Which square the leader aims at: the one the pointer is on, or the next one the way they face.</summary>
public partial class FarmAim : Node
{
    private const float WayDegrees = 45f;

    /// <summary>Degrees past the middle between two ways before the aim turns to the other.</summary>
    [Export] public float TurnDegrees { get; set; } = 10f;

    /// <summary>Metres past the edge of a square before the leader counts as on the next.</summary>
    [Export] public float EdgeMetres { get; set; } = 0.12f;

    /// <summary>Seconds without use after which the pointer gives way to the facing while the leader walks.</summary>
    [Export] public float PointerSeconds { get; set; } = 1.5f;

    /// <summary>Pixels the mouse moves before its pointer aims, and how many it loses again in a second.</summary>
    [Export] public float PointerWake { get; set; } = 6f;
    [Export] public float PointerFade { get; set; } = 12f;

    private Vector2I? _foot;
    private int? _way;
    private bool _points;
    private float _rest, _travel;

    /// <summary>The square the leader stands on.</summary>
    public Vector2I Foot => _foot ?? default;

    /// <summary>The square aimed at.</summary>
    public Vector2I Square { get; private set; }

    /// <summary>The pointer aims, and not the facing.</summary>
    public bool Points => _points && !InputDevice.PadActive;

    /// <summary>Where the pointer is on the screen, as the last mouse event had it.</summary>
    public Vector2 Mouse { get; private set; }

    /// <summary>Where the pointer is on the floor, seen from above, while it aims.</summary>
    public Vector2 Pointer { get; private set; }

    /// <summary>The way from the leader to the aim, on the ground.</summary>
    public Vector2 Way { get; private set; } = Vector2.Down;

    public override void _Input(InputEvent e)
    {
        if (e is InputEventMouse mouse) Mouse = mouse.Position;
        // A drag with the middle or right button turns the camera.
        if (e is not InputEventMouseMotion move || (move.ButtonMask & (MouseButtonMask.Middle | MouseButtonMask.Right)) != 0) return;
        _travel += move.Relative.Length();
        if (_points || _travel >= PointerWake) UsePointer();
    }

    /// <summary>Aim at the pointer from now on.</summary>
    public void UsePointer() => (_points, _rest, _travel) = (true, 0f, 0f);

    /// <summary>The leader came to another map.</summary>
    public void Forget() => (_foot, _way) = (null, null);

    public void Tick(float delta, bool walks)
    {
        _travel = Mathf.Max(0f, _travel - PointerFade * delta);
        if (InputDevice.PadActive) _points = false;
        // A held button works where the pointer is.
        _rest = Input.IsMouseButtonPressed(MouseButton.Left) ? 0f : _rest + delta;
        if (walks && _rest > PointerSeconds) _points = false;
    }

    /// <summary>Work out the aim.</summary>
    /// <param name="corner">Where the squares are counted from, seen from above.</param>
    public void Look(PartyWalker leader, Vector2 corner)
    {
        var at = Flat(leader.GlobalPosition) - corner;
        if (_foot is not { } foot || !new Rect2(foot, Vector2.One).Grow(EdgeMetres).HasPoint(at)) _foot = foot = Floor(at);
        _way = WayOf(leader.Facing, _way);
        (Way, Square) = (leader.Facing, foot + StepOf(_way.Value));
        if (!Points || PointerOn(leader.GlobalPosition.Y) is not { } on) return;
        Pointer = on;
        var (over, to) = (Floor(on - corner), on - corner - at);
        if (to != Vector2.Zero) Way = to.Normalized();
        var by = (over - foot).Abs();
        Square = by.X <= 1 && by.Y <= 1 ? over : foot + StepOf(WayOf(to, null));
    }

    /// <summary>The way of the eight nearest to a direction. The last one stays until the direction is well past the middle to the next.</summary>
    private int WayOf(Vector2 direction, int? last)
    {
        float degrees = Mathf.RadToDeg(direction.Angle());
        if (last is { } way && Mathf.Abs(Mathf.Wrap(degrees - way * WayDegrees, -180f, 180f)) <= WayDegrees / 2f + TurnDegrees) return way;
        return Mathf.PosMod(Mathf.RoundToInt(degrees / WayDegrees), 8);
    }

    private static Vector2I StepOf(int way)
    {
        var to = Vector2.FromAngle(Mathf.DegToRad(way * WayDegrees));
        return new(Mathf.RoundToInt(to.X), Mathf.RoundToInt(to.Y));
    }

    private Vector2? PointerOn(float floor)
    {
        if (GetViewport().GetCamera3D() is not { } camera) return null;
        return new Plane(Vector3.Up, floor).IntersectsRay(camera.ProjectRayOrigin(Mouse), camera.ProjectRayNormal(Mouse)) is { } hit ? Flat(hit) : null;
    }

    private static Vector2I Floor(Vector2 at) => new(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Y));

    private static Vector2 Flat(Vector3 at) => new(at.X, at.Z);
}
