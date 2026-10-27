using System.Collections.Generic;
using System.Linq;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// The forecast's damage line: the ability modifier, each damage bonus and penalty, each extra damage
/// with its source and type, then the target's weakness and resistance to those types once the bestiary
/// knows them. Core computed every entry for the forecast through the real damage roll.
/// </summary>
internal static class ForecastDamage
{
    internal static IReadOnlyList<DamagePartView> Parts(ICharacter attacker, ICharacter target, AttackPreviewData data)
        => Build(attacker, target, data.DamageFormula, data.DamageType, data.DamageAbility, data.DamageAbilityModifier,
            data.DamageModifiers, data.ExtraDamage);

    internal static IReadOnlyList<DamagePartView> Parts(ICharacter caster, ICharacter target, SavePreviewData data)
        => Build(caster, target, data.DamageFormula, data.DamageType, null, 0, data.DamageModifiers, data.ExtraDamage);

    private static IReadOnlyList<DamagePartView> Build(ICharacter attacker, ICharacter target, string? formula, DamageType type,
        AbilityScore? ability, int abilityModifier, IEnumerable<ConditionModifier> modifiers, IEnumerable<BonusDamageLogEntry> extras)
    {
        var parts = new List<DamagePartView>();
        if (string.IsNullOrEmpty(formula)) return parts;
        if (abilityModifier != 0)
            parts.Add(new(ability is { } a ? a.ToString()[..3] : "Ability", $"{abilityModifier:+0;-0}"));
        foreach (var chip in ModifierBreakdown.FromEngine(attacker, modifiers))
            parts.Add(new(chip.Label, $"{chip.Value:+0;-0}", chip.IconKey));
        var types = new HashSet<DamageType> { type };
        foreach (var extra in extras)
        {
            string amount = extra.Dice != null
                ? new DiceFormula(extra.Dice.NumberOfDice, extra.Dice.DieSize, extra.Dice.Modifier + extra.FlatBonus).ToString()
                : extra.FlatBonus.ToString();
            parts.Add(new(extra.Source ?? "Extra", $"+{amount} {TypeName(extra.Type)}"));
            types.Add(extra.Type == DamageType.Precision ? type : extra.Type);
        }
        var knowledge = BestiaryGate.KnowledgeOf(attacker);
        if (target.DefenseProfile is { } defense)
            foreach (var each in types)
            {
                if (defense.GetWeakness(each) is > 0 and var weakness && BestiaryGate.Known(knowledge, target, CreatureKnowledgeField.Weaknesses))
                    parts.Add(new("Weakness", $"+{weakness} {TypeName(each)}"));
                if (defense.GetResistance(each) is > 0 and var resistance && BestiaryGate.Known(knowledge, target, CreatureKnowledgeField.Resistances))
                    parts.Add(new("Resistance", $"-{resistance} {TypeName(each)}"));
            }
        return parts;
    }

    private static string TypeName(DamageType type) => type.ToString().ToLowerInvariant();
}

/// <summary>One part of a forecast's damage: its source and its amount ("+1 fire", "+1d6 precision", "-1").</summary>
public sealed record DamagePartView(string Label, string Amount, string IconKey = "")
{
    public string Text => $"{Label} {Amount}";
}
