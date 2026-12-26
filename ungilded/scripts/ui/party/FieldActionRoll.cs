using PF2e.Core;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>An action done from the menu as the fight's roll panel shows it.</summary>
public static class FieldActionRoll
{
    public static CombatRoll Check(FieldActionResult result, ICharacter patient)
        => new(result.Skill, result.Die ?? 0, RollChip.Signed(result.Total - (result.Die ?? 0)), result.Total, "DC", result.Dc, result.Degree.ToString())
        {
            HasDie = result.Die != null,
            Card = new RollCard(Side(result.Healer), Side(patient), result.Skill),
        };

    /// <summary>The healing or the damage with its dice, or null when the check changed nothing.</summary>
    public static RollDamage? Change(FieldActionResult result)
        => result.Healing is { } healing ? RollDamage.Healing(healing)
            : result.Harm > 0 ? new RollDamage(result.Harm, "") { Dice = new[] { new DamageDie(result.HarmSides, result.Harm) } }
            : null;

    private static RollFighter Side(ICharacter hero) => new(hero.Name, false, UnitPortraits.For(hero.Id, ""));
}
