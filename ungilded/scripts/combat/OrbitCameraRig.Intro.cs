using System.Collections.Generic;
using System.Threading;
using System.Threading.Tasks;
using Ungilded.UI;
using Godot;

namespace Ungilded.Combat;

/// <summary>The fight an intro shows: the pack's centre and the feet of every unit on the board.</summary>
public readonly record struct IntroSubjects(Vector3 Pack, IReadOnlyList<Vector3> Units);

/// <summary>The encounter intro: from an opening view the camera closes in on the pack, orbits its
/// centre at <see cref="IntroOrbitDistanceShare"/> of the tactical distance while the title holds,
/// then pulls back to an end pose at the tactical yaw and pitch that frames every unit. Without
/// subjects the orbit centres on the pivot and the intro ends on the tactical pose. Orbit input is
/// ignored while it plays. A host that shows the board before the intro plays parks the camera on
/// the opening pose first (<see cref="ParkIntro"/>) and plays it later (<see cref="PlayParkedIntro"/>).</summary>
public partial class OrbitCameraRig
{
    private Tween? _introTween;
    private ParkedIntro? _parked;

    private sealed record ParkedIntro(Transform3D Start, IntroPath Path, float Fov);

    /// <summary>The orbit around the pack and the pose the intro ends on, with the orbit state to
    /// leave behind it.</summary>
    private sealed record IntroPath(Vector3 Centre, float Distance, float Pitch, float YawFrom, float YawTo,
        Transform3D End, Vector3 EndPivot, float EndDistance, float TacticalDistance);

    /// <summary>Seconds the zoom takes back to the tactical distance after an intro whose end pose
    /// had to back off to fit every unit (a large board).</summary>
    [Export] public double IntroZoomBackSeconds { get; set; } = 0.6;

    /// <summary>The zoom distance before the last intro, which the camera returns to after it.</summary>
    public float IntroTacticalDistance { get; private set; }

    public bool IntroPlaying => _introTween != null || _parked != null;

    /// <summary>True while the camera holds the opening pose of an intro that has not played yet.</summary>
    public bool IntroParked => _parked != null;

    /// <summary>Seconds from the opening view to the orbit, of the orbit (the title's hold), and from
    /// the orbit to the end pose.</summary>
    [Export] public double IntroRevealSeconds { get; set; } = 0.35;
    [Export] public double IntroHoldSeconds { get; set; } = 0.9;
    [Export] public double IntroSettleSeconds { get; set; } = 0.65;

    /// <summary>The orbit's distance from the pack's centre over the tactical distance.</summary>
    [Export(PropertyHint.Range, "0.2,2,0.05")] public float IntroOrbitDistanceShare { get; set; } = 0.7f;

    /// <summary>The orbit's yaw at its start and end and its pitch, degrees from the tactical pose.</summary>
    [Export] public float IntroOrbitYawFromDegrees { get; set; } = -30f;
    [Export] public float IntroOrbitYawToDegrees { get; set; } = -8f;
    [Export] public float IntroOrbitPitchDegrees { get; set; } = -8f;

    /// <summary>Metres above the pack's feet the orbit looks at.</summary>
    [Export] public float IntroOrbitHeight { get; set; } = 0.4f;

    /// <summary>Share of the viewport's width and height kept clear on each side of the units at the end pose.</summary>
    [Export(PropertyHint.Range, "0,0.45,0.01")] public float IntroFrameMargin { get; set; } = 0.12f;

    /// <summary>Metres above a unit's feet counted as its head when the end pose frames it.</summary>
    [Export] public float IntroUnitHeight { get; set; } = 1f;

    /// <summary>A parked intro's opening pose: yaw and pitch, degrees from the tactical pose, and its
    /// distance from the orbit's centre over the tactical distance.</summary>
    [Export] public float IntroStartYawDegrees { get; set; } = -40f;
    [Export] public float IntroStartPitchDegrees { get; set; } = -12f;
    [Export] public float IntroStartDistanceScale { get; set; } = 1.3f;

    /// <summary>The intro's last pose: the camera's transform once it lands.</summary>
    public Transform3D? IntroEnd => _parked?.Path.End;

    /// <summary>Stop the intro. A parked camera goes to the pose the intro ends on.</summary>
    public void CancelIntro()
    {
        _introTween?.Kill();
        _introTween = null;
        if (_parked is not { } parked) return;
        _parked = null;
        Land(parked.Path, parked.Fov);
    }

