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

    /// <summary>The creature clip now drawn.</summary>
    public StringName? DrawnClip => _enemyAnimation.Animation;

    /// <summary>The clip the body stands with at ease while it holds something up, "book" for "book_front"
    /// and the other sides. Empty, or art without that clip, stands as usual. Walking puts it away.</summary>
    public StringName HeldPose
    {
        get => _heldPose;
        set
        {
            if (_heldPose == value) return;
            _heldPose = value;
            if (ViewsActive && !Frozen) PlayEnemyAnimation(ViewClip(_enemyDefinition!));
        }
    }
    private StringName _heldPose = "";

    /// <summary>The side now drawn, as its clip name ending, or empty for art with one side.</summary>
    public string DrawnView => ViewsActive ? ViewSuffixes[_view] : "";

    private bool ViewsActive => _atEase && !_isHero && !_enemyActing && Lying == LyingPose.None && _enemyDefinition is { EaseViews: true };

    /// <summary>Walk, run or stand at <paramref name="speed"/> metres per second.
    /// <paramref name="clipSpeed"/> is the pace of a walk clip that does not name its own.</summary>
    public void SetPace(bool moving, float speed, float clipSpeed)
    {
        var art = _atEase ? _enemyDefinition : null;
        bool running = moving && art is { EaseRunSpeed: > 0f } && speed > (art.EaseMoveSpeed + art.EaseRunSpeed) * 0.5f;
        bool gaitChanged = running != _running;
        _running = running;
        if (moving) _heldPose = "";
        bool wasMoving = _moving;
        SetMoving(moving);
        if (gaitChanged && wasMoving && moving && ViewsActive) PlayEnemyAnimation(ViewClip(_enemyDefinition!));
        float own = running ? art!.EaseRunSpeed : art?.EaseMoveSpeed ?? 0f;
        float authored = own > 0f ? own : clipSpeed;
        AnimationSpeed = moving && authored > 0f ? speed / authored : 1f;
    }

    private StringName ViewClip(EnemySpriteDefinition definition)
    {
        if (!_moving && !_heldPose.IsEmpty)
        {
            var held = definition.ViewClip(_heldPose, ViewSuffixes[_view]);
            if (definition.Frames?.HasAnimation(held) == true) return held;
        }
        var clip = !_moving ? definition.EaseIdleAnimation : _running ? definition.EaseRunAnimation : definition.EaseMoveAnimation;
        return definition.ViewClip(clip, ViewSuffixes[_view]);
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
        FlipH = _viewLeft && _view is > 0 and < 4;
        var clip = ViewClip(_enemyDefinition!);
        if (_enemyAnimation.Animation != clip && _enemyAnimation.Turn(clip)) Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }
}
