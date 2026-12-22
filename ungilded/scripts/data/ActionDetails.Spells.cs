using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Heightening;

namespace Ungilded.Data;

public static partial class ActionDetails
{
    /// <summary>Rank is the resolved cast rank. Omitting it shows the source spell's base rank.</summary>
    public static ActionDetail ForSpell(SpellAction action, int variantIndex = -1, int? effectiveRank = null,
        int? healingDieSize = null)
    {
        var spell = action.Spell;
        if (spell == null) throw new ArgumentException("The action has no spell definition.", nameof(action));
        var variants = spell.CostVariants ?? new List<SpellCostVariant>();
        if (variantIndex < -1 || variantIndex >= variants.Count)
            throw new ArgumentOutOfRangeException(nameof(variantIndex));
        var variant = variantIndex >= 0 ? variants[variantIndex] : action.ActiveVariant ?? (variants.Count == 1 ? variants[0] : null);
        int rank = effectiveRank ?? Math.Max(1, spell.SpellLevel);
        var fields = new List<ActionDetailField>();
        Add(fields, "Rank", spell.IsCantrip ? $"Cantrip {rank}" : rank.ToString());
        if (spell.Traditions?.Count > 0) Add(fields, "Traditions", string.Join(", ", spell.Traditions));
        if (spell.IsFocusSpell) Add(fields, "Cost", "1 Focus Point");
        var traits = Traits(action).ToList();
        if (spell.IsCantrip && !traits.Contains("Cantrip")) traits.Add("Cantrip");
        if (spell.IsFocusSpell && !traits.Contains("Focus")) traits.Add("Focus");
        bool allVariants = spell.HasCostVariants && variant == null;
        if (allVariants)
        {
            Add(fields, "Actions", string.Join(", ", variants.Select(v => v.ActionCost).Distinct().Order()));
            foreach (var v in variants)
            {
                string cost = v.ActionCost == 1 ? "1 action" : $"{v.ActionCost} actions";
                var area = v.IsAreaEffect ? SpellHeightening.AreaAt(spell, v.Area, rank) : null;
                int rangeFeet = SpellHeightening.RangeAt(spell, v.RangeInFeet, rank);
                string range = area != null ? AreaText(area) : v.RangeKind == SpellRangeKind.Self ? "Self" : rangeFeet > 0 ? Feet(rangeFeet) : "Touch";
                string targets = v.IsAreaEffect ? v.TargetMode.ToString().ToLowerInvariant()
                    : v.RangeKind == SpellRangeKind.Self ? "Self" : TargetText(v.TargetMode, SpellHeightening.MaxTargetsAt(spell, v.MaxTargets, rank), v.CanTargetSelf);
                var parts = new List<string> { range, targets };
                var healing = v.GetEffectiveHealing(spell, rank);
                var damage = v.GetEffectiveDamage(spell, rank) ?? spell.GetEffectiveDamage(rank);
                if (healing != null) parts.Add($"{HealingText(healing, healingDieSize)} healing");
                if (damage != null) parts.Add($"{SpellDamageText(action, damage, v.DamageTypeOverride ?? spell.DamageType, rank)} damage");
                Add(fields, cost, string.Join("; ", parts));
            }
        }
        else
        {
            var baseArea = variant?.Area ?? action.Area;
            var area = baseArea?.HasArea == true ? SpellHeightening.AreaAt(spell, baseArea, rank) : null;
            int range = SpellHeightening.RangeAt(spell, variant?.RangeInFeet ?? action.RuntimeRangeOverride ?? baseArea?.RangeInFeet ?? 0, rank);
            bool self = (variant?.RangeKind ?? action.RangeKind) == SpellRangeKind.Self;
            if (area != null) Add(fields, "Area", AreaText(area));
            Add(fields, "Range", self || variant?.IsSelfCentered == true ? "Self" : range > 0 ? Feet(range)
                : area != null ? "Self" : "Touch");
            bool isArea = variant?.IsAreaEffect ?? (action.RequiresAreaTarget || area != null);
            int maxTargets = SpellHeightening.MaxTargetsAt(spell, variant?.MaxTargets ?? action.EffectiveMaxTargets, rank);
            Add(fields, "Targets", isArea ? (variant?.TargetMode ?? action.EffectiveTargetMode).ToString()
                : self ? "Self" : TargetText(variant?.TargetMode ?? action.EffectiveTargetMode, maxTargets,
                    variant?.CanTargetSelf ?? action.EffectiveCanTargetSelf));
            var healing = variant?.GetEffectiveHealing(spell, rank) ?? spell.GetEffectiveHealing(rank);
            var damage = variant?.GetEffectiveDamage(spell, rank) ?? spell.GetEffectiveDamage(rank);
            if (healing != null) Add(fields, "Healing", HealingText(healing, healingDieSize));
            if (damage != null) Add(fields, "Damage", SpellDamageText(action, damage, variant?.DamageTypeOverride ?? spell.DamageType, rank));
        }
        Add(fields, "Defense", spell.DefenseType switch
        {
            SpellDefenseType.SpellAttack => "Spell attack vs AC",
            SpellDefenseType.BasicSave => $"Basic {spell.SaveType} save",
            SpellDefenseType.Save => $"{spell.SaveType} save",
            _ => "No attack roll or save",
        });
        Add(fields, "Duration", SpellDurationText(spell, rank));
        AddDegreeRows(fields, spell, rank, allVariants ? null : variant);
        Add(fields, "Heightened", HeightenedText(spell));
        return new()
        {
            Id = action.SpellId ?? ActionId(action), Name = action.ActionName ?? "", Description = action.Description ?? "",
            Use = action.IsReaction ? ActionUseKind.Reaction : action.IsFreeAction ? ActionUseKind.FreeAction : ActionUseKind.Action,
            ActionCost = allVariants || action.IsReaction || action.IsFreeAction ? null : variant?.ActionCost ?? action.ActionCostCount,
            CostRange = allVariants ? (spell.CostVariants.Min(v => v.ActionCost), spell.CostVariants.Max(v => v.ActionCost)) : null,
            Traits = traits, Fields = fields, RulesText = RulesTextCleaner.Clean(SourceRulesText(action), rank),
        };
    }

