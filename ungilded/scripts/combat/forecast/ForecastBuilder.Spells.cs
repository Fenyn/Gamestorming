using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Utilities;
using PF2e.Spellcasting.Summoning.Extra;

namespace Ungilded.Combat;

internal static partial class ForecastBuilder
{
    /// <summary>A spell against one creature: a spell attack, a save, or a spell with no roll (a heal, an
    /// automatic hit).</summary>
    public static Forecast Spell(ICharacter actor, ICharacter target, SpellCastAction spell, SpellCostVariant? variant = null)
    {
        var forecast = SpellByRoll(actor, target, spell, variant);
        return CarrierDelivery.Carries(actor, spell, target, variant) ? forecast with { Action = $"{forecast.Action}, Ghostly Carrier" } : forecast;
    }

    private static Forecast SpellByRoll(ICharacter actor, ICharacter target, SpellCastAction spell, SpellCostVariant? variant)
    {
        if (SpellshapeRules.Preview(actor, spell, target, variant)?.ReplacesEffects == true)
            return Save(actor, target, spell, variant);
        // Heal and harm heal a creature their energy restores; only the creatures it damages roll.
        if (spell.Spell.VitalityVoid != VitalityVoidSpell.None && VitalityVoidRules.Heals(spell.Spell.VitalityVoid, target))
            return NoRollSpell(actor, target, spell, variant);
        if (Immune(actor, target, spell) is { } immune)
            return new Forecast(spell.ActionName, target.Name, Array.Empty<RollStep>(), immune, Array.Empty<Warning>()) { TargetId = target.UniqueId };
        if (spell.Spell.DefenseType == SpellDefenseType.SpellAttack)
            return Attack(actor, target, CombatPreviewCalculator.CalculateSpellAttackPreview(actor, target, spell), spell.ActionName);
        if (spell.Spell.DefenseType is SpellDefenseType.BasicSave or SpellDefenseType.Save)
            return Save(actor, target, spell, variant);
        return NoRollSpell(actor, target, spell, variant);
    }

    private static Forecast Save(ICharacter caster, ICharacter target, SpellCastAction spell, SpellCostVariant? variant)
    {
        var save = CombatPreviewCalculator.CalculateSavePreview(caster, target, spell);
        var shape = SpellshapeRules.Preview(caster, spell, target, variant);
        if (save.ReplacesNormalEffects && !save.CanAffectTarget)
            return new Forecast(save.EffectName, target.Name, Array.Empty<RollStep>(), null, Array.Empty<Warning>())
                { TargetId = target.UniqueId, Hover = "This target cannot be affected." };
        var effectiveSave = shape?.SaveType ?? spell.Spell.SaveType;
        bool Known(ICharacter creature) => creature.TeamId == caster.TeamId
            || BestiaryGate.Known(BestiaryGate.KnowledgeOf(caster), creature, BestiaryGate.SaveField(effectiveSave));
        bool known = Known(target) && (shape?.AdditionalSaver == null || Known(shape.AdditionalSaver));
        var mods = ForecastModifiers.Save(caster, target, save);
        int own = ModifierBreakdown.FromEngine(caster, save.DCModifiers).Count;
        // The target rolls, so the strip runs in the target's zone order and the caster's chance is its failure.
        var bands = Bands.From(save.Degrees, target.TeamId != 1);
        var ledger = new RollLedger(SpellDcLabel, save.SpellDC - mods.Take(own).Sum(m => m.Value),
            save.SaveName, known ? save.SaveBonus + mods.Skip(own).Sum(m => m.Value) : null,
            mods.Select(m => new LedgerMod(m.Label, m.Value)).ToList(), known && shape?.AdditionalSaver == null && save.SuccessFace > 0 ? save.SuccessFace : null,
            known ? bands : null, RollSide.Save);
        var step = new RollStep($"{save.SaveName} {(shape?.AdditionalSaver == null ? "save" : "saves")}", $"DC {save.SpellDC}", known ? bands.FailureOrWorse : null,
            known ? bands : null, ledger, null, save.SpellDC);
        var result = SaveResult(caster, target, spell, variant, save, known ? bands : null, out var failure);
        return new Forecast(save.ReplacesNormalEffects ? save.EffectName : spell.ActionName, target.Name, new[] { step }, result, Array.Empty<Warning>())
        {
            TargetId = target.UniqueId,
            Hp = failure is { } range ? HpLoss(caster, target, range) : null,
        };
    }

