using PF2e.Conditions;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    /// <summary>How the hero lies now, for art with a downed picture.</summary>
    public LyingPose Lying => _sprite.Lying;

    /// <summary>Lie down at 0 HP on the bar or while unconscious. A hero who wakes stays down, eyes open,
    /// until the rules stand it up; one who is only knocked prone keeps standing.</summary>
    private void RefreshLying()
    {
        if (!_isHero || _dead || !_sprite.DownedArt || _character.Health is not { } health) return;
        // The rules drop a hero before the hit is on screen, so at 0 HP the bar decides.
        bool asleep = ShownHp <= 0 || health.CurrentHP > 0 && _character.Conditions?.HasCondition(Condition.Unconscious) == true;
        bool stillDown = _sprite.Lying != LyingPose.None && _character.Conditions?.HasCondition(Condition.Prone) == true;
        _sprite.SetLying(asleep ? LyingPose.Unconscious : stillDown ? LyingPose.Awake : LyingPose.None);
    }

    /// <summary>Stand as a statue while petrified. A dead hero keeps the picture it died with.</summary>
    public void ShowStone(bool petrified)
    {
        if (_isHero && !_dead) _sprite.SetStone(petrified);
    }
}
