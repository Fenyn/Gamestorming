using System.Collections.Generic;
using Godot;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Tutorial;

/// <summary>
/// Turns an intended degree of success into the d20 that produces it, so an encounter script can
/// say "this strike hits" without picking numbers by hand. The roll is the middle of the d20
/// values that give the degree once natural 1 and 20 are applied: a plain hit sits clear of the
/// crit band. Bonuses are read when called, so call right before the action. Nothing here throws:
/// a degree no d20 can give returns null with a warning, and the roll stays live.
/// </summary>
internal static class TutorialDice
{
    internal static int? ForStrike(ICharacter attacker, ICharacter target, DegreeOfSuccess degree)
    {
        WarnIfFlatCheck(attacker, target);
        var ctx = AttackResolver.PreviewStrike(attacker, target,
            creatureStrikeIndex: StrikeActions.CreatureStrikeIndex(attacker));
        return ForCheck(ctx.EffectiveBonus, ctx.TargetAC, degree);
    }

    internal static int? ForSkill(ICharacter actor, ICharacter target, string actionId, DegreeOfSuccess degree)
    {
        if (SkillActions.ResolveOwnedAction(actor, actionId) is not SkillActionBase skill)
        {
            GD.PushWarning($"[TutorialDice] '{actionId}' is not a skill check action of {actor.Name}; the roll stays live.");
            return null;
        }
        var check = CombatPreviewCalculator.CalculateSkillCheckPreview(actor, target, skill);
        return ForCheck(check.TotalBonus, check.DC, degree);
    }

    /// <summary>The middle d20 that gives the degree, or null when none can, for example a critical
    /// failure against a DC the modifier always beats by 10.</summary>
    internal static int? ForCheck(int modifier, int dc, DegreeOfSuccess degree)
    {
        var rolls = new List<int>();
        for (int d20 = 1; d20 <= 20; d20++)
            if (DegreeOfSuccessCalculator.Calculate(d20, dc, modifier) == degree) rolls.Add(d20);
        if (rolls.Count == 0)
        {
            GD.PushWarning($"[TutorialDice] no d20 gives {degree} at {modifier:+0;-0;0} against DC {dc}; the roll stays live.");
            return null;
        }
        return rolls[(rolls.Count - 1) / 2];
    }

    /// <summary>
    /// A flat check before the attack (concealment, dazzled, blinded, hidden, a condition's action
    /// check) would take the forced d20 first. The Prologue has none; an error marks the script fault.
    /// </summary>
    internal static void WarnIfFlatCheck(ICharacter attacker, ICharacter target)
    {
        if (FlatCheckBefore(attacker, target) is { } reason)
            GD.PushError($"[TutorialDice] {attacker.Name} vs {target.Name}: a flat check ({reason}) would take the forced d20.");
    }

    internal static string? FlatCheckBefore(ICharacter attacker, ICharacter target)
    {
        var mine = attacker.Conditions;
        if (mine != null)
        {
            if (mine.HasCondition(Condition.Dazzled)) return "dazzled";
            if (mine.HasCondition(Condition.Blinded)) return "blinded";
            foreach (var c in mine.GetAllConditions())
                if (c.Definition.ActionFlatCheckDC > 0 && !c.Definition.ActionFlatCheckSpellcastingOnly)
                    return c.Definition.DisplayName;
        }
        var theirs = target.Conditions;
        if (theirs?.HasCondition(Condition.Concealed) == true) return "concealed";
        switch (DetectionRules.StateOf(attacker, target))
        {
            case DetectionState.Hidden: return "hidden";
            case >= DetectionState.Undetected: return "undetected";
        }
        if (theirs?.HasCondition(Condition.Invisible) == true) return "invisible";
        if (TileEffectRules.GetZoneConcealmentDC(target.GridPosition) > 0) return "zone concealment";
        if (VisionRules.Evaluate(attacker, target).Reason is { } light) return light;
        return null;
    }
}