    /// <summary>Run the intro to its end now: the camera lands on the end pose, takes input at
    /// once, and <see cref="PlayIntro"/> returns. The step covers the whole intro twice over, so
    /// rounding cannot leave the last tweener short.</summary>
    public void SkipIntro()
    {
        if (_introTween?.IsValid() != true) return;
        _introTween.CustomStep(2 * (IntroRevealSeconds + IntroHoldSeconds + IntroSettleSeconds));
        _introTween = null;
    }

    /// <summary>Blend from the outgoing view to the orbit around <paramref name="subjects"/>' pack,
    /// then to the end pose.</summary>
    public Task PlayIntro(Transform3D from, float fromFov, CancellationToken token, IntroSubjects? subjects = null)
    {
        token.ThrowIfCancellationRequested();
        CancelIntro();
        SettleForIntro();
        return RunIntro(from, fromFov, PathFor(subjects), _camera.Fov, token);
    }

    /// <summary>Hold the camera on the intro's opening pose. Orbit, pan and follow wait until it has played.</summary>
    public void ParkIntro(IntroSubjects? subjects = null)
    {
        CancelIntro();
        SettleForIntro();
        var path = PathFor(subjects);
        var start = PoseAround(path.Centre, _yaw + IntroStartYawDegrees,
            Mathf.Max(PitchMinDegrees, _pitch + IntroStartPitchDegrees), ViewDistance * IntroStartDistanceScale);
        _parked = new ParkedIntro(start, path, _camera.Fov);
        _camera.GlobalTransform = start;
    }

    /// <summary>Play the parked intro from its opening pose to the end pose. Returns at once when
    /// nothing is parked.</summary>
    public Task PlayParkedIntro(CancellationToken token)
    {
        token.ThrowIfCancellationRequested();
        if (_parked is not { } parked) return Task.CompletedTask;
        _parked = null;
        return RunIntro(parked.Start, parked.Fov, parked.Path, parked.Fov, token);
    }

    /// <summary>Camera input while the intro waits parked drops it: the camera goes to the end pose
    /// and takes the input as usual. A playing intro keeps ignoring it.</summary>
    private void UnparkOnInput(InputEvent @event)
    {
        if (_parked == null || _introTween != null) return;
        bool camera = @event is InputEventMouseButton
            {
                Pressed: true,
                ButtonIndex: MouseButton.Middle or MouseButton.Right or MouseButton.WheelUp or MouseButton.WheelDown,
            }
            || @event.IsActionPressed(InputNames.RotateLeft) || @event.IsActionPressed(InputNames.RotateRight);
        if (camera) CancelIntro();
    }

    /// <summary>Land any snap or glide in flight and drop a held drag, so the intro starts from a still view.</summary>
    private void SettleForIntro()
    {
        CompleteSnap();
        if (_focusTween?.IsValid() == true) _focusTween.CustomStep(2 * FocusSeconds);
        KillFocus();
        _middleDragging = false;
        _rightHeld = false;
    }

    /// <summary>The orbit and end pose for <paramref name="subjects"/> from the current orbit.</summary>
    private IntroPath PathFor(IntroSubjects? subjects)
    {
        float distance = ViewDistance;
        var centre = subjects is { } s ? s.Pack + Vector3.Up * IntroOrbitHeight : GlobalPosition;
        var endPivot = GlobalPosition;
        float endDistance = _distance;
        if (subjects is { Units.Count: > 0 } framed)
        {
            endPivot = Middle(framed.Units) + Vector3.Up * (IntroUnitHeight * 0.5f);
            endDistance = Mathf.Min(Mathf.Max(_distance, FrameDistance(framed.Units, endPivot)), ZoomMax);
        }
        var end = PoseAround(endPivot, _yaw, _pitch, endDistance * _dolly);
        IntroTacticalDistance = _distance;
        return new IntroPath(centre, distance * IntroOrbitDistanceShare,
            Mathf.Max(PitchMinDegrees, _pitch + IntroOrbitPitchDegrees),
            _yaw + IntroOrbitYawFromDegrees, _yaw + IntroOrbitYawToDegrees, end, endPivot, endDistance, _distance);
    }

    /// <summary>The middle of the units' extent on the ground.</summary>
    private static Vector3 Middle(IReadOnlyList<Vector3> units)
    {
        var low = units[0];
        var high = units[0];
        foreach (var unit in units)
        {
            low = low.Min(unit);
            high = high.Max(unit);
        }
        return (low + high) / 2f;
    }

