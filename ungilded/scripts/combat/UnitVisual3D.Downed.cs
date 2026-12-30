using Godot;
using PF2e.Conditions;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    /// <summary>The light a dead hero's gray body keeps.</summary>
    [Export] public Color DeadTint { get; set; } = new(0.78f, 0.78f, 0.8f);

    /// <summary>Metres from the floor to the top of a body that lies on it, where its bar, name or skull sits.</summary>
    [Export] public float LyingPlateY { get; set; } = 0.25f;

    /// <summary>Put the bar and the name over the head, or low over a body that lies on the floor. The badges follow the bar.</summary>
    private void PlacePlates()
    {
        float top = Lying == LyingPose.None ? _hpBarY : LyingPlateY;
        _hpBar.RestPosition = new Vector3(0f, top + BoardPlateLift, 0f);
        _plate.Position = new Vector3(0f, top, 0f);
    }

    /// <summary>A hero's death: the body stays on the floor, loses its color and gets the skull.</summary>
    /// <param name="atOnce">The hero was dead before the board showed it.</param>
    public void PlayDeath(bool atOnce = false)
    {
        RefreshLying();
        _sprite.FinishDrop();
        Retire();
        GetNode<DeadMark>("%DeadMark").ShowMark(atOnce);
        if (atOnce)
        {
            _sprite.Modulate = DeadTint;
            _sprite.SetDrained(1f);
            return;
        }
        _modulateTween = CreateTween().SetParallel();
        _modulateTween.TweenProperty(_sprite, "modulate", DeadTint, DeathFadeDuration);
        _modulateTween.TweenMethod(Callable.From<float>(_sprite.SetDrained), 0f, 1f, DeathFadeDuration);
    }

    /// <summary>The conditions the board has shown on this unit. Null reads the rules, for a token with no fight round it.</summary>
    public System.Func<Condition, bool>? ShowsCondition { get; set; }

    private bool Shows(Condition condition) => ShowsCondition?.Invoke(condition) ?? _character.Conditions?.HasCondition(condition) == true;

    /// <summary>True once the board has shown this unit die. One that was dead as the fight began counts too.</summary>
    public bool ShownDead => _dead || _cameDead;
    private bool _cameDead;

    private bool _outCold;

    /// <summary>Art with no downed picture stops and turns dark while the unit is knocked out.</summary>
    private void Darken(bool outCold)
    {
        if (_outCold == outCold) return;
        _outCold = _sprite.Frozen = outCold;
        SettleTint(DeathFadeDuration);
    }

    /// <summary>How the hero lies now, for art with a downed picture.</summary>
    public LyingPose Lying => _sprite.Lying;

    /// <summary>A hit is still landing: the unit keeps its hurt pose and falls or gets up only after it.</summary>
    public bool HoldsStance { get; set; }

    /// <summary>Lie down at 0 HP on the bar or while unconscious. A hero who wakes stays down, eyes open,
    /// until the rules stand it up; one who is only knocked prone keeps standing.</summary>
    private void RefreshLying()
    {
        if (_dead || HoldsStance || _character.Health == null) return;
        if (!_isHero || !_sprite.DownedArt)
        {
            Darken(ShownHp <= 0 && Shows(Condition.Unconscious));
            return;
        }
        bool asleep = ShownHp <= 0 || Shows(Condition.Unconscious);
        bool stillDown = _sprite.Lying != LyingPose.None && Shows(Condition.Prone);
        var before = Lying;
        _sprite.SetLying(asleep ? LyingPose.Unconscious : stillDown ? LyingPose.Awake : LyingPose.None);
        if (before != Lying) PlacePlates();
    }

    /// <summary>Stand as a statue while petrified. A dead hero keeps the picture it died with.</summary>
    public void ShowStone(bool petrified)
    {
        if (_isHero && !_dead) _sprite.SetStone(petrified);
    }
}
