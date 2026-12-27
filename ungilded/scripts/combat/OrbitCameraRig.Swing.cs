using Godot;

namespace Ungilded.Combat;

/// <summary>A view of its own during a talk: the camera swings round to another side and back to the talk's view. One eased move carries the
/// point, the turn, the height and the distance, so none of them arrives before the rest.</summary>
public partial class OrbitCameraRig
{
    private readonly record struct SwingPose(float Yaw, float Pitch, float Distance, Vector2 Composition);

    private SwingPose? _beforeSwing;
    private Tween? _swingTween;

    /// <summary>True from the start of the swing until the camera is back at the talk.</summary>
    public bool Swung => _beforeSwing != null;

    public void SwingTo(Vector3 floorPoint, float yawDegrees, float pitchDegrees, float metres, double seconds)
    {
        if (!DialogueFramed || _talkPoint == null) return;
        FinishComposition();
        CompleteSnap();
        _beforeSwing ??= new SwingPose(_yaw, _pitch, _distance, _composition);
        var from = GlobalPosition;
        var to = floorPoint + Vector3.Up * TalkPivotHeight;
        Swing(yawDegrees, pitchDegrees, () => metres, QuietComposeShift, share => from.Lerp(to, share), seconds);
    }

    /// <summary>Back to the talk's view, wherever those who talk have gone meanwhile.</summary>
    public void SwingBack(double seconds)
    {
        if (_beforeSwing is not { } back) return;
        var from = GlobalPosition;
        Swing(back.Yaw, back.Pitch, () => back.Distance * _dolly * RoomFit(), back.Composition, share => from.Lerp(_talkPoint ?? from, share), seconds);
        if (_swingTween == null) EndSwing(back);
        else _swingTween.TweenCallback(Callable.From(() => EndSwing(back)));
    }

    private void Swing(float yaw, float pitch, System.Func<float> metres, Vector2 shift, System.Func<float, Vector3> at, double seconds)
    {
        _swingTween?.Kill();
        _swingTween = null;
        var (fromYaw, fromPitch, fromMetres, fromShift) = (_yaw, _pitch, ViewDistance, _composition);
        float turn = Mathf.RadToDeg(Mathf.AngleDifference(Mathf.DegToRad(fromYaw), Mathf.DegToRad(yaw)));
        if (seconds <= 0)
        {
            Move(1f);
            return;
        }
        _swingTween = CreateTween();
        _swingTween.TweenMethod(Callable.From<float>(Move), 0f, 1f, seconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);

        void Move(float share)
        {
            GlobalPosition = at(share);
            _yaw = fromYaw + turn * share;
            _pitch = Mathf.Lerp(fromPitch, pitch, share);
            // The room asks for more or less distance from each side.
            _distance = Mathf.Lerp(fromMetres, metres(), share) / Mathf.Max(0.01f, _dolly * RoomFit());
            _composition = fromShift.Lerp(shift, share);
            UpdateCameraPose();
        }
    }

    private void EndSwing(SwingPose back)
    {
        (_beforeSwing, _swingTween, _talkVelocity) = (null, null, Vector3.Zero);
        (_yaw, _pitch, _distance) = (back.Yaw, back.Pitch, back.Distance);
        UpdateCameraPose();
    }

    /// <summary>The talk is over with the camera still away: take the talk's own side at once.</summary>
    private void DropSwing()
    {
        if (_beforeSwing is not { } back) return;
        _swingTween?.Kill();
        EndSwing(back);
    }
}
