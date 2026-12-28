using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;

namespace Ungilded.Combat;

internal static partial class ForecastBuilder
{
    /// <summary>The weapon's dice and every part of the damage line, the plain-hit range and the crit range. Both
    /// ranges include the target's weakness, resistance and immunity once the bestiary knows all three.</summary>
    private static ResultBlock? Damage(ICharacter actor, ICharacter target, AttackPreviewData data)
    {
        if (string.IsNullOrEmpty(data.DamageFormula)) return null;
        var parts = new List<ResultPart>();
        if (!string.IsNullOrEmpty(data.DamageDice))
            parts.Add(new(data.WeaponName, $"{data.DamageDice} {TypeName(data.DamageType)}"));
        parts.AddRange(ForecastDamage.Parts(actor, target, data).Select(p => new ResultPart(p.Label, p.Amount)));
        var hit = DamageRange(actor, target, data);
        parts.Add(new(RangeLabel, ForecastText.Range(hit.Min, hit.Max)));
        var crit = DefencesKnown(actor, target) ? data.CritDamageAfterDefences : data.CritDamage;
        if (!crit.IsEmpty) parts.Add(new(CritLabel, ForecastText.Range(crit.Min, crit.Max)));
        return new ResultBlock(hit.Min, hit.Max, parts, null, null, DamageCaption, DamageCaption, LabelStrip: false, data.DamageFormula ?? "")
            { Type = TypeName(data.DamageType) };
    }

    private static string TypeName(DamageType type) => type.ToString().ToLowerInvariant();

    /// <summary>A plain hit's damage, after the target's defences when the bestiary knows them.</summary>
    private static DamageRange DamageRange(ICharacter actor, ICharacter target, AttackPreviewData data)
        => DefencesKnown(actor, target) && data.DamageMax > 0
            ? data.DamageAfterDefences
            : new DamageRange(data.DamageMin, data.DamageMax);

    /// <summary>The bestiary knows every defence that moves damage: weaknesses, resistances and immunities.</summary>
    private static bool DefencesKnown(ICharacter actor, ICharacter target)
    {
        var knowledge = BestiaryGate.KnowledgeOf(actor);
        return target.TeamId == actor.TeamId
            || BestiaryGate.Known(knowledge, target, CreatureKnowledgeField.Weaknesses)
            && BestiaryGate.Known(knowledge, target, CreatureKnowledgeField.Resistances)
            && BestiaryGate.Known(knowledge, target, CreatureKnowledgeField.Immunities);
    }

    /// <summary>The result against a creature immune to one of the action's traits. An immunity of its stat block counts once the
    /// bestiary knows it; until then the forecast reads as it does for any other creature.</summary>
    private static ResultBlock? Immune(ICharacter actor, ICharacter target, BaseAction action)
        => ImmuneTo(actor, target, action) is { } trait
            ? new ResultBlock(null, null, new[] { new ResultPart(ImmuneLabel, trait) }, null, ImmuneLabel, action.ActionName, EffectCaption, LabelStrip: false)
            : null;

    private static string? ImmuneTo(ICharacter actor, ICharacter target, BaseAction action)
        => target.DefenseProfile?.BlockingTrait(action.Traits, grantedOnly: !ImmunitiesKnown(actor, target));

    private static bool ImmunitiesKnown(ICharacter actor, ICharacter target)
        => target.TeamId == actor.TeamId || BestiaryGate.Known(BestiaryGate.KnowledgeOf(actor), target, CreatureKnowledgeField.Immunities);

    /// <summary>The target's HP loss for the HP bars; null while its HP is masked or nothing is dealt.</summary>
    private static HpChange? HpLoss(ICharacter actor, ICharacter target, DamageRange range)
        => HpChangeOf(actor, target, range, healing: false);

    private static HpChange? HpChangeOf(ICharacter actor, ICharacter target, DamageRange range, bool healing)
    {
        if (target.Health is not { } health || range.Max <= 0 || health.MaxHP <= 0) return null;
        if (target.TeamId != actor.TeamId && !BestiaryGate.Known(BestiaryGate.KnowledgeOf(actor), target, CreatureKnowledgeField.MaxHP))
            return null;
        return new HpChange(target.UniqueId, health.CurrentHP, health.MaxHP, Math.Max(0, range.Min), range.Max, healing);
    }

    /// <summary>What each degree of the skill check does, from Core. The rest value is the success effect.</summary>
    private static ResultBlock? SkillResult(ICharacter actor, ICharacter target, SkillActionBase skill)
    {
        var perDegree = PerDegree(skill.PreviewDegreeEffects(actor, target, hidesOwnImmunities: !ImmunitiesKnown(actor, target)));
        if (perDegree.All(e => e == null)) return null;
        string? rest = perDegree[(int)DegreeOfSuccess.Success]?.Full ?? perDegree[(int)DegreeOfSuccess.CriticalSuccess]?.Full;
        return new ResultBlock(null, null, Array.Empty<ResultPart>(), perDegree, rest, skill.ActionName, EffectCaption, LabelStrip: true);
    }

    /// <summary>Core's per-degree table in zone order (crit failure first).</summary>
    private static DegreeEffect?[] PerDegree(DegreeEffectTable table)
    {
        var result = new DegreeEffect?[4];
        for (int zone = 0; zone < 4; zone++)
        {
            var effects = table.For((DegreeOfSuccess)zone);
            if (effects.Count == 0) continue;
            result[zone] = new DegreeEffect(ShortName(effects[0]) + (effects.Count > 1 ? MoreMark : ""),
                string.Join(", ", effects.Select(FullName)));
        }
        return result;
    }

    /// <summary>"Fr2" for a valued condition, the name for one without a value, "You prone" for the actor.</summary>
    private static string ShortName(PreviewEffect effect)
    {
        if (effect.Condition == null) return effect.Text;
        string name = effect.Condition.HasValue && effect.Value > 0
            ? $"{effect.Condition.DisplayName[..Math.Min(2, effect.Condition.DisplayName.Length)]}{effect.Value}"
            : effect.Condition.DisplayName;
        return effect.Subject == EffectSubject.Actor ? $"{YouPrefix} {name.ToLowerInvariant()}" : name;
    }

    private static string FullName(PreviewEffect effect)
        => effect.Subject == EffectSubject.Actor && effect.Condition != null ? $"{YouPrefix}: {effect.Name}" : effect.Name;

    /// <summary>Warnings from the preview's typed fields. Signs follow the attacker's chance, so cover reads
    /// "Cover -2" beside "MAP -5"; the hover gives the AC side.</summary>
    private static void AddAttackWarnings(AttackPreviewData data, int row, FlatCheckInfo? flat, List<Warning> warnings)
    {
        if (flat != null) warnings.Add(new Warning(WarningKind.FlatCheck, flat.Tag, row, flat.Note ?? flat.Tag));
        if (data.MAP != 0) warnings.Add(new Warning(WarningKind.Map, $"MAP {Penalty(data.MAP):+0;-0}", row, MapHover(Penalty(data.MAP))));
        if (data.CoverBonus > 0)
            warnings.Add(new Warning(WarningKind.Cover, $"Cover {-data.CoverBonus:+0;-0}", row, $"The target has cover: +{data.CoverBonus} to its AC."));
    }

    private static string MapHover(int value) => $"The multiple attack penalty for this attack is {value}.";

    internal const string ImmuneLabel = "Immune";
    private const string RangeLabel = "Range";
    private const string CritLabel = "Crit";
    private const string MoreMark = "+";
    private const string YouPrefix = "You";
}
