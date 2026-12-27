using Godot;

namespace Ungilded.Combat;

/// <summary>The way from another camera's picture into the dialogue framing that stands now.</summary>
public partial class OrbitCameraRig
{
    private Tween? _joinTween;

    /// <summary>Show the picture of <paramref name="start"/> at once, its distance the whole way to the pivot, and move from it to the picture shown until
    /// now over <paramref name="seconds"/>.</summary>
    public void JoinFrom(CameraPose start, Vector2 shift, float seconds)
    {
        _joinTween?.Kill();
        var (point, distance, pitch, yaw, composition) = (GlobalPosition, _distance, _pitch, _yaw, _composition);
        float turn = Mathf.Wrap(start.Yaw - yaw, -180f, 180f);
        Compose(shift, 0);
        SetPose(start with { Yaw = yaw + turn, Distance = start.Distance / Mathf.Max(0.01f, _dolly * RoomFit()) });
        GlideDialogue(point, distance, pitch, seconds);
        Compose(composition, seconds);
        _joinTween = CreateTween();
        _joinTween.TweenMethod(Callable.From<float>(y => { _yaw = y; UpdateCameraPose(); }), yaw + turn, yaw, seconds)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }
}
