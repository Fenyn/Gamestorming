namespace Ungilded.Combat;

public partial class BillboardSpriteAnimator
{
    private bool _swims;

    /// <summary>In deep water a creature moves with its swim clip, for art that has one.</summary>
    public void SetSwimming(bool swims)
    {
        if (_swims == swims) return;
        _swims = swims;
        if (_moving && !_isHero && !_waiting && !Frozen && !_enemyActing && _enemyDefinition is { } art && !art.SwimAnimation.IsEmpty)
            PlayEnemyAnimation(StanceClip(art));
    }
}
