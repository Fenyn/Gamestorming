using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Builds the typed <see cref="Forecast"/> the forecast card draws from Core's previews, masked through
/// <see cref="BestiaryGate"/> by the journal of the actor's encounter. Core computes every number (the four
/// degrees with the flat check and the Sneak gate folded in, the d20 face needed, damage after defences, the
/// crit range, per-degree effects); this class only picks what the bestiary lets the player see and labels
/// it. Call inside <see cref="PlayerActionExecutor.Query{T}"/>.
/// </summary>
internal static partial class ForecastBuilder
{
    /// <summary>A Strike with the held or the given weapon; null when the actor cannot Strike the target.</summary>
    public static Forecast? Strike(PlayerActionExecutor exec, ICharacter actor, ICharacter target, WeaponInstance? weapon = null)
        => exec.GetAttackPreview(actor, target, weapon) is { } data ? Attack(actor, target, data) : null;

    /// <summary>A Strike, a bomb or a spell attack from Core's attack preview. <paramref name="header"/> replaces
    /// the weapon's name in the header (the action that makes the Strike).</summary>
    public static Forecast Attack(ICharacter actor, ICharacter target, AttackPreviewData data, string? header = null)
    {
        var warnings = new List<Warning>();
        var rolls = new List<RollStep>();
        RollStep? gate = null;
        if (data.GateCheck is { } check)
        {
            gate = CheckStep(actor, target, check, "Sneak", "Perc", CreatureKnowledgeField.Perception, 0, warnings, flagMap: false);
            rolls.Add(gate);
        }
        rolls.Add(AttackStep(actor, target, data, gate, rolls.Count, warnings));
        return new Forecast(header ?? data.WeaponName, target.Name, rolls, Damage(actor, target, data), warnings)
        {
            TargetId = target.UniqueId,
            Hp = HpLoss(actor, target, DamageRange(actor, target, data)),
        };
    }

    /// <summary>A skill action, an action that opens with a Strike (from <paramref name="strikeFrom"/> with
    /// <paramref name="weapon"/>), or an action with no roll.</summary>
    public static Forecast? Ability(ICharacter actor, ICharacter target, BaseAction action,
        PF2e.Vector2Int? strikeFrom = null, WeaponInstance? weapon = null)
    {
        if (action is SkillActionBase skill)
            return CombatPreviewCalculator.CalculateSkillCheckPreview(actor, target, skill) is { } check ? Skill(actor, target, skill, check) : null;
        return OpeningStrike(actor, target, action, strikeFrom, weapon) ?? NoRoll(actor, target, action);
    }

    /// <summary>The forecast of the action's first Strike from <paramref name="strikeFrom"/>, led by the Sneak it
    /// waits on; null when the action makes no Strike there.</summary>
    public static Forecast? OpeningStrike(ICharacter actor, ICharacter target, BaseAction action,
        PF2e.Vector2Int? strikeFrom = null, WeaponInstance? weapon = null)
    {
        var opening = CombatPreviewCalculator.CalculateOpeningStrikePreview(actor, target, action, strikeFrom, weapon);
        if (opening == null && SkillActionCatalog.IdForGrantedAction(action) is { } id && SkillActionCatalog.Get(id)?.OpeningStrike == true)
            opening = CombatPreviewCalculator.CalculateAttackPreview(actor, target, weapon);
        return opening == null ? null : Attack(actor, target, opening, action.ActionName) with { Hover = OpeningHover(actor, opening) };
    }

    public static Forecast Skill(ICharacter actor, ICharacter target, SkillActionBase skill, SkillCheckPreviewData check)
    {
        var warnings = new List<Warning>();
        var field = BestiaryGate.DefenceField(skill);
        var step = CheckStep(actor, target, check, check.SkillName, Short(check.DefenseLabel), field, 0, warnings, flagMap: true);
        return new Forecast(skill.ActionName, target.Name, new[] { step }, Immune(actor, target, skill) ?? SkillResult(actor, target, skill), warnings)
        {
            TargetId = target.UniqueId,
        };
    }

    /// <summary>An action that rolls nothing: its primary effect when it names one, its description as the hover.</summary>
    private static Forecast NoRoll(ICharacter actor, ICharacter target, BaseAction action)
    {
        var result = Immune(actor, target, action);
        if (result == null && action.PrimaryEffect is { } condition
            && PF2e.Conditions.ConditionDatabase.Instance?.GetCondition(condition) is { } def)
            result = new ResultBlock(null, null, Array.Empty<ResultPart>(), null, def.DisplayName, action.ActionName, EffectCaption, false);
        return new Forecast(action.ActionName, target.Name, Array.Empty<RollStep>(), result, Array.Empty<Warning>())
        {
            TargetId = target.UniqueId,
            Hover = string.IsNullOrEmpty(action.Description) ? null : action.Description,
        };
    }

    /// <summary>The forecast at <paramref name="shown"/> with every creature's own behind it.</summary>
    public static Forecast Group(IReadOnlyList<Forecast> each, int shown)
        => each.Count < 2 ? each[shown] : each[shown] with { OtherTargets = each.Count - 1, Targets = each };

