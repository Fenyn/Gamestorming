using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Contexts;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>What Hunt Prey changes in the ranger's attacks.</summary>
internal static class RangerRules
{
    /// <summary>One range increment's penalty.</summary>
    private const int IncrementPenalty = 2;

    /// <summary>The penalty for the second range increment does not apply against the prey.</summary>
    internal static void IgnoreSecondIncrement(ICharacter ranger, AttackRollContext shot)
    {
        if (shot.AttackType != AttackType.Ranged || shot.Weapon == null) return;
        int feet = AreaCalculator.GetPF2eDistance(ranger.GridPosition, ranger.TileWidth, shot.Defender.GridPosition, shot.Defender.TileWidth) * PF2eRules.FeetPerTile;
        if (WeaponRangeRules.Penalty(ranger, shot.Weapon, feet, throwing: shot.Weapon.IsMelee) == -IncrementPenalty)
            shot.Modifiers.Add(ModifierType.Untyped, IncrementPenalty, "Hunt Prey");
    }
}
