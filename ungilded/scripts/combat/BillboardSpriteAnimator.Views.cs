using System;
using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>
/// At-ease clips drawn from five sides (<see cref="EnemySpriteDefinition.EaseViews"/>): the drawn side
/// follows the facing as the camera sees it, and the three turned sides flip for screen left. The gait
/// follows the ground speed, and its clip plays at the rate that keeps a planted foot in place.
/// </summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>Clip name endings, from the side toward the camera to the side away from it.</summary>
    private static readonly string[] ViewSuffixes = { "_front", "_front34", "_side", "_back34", "_back" };

    /// <summary>Degrees past the border between two sides before the drawn side changes, so a heading
    /// on the border does not flicker.</summary>
    [Export] public float ViewHoldDegrees { get; set; } = 6f;

    private const float ViewStepDegrees = 45f;
    private int _view = 2;
    private bool _viewLeft;
    private bool _running;
    /// <summary>True from the last step at ease to the end of the settling clip.</summary>
    private bool _settles;

    /// <summary>The creature clip now drawn.</summary>
    public StringName? DrawnClip => _enemyAnimation.Animation;

    /// <summary>The clip the body stands with at ease while it holds something up, "book" for "book_front"
    /// and the other sides, or the clip's own name for art with one side. Empty, or art without that clip, stands
    /// as usual. Walking puts it away, and so does the end of a clip that does not loop.</summary>
    public StringName HeldPose
    {
        get => _heldPose;
        set
        {
            _poseStays = false;
            if (_heldPose == value) return;
            _heldPose = value;
            // The end of a held clip is not the end of the settling step before it.
            if (!value.IsEmpty) _settles = false;
            if (!_isHero && _enemyDefinition != null && !Frozen && !_enemyActing) PlayEnemyAnimation(StanceClip(_enemyDefinition));
        }
    }
    private StringName _heldPose = "";
    private bool _poseStays;

    /// <summary>Set <see cref="HeldPose"/>. With <paramref name="stays"/> a clip that does not loop stands on its last
    /// frame until the body walks or takes another pose. The clip starts at <paramref name="from"/>, or stands on it when <paramref name="still"/>.</summary>
    public void HoldPose(StringName pose, bool stays, int from = 0, bool still = false)
    {
        _enemyAnimation.Backwards = false;
        HeldPose = pose;
        _poseStays = stays || still;
        if ((from <= 0 && !still) || (DrawnClip != pose && DrawnClip != pose + DrawnView)) return;
        _enemyAnimation.SkipTo(from, still);
        Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }

    /// <summary>Go on in the walk now drawn from picture <paramref name="picture"/>.</summary>
    public void WalkFrom(int picture)
    {
        if (!_moving || PicturesIn(DrawnClip ?? "") <= picture) return;
        _enemyAnimation.SkipTo(picture, still: false);
        Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }

    /// <summary>Play a clip that does not loop from its end to its start and stand on its first frame.</summary>
    public void RewindPose(StringName pose)
    {
        HoldPose(pose, stays: true);
        if (DrawnClip != pose || _enemyDefinition?.Frames is not { } frames) return;
        _enemyAnimation.SkipTo(frames.GetFrameCount(pose) - 1, still: false);
        _enemyAnimation.Backwards = true;
        Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }

    /// <summary>The art's pictures, or null before it has any.</summary>
    public SpriteFrames? Pictures => _enemyDefinition?.Frames;

    /// <summary>Seconds one run of <paramref name="clip"/> takes, or 0 for art without it.</summary>
    public float ClipSeconds(StringName clip) => ClipSeconds(_enemyDefinition?.Frames, clip);

    public static float ClipSeconds(SpriteFrames? frames, StringName clip, int upTo = int.MaxValue)
    {
        if (frames?.HasAnimation(clip) != true || frames.GetAnimationSpeed(clip) <= 0) return 0f;
        float seconds = 0f;
        for (int i = 0; i < Math.Min(upTo, frames.GetFrameCount(clip)); i++) seconds += frames.GetFrameDuration(clip, i);
        return seconds / (float)frames.GetAnimationSpeed(clip);
    }

    /// <summary>How many pictures <paramref name="clip"/> has.</summary>
    public int PicturesIn(StringName clip) => Pictures?.HasAnimation(clip) == true ? Pictures.GetFrameCount(clip) : 0;

    /// <summary>The frame of <see cref="DrawnClip"/> now drawn, from 0.</summary>
    public int DrawnFrame => _enemyAnimation.FrameIndex;

    /// <summary>Seconds from the start of <see cref="DrawnClip"/> to the moment now drawn, also for one that runs backwards.</summary>
    public float ClipAt => _enemyAnimation.Backwards && ClipSeconds(Pictures, _enemyAnimation.Animation, DrawnFrame) is var start
        ? start + ClipSeconds(Pictures, _enemyAnimation.Animation, DrawnFrame + 1) - _enemyAnimation.At : _enemyAnimation.At;

    /// <summary>The hand's pixel in picture <paramref name="picture"/> of <paramref name="clip"/>, or null when the art does not place it.</summary>
    public Vector2I? HandPixelIn(StringName clip, int picture) => _enemyDefinition?.HandPixel(clip, picture);

    /// <summary>A pixel of the drawn picture (from the top left, unflipped) as the camera sees it: metres from the parent's origin.</summary>
    public Vector3 PointOf(Vector2I pixel)
    {
        if (Texture == null) return Vector3.Zero;
        var basis = GetViewport()?.GetCamera3D()?.GlobalBasis ?? Basis.Identity;
        float right = (pixel.X + 0.5f - Texture.GetWidth() * 0.5f) * (FlipH ? -1f : 1f) + Offset.X, up = Texture.GetHeight() * 0.5f - pixel.Y - 0.5f + Offset.Y;
        return Position + (basis.X * right + basis.Y * up) * PixelSize;
    }

    /// <summary>True once a clip that does not loop has reached its end.</summary>
    public bool ClipOver => !_enemyAnimation.Playing;

    /// <summary>The side now drawn, as its clip name ending, or empty for art with one side.</summary>
    public string DrawnView => ViewsActive ? ViewSuffixes[_view] : "";

    private bool ViewsActive => _atEase && !_isHero && !_enemyActing && Lying == LyingPose.None && _enemyDefinition is { EaseViews: true };

    /// <summary>The clip a walk at ease plays in place of the art's own, for art with one side. Set it before the walk
    /// starts. Empty, or art without that clip, walks as usual.</summary>
    public StringName WalkClip { get; set; } = "";

    private bool WalksByName => _atEase && _moving && !WalkClip.IsEmpty && _enemyDefinition is { EaseViews: false }
        && _enemyDefinition.Frames?.HasAnimation(WalkClip) == true;

    /// <summary>Walk, run or stand at <paramref name="speed"/> metres per second.
    /// <paramref name="clipSpeed"/> is the pace of a walk clip that does not name its own. <paramref name="backwards"/>
    /// plays the walk from its end to its start.</summary>
    public void SetPace(bool moving, float speed, float clipSpeed, bool backwards = false)
    {
        _enemyAnimation.Backwards = backwards;
        var art = _atEase ? _enemyDefinition : null;
        bool running = moving && art is { EaseRunSpeed: > 0f } && speed > (art.EaseMoveSpeed + art.EaseRunSpeed) * 0.5f;
        bool gaitChanged = running != _running;
        _running = running;
        if (moving) _heldPose = "";
        bool wasMoving = _moving;
        _settles = !moving && (_settles || wasMoving && ViewsActive);
        SetMoving(moving);
        if (gaitChanged && wasMoving && moving && ViewsActive) PlayEnemyAnimation(ViewClip(_enemyDefinition!));
        bool runs = art is { EaseViews: true } ? Gait(art) == art.EaseRunAnimation : running;
        float own = WalksByName ? 0f : runs ? art!.EaseRunSpeed : art?.EaseMoveSpeed ?? 0f;
        float authored = own > 0f ? own : clipSpeed;
        AnimationSpeed = moving && authored > 0f ? speed / authored : 1f;
    }

    private StringName ViewClip(EnemySpriteDefinition definition)
    {
        if (!_moving && !_heldPose.IsEmpty)
        {
            var held = definition.ViewClip(_heldPose, ViewSuffixes[_view]);
            if (definition.Frames?.HasAnimation(held) == true) return held;
            if (definition.Frames?.HasAnimation(_heldPose) == true) return _heldPose;
        }
        return (_moving ? EmptyWalk(definition) ?? Drawn(definition, Gait(definition)) : _settles ? Drawn(definition, definition.EaseSettleAnimation) : null)
            ?? (!_moving && !HoldsLight ? Drawn(definition, definition.EaseEmptyAnimation) : null)
            ?? Drawn(definition, definition.EaseIdleAnimation) ?? definition.IdleAnimation;
    }

    /// <summary>True while a lantern or a torch shows in the hand. Set by <see cref="HandLantern"/>. A body at ease changes
    /// its stand and walk with it (<see cref="EnemySpriteDefinition.EaseEmptyAnimation"/>).</summary>
    public bool HoldsLight { get; set; } = true;

    private StringName? EmptyWalk(EnemySpriteDefinition definition)
        => HoldsLight || Gait(definition) != definition.EaseMoveAnimation ? null : Drawn(definition, definition.EaseEmptyMoveAnimation);

    private void EndSettle()
    {
        if (!_settles || _enemyActing || _enemyAnimation.Playing) return;
        _settles = false;
        PlayEnemyAnimation(StanceClip(_enemyDefinition!));
    }

    /// <summary>The walk or the run. Art with only one of them plays it for both.</summary>
    private StringName Gait(EnemySpriteDefinition definition)
    {
        var (gait, other) = _running ? (definition.EaseRunAnimation, definition.EaseMoveAnimation) : (definition.EaseMoveAnimation, definition.EaseRunAnimation);
        return Drawn(definition, gait) == null && Drawn(definition, other) != null ? other : gait;
    }

    /// <summary>The side of <paramref name="clip"/> now seen, or null when the art lacks it.</summary>
    private StringName? Drawn(EnemySpriteDefinition definition, StringName clip)
    {
        if (clip.IsEmpty) return null;
        var side = definition.ViewClip(clip, ViewSuffixes[_view]);
        return definition.Frames?.HasAnimation(side) == true ? side : null;
    }

    /// <summary>Draw the side the camera sees. A turn keeps the step: the new side continues at the same frame.</summary>
    private void ApplyView()
    {
        var screen = ScreenFacing();
        float turned = Mathf.RadToDeg(Mathf.Atan2(Mathf.Abs(screen.X), -screen.Y)); // 0 toward the camera, 180 away
        if (Mathf.Abs(turned - _view * ViewStepDegrees) > ViewStepDegrees * 0.5f + ViewHoldDegrees)
            _view = Math.Clamp(Mathf.RoundToInt(turned / ViewStepDegrees), 0, ViewSuffixes.Length - 1);
        if (screen.X < -0.1f) _viewLeft = true;
        else if (screen.X > 0.1f) _viewLeft = false;
        var clip = ViewClip(_enemyDefinition!);
        // A held clip with one side, and the rest clip that stands in for missing art, turn on every heading.
        FlipH = clip == _heldPose || clip == _enemyDefinition!.IdleAnimation ? _viewLeft == _enemyDefinition!.FacesRight : _viewLeft && _view is > 0 and < 4;
        if (_enemyAnimation.Animation != clip && _enemyAnimation.Turn(clip)) Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }
}
