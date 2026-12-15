using PF2e.Core;

namespace Ungilded.Tutorial.Encounters;

/// <summary>
/// A hero at 0 HP once a fight is over. A dying hero is made stable, so Dying ends and Wounded rises
/// by 1 (dying.json). A hero unconscious at 0 HP and not dying returns to 1 HP and wakes after
/// sufficient time, at least <see cref="WakeMinutes"/> (unconscious.json); healing wakes the hero
/// sooner. The hero wakes prone and empty-handed; both clear between fights.
/// </summary>
internal static class ZeroHpWake
{
    /// <summary>The least time a stable hero at 0 HP stays unconscious (unconscious.json: "a minimum
    /// of 10 minutes").</summary>
    internal const int WakeMinutes = 10;

    /// <summary>At 0 HP and not dead: dying or knocked out.</summary>
    public static bool IsDown(ICharacter hero) => hero.Health is { CurrentHP: <= 0, IsDead: false };

    /// <summary>End Dying (Wounded +1). False, and no change, unless the hero is down.</summary>
    public static bool Stabilize(ICharacter hero)
    {
        if (!IsDown(hero)) return false;
        hero.Health.DyingSystem?.Stabilize();
        return true;
    }

    /// <summary>Stabilize and return the hero to 1 HP, once the wake time has passed. False, and no
    /// change, unless the hero is down.</summary>
    public static bool Wake(ICharacter hero)
    {
        if (!Stabilize(hero)) return false;
        hero.Health.Heal(1);
        return true;
    }
}
