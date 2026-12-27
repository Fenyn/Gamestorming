using System.Collections.Generic;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// The view of a talk the player starts on the field. The camera keeps the player's turn, height and distance, and the picture
/// only shifts as far as it must for those who talk to stand clear of the text box. A story talk
/// (<see cref="FrameTalkClose"/>) closes in on the point between them instead, never farther off than before; in a held room it
/// leaves the room's middle for them. The way there and back is slow at both ends. A talk that starts during the way back
/// returns to the view from before the first one.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>The lowest place on screen for the feet of those who talk, in viewport heights below the centre, while <see cref="TextTop"/> is not known.</summary>
    [Export] public float TalkFeetAt { get; set; } = 0.165f;

    /// <summary>Viewport heights kept free between their feet and the text box.</summary>
    [Export] public float TalkFeetGap { get; set; } = 0.027f;

    /// <summary>The top edge of the talk's text box, in viewport heights from the top. Null until a talk sets it, and again after it.</summary>
    public float? TextTop { get; set; }

    /// <summary>Viewport heights kept free of them at the top and the sides.</summary>
    [Export] public float TalkEdge { get; set; } = 0.05f;

    /// <summary>Metres from their feet to the top of their heads.</summary>
    [Export] public float TalkHeadHeight { get; set; } = 1.8f;

    /// <summary>Metres to those who talk in a close view. A camera already closer stays where it is.</summary>
    [Export] public float TalkDistance { get; set; } = 13f;

    /// <summary>The same in a held room.</summary>
    [Export] public float RoomTalkDistance { get; set; } = 7.5f;

    /// <summary>The share of the picture's width that those who talk may take in a close view, and the metres added at their sides.</summary>
    [Export] public float TalkWidthShare { get; set; } = 0.6f;
    [Export] public float TalkSideMetres { get; set; } = 1.6f;

    /// <summary>Metres above the floor of the point the camera looks at.</summary>
    [Export] public float TalkPivotHeight { get; set; } = 0.75f;

    /// <summary>Where that point is on screen, in viewport heights from the centre (x right, y down): the middle of what the text box leaves free.</summary>
    [Export] public Vector2 RoomTalkComposeShift { get; set; } = new(0f, -0.02f);

    [Export] public Vector2 TalkComposeShift { get; set; } = new(0f, -0.12f);

    /// <summary>The same for a quiet stretch without the text box.</summary>
    [Export] public Vector2 QuietComposeShift { get; set; } = new(0f, 0.045f);

    [Export] public double TalkBlendSeconds { get; set; } = 0.9;

    /// <summary>Seconds the camera takes to come up with a point that moves.</summary>
    [Export] public float TalkSmoothSeconds { get; set; } = 0.4f;

    private IReadOnlyList<Vector3>? _talkFeet;
    private Vector2 _talkShift, _talkShiftVelocity;
    private Vector3? _talkPoint;
    private float? _composedFor;
    private float _closeDistance;
    private Vector3 _talkVelocity;
    private double _talkBlend;
    private Vector3 _wayBack;
    private double _wayBackLeft;

    /// <summary>True while the view is on a talk, from its first line until the player has the camera back.</summary>
    public bool TalkFramed => _talkPoint != null || _talkFeet != null;

    /// <summary>Keep those who talk clear of the text box. Call it again as they move.</summary>
    /// <param name="feet">Where each of them stands.</param>
    public void FrameTalk(IReadOnlyList<Vector3> feet)
    {
        if (_talkPoint != null || !Following) return;
        if (_talkFeet == null)
        {
            if (DialogueFramed) return;
            TakeDialogue();
            _composeTween?.Kill();
            _composeTween = null;
            (_talkShift, _talkShiftVelocity) = (_compositionBeforeDialogue, Vector2.Zero);
        }
        _talkFeet = feet;
    }

    /// <summary>Look at <paramref name="floorPoint"/> between those who talk. Call it again as they move.</summary>
    /// <param name="spread">Metres between the two farthest of them.</param>
    public void FrameTalkClose(Vector3 floorPoint, float spread)
    {
        var point = floorPoint + Vector3.Up * TalkPivotHeight;
        if (_talkPoint != null)
        {
            _talkPoint = point;
            if (TextTop != null && _composedFor == null) ComposeTalk();
            return;
        }
        if (DialogueFramed && _talkFeet == null || !Following) return;
        if (!DialogueFramed) TakeDialogue();
        _talkFeet = null;
        float near = HoldsRoom ? RoomTalkDistance / RoomFit() : TalkDistance;
        _closeDistance = Mathf.Min(_distanceBeforeDialogue, Mathf.Max(near, DistanceFor(spread) / RoomFit()));
        BlendDistance(_closeDistance, TalkBlendSeconds);
        ComposeTalk();
        _talkPoint = point;
        _talkBlend = TalkBlendSeconds;
        _talkVelocity = Vector3.Zero;
        _wayBackLeft = 0;
    }

    /// <summary>Metres from which a group <paramref name="spread"/> metres apart fits between the top edge and the text box, and into its share of the width.</summary>
    private float DistanceFor(float spread)
    {
        var window = _camera.GetViewport().GetVisibleRect().Size;
        float tan = 2f * Mathf.Tan(Mathf.DegToRad(_camera.Fov) * 0.5f), pitch = Mathf.DegToRad(_pitch);
        float wide = (spread + TalkSideMetres) / (TalkWidthShare * tan * window.X / Mathf.Max(1f, window.Y));
        float high = (TalkHeadHeight * Mathf.Cos(pitch) + spread * Mathf.Sin(pitch)) / ((LowestFeet + 0.5f - TalkEdge) * tan);
        return Mathf.Max(wide, high);
    }

    /// <summary>The lowest place for feet, in viewport heights below the centre.</summary>
    private float LowestFeet => TextTop is { } edge ? edge - 0.5f - TalkFeetGap : TalkFeetAt;

    /// <summary>Put the middle of those who talk in the middle of what the text box leaves free.</summary>
    private void ComposeTalk()
    {
        _composedFor = TextTop;
        float tan = 2f * Mathf.Tan(Mathf.DegToRad(_camera.Fov) * 0.5f);
        float middle = (TalkEdge - 0.5f + LowestFeet) * 0.5f;
        float below = (TalkHeadHeight * 0.5f - TalkPivotHeight) * Mathf.Cos(Mathf.DegToRad(_pitch)) / (_closeDistance * _dolly * RoomFit() * tan);
        Compose(new Vector2(0f, middle + below), TalkBlendSeconds);
    }

    /// <summary>During a talk in a held room, a quiet view from <paramref name="metres"/> with nothing under it. 0 goes back to the talk's own.</summary>
    public void FrameQuiet(float metres)
    {
        if (_talkPoint == null || !HoldsRoom) return;
        BlendDistance(Mathf.Min(_distanceBeforeDialogue, (metres > 0f ? metres : RoomTalkDistance) / RoomFit()), TalkBlendSeconds);
        Compose(metres > 0f ? QuietComposeShift : RoomTalkComposeShift, TalkBlendSeconds);
    }

    /// <summary>During a talk, go closer to <paramref name="floorPoint"/> and stay until <see cref="ReleaseDialogue"/>.</summary>
    public void FrameClose(Vector3 floorPoint, float metres, double seconds)
    {
        if (!DialogueFramed) return;
        if (_talkPoint == null) _talkVelocity = Vector3.Zero;
        _talkFeet = null;
        _talkPoint = floorPoint + Vector3.Up * TalkPivotHeight;
        _talkBlend = seconds;
        BlendDistance(Mathf.Min(_distanceBeforeDialogue, metres / RoomFit()), seconds);
        Compose(RoomTalkComposeShift, seconds);
    }

    /// <summary>Ease the picture to where those who talk are clear of the text box and the edges. It moves no farther than it must.</summary>
    private void ShiftStep(IReadOnlyList<Vector3> feet, double delta)
    {
        if (feet.Count > 0) _talkShift = ShiftFor(feet, _talkShift);
        float omega = 4f / (float)TalkBlendSeconds, x = omega * (float)delta;
        float fade = 1f / (1f + x + 0.48f * x * x + 0.235f * x * x * x);
        var off = _composition - _talkShift;
        var pull = (_talkShiftVelocity + omega * off) * (float)delta;
        _talkShiftVelocity = (_talkShiftVelocity - omega * pull) * fade;
        SetComposition(_talkShift + (off + pull) * fade);
    }

    /// <summary>The composition nearest to <paramref name="shift"/> that shows everyone on <paramref name="feet"/>, with the pivot at rest.</summary>
    private Vector2 ShiftFor(IReadOnlyList<Vector3> feet, Vector2 shift)
    {
        var window = _camera.GetViewport().GetVisibleRect().Size;
        float side = window.X / Mathf.Max(1f, window.Y) * 0.5f - TalkEdge, distance = ViewDistance;
        float lowest = LowestFeet;
        float tan = 2f * Mathf.Tan(Mathf.DegToRad(_camera.Fov) * 0.5f);
        float yaw = Mathf.DegToRad(_yaw), pitch = Mathf.DegToRad(_pitch);
        var back = new Vector3(Mathf.Sin(yaw) * Mathf.Cos(pitch), Mathf.Sin(pitch), Mathf.Cos(yaw) * Mathf.Cos(pitch));
        var right = new Vector3(Mathf.Cos(yaw), 0f, -Mathf.Sin(yaw));
        var top = back.Cross(right);
        var (low, high) = (new Vector2(-10f, -10f), new Vector2(10f, 10f));
        foreach (var at in feet)
        {
            var foot = At(at);
            var head = At(at + Vector3.Up * TalkHeadHeight);
            high.Y = Mathf.Min(high.Y, (lowest - foot.Y) / foot.Z);
            low.Y = Mathf.Max(low.Y, (TalkEdge - 0.5f - head.Y) / head.Z);
            high.X = Mathf.Min(high.X, (side - foot.X) / foot.Z);
            low.X = Mathf.Max(low.X, (-side - foot.X) / foot.Z);
        }
        return new Vector2(Within(shift.X, low.X, high.X), Within(shift.Y, low.Y, high.Y));

        // Its place on screen without a shift, in viewport heights, and how much of a shift it takes part in.
        Vector3 At(Vector3 point)
        {
            var from = point - FollowPoint;
            float depth = Mathf.Max(0.1f, distance - from.Dot(back));
            return new Vector3(from.Dot(right) / (depth * tan), -from.Dot(top) / (depth * tan), distance / depth);
        }
    }

    /// <summary>One step of the talk's view. False when the pivot stays with the party.</summary>
    private bool TalkStep(double delta)
    {
        if (_talkFeet is { } feet) ShiftStep(feet, delta);
        if (_talkPoint is not { } point) return false;
        if (Swung) return true;
        float smooth = (float)_talkBlend * 0.5f;
        if (_distanceTween?.IsValid() != true) smooth = TalkSmoothSeconds;
        float omega = 2f / smooth, x = omega * (float)delta;
        float fade = 1f / (1f + x + 0.48f * x * x + 0.235f * x * x * x);
        var off = GlobalPosition - point;
        var pull = (_talkVelocity + omega * off) * (float)delta;
        _talkVelocity = (_talkVelocity - omega * pull) * fade;
        GlobalPosition = point + (off + pull) * fade;
        UpdateCameraPose();
        return true;
    }

    /// <summary>Let go of the talk's point. The pivot goes back to the party over the blend, also while the party walks.</summary>
    private void LeaveTalk()
    {
        TextTop = _composedFor = null;
        _talkFeet = null;
        if (_talkPoint == null) return;
        _talkPoint = null;
        _wayBack = GlobalPosition - FollowPoint;
        _wayBackLeft = TalkBlendSeconds;
    }

    /// <summary>One step of the pivot's way back. False once it is over.</summary>
    private bool WayBackStep(double delta)
    {
        if (_wayBackLeft <= 0) return false;
        _wayBackLeft -= delta;
        GlobalPosition = FollowPoint + _wayBack * Mathf.SmoothStep(0f, 1f, (float)Mathf.Max(0, _wayBackLeft / TalkBlendSeconds));
        if (HoldsRoom) UpdateCameraPose();
        return true;
    }
}
