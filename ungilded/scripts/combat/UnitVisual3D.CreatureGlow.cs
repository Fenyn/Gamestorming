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

    private (bool Lit, bool Seen)? _shownLight;

    /// <summary>Keep the glow in step with the creature's light in the rules. It ends in a flash when the light goes
    /// out, and it does not show where the heroes can't see the creature.</summary>
    public void FollowLight(bool lit, bool seen)
    {
        if (_creatureGlow == null || _shownLight == (lit, seen)) return;
        bool wentOut = _shownLight is { Lit: true } && !lit;
        _shownLight = (lit, seen);
        if (wentOut && CreatureGlowEnabled) PlayCreatureFlash();
        else SetCreatureGlowEnabled(lit && seen);
    }

    /// <summary>Visual-only flash that extinguishes the creature's light.</summary>
    public void PlayCreatureFlash() => _creatureGlow?.PlayFlash();
}
