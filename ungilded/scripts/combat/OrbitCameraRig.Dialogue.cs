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
    private Vector2 _compositionBeforeDialogue;

    public bool DialogueFramed { get; private set; }

    public void FrameDialogue()
    {
        if (DialogueFramed) return;
        DialogueFramed = true;
        _middleDragging = false;
        _rightHeld = false;
        CompleteSnap();
        _distanceBeforeDialogue = _distance;
        _compositionBeforeDialogue = _composition;
        BlendDistance(DialogueDistance);
        Compose(DialogueComposeShift, DialogueBlendSeconds);
    }

    public void ReleaseDialogue()
    {
        if (!DialogueFramed) return;
        DialogueFramed = false;
        BlendDistance(_distanceBeforeDialogue);
        Compose(_compositionBeforeDialogue, DialogueBlendSeconds);
    }

    /// <summary>End the framing at once, without the blend back, for a caller that sets the pose
    /// itself next.</summary>
    private void DropDialogue()
    {
        if (!DialogueFramed) return;
        DialogueFramed = false;
        _distanceTween?.Kill();
        _distanceTween = null;
        Compose(_compositionBeforeDialogue, 0);
    }

    private void BlendDistance(float to)
    {
        _distanceTween?.Kill();
        _distanceTween = CreateTween();
        _distanceTween.TweenMethod(Callable.From<float>(SetDistance), _distance, to, DialogueBlendSeconds)
            .SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }
}
