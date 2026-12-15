using System.Threading.Tasks;
using Godot;
using Ungilded.Terrain;
using Ungilded.UI;

namespace Ungilded.Dev;

/// <summary>The follow camera's pose, its follow point, its snaps and the sight line, plus the yaw
/// latch, the freeze and the placement after a jump.</summary>
public partial class PartyWalkSpike
{
    [Export] public float PoseDistance { get; set; } = 18f;
    [Export] public float PosePitch { get; set; } = 42f;
    [Export] public float PoseFov { get; set; } = 22f;
    [Export] public float AngleTolerance { get; set; } = 0.5f;
    [Export] public float DistanceTolerance { get; set; } = 0.05f;
    [Export] public float CameraTolerance { get; set; } = 0.5f;

    /// <summary>Seconds after a rotate press before the snap counts as landed.</summary>
    [Export] public float SnapSettleSeconds { get; set; } = 0.5f;

    /// <summary>Snap steps in a full turn, for the sight check.</summary>
    [Export] public int SnapsPerTurn { get; set; } = 4;

    /// <summary>Metres above the leader's feet the sight line starts.</summary>
    [Export] public float SightHeight { get; set; } = 0.6f;

    /// <summary>Mouse travel of the test drag, pixels.</summary>
    [Export] public Vector2 DragPixels { get; set; } = new(50f, 0f);

    /// <summary>World direction of the latch walk, its length, the frames walked before the snap, and
    /// the sideways drift allowed.</summary>
    [Export] public Vector3 LatchDirection { get; set; } = Vector3.Back;
    [Export] public float LatchSeconds { get; set; } = 0.8f;
    [Export] public int LatchLeadFrames { get; set; } = 5;
    [Export] public float LatchTolerance { get; set; } = 0.05f;

    /// <summary>Where the second screen places the leader, its facing, and how long the frozen party
    /// is pushed.</summary>
    [Export] public Vector2 PlaceAt { get; set; }
    [Export] public float FrozenSeconds { get; set; } = 0.5f;

    /// <summary>A leader spot and facing whose spot behind is not floor, and where the follower
    /// should land instead.</summary>
    [Export] public Vector2 BlockedPlaceAt { get; set; }
    [Export] public Vector2 BlockedPlaceFacing { get; set; } = Vector2.Down;
    [Export] public Vector2 BlockedPlaceExpected { get; set; }

    private void CheckPose(float yaw, string label)
    {
        var offset = _rig.Camera.Position;
        float distance = offset.Length();
        float pitch = Mathf.RadToDeg(Mathf.Asin(offset.Y / distance));
        float seen = Mathf.RadToDeg(Mathf.Atan2(offset.X, offset.Z));
        float yawError = Mathf.Abs(Mathf.AngleDifference(Mathf.DegToRad(seen), Mathf.DegToRad(yaw)));
        Check($"{label}: camera yaw {yaw} ({seen:0.0})", Mathf.RadToDeg(yawError) <= AngleTolerance);
        Check($"{label}: camera pitch {PosePitch} ({pitch:0.0})", Mathf.Abs(pitch - PosePitch) <= AngleTolerance);
        Check($"{label}: camera distance {PoseDistance} ({distance:0.00})", Mathf.Abs(distance - PoseDistance) <= DistanceTolerance);
        Check($"{label}: camera FOV {PoseFov} ({_rig.Camera.Fov:0.0})", Mathf.IsEqualApprox(_rig.Camera.Fov, PoseFov));
    }

    private void CheckFollowPoint()
    {
        var feet = _walker.GlobalPosition;
        var point = _rig.FollowPoint;
        var lead = new Vector2(point.X - feet.X, point.Z - feet.Z);
        Check($"follow point {_rig.FollowPivotHeight} m above the feet ({point.Y - feet.Y:0.00})",
            Mathf.Abs(point.Y - feet.Y - _rig.FollowPivotHeight) <= DistanceTolerance);
        Check($"follow point sits the eased lead from the feet ({lead.X:0.00}, {lead.Y:0.00})",
            lead.DistanceTo(_rig.Lead) <= DistanceTolerance);
        float lag = _rig.GlobalPosition.DistanceTo(point);
        Check($"camera pivot on its follow point ({lag:0.00} m)", lag <= CameraTolerance);
    }

