using System.Collections.Generic;
using System.Linq;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Heightening;

namespace Ungilded.Data;

/// <summary>Spell rows read from Core data: duration, the condition list per degree and heightening.</summary>
public static partial class ActionDetails
{
    private static readonly (DegreeOfSuccess Degree, string Label)[] ConditionDegrees =
    [
        (DegreeOfSuccess.Success, "Success"),
        (DegreeOfSuccess.Failure, "Failure"),
        (DegreeOfSuccess.CriticalFailure, "Critical failure"),
    ];

    private static void AddDegreeRows(List<ActionDetailField> fields, SpellDefinition spell, int rank, SpellCostVariant? variant)
    {
        var effects = SpellHeightening.ConditionEffectsAt(spell, rank, variant)
            .Where(effect => effect?.Condition != null || effect?.PersistentDamageDice != null).ToList();
        if (effects.Count == 0) return;
        var rows = ConditionDegrees.Select(d => (d.Label, Parts: effects.SelectMany(e => DegreeParts(spell, e, d.Degree, rank)).ToList()))
            .Where(row => row.Parts.Count > 0).ToList();
        if (rows.Count == 0) return;
        if (spell.DefenseType == SpellDefenseType.Save && !spell.IsDamaging) Add(fields, "Critical success", "Unaffected");
        foreach (var (label, parts) in rows) Add(fields, label, string.Join(", ", parts));
    }

    private static IEnumerable<string> DegreeParts(SpellDefinition spell, SpellConditionEffect effect, DegreeOfSuccess degree, int rank)
    {
        if (degree == DegreeOfSuccess.Success && effect.SuccessCondition != null)
            yield return ConditionText(effect.SuccessCondition, effect.SuccessConditionValue,
                ConditionDuration(effect.SuccessConditionDurationKind, effect.SuccessConditionDuration));
        int value = degree switch
        {
            DegreeOfSuccess.Success => effect.ValueOnSuccess,
            DegreeOfSuccess.Failure => effect.ValueOnFailure,
            _ => effect.ValueOnCritFailure,
        };
        if (value <= 0) yield break;
        var kind = effect.GetDurationKind(degree);
        // A condition that drops by itself (frightened) shows no encounter-long cap.
        string duration = kind == SpellConditionDuration.Encounter && effect.Condition?.AutoDecrement == true ? ""
            : ConditionDuration(kind, effect.GetDuration(degree));
        var persistent = SpellHeightening.PersistentDiceAt(spell, effect, rank);
        if (persistent != null)
        {
            if (degree == DegreeOfSuccess.CriticalFailure)
                persistent = new DiceFormula(persistent.NumberOfDice * 2, persistent.DieSize, persistent.Modifier * 2);
            yield return $"{persistent} persistent {DamageTypeText(effect.ConditionDamageType)}";
        }
        else if (effect.Condition != null) yield return ConditionText(effect.Condition, value, duration);
        if (degree == DegreeOfSuccess.CriticalFailure && effect.CritFailureExtraCondition != null)
            yield return ConditionText(effect.CritFailureExtraCondition, effect.CritFailureExtraValue, duration);
    }

    private static string ConditionText(PF2e.Conditions.ConditionDefinition condition, int value, string duration)
    {
        string name = condition.DisplayName ?? "";
        if (condition.HasValue && value > 0) name += $" {value}";
        return duration.Length > 0 ? $"{name} {duration}" : name;
    }

    private static string ConditionDuration(SpellConditionDuration kind, int count) => kind switch
    {
        SpellConditionDuration.Rounds or SpellConditionDuration.Default when count > 0 => $"for {Count(count, "round")}",
        SpellConditionDuration.Minutes when count > 0 => $"for {Count(count, "minute")}",
        SpellConditionDuration.UntilTargetTurnEnd => "until the end of its next turn",
        SpellConditionDuration.UntilTargetTurnStart => "until the start of its next turn",
        SpellConditionDuration.UntilCasterTurnEnd => "until the end of your next turn",
        SpellConditionDuration.Encounter => "for the encounter",
        _ => "",
    };

    private static string SpellDurationText(SpellDefinition spell, int rank)
    {
        var (duration, value) = SpellHeightening.DurationAt(spell, rank);
        return duration switch
        {
            SpellDuration.Rounds => value > 0 ? Rounds(value) : "",
            SpellDuration.Minutes => Count(value > 0 ? value : 1, "minute"),
            SpellDuration.Hours => Count(value > 0 ? value : 1, "hour"),
            SpellDuration.Sustained => value > 0 ? $"Sustained up to {Rounds(value)}" : "Sustained",
            SpellDuration.UntilDailyPreparations => "Until your next daily preparations",
            SpellDuration.Unlimited => "Unlimited",
            _ => "",
        };
    }

    /// <summary>Whole minutes read as minutes: 10 rounds is "1 minute".</summary>
    private static string Rounds(int rounds) => rounds % 10 == 0 ? Count(rounds / 10, "minute") : Count(rounds, "round");

    private static string Count(int count, string unit) => count == 1 ? $"1 {unit}" : $"{count} {unit}s";

    private static string HeightenedText(SpellDefinition spell)
    {
        var lines = new List<string>();
        if (spell.HeightenIncrement > 0)
        {
            var parts = new List<string>();
            if (spell.HeightenBonusDamage is { NumberOfDice: > 0 } damage) parts.Add($"+{damage} damage");
            if (spell.HeightenBonusHealing is { NumberOfDice: > 0 } healing) parts.Add($"+{healing} healing");
            if (spell.HeightenAreaGrowthFeet > 0) parts.Add($"+{spell.HeightenAreaGrowthFeet} ft area");
            foreach (var effect in spell.ConditionEffects)
                if (effect?.HeightenPersistentDice is { NumberOfDice: > 0 } dice) parts.Add($"+{dice} persistent damage");
            if (parts.Count > 0)
                lines.Add($"(+{spell.HeightenIncrement}) {string.Join(", ", parts)}");
        }
        foreach (var entry in spell.FixedHeightening.Where(e => e != null).OrderBy(e => e.Rank))
        {
            var parts = new List<string>();
            if (entry.Damage != null) parts.Add($"{entry.Damage} damage");
            if (entry.Healing != null) parts.Add($"{entry.Healing} healing");
            if (entry.MaxTargets > 0) parts.Add(Count(entry.MaxTargets, "target"));
            if (entry.RangeInFeet > 0) parts.Add($"range {Feet(entry.RangeInFeet)}");
            if (entry.Area != null) parts.Add(AreaText(entry.Area));
            if (entry.Duration is { } duration && duration != SpellDuration.Instantaneous)
                parts.Add(duration == SpellDuration.Rounds ? Rounds(entry.DurationValue) : Count(entry.DurationValue, duration.ToString().ToLowerInvariant().TrimEnd('s')));
            if (parts.Count > 0) lines.Add($"(rank {entry.Rank}) {string.Join(", ", parts)}");
        }
        return string.Join("; ", lines);
    }
}
