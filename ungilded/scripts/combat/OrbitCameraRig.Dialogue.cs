using Godot;

namespace Ungilded.Combat;

/// <summary>
/// Dialogue framing on the field: the camera pushes in to <see cref="DialogueDistance"/> and lifts
/// the pivot on screen by <see cref="DialogueComposeShift"/>, so the speakers stand above the dialogue
/// box. While framed, drag orbit, wheel zoom and the rotate snaps are ignored, so the yaw holds, and
/// the follow lead is zero. The depth of field already focuses on the pivot. <see cref="ReleaseDialogue"/>
/// eases the distance and the composition back.
/// </summary>
public partial class OrbitCameraRig
{
    [Export] public float DialogueDistance { get; set; } = 13f;

    /// <summary>Pivot shift on screen while framed, in viewport heights (x right, y down).</summary>
    [Export] public Vector2 DialogueComposeShift { get; set; } = new(0f, -0.1f);

    [Export] public double DialogueBlendSeconds { get; set; } = 0.5;

    private float _distanceBeforeDialogue;
    private bool _goesBack;
    private Vector2 _compositionBeforeDialogue;
    private float? _pitchBeforeDialogue;
    private Tween? _pitchTween;

    public bool DialogueFramed { get; private set; }

    public void FrameDialogue()
    {
        if (DialogueFramed) return;
        TakeDialogue();
        if (!HoldsRoom) BlendDistance(DialogueDistance, DialogueBlendSeconds);
        Compose(HoldsRoom ? RoomDialogueShift : DialogueComposeShift, DialogueBlendSeconds);
    }

    /// <summary>Take the camera from the player. On its way back from a framing it keeps the pose that way ends in.</summary>
    private void TakeDialogue()
    {
        DialogueFramed = true;
        _middleDragging = false;
        _rightHeld = false;
        CompleteSnap();
        if (_goesBack && _distanceTween?.IsValid() == true) return;
        _distanceBeforeDialogue = _distance;
        _compositionBeforeDialogue = _composition;
    }

    /// <summary>Ease the framed dialogue down to the rig's lowest pitch, so figures far ahead of the
    /// party stay in the picture. The pitch goes back when the framing ends.</summary>
    public void LowerDialogue()
    {
        if (!DialogueFramed) return;
        _pitchBeforeDialogue ??= _pitch;
        BlendPitch(PitchMinDegrees);
    }

    public void ReleaseDialogue()
    {
        if (!DialogueFramed) return;
        DropSwing();
        DialogueFramed = false;
        double seconds = TalkFramed ? TalkBlendSeconds : DialogueBlendSeconds;
        LeaveTalk();
        BlendDistance(_distanceBeforeDialogue, seconds);
        _goesBack = true;
        Compose(_compositionBeforeDialogue, seconds);
        if (_pitchBeforeDialogue is { } pitch) BlendPitch(pitch);
        _pitchBeforeDialogue = null;
    }

    /// <summary>End the framing at once, without the blend back, for a caller that sets the pose
    /// itself next.</summary>
    private void DropDialogue()
    {
        if (!DialogueFramed) return;
        DropSwing();
        DialogueFramed = false;
        _talkPoint = null;
        _talkFeet = null;
        _distanceTween?.Kill();
        _distanceTween = null;
        Compose(_compositionBeforeDialogue, 0);
        _pitchTween?.Kill();
        _pitch = _pitchBeforeDialogue ?? _pitch;
        _pitchBeforeDialogue = null;
    }

    private void BlendPitch(float to)
    {
        _pitchTween?.Kill();
        _pitchTween = CreateTween();
        _pitchTween.TweenMethod(Callable.From<float>(p => { _pitch = p; UpdateCameraPose(); }), _pitch, to, DialogueBlendSeconds)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    private void BlendDistance(float to, double seconds)
    {
        _goesBack = false;
        _distanceTween?.Kill();
        _distanceTween = CreateTween();
        _distanceTween.TweenMethod(Callable.From<float>(SetDistance), _distance, to, seconds)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }
}