    /// <summary>Each degree of the target's save in its zone order, with only the conditions that change the
    /// target, and the damage at each degree after its known defences.</summary>
    private static ResultBlock? SaveResult(ICharacter caster, ICharacter target, SpellCastAction spell, SpellCostVariant? variant,
        SavePreviewData save, Bands? bands, out DamageRange? failure)
    {
        var perDegree = PerDegree(spell.PreviewDegreeEffects(caster, target, variant, hidesOwnImmunities: !ImmunitiesKnown(caster, target)));
        bool damaging = !string.IsNullOrEmpty(save.DamageFormula);
        bool hasEffect = perDegree.Any(e => e != null);
        failure = null;
        if (!damaging && !hasEffect) return null;
        var parts = new List<ResultPart>();
        if (damaging)
        {
            parts.AddRange(ForecastDamage.Parts(caster, target, save).Select(p => new ResultPart(p.Label, p.Amount)));
            var byDegree = DefencesKnown(caster, target) ? save.DamageAfterDefencesByDegree : save.DamageByDegree;
            for (int zone = 0; zone < byDegree.Length; zone++)
                if (!byDegree[zone].IsEmpty) parts.Add(new(SaveDegreeWords[zone], ForecastText.Range(byDegree[zone].Min, byDegree[zone].Max)));
            failure = byDegree[(int)DegreeOfSuccess.Failure];
        }
        // The most likely failing degree: zone 0 (crit failure) or zone 1 (failure).
        int likely = bands == null || bands.Failure >= bands.CritFailure ? 1 : 0;
        string? effect = perDegree[likely]?.Full ?? perDegree[1 - likely]?.Full;
        return new ResultBlock(failure?.Min, failure?.Max, parts, perDegree, damaging ? null : effect, $"{save.SaveName} save",
            damaging ? DamageCaption : EffectCaption, LabelStrip: hasEffect, save.DamageFormula ?? "")
            { Type = damaging ? SpellType(spell, variant) : "" };
    }

    /// <summary>A spell that rolls nothing: its healing or its damage as a range, and the HP bars' change.</summary>
    private static Forecast NoRollSpell(ICharacter actor, ICharacter target, SpellCastAction spell, SpellCostVariant? variant)
    {
        int rank = spell.GetCastLevel(actor);
        bool healing = spell.Spell.IsHealing;
        var formula = healing
            ? variant?.GetEffectiveHealing(spell.Spell, rank) ?? spell.Spell.GetEffectiveHealing(rank)
            : spell.Spell.IsDamaging ? variant?.GetEffectiveDamage(spell.Spell, rank) ?? spell.Spell.GetEffectiveDamage(rank) : null;
        var forecast = new Forecast(spell.ActionName, target.Name, Array.Empty<RollStep>(), null, Array.Empty<Warning>())
        {
            TargetId = target.UniqueId,
            Hover = string.IsNullOrEmpty(spell.Description) ? null : spell.Description,
        };
        if (formula == null) return forecast;
        int bonus = healing ? spell.Spell.BonusFlatHealing : 0;
        var range = new DamageRange(formula.GetMinimum() + bonus, formula.GetMaximum() + bonus);
        string caption = healing ? HealingCaption : DamageCaption;
        var parts = new[] { new ResultPart(caption, formula.ToString() + (bonus > 0 ? $"+{bonus}" : "")) };
        return forecast with
        {
            Result = new ResultBlock(range.Min, range.Max, parts, null, null, spell.ActionName, caption, false, formula.ToString())
                { Type = healing ? "" : SpellType(spell, variant) },
            Hp = HpChangeOf(actor, target, range, healing),
        };
    }

    private static string SpellType(SpellCastAction spell, SpellCostVariant? variant)
        => TypeName(variant?.DamageTypeOverride ?? spell.Spell.DamageType);

    /// <summary>The target's save degrees by zone, crit failure first.</summary>
    private static IReadOnlyList<string> SaveDegreeWords => new[] { "Crit fail", "Failure", "Success", "Crit success" };

    private const string SpellDcLabel = "Spell DC";
}
