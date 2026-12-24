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

    /// <summary>Lie down, open the eyes, or stand up, at once. Art without the picture keeps standing.</summary>
    public void SetLying(LyingPose pose)
    {
        if (Lying == pose || Frozen || !DownedArt) return;
        Lying = pose;
        _enemyActing = false;
        _moveClip = "";
        PlayEnemyAnimation(StanceClip(_enemyDefinition!));
    }

    private StringName LyingClip(Data.EnemySpriteDefinition definition)
        => Lying == LyingPose.Awake && definition.Frames!.HasAnimation(definition.DownedAwakeAnimation)
            ? definition.DownedAwakeAnimation : definition.DownedAnimation;
}
