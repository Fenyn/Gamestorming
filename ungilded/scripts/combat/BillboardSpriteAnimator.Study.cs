using System.Linq;
using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

/// <summary>A creature rearing when the study goes badly wrong.</summary>
public partial class BillboardSpriteAnimator
{
    /// <summary>Words in the key of a clip in which a creature shouts.</summary>
    private static readonly string[] Shouts = { "shout", "roar", "shriek", "screech", "croak", "scream", "howl", "bellow", "moan" };

    /// <summary>The wind-up of the attack, held by <see cref="RearTo"/>. Null while the creature shouts or does not rear.</summary>
    private EnemyActionClip? _rear;

    /// <summary>Start the creature's own shout, or for art without one the first picture of its attack.</summary>
    public bool BeginRear()
    {
        if (_isHero || Frozen || _enemyActing || _gripShown || Lying != LyingPose.None || _enemyDefinition is not { Frames: { } frames } art) return false;
        var shout = art.ActionClips.FirstOrDefault(clip => clip is { Reveals: false, PutsOutGlow: false }
            && clip.Keys.Any(key => !key.Contains('/') && Shouts.Any(key.Contains)));
        if (shout != null && PlayActionClip(out _, shout.Keys.First(key => Shouts.Any(key.Contains)))) return true;
        if (art.AttackImpactFrame < 1 || !IsStrike(frames, art.AttackAnimation, art.AttackImpactFrame)
            || !_enemyAnimation.Play(Pages(art.AttackAnimation), art.AttackAnimation)) return false;
        // The hold only stops the clip from ending by itself.
        _actionClip = _rear = new EnemyActionClip { Animation = art.AttackAnimation, ImpactFrame = art.AttackImpactFrame, HoldSeconds = 30f };
        _endHeld = 0;
        _hurtSpeed = 1;
        _enemyActing = true;
        RearTo(0f);
        return true;
    }

    /// <summary>Show the wind-up at a share from its first picture to the last before the blow.</summary>
    public void RearTo(float share)
    {
        if (!Rearing) return;
        _enemyAnimation.SkipTo(Mathf.Clamp(Mathf.FloorToInt(share * _rear!.ImpactFrame), 0, _rear.ImpactFrame - 1), still: true);
        ApplyEnemyTexture();
    }

    public void EndRear()
    {
        bool mine = Rearing;
        _rear = null;
        if (!mine) return;
        _enemyActing = false;
        _actionClip = null;
        if (!Frozen) PlayEnemyAnimation(StanceClip(_enemyDefinition!));
    }

    private bool Rearing => _rear != null && _enemyActing && _actionClip == _rear && _enemyAnimation.Animation == _rear.Animation;
}
