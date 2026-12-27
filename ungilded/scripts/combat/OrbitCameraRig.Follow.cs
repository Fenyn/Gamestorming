using Godot;
using Ungilded.Settings;

namespace Ungilded.Combat;

/// <summary>
/// Follow mode for field screens. The pivot eases each frame onto a point
/// <see cref="FollowPivotHeight"/> above the target's feet and up to <see cref="FollowLead"/> ahead
/// along its facing, scaled by its pace (<see cref="IFollowFacing"/>), so the view leads the walk.
/// <see cref="TurnTo(float)"/> eases the yaw for a room change. The field pose (pitch,
/// distance, field of view) replaces the combat pose; drag orbit still works and yaw snaps come
/// only from the rotate actions, never from releasing a drag. The zoom reads and writes the
/// <see cref="FollowSlot"/> slot. The key pan and the board clamp are off, since the
/// walk actions share those keys. <see cref="Unfollow"/> puts back everything follow mode changed.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>Seconds for the pivot to close half its distance to the follow point.</summary>
    [Export] public float FollowHalfLifeSeconds { get; set; } = 0.15f;

    /// <summary>Zoom distance, metres, while following when the player has not zoomed in exploration.</summary>
    [Export] public float FollowDistance { get; set; } = 18f;

    /// <summary>Which remembered zoom the camera uses while following.</summary>
    [Export] public CameraZoomSlot FollowSlot { get; set; } = CameraZoomSlot.Exploration;

    [Export] public float FollowPitchDegrees { get; set; } = 42f;

    [Export] public float FollowFov { get; set; } = 22f;

    /// <summary>Metres above the target's feet the pivot sits.</summary>
    [Export] public float FollowPivotHeight { get; set; } = 0.6f;

    /// <summary>Metres ahead of the target, along its facing, the pivot sits at full pace. The lead
    /// shrinks with the pace and is 0 at rest, so turning round on the spot does not swing the view.</summary>
    [Export] public float FollowLead { get; set; } = 1f;

    /// <summary>Seconds for the lead to close half its distance to its pace-scaled target.</summary>
    [Export] public float FollowLeadHalfLifeSeconds { get; set; } = 0.4f;

    /// <summary>Seconds a <see cref="TurnTo(float)"/> takes.</summary>
    [Export] public double TurnSeconds { get; set; } = 0.5;

    private Node3D? _followTarget;
    private FollowRestore _restore;
    private Vector2 _lead;

    /// <summary>The combat pose and settings follow mode replaced.</summary>
    private readonly record struct FollowRestore(CameraZoomSlot Slot, float Distance, float Yaw, float Pitch,
        float Fov, bool SnapOnRelease, float SnapOrigin);

    public bool Following => _followTarget != null;

    /// <summary>Orbit yaw and pitch, degrees.</summary>
    public float Yaw => _yaw;
    public float Pitch => _pitch;

    /// <summary>The point the pivot eases toward: above the target's feet plus the eased lead. The
    /// pivot itself when not following.</summary>
    public Vector3 FollowPoint => _followTarget == null
        ? GlobalPosition
        : _room is { } room ? RoomPivot(room, _followTarget.GlobalPosition)
        : _followTarget.GlobalPosition + Vector3.Up * FollowPivotHeight + new Vector3(_lead.X, 0f, _lead.Y);

    /// <summary>The eased lead on the ground plane (x along world X, y along world Z).</summary>
    public Vector2 Lead => _lead;

    /// <summary>The lead the eased one moves toward: the facing times <see cref="FollowLead"/> times the pace.</summary>
    private Vector2 LeadTarget =>
        !DialogueFramed && _room == null && _followTarget is IFollowFacing { Facing: var facing, Pace: var pace } && facing != Vector2.Zero
            ? facing.Normalized() * FollowLead * pace
            : Vector2.Zero;

    /// <summary>Turn to <see cref="TurnSeconds"/>-eased <paramref name="yawDegrees"/>.</summary>
    public void TurnTo(float yawDegrees) => TurnTo(yawDegrees, TurnSeconds);

    /// <summary>Ease the yaw to <paramref name="yawDegrees"/> the short way round over
    /// <paramref name="seconds"/>, leaving pitch, distance and field of view alone. A turn or snap in
    /// flight is dropped. Later snaps land on the new yaw plus whole steps.</summary>
    public void TurnTo(float yawDegrees, double seconds)
    {
        _snapTween?.Kill();
        _snapTween = null;
        InitialYawDegrees = yawDegrees;
        float target = _yaw + Mathf.RadToDeg(Mathf.AngleDifference(Mathf.DegToRad(_yaw), Mathf.DegToRad(yawDegrees)));
        _snapTarget = target;
        if (seconds <= 0)
        {
            _yaw = target;
            UpdateCameraPose();
            return;
        }
        TurnSerial++;
        _snapTween = CreateTween();
        _snapTween.TweenMethod(Callable.From<float>(yaw => { _yaw = yaw; UpdateCameraPose(); }),
            _yaw, target, seconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    /// <summary>Follow <paramref name="target"/> from the current yaw.</summary>
    public void Follow(Node3D target) => Follow(target, _yaw);

    /// <summary>Turn to <paramref name="startYawDegrees"/>, put the pivot on <paramref name="target"/>
    /// and keep it there as it moves.</summary>
    public void Follow(Node3D target, float startYawDegrees)
    {
        CompleteSnap();
        RestorePlanningView(true);
        KillFocus();
        if (_followTarget == null)
            _restore = new FollowRestore(ZoomSlot, _distance, _yaw, _pitch, _camera.Fov, SnapOnRelease, InitialYawDegrees);
        _followTarget = target;
        _room = null;
        _roomBox = null;
        _userPanned = false;
        ZoomSlot = FollowSlot;
        SnapOnRelease = false;
        // Snaps land on the start yaw plus whole steps, so a field screen keeps its authored grid.
        InitialYawDegrees = startYawDegrees;
        _distance = ViewPreferences.TryGetCameraDistance(ZoomSlot, out float stored)
            ? Mathf.Clamp(stored, ZoomMin, ZoomMax)
            : Mathf.Clamp(FollowDistance, ZoomMin, ZoomMax);
        _camera.Fov = FollowFov;
        _yaw = startYawDegrees;
        _pitch = Mathf.Clamp(FollowPitchDegrees, PitchMinDegrees, PitchMaxDegrees);
        SnapToFollowTarget();
    }

    /// <summary>Put the pivot on the follow point at once, as after a teleport.</summary>
    public void SnapToFollowTarget()
    {
        if (_followTarget == null) return;
        _lead = LeadTarget;
        _wayBackLeft = 0;
        GlobalPosition = FollowPoint;
        UpdateCameraPose();
    }

    /// <summary>Stop following and put back the combat pose and settings from before <see cref="Follow"/>.</summary>
    public void Unfollow()
    {
        if (_followTarget == null) return;
        _followTarget = null;
        _room = null;
        CompleteSnap();
        DropDialogue();
        ZoomSlot = _restore.Slot;
        _distance = _restore.Distance;
        _yaw = _restore.Yaw;
        _pitch = _restore.Pitch;
        _camera.Fov = _restore.Fov;
        SnapOnRelease = _restore.SnapOnRelease;
        InitialYawDegrees = _restore.SnapOrigin;
        UpdateCameraPose();
    }

    /// <summary>Ease the pivot toward the follow point. False when not following, so the caller
    /// runs its combat pan instead.</summary>
    private bool FollowStep(double delta)
    {
        if (_followTarget == null) return false;
        if (!IsInstanceValid(_followTarget))
        {
            Unfollow();
            return false;
        }
        _lead = _lead.Lerp(LeadTarget, Ease(delta, FollowLeadHalfLifeSeconds));
        if (WayBackStep(delta)) return true;
        GlobalPosition = GlobalPosition.Lerp(FollowPoint, Ease(delta, PivotHalfLife));
        if (HoldsRoom) UpdateCameraPose();
        return true;
    }

    /// <summary>Exponential smoothing weight for one frame at <paramref name="halfLife"/> seconds.</summary>
    private static float Ease(double delta, float halfLife) => 1f - Mathf.Pow(2f, -(float)delta / halfLife);
}
