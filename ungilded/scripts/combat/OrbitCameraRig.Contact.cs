using System.Collections.Generic;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Combat;

/// <summary>
/// Two field moves that replace the follow step while they last. A group framing: a dialogue that
/// frames several figures (the party and a story pack) eases the pivot to their centre, lowered
/// along the camera's down so the group stands above the dialogue box, and backs the camera off far
/// enough to keep them all on screen. A contact push: before a fight the pivot and the camera move
/// <c>share</c> of the way toward the contact point, slow at first (sine in), and hold there. Both
/// hold until <see cref="ReleaseHold"/>, which hands the pivot back to the follow step.
/// </summary>
public partial class OrbitCameraRig
{
    /// <summary>Metres of camera distance per metre between the two farthest figures of a framed group.</summary>
    [Export] public float GroupDistancePerMetre { get; set; } = 3f;

    /// <summary>Metres the group framing's pivot moves along the camera's down per metre of camera
    /// distance. The group shows that much higher on screen.</summary>
    [Export] public float GroupDropPerMetre { get; set; } = 0.038f;

    private Vector3? _hold;
    private bool _holdEases;
    private float _dollyBeforePush = 1f;
    private bool _pushed;
    private Tween? _pushTween;
    private TaskCompletionSource? _pushDone;

    /// <summary>The point the pivot holds on instead of the follow point, or null.</summary>
    public Vector3? HoldPoint => _hold;

    /// <summary>Frame a dialogue on <paramref name="figures"/>: as <see cref="FrameDialogue()"/>, with
    /// the pivot on their centre and the camera far enough back for their spread.</summary>
    public void FrameDialogue(IReadOnlyList<Vector3> figures)
    {
        FrameDialogue();
        if (figures.Count < 2 || HoldsRoom) return;
        var centre = Vector3.Zero;
        foreach (var point in figures) centre += point;
        centre /= figures.Count;
        float spread = 0f;
        for (int i = 0; i < figures.Count; i++)
            for (int j = i + 1; j < figures.Count; j++)
                spread = Mathf.Max(spread, new Vector2(figures[i].X - figures[j].X, figures[i].Z - figures[j].Z).Length());
        float wanted = Mathf.Min(spread * GroupDistancePerMetre, ZoomMax);
        if (wanted > DialogueDistance) BlendDistance(wanted, DialogueBlendSeconds);
        float distance = Mathf.Max(wanted, DialogueDistance) * _dolly;
        var down = -_camera.GlobalBasis.Y;
        _hold = centre + Vector3.Up * FollowPivotHeight + down * (GroupDropPerMetre * distance);
        _holdEases = true;
    }

    /// <summary>Frame a dialogue on <paramref name="point"/> from <paramref name="distance"/> metres.</summary>
    public void FrameDialogue(Vector3 point, float distance)
    {
        FrameDialogue();
        BlendDistance(distance, DialogueBlendSeconds);
        _pushIn = 0f;
        _hold = point;
        _holdEases = true;
    }

    /// <summary>Show a dialogue on <paramref name="point"/> from <paramref name="distance"/> metres and
    /// <paramref name="pitch"/> degrees up, with no move on the way, then close in by <paramref name="pushIn"/> metres a
    /// second.</summary>
    public void CutDialogue(Vector3 point, float distance, float pitch, float pushIn = 0f)
    {
        FrameDialogue();
        _glideTween?.Kill();
        _distanceTween?.Kill();
        _pitchTween?.Kill();
        _pitchBeforeDialogue ??= _pitch;
        _pitch = pitch;
        _distance = distance;
        _hold = point;
        _holdEases = true;
        _pushIn = pushIn;
        GlobalPosition = point;
        Compose(DialogueComposeShift, 0);
        UpdateCameraPose();
    }

    private Tween? _glideTween;

    /// <summary>Move from the picture now shown to the one <see cref="CutDialogue"/> would show, over <paramref name="seconds"/>, slowly at
    /// both ends, and hold there.</summary>
    public void GlideDialogue(Vector3 point, float distance, float pitch, float seconds)
    {
        if (!DialogueFramed || seconds <= 0f) { CutDialogue(point, distance, pitch); return; }
        _glideTween?.Kill();
        _distanceTween?.Kill();
        _pitchTween?.Kill();
        _pitchBeforeDialogue ??= _pitch;
        _pushIn = 0f;
        _holdEases = false;
        var (from, fromDistance, fromPitch) = (GlobalPosition, _distance, _pitch);
        _hold = from;
        _glideTween = CreateTween();
        _glideTween.TweenMethod(Callable.From<float>(share =>
        {
            _hold = GlobalPosition = from.Lerp(point, share);
            _distance = Mathf.Lerp(fromDistance, distance, share);
            _pitch = Mathf.Lerp(fromPitch, pitch, share);
            UpdateCameraPose();
        }), 0f, 1f, seconds).SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.InOut);
    }

    /// <summary>Metres at which a cut stops closing in.</summary>
    [Export] public float PushInClosest { get; set; } = 2f;

    private float _pushIn;

    /// <summary>Move the pivot and the camera <paramref name="share"/> of the way toward
    /// <paramref name="point"/> over <paramref name="seconds"/> and hold there. The task ends with
    /// the move.</summary>
    public Task PushToward(Vector3 point, float share, double seconds)
    {
        CompleteSnap();
        KillFocus();
        _pushTween?.Kill();
        _pushDone?.TrySetResult();
        var from = GlobalPosition;
        var to = from + (point - from) * share;
        _hold = to;
        _holdEases = false;
        if (!_pushed) _dollyBeforePush = _dolly;
        _pushed = true;
        if (seconds <= 0)
        {
            GlobalPosition = to;
            SetDolly(_dolly * (1f - share));
            return Task.CompletedTask;
        }
        var done = new TaskCompletionSource();
        _pushDone = done;
        var tween = CreateTween().SetParallel().SetTrans(Tween.TransitionType.Sine).SetEase(Tween.EaseType.In);
        _pushTween = tween;
        tween.TweenProperty(this, "global_position", to, seconds);
        tween.TweenMethod(Callable.From<float>(SetDolly), _dolly, _dolly * (1f - share), seconds);
        tween.Finished += () => done.TrySetResult();
        return done.Task;
    }

    /// <summary>Drop a group framing or a push: the dolly goes back to where it was and the follow
    /// step has the pivot again. A push still moving ends where it is.</summary>
    public void ReleaseHold()
    {
        _glideTween?.Kill();
        if (_pushTween?.IsValid() == true) _pushTween.Kill();
        _pushTween = null;
        _pushDone?.TrySetResult();
        _pushDone = null;
        _hold = null;
        _pushIn = 0f;
        if (!_pushed) return;
        _pushed = false;
        SetDolly(_dollyBeforePush);
    }

    /// <summary>While a hold lasts, ease the pivot onto it (a group) or leave it to the push tween.
    /// False when nothing holds, so the follow step runs.</summary>
    private bool HoldStep(double delta)
    {
        if (_hold is not { } point) return false;
        if (_pushIn > 0f) SetDistance(Mathf.Max(PushInClosest, _distance - _pushIn * (float)delta));
        if (_holdEases) GlobalPosition = GlobalPosition.Lerp(point, Ease(delta, FollowHalfLifeSeconds));
        return true;
    }
}
