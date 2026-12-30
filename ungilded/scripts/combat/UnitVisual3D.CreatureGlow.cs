using Godot;
using Ungilded.Data;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    private CreatureGlow? _creatureGlow;

    public bool CreatureGlowEnabled => _creatureGlow?.Enabled == true;
    public CreatureGlow? GlowComponent => _creatureGlow;

    private void ConfigureCreatureGlow()
    {
        if (_isHero || _enemyFolder == null) return;
        var scene = EnemySpriteMap.Definition(_enemyFolder)?.GlowScene;
        if (scene == null) return;
        _creatureGlow = scene.Instantiate<CreatureGlow>();
        AddChild(_creatureGlow);
        _creatureGlow.Bind(_sprite);
    }

    /// <summary>Visual state for a creature's persistent light. Rules or encounter code can switch
    /// this off when the aura ends.</summary>
    public void SetCreatureGlowEnabled(bool enabled) => _creatureGlow?.SetEnabled(enabled);

    /// <summary>Colour over a creature whose own light is out, for one whose glow is painted on its body.</summary>
    [Export] public Color PutOutTint { get; set; } = new(0.34f, 0.36f, 0.46f);

    /// <summary>Seconds a painted glow takes to dim or come back.</summary>
    [Export] public float PutOutSeconds { get; set; } = 0.5f;

    /// <summary>The corpse gray, but solid: a creature knocked out is still on the board and can still be hit.</summary>
    [Export] public Color OutColdTint { get; set; } = new(0.4f, 0.4f, 0.4f);

    private bool _putOut;
    private (bool Lit, bool Seen)? _shownLight;

    /// <summary>The body's colour between flashes.</summary>
    private Color RestTint() => _lookTint * (FormShown ? FormTint : Colors.White) * (_putOut ? PutOutTint : Colors.White) * (_outCold ? OutColdTint : Colors.White);

    private void DimPaintedGlow(bool lit)
    {
        if (_putOut == !lit) return;
        _putOut = !lit;
        SettleTint(PutOutSeconds);
    }

    /// <summary>Move the body to its new colour between flashes.</summary>
    private void SettleTint(float seconds)
    {
        _restTint = RestTint();
        _modulateTween?.Kill();
        _modulateTween = CreateTween();
        _modulateTween.TweenProperty(_sprite, "modulate", _restTint, seconds);
    }

    /// <summary>Keep the glow in step with the creature's light in the rules. It ends in a flash when the light goes
    /// out, and it does not show where the heroes can't see the creature.</summary>
    public void FollowLight(bool lit, bool seen)
    {
        if (_creatureGlow == null) { DimPaintedGlow(lit); return; }
        if (_shownLight == (lit, seen)) return;
        bool wentOut = _shownLight is { Lit: true } && !lit;
        _shownLight = (lit, seen);
        if (wentOut && CreatureGlowEnabled) PlayCreatureFlash();
        else SetCreatureGlowEnabled(lit && seen);
    }

    /// <summary>Visual-only flash that extinguishes the creature's light.</summary>
    public void PlayCreatureFlash() => _creatureGlow?.PlayFlash();
}
