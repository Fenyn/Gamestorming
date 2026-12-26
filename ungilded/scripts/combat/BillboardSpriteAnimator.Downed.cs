using Godot;

namespace Ungilded.Combat;

/// <summary>How a body lies on the floor.</summary>
public enum LyingPose { None, Unconscious, Awake }

public partial class BillboardSpriteAnimator
{
    /// <summary>The body lies on the floor in place of its stance. Strikes, throws and hurt clips are drawn
    /// upright, so none plays until it stands.</summary>
    public LyingPose Lying { get; private set; }

    /// <summary>True when the art has a picture of the body unconscious on the floor.</summary>
    public bool DownedArt => !_isHero && _enemyDefinition is { Frames: { } frames } definition && frames.HasAnimation(definition.DownedAnimation);

    private bool _rising;

    /// <summary>Lie down, open the eyes, or stand up. An awake body at ease gets to its feet over its rise clip;
    /// everything else changes at once. Art without the picture keeps standing.</summary>
    public void SetLying(LyingPose pose)
    {
        if (Lying == pose || Frozen || !DownedArt) return;
        bool rises = _atEase && pose == LyingPose.None && Lying == LyingPose.Awake;
        Lying = pose;
        _rising = false;
        _enemyActing = false;
        _moveClip = "";
        if (rises && PlayEnemyAnimation(_enemyDefinition!.RiseAnimation) && _enemyAnimation.Animation == _enemyDefinition.RiseAnimation)
        {
            _hurtSpeed = 1;
            _enemyActing = _rising = true;
            return;
        }
        PlayEnemyAnimation(StanceClip(_enemyDefinition!));
    }

    /// <summary>A body that walks off stops getting up.</summary>
    private void EndRise()
    {
        if (!_rising) return;
        _rising = _enemyActing = false;
    }

    private StringName LyingClip(Data.EnemySpriteDefinition definition)
        => Lying == LyingPose.Awake && definition.Frames!.HasAnimation(definition.DownedAwakeAnimation)
            ? definition.DownedAwakeAnimation : definition.DownedAnimation;
}