    private static RollStep AttackStep(ICharacter actor, ICharacter target, AttackPreviewData data, RollStep? gate, int row,
        List<Warning> warnings)
    {
        bool known = BestiaryGate.Known(BestiaryGate.KnowledgeOf(actor), target, CreatureKnowledgeField.AC);
        var mods = ForecastModifiers.Attack(actor, target, data);
        int own = ModifierBreakdown.FromEngine(actor, data.AttackModifiers).Count;
        int baseAc = data.TargetAC + mods.Skip(own).Sum(m => m.Value);
        bool enemy = actor.TeamId != 1;
        // A Strike's crit failure does nothing a failure does not, so it folds into the failure.
        var ifGatePasses = Bands.From(data.DegreesIfGatePasses, enemy).CritFailureAsFailure();
        var bands = Bands.From(data.Degrees, enemy).CritFailureAsFailure();
        bool open = known && (gate == null || gate.Chance != null);
        FlatCheckInfo? flat = data.FlatCheckDC > 1 && FlatCheckText.Tag(data.FlatCheckDC) is { } tag
            ? new FlatCheckInfo(tag, data.FlatCheckChance, FlatCheckText.Note(data.FlatCheckDC, data.FlatCheckReason)) : null;
        var ledger = new RollLedger("Attack", data.TotalAttackBonus - mods.Take(own).Sum(m => m.Value), "AC", known ? baseAc : null,
            mods.Select(m => new LedgerMod(m.Label, m.Value)).ToList(), known && data.SuccessFace > 0 ? data.SuccessFace : null,
            known ? ifGatePasses : null, RollSide.Attack, flat,
            gate != null ? new Gate(gate.Label, open ? ifGatePasses.SuccessOrBetter : null) : null);
        AddAttackWarnings(data, row, flat, warnings);
        return new RollStep(gate == null ? HitLabel : ThenStrikeLabel, $"vs AC {BestiaryGate.Value(data.TargetAC, known)}",
            open ? bands.SuccessOrBetter : null, open ? bands : null, ledger, gate?.Label, data.TotalAttackBonus);
    }

    private static RollStep CheckStep(ICharacter actor, ICharacter target, SkillCheckPreviewData check, string label, string defence,
        CreatureKnowledgeField? field, int row, List<Warning> warnings, bool flagMap)
    {
        bool known = target.TeamId == actor.TeamId || field is { } f && BestiaryGate.Known(BestiaryGate.KnowledgeOf(actor), target, f);
        bool shown = known || check.AutoFailReason != null;
        var mods = ForecastModifiers.Check(actor, target, check);
        int own = ModifierBreakdown.FromEngine(actor, check.CheckModifiers).Count;
        int baseDc = check.DC + mods.Skip(own).Sum(m => m.Value);
        var bands = Bands.From(check.Degrees, actor.TeamId != 1);
        var ledger = new RollLedger(check.SkillName, check.TotalBonus - mods.Take(own).Sum(m => m.Value), $"{defence} DC",
            known ? baseDc : null, mods.Select(m => new LedgerMod(m.Label, m.Value)).ToList(),
            known && check.SuccessFace > 0 ? check.SuccessFace : null, shown ? bands : null, RollSide.Check);
        if (flagMap && check.MAP != 0)
            warnings.Add(new Warning(WarningKind.Map, $"MAP {Penalty(check.MAP):+0;-0}", row, MapHover(Penalty(check.MAP))));
        string dc = BestiaryGate.Value(check.DC, known);
        string dcText = defence == "DC" ? $"vs DC {dc}" : $"vs {defence} {dc}";
        return new RollStep(label, dcText, shown ? bands.SuccessOrBetter : null, shown ? bands : null, ledger, null, check.TotalBonus);
    }

    /// <summary>Where the opening Strike comes from and how it counts for MAP, for the card's hover.</summary>
    private static string? OpeningHover(ICharacter actor, AttackPreviewData opening)
    {
        var lines = new List<string>();
        if (opening.AttackerOrigin is { } from && from != actor.GridPosition) lines.Add("The Strike comes from the square the action moves you to.");
        if (opening.NoMapOnFailure) lines.Add("A failure does not add to MAP.");
        else if (opening.MapAttacks > 1) lines.Add($"It counts as {opening.MapAttacks} attacks for MAP.");
        return lines.Count == 0 ? null : string.Join(" ", lines);
    }

    /// <summary>A penalty as a negative number, whichever sign Core stores it with.</summary>
    private static int Penalty(int map) => -Math.Abs(map);

    private static string Short(string defenceLabel) => defenceLabel switch
    {
        "Fortitude" => "Fort",
        "Reflex" => "Ref",
        "Perception" => "Perc",
        _ => defenceLabel,
    };

    private const string HitLabel = "Hit";
    private const string ThenStrikeLabel = "then Strike";
    internal const string DamageCaption = "Damage";
    internal const string EffectCaption = "Effect";
    internal const string HealingCaption = "Healing";
}