    /// <summary>The leader is in sight at the current yaw and after each snap of a full turn.</summary>
    private async Task CheckSight(TerrainStage stage, string label)
    {
        for (int i = 0; i <= SnapsPerTurn; i++)
        {
            if (i > 0) await Rotate(InputNames.RotateRight);
            await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
            var blocker = FieldSight.FirstBlocker(stage, _walker.GlobalPosition + Vector3.Up * SightHeight, _rig.Camera.GlobalPosition);
            Check($"{label}: leader in sight at yaw {_rig.Yaw:0} (blocker {blocker?.ToString() ?? "none"})", blocker == null);
        }
    }

    /// <summary>A released drag leaves the yaw where the drag put it; the next rotate press lands on
    /// the screen's grid again.</summary>
    private async Task CheckDragRelease()
    {
        float before = _rig.Yaw;
        Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.Middle, Pressed = true });
        Input.ParseInputEvent(new InputEventMouseMotion { Relative = DragPixels });
        Input.ParseInputEvent(new InputEventMouseButton { ButtonIndex = MouseButton.Middle, Pressed = false });
        await WaitSeconds(SnapSettleSeconds);
        float dragged = _rig.Yaw;
        Check($"drag orbits the camera ({before:0.0} to {dragged:0.0})", !Mathf.IsEqualApprox(dragged, before));
        Check($"released drag does not snap (yaw {dragged:0.0})", !OnGrid(dragged));
        await Rotate(InputNames.RotateRight);
        Check($"rotate lands on the grid again (yaw {_rig.Yaw:0.0})", OnGrid(_rig.Yaw));
    }

    private bool OnGrid(float yaw) => OnGrid(yaw, StartYaw);

    private bool OnGrid(float yaw, float origin) =>
        Mathf.Abs(Mathf.PosMod(yaw - origin + AngleTolerance, _rig.SnapStepDegrees)) <= 2f * AngleTolerance;

    /// <summary>A rotate pressed mid-walk does not bend the walk; once the keys are up, the same
    /// input follows the new yaw.</summary>
    private async Task CheckLatch()
    {
        var input = PartyDrive.ToInput(_walker, LatchDirection.Normalized());
        _walker.DebugMove = input;
        for (int i = 0; i < LatchLeadFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        var start = _walker.GlobalPosition;
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = true });
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = false });
        int frames = Mathf.RoundToInt(LatchSeconds * Engine.PhysicsTicksPerSecond);
        for (int i = 0; i < frames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        var travel = _walker.GlobalPosition - start;
        var along = LatchDirection.Normalized();
        float drift = (travel - along * travel.Dot(along)).Length();
        Check($"walk keeps its line through a snap (drift {drift:0.000} m over {travel.Dot(along):0.00} m)",
            drift <= LatchTolerance && travel.Dot(along) > 0f);

        _walker.DebugMove = Vector2.Zero;
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        _walker.DebugMove = input;
        for (int i = 0; i < LatchLeadFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        _walker.DebugMove = Vector2.Zero;
        var facing = new Vector3(_walker.Facing.X, 0f, _walker.Facing.Y);
        Check($"a new press follows the new yaw (facing {_walker.Facing})", facing.Dot(along) < 0.5f);
        await Rotate(InputNames.RotateLeft);

        // A press that starts while a snap is in flight is not latched: it lands on the new yaw.
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = true });
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = false });
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Check("the snap is in flight when the press starts", _rig.Turning);
        _walker.DebugMove = input;
        await WaitSeconds(SnapSettleSeconds);
        var (forward, right) = _walker.InputAxes;
        var landed = (right * input.X - forward * input.Y).Normalized();
        facing = new Vector3(_walker.Facing.X, 0f, _walker.Facing.Y);
        Check($"a press during a snap follows the landed yaw (facing {_walker.Facing}, latched {_walker.InputLatched})",
            !_walker.InputLatched && facing.Dot(landed) > 0.99f);

        // A latch ends when the pressed keys change.
        _walker.DebugMove = Vector2.Zero;
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        _walker.DebugMove = input;
        for (int i = 0; i < LatchLeadFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = true });
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = false });
        for (int i = 0; i < LatchLeadFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Check("a snap mid-press latches the input", _walker.InputLatched);
        // One more key, as GetVector would report it: the pair normalised.
        _walker.DebugMove = (input + (input.X == 0f ? new Vector2(1f, 0f) : new Vector2(0f, 1f))).Normalized();
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Check("a change of keys ends the latch", !_walker.InputLatched);
        _walker.DebugMove = Vector2.Zero;
        await WaitSeconds(SnapSettleSeconds);

        // A room turn that replaces a snap in flight still latches a press made during the snap.
        float grid = _rig.Yaw;
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = true });
        Input.ParseInputEvent(new InputEventAction { Action = InputNames.RotateRight, Pressed = false });
        await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        _walker.DebugMove = input;
        for (int i = 0; i < LatchLeadFrames; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Check("the press during the snap is not latched before the turn", _rig.Turning && !_walker.InputLatched);
        _rig.TurnTo(grid + 2f * _rig.SnapStepDegrees);
        for (int i = 0; i < 2; i++) await ToSignal(GetTree(), SceneTree.SignalName.PhysicsFrame);
        Check("a turn that replaces the snap latches the held press", _walker.InputLatched);
        _walker.DebugMove = Vector2.Zero;
        await WaitSeconds((float)_rig.TurnSeconds + SnapSettleSeconds);
        for (int i = 0; i < 4; i++) await Rotate(InputNames.RotateLeft);
        // A straight walk to finish, so the follower trails behind the leader's facing again.
        await PartyDrive.Walk(this, _walker, LatchDirection, LatchSeconds);
    }

    /// <summary>A frozen party ignores input; the follower is then placed <see cref="Follower.Gap"/>
    /// behind the leader and the camera snaps onto it.</summary>
    private async Task CheckPlacement()
    {
        _walker.Frozen = true;
        _follower.Frozen = true;
        _walker.Teleport(new Vector3(BlockedPlaceAt.X, 0f, BlockedPlaceAt.Y));
        _follower.PlaceBehind(_walker.GlobalPosition, BlockedPlaceFacing);
        CheckPlaced($"blocked behind: follower moves to the side {BlockedPlaceExpected}", BlockedPlaceExpected);

        _walker.Teleport(new Vector3(PlaceAt.X, 0f, PlaceAt.Y));
        _follower.PlaceBehind(_walker);
        var behind = new Vector2(_walker.GlobalPosition.X, _walker.GlobalPosition.Z) - _walker.Facing.Normalized() * _follower.Gap;
        CheckPlaced($"follower placed {_follower.Gap} m behind the leader's facing {_walker.Facing}", behind);
        Check("placed follower faces the leader's way", _follower.Facing.IsEqualApprox(_walker.Facing.Normalized()));

        var held = (_walker.GlobalPosition, _follower.GlobalPosition);
        _walker.DebugMove = PartyDrive.ToInput(_walker, Vector3.Right);
        await WaitSeconds(FrozenSeconds);
        _walker.DebugMove = Vector2.Zero;
        Check("frozen party does not move", (_walker.GlobalPosition, _follower.GlobalPosition) == held && !_walker.IsMoving);

        _rig.SnapToFollowTarget();
        float lag = _rig.GlobalPosition.DistanceTo(_rig.FollowPoint);
        Check($"camera snaps onto the leader ({lag:0.000} m)", lag <= DistanceTolerance);
        _walker.Frozen = false;
        _follower.Frozen = false;
    }

    private void CheckPlaced(string label, Vector2 expected)
    {
        var placed = _follower.GlobalPosition;
        float off = new Vector2(placed.X, placed.Z).DistanceTo(expected);
        Check($"{label} ({off:0.000} m off)", off <= DistanceTolerance);
        Check($"placed follower stands on the floor (y {placed.Y:0.00})",
            Mathf.IsEqualApprox(placed.Y, _follower.Ground!.HeightAt(placed)));
    }

    private async Task Rotate(StringName action)
    {
        Input.ParseInputEvent(new InputEventAction { Action = action, Pressed = true });
        Input.ParseInputEvent(new InputEventAction { Action = action, Pressed = false });
        await WaitSeconds(SnapSettleSeconds);
    }
}
