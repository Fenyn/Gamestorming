using System;
using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>A resting clip that sways: bodies of the same art start it apart, and a strike first brings it back to picture 1.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>Share of the loop between one body and the next, so that neighbours never start close together.</summary>
    private const double SwayApart = 0.618034;
    private static int _swaysStarted;

    private StringName _strikeNext = "";
    private int _swayFrom;
    private double _easeSeconds, _eased;

    /// <summary>A body that has just appeared starts its sway somewhere in the loop. After a walk it starts on picture 1.</summary>
    private void StartSwayApart(EnemySpriteDefinition definition)
    {
        _strikeNext = "";
        if (!definition.SwaysApart || !SwaysNow(definition)) return;
        double share = _swaysStarted++ * SwayApart % 1.0;
        _enemyAnimation.SkipTo((int)(share * PicturesIn(_enemyAnimation.Animation)), still: false);
        Texture = _enemyAnimation.Texture;
        ApplyGroundAnchor();
    }

    private bool SwaysNow(EnemySpriteDefinition definition) => _enemyAnimation.Animation is { } clip
        && (clip == definition.IdleAnimation || clip == definition.EaseIdleAnimation)
        && definition.Frames is { } frames && frames.HasAnimation(clip) && frames.GetAnimationLoop(clip);

    /// <summary>Run the sway back to picture 1, the short way round, before <paramref name="strike"/> starts.</summary>
    /// <returns>The seconds it takes, or 0 when the strike can start at once.</returns>
    private float EaseInto(StringName strike)
    {
        _strikeNext = "";
        if (DrawInto(strike) is > 0f and var draw) return draw;
        if (_enemyDefinition is not { StrikeEaseSeconds: > 0f } definition || !SwaysNow(definition)) return 0f;
        int pictures = PicturesIn(_enemyAnimation.Animation), at = _enemyAnimation.FrameIndex;
        int steps = Math.Min(at, pictures - at);
        if (steps == 0) return 0f;
        _strikeNext = strike;
        _swayFrom = at;
        _eased = 0;
        _easeSeconds = definition.StrikeEaseSeconds * steps / (pictures * 0.5);
        return (float)_easeSeconds;
    }

    /// <summary>Move the sway toward picture 1, and start the strike there.</summary>
    /// <returns>The part of <paramref name="delta"/> left for the clip now playing.</returns>
    private double TickEase(double delta)
    {
        if (_strikeNext.IsEmpty) return delta;
        // Something else took over: a hurt clip, a move or a fall.
        if (!_enemyActing || _enemyDefinition is not { } definition || !SwaysNow(definition) && !Drawing)
        {
            _strikeNext = "";
            return delta;
        }
        _eased += delta;
        if (_eased >= _easeSeconds)
        {
            var strike = _strikeNext;
            _strikeNext = "";
            _enemyAnimation.Play(Pages(strike), strike);
            return _eased - _easeSeconds;
        }
        if (Drawing) return 0;
        int pictures = PicturesIn(_enemyAnimation.Animation);
        int end = _swayFrom * 2 <= pictures ? 0 : pictures;
        _enemyAnimation.SkipTo(Mathf.RoundToInt(Mathf.Lerp(_swayFrom, end, _eased / _easeSeconds)) % pictures, still: false);
        return 0;
    }

    /// <summary>True for a Strike the attack clip does not show, such as a bite when the clip swings an arm.</summary>
    public bool PlaysPlain(string strike) => _enemyDefinition is { PlainStrikes.Length: > 0 } definition
        && Array.IndexOf(definition.PlainStrikes, CreatureSlug.Normalize(strike)) >= 0;
}
