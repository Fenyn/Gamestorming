using System;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The moments of a party hero who goes down or dies, played from the same event as the fall.</summary>
public sealed partial class GodotPresenter3D
{
    public FallenMoment? Fallen { get; set; }

    /// <summary>True for a hero of the party, and false for a creature, a companion or a foe.</summary>
    public Func<ICharacter, bool> IsPartyHero { get; set; } = _ => false;

    /// <summary>Wait for the moment on the board, unless <paramref name="evt"/> can belong to the same blow: another
    /// creature's damage, a death, or a condition.</summary>
    public Task BoardSettled(BattleEvent evt) => evt.Type is BattleEventType.DamageDealt or BattleEventType.CreatureDied
        or BattleEventType.ConditionApplied or BattleEventType.ConditionRemoved or BattleEventType.ConditionValueChanged
        ? Task.CompletedTask : BoardMoment.WaitAsync(CancellationToken);

    /// <param name="hpBefore">The HP the bar showed before the hit.</param>
    private void ShowDown(UnitVisual3D unit, int hpBefore)
    {
        // A killing blow plays only the death.
        if (Fallen == null || hpBefore <= 0 || unit.ShownHp > 0 || unit.Character.Health?.IsDead == true || !IsPartyHero(unit.Character)) return;
        BoardMoment = Fallen.ShowDown(unit);
    }

    private bool ShowDeath(UnitVisual3D unit)
    {
        if (Fallen == null || !IsPartyHero(unit.Character)) return false;
        BoardMoment = Fallen.ShowDeath(unit);
        return true;
    }
}
