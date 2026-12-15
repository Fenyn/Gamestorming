using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// A flight that lands on the follow pose. <see cref="PoseFlyby"/> takes the camera off its follow
/// target and holds it on the first leg's pose. <see cref="PlayFlyby"/> flies the legs, then down onto
/// the follow pose the rig had when posed, at the target's position as the flight starts, on one
/// <see cref="CameraFlight"/> that starts and ends at rest. <see cref="SettleFlyby"/> replaces the rest
/// of the flight with a short one from the current pose and speed. While flying the rig takes no
/// orbit, zoom or rotate input and does not follow; once it lands it follows again. The field of view
/// stays the one the rig had.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>Shortest leg, seconds, so two keys never share a time.</summary>
    private const double MinLegSeconds = 0.05;

    private IReadOnlyList<(CameraPose Pose, double Seconds)>? _legs;
    private double _legHold, _legLand;
    private CameraPose _flightEnd;
    private CameraFlight? _flight;
    private double _flightHold, _flightClock;
    private TaskCompletionSource? _landed, _nearLanding;
    private double _nearSeconds;

    /// <summary>True from <see cref="PoseFlyby"/> until the camera lands.</summary>
    public bool Flying => _legs != null;

    /// <summary>The pose the flight lands on.</summary>
    public CameraPose FlybyEnd => _flightEnd;

    /// <summary>The orbit pose now.</summary>
    public CameraPose Pose => new(GlobalPosition, _yaw, _pitch, _distance);

    /// <summary>Seconds from the start of the flight in the air (its hold included) to the landing.
    /// Zero while posed.</summary>
    public double FlybySeconds => _flight == null ? 0 : _flightHold + _flight.Length;

    /// <summary>Seconds since the flight in the air started. Setting it moves the camera there at once,
    /// for captures; the clock runs on from there.</summary>
    public double FlybyClock
    {
        get => _flightClock;
        set
        {
            if (_flight == null) return;
            _flightClock = value;
            ApplyFlight();
        }
    }

    /// <summary>Hold the camera on the first of <paramref name="legs"/> until <see cref="PlayFlyby"/>.
    /// Each leg's seconds run from the leg before; the first leg's are not used. The flight waits
    /// <paramref name="holdSeconds"/> before it moves, and takes <paramref name="landSeconds"/> from the
    /// last leg to the follow pose the rig has now.</summary>
    public void PoseFlyby(IReadOnlyList<(CameraPose Pose, double Seconds)> legs, double holdSeconds, double landSeconds)
    {
        if (legs.Count == 0) return;
        CompleteSnap();
        KillFocus();
        DropDialogue();
        _middleDragging = false;
        _rightHeld = false;
        if (!Flying) _flightEnd = new CameraPose(FollowPoint, _yaw, _pitch, _distance);
        _legs = legs;
        _legHold = holdSeconds;
        _legLand = landSeconds;
        _flight = null;
        _flightClock = 0;
        SetPose(legs[0].Pose);
    }

    /// <summary>Fly the posed legs and land. Completes as the camera lands.</summary>
    public Task PlayFlyby()
    {
        if (_legs == null) return Task.CompletedTask;
        if (_flight != null) return _landed!.Task;
        if (Following) _flightEnd = _flightEnd with { Pivot = FollowPoint };
        var keys = new List<(CameraPose, double)>();
        double at = 0;
        for (int i = 0; i < _legs.Count; i++)
        {
            if (i > 0) at += Math.Max(_legs[i].Seconds, MinLegSeconds);
            keys.Add((_legs[i].Pose, at));
        }
        keys.Add((_flightEnd, at + Math.Max(_legLand, MinLegSeconds)));
        _landed = new TaskCompletionSource();
        Launch(new CameraFlight(keys), _legHold);
        return _landed.Task;
    }

    /// <summary>Cut the flight short: from the current pose and speed down to the landing in
    /// <paramref name="seconds"/>. A posed flight starts first.</summary>
    public void SettleFlyby(double seconds)
    {
        if (_legs == null) return;
        if (_flight == null) PlayFlyby();
        double t = _flightClock - _flightHold;
        var rate = t > 0 ? _flight!.RateAt(t) : default(CameraPose?);
        if (Following) _flightEnd = _flightEnd with { Pivot = FollowPoint };
        Launch(new CameraFlight(new[] { (Pose, 0.0), (_flightEnd, Math.Max(seconds, MinLegSeconds)) }, rate), 0);
    }

    /// <summary>Land at once.</summary>
    public void LandFlyby()
    {
        if (_legs != null) Land();
    }

    /// <summary>Completes once the flight in the air has <paramref name="seconds"/> or less to go, or
    /// has landed. One waiter at a time; a new call releases the one before.</summary>
    public Task FlybyNear(double seconds)
    {
        _nearLanding?.TrySetResult();
        _nearLanding = null;
        if (_legs == null) return Task.CompletedTask;
        _nearLanding = new TaskCompletionSource();
        _nearSeconds = seconds;
        ApplyFlight();
        return _nearLanding?.Task ?? Task.CompletedTask;
    }

    /// <summary>Advance the flight. False when not flying, so the caller follows or pans instead.</summary>
    private bool FlyStep(double delta)
    {
        if (_legs == null) return false;
        if (_flight == null) return true;
        _flightClock += delta;
        ApplyFlight();
        return true;
    }

    private void Launch(CameraFlight flight, double hold)
    {
        _flight = flight;
        _flightHold = hold;
        _flightClock = 0;
        ApplyFlight();
    }

    private void ApplyFlight()
    {
        if (_flight == null) return;
        if (_flightClock >= FlybySeconds)
        {
            Land();
            return;
        }
        SetPose(_flight.At(_flightClock - _flightHold));
        if (_nearLanding != null && FlybySeconds - _flightClock <= _nearSeconds) Release(ref _nearLanding);
    }

    private void Land()
    {
        _legs = null;
        _flight = null;
        _yaw = _flightEnd.Yaw;
        _pitch = _flightEnd.Pitch;
        _distance = _flightEnd.Distance;
        if (Following) SnapToFollowTarget();
        else
        {
            GlobalPosition = _flightEnd.Pivot;
            UpdateCameraPose();
        }
        Release(ref _nearLanding);
        Release(ref _landed);
    }

    private void SetPose(CameraPose pose)
    {
        GlobalPosition = pose.Pivot;
        _yaw = pose.Yaw;
        _pitch = pose.Pitch;
        _distance = pose.Distance;
        UpdateCameraPose();
    }

    private static void Release(ref TaskCompletionSource? waiter)
    {
        var done = waiter;
        waiter = null;
        done?.TrySetResult();
    }
}