    /// <summary>The zoom distance at the tactical yaw and pitch that keeps every unit, feet and head,
    /// <see cref="IntroFrameMargin"/> inside the viewport, looking at <paramref name="pivot"/>.</summary>
    private float FrameDistance(IReadOnlyList<Vector3> units, Vector3 pivot)
    {
        var held = _camera.GlobalTransform;
        var view = GetViewport().GetVisibleRect();
        var clear = view.Grow(-Mathf.Min(view.Size.X, view.Size.Y) * IntroFrameMargin);
        float distance = _distance;
        for (int pass = 0; pass < 3; pass++)
        {
            _camera.GlobalTransform = PoseAround(pivot, _yaw, _pitch, distance * _dolly);
            float k = 0f;
            foreach (var unit in units)
                foreach (var point in new[] { unit, unit + Vector3.Up * IntroUnitHeight })
                {
                    if (_camera.IsPositionBehind(point)) continue;
                    var off = _camera.UnprojectPosition(point) - clear.GetCenter();
                    k = Mathf.Max(k, Mathf.Max(Mathf.Abs(off.X) / (clear.Size.X / 2f), Mathf.Abs(off.Y) / (clear.Size.Y / 2f)));
                }
            if (k <= 1f) break;
            distance *= k;
        }
        _camera.GlobalTransform = held;
        return distance;
    }

    /// <summary>The camera's transform at <paramref name="yaw"/> and <paramref name="pitch"/> degrees,
    /// <paramref name="distance"/> metres from <paramref name="pivot"/>, looking at it.</summary>
    private static Transform3D PoseAround(Vector3 pivot, float yaw, float pitch, float distance)
    {
        float pitchRad = Mathf.DegToRad(pitch), yawRad = Mathf.DegToRad(yaw);
        float horizontal = distance * Mathf.Cos(pitchRad);
        var origin = pivot + new Vector3(horizontal * Mathf.Sin(yawRad), distance * Mathf.Sin(pitchRad), horizontal * Mathf.Cos(yawRad));
        return new Transform3D(Basis.Identity, origin).LookingAt(pivot, Vector3.Up);
    }

    private Transform3D OrbitAt(IntroPath path, float t)
        => PoseAround(path.Centre, Mathf.Lerp(path.YawFrom, path.YawTo, t), path.Pitch, path.Distance);

    /// <summary>Leave the orbit on the end pose: the pivot and zoom the intro framed, the tactical yaw
    /// and pitch. An end pose that backed off past the tactical distance zooms back to it over
    /// <see cref="IntroZoomBackSeconds"/>, so a large board does not stay zoomed out.</summary>
    private void Land(IntroPath path, float fov)
    {
        GlobalPosition = path.EndPivot;
        _distance = path.EndDistance;
        _camera.Fov = fov;
        UpdateCameraPose();
        if (path.EndDistance <= path.TacticalDistance) return;
        _distanceTween?.Kill();
        if (IntroZoomBackSeconds <= 0)
        {
            SetDistance(path.TacticalDistance);
            return;
        }
        _distanceTween = CreateTween();
        _distanceTween.TweenMethod(Callable.From<float>(SetDistance), _distance, path.TacticalDistance, IntroZoomBackSeconds)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    private async Task RunIntro(Transform3D from, float fromFov, IntroPath path, float tacticalFov, CancellationToken token)
    {
        _camera.GlobalTransform = from;
        _camera.Fov = fromFov;
        var orbitEnd = OrbitAt(path, 1f);
        var done = new TaskCompletionSource();
        var tween = CreateTween();
        _introTween = tween;
        // The orbit runs from the first frame and slows to a stop as the title's hold ends; the
        // opening view blends into it over the reveal, so the two never meet at a corner.
        double lead = IntroRevealSeconds + IntroHoldSeconds;
        float revealShare = lead > 0 ? (float)(IntroRevealSeconds / lead) : 0f;
        tween.TweenMethod(Callable.From<float>(u =>
        {
            float blend = revealShare > 0f ? Mathf.SmoothStep(0f, revealShare, u) : 1f;
            _camera.GlobalTransform = from.InterpolateWith(OrbitAt(path, Mathf.Sin(u * Mathf.Pi / 2f)), blend);
            _camera.Fov = Mathf.Lerp(fromFov, tacticalFov, blend);
        }), 0f, 1f, lead);
        tween.TweenMethod(Callable.From<float>(t => _camera.GlobalTransform = orbitEnd.InterpolateWith(path.End, t)),
            0f, 1f, IntroSettleSeconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
        tween.TweenCallback(Callable.From(() => done.TrySetResult()));
        try { await done.Task.WaitAsync(token); }
        finally
        {
            // A skip has already dropped the tween; a newer intro owns the camera.
            if (_introTween == null || ReferenceEquals(_introTween, tween))
            {
                _introTween?.Kill();
                _introTween = null;
                Land(path, tacticalFov);
            }
        }
    }
}