    /// <summary>The spell's own pack text, else the catalog spell's of the same id or name. Host-built
    /// copies such as the preset and divine font Heal carry none of their own.</summary>
    private static string SourceRulesText(SpellAction action)
    {
        if (!string.IsNullOrEmpty(action.Spell.RulesText)) return action.Spell.RulesText;
        string? name = action.Spell.Identity?.SpellName ?? action.ActionName;
        foreach (var id in new[] { action.SpellId, name?.ToLowerInvariant().Replace(' ', '-') })
            if (!string.IsNullOrEmpty(id) && SpellCatalog.TryCreate(id, out var source)
                && !string.IsNullOrEmpty(source.Spell?.RulesText))
                return source.Spell.RulesText;
        return "";
    }

    public static IReadOnlyList<ActionDetail> ForSpellVariants(SpellAction action, int? effectiveRank = null) =>
        action.Spell.HasCostVariants ? Enumerable.Range(0, action.Spell.CostVariants.Count)
            .Select(i => ForSpell(action, i, effectiveRank)).ToArray() : [ForSpell(action, effectiveRank: effectiveRank)];

    private static string HealingText(DiceFormula formula, int? dieSize) => dieSize.HasValue
        ? new DiceFormula(formula.NumberOfDice, dieSize.Value, formula.Modifier).ToString() : formula.ToString();

    private static string DamageTypeText(DamageType type) => type.ToString().ToLowerInvariant();

    private static string SpellDamageText(SpellAction action, DiceFormula primary, DamageType type, int rank)
    {
        var parts = new List<string> { $"{primary} {DamageTypeText(type)}" };
        if (action is SpellCastAction cast)
            foreach (var partition in cast.AdditionalDamage ?? [])
                if (partition?.GetEffectiveDice(action.Spell, rank) is { } dice)
                    parts.Add($"{dice} {DamageTypeText(partition.Type)}");
        return string.Join(" + ", parts);
    }
}
