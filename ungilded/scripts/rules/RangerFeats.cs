using System;
using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Reactions;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>The ranger's low-level class feats.</summary>
internal static class RangerFeats
{
    internal static readonly IReadOnlyList<FeatActionSpec> Actions =
    [
        new("hunted-shot", "Hunted Shot", 1, "Make two Strikes against your hunted prey with a ranged weapon that has reload 0. Two hits combine their damage for resistances and weaknesses.")
        {
            Traits = [TraitIds.Flourish], Reach = actor => WeaponRangeRules.RangeTiles(actor, WeaponAttackCalculator.ResolveWeapon(actor)),
            Allowed = (actor, target) => Bow(actor) != null && IsPrey(actor, target),
            Strike = (action, actor, _) => new StrikeRequest { Source = action, Weapon = Bow(actor), MapAttacks = 2 },
            Choose = (action, _, actor, target) => FeatActions.Ready(_ => TwinStrikes.Resolve(actor, target, Bow(actor)!, Bow(actor)!, action)),
        },
        new("twin-takedown", "Twin Takedown", 1, "Strike your hunted prey once with each of two melee weapons you hold. Two hits combine their damage for resistances and weaknesses.")
        {
            Traits = [TraitIds.Flourish],
            Reach = actor => Pair(actor) is { } pair ? Math.Min(WeaponRangeRules.RangeTiles(actor, pair.Main), WeaponRangeRules.RangeTiles(actor, pair.Off)) : 0,
            Allowed = (actor, target) => Pair(actor) != null && IsPrey(actor, target),
            Strike = (action, actor, _) => new StrikeRequest { Source = action, Weapon = Pair(actor)?.Main, MapAttacks = 2 },
            Choose = (action, _, actor, target) => FeatActions.Ready(_ => TwinStrikes.Resolve(actor, target, Pair(actor)!.Value.Main, Pair(actor)!.Value.Off, action)),
        },
    ];

    internal static bool IsPrey(ICharacter ranger, ICharacter? target)
        => WayfarerFeature.State(ranger).Prey is { } prey && (target == null || target == prey);

    private static WeaponInstance? Bow(ICharacter actor)
        => WeaponAttackCalculator.ResolveWeapon(actor) is { IsMelee: false, Reload: 0 } weapon ? weapon : null;

    private static (WeaponInstance Main, WeaponInstance Off)? Pair(ICharacter actor)
        => actor.Equipment is { MainHandWeapon: { IsMelee: true } main, OffHandWeapon: { IsMelee: true } off } ? (main, off) : null;
}

/// <summary>Disrupt Prey: a Stand Still that answers only the hunted prey, and its manipulate actions too.</summary>
public sealed class DisruptPreyFeat : EncounterBoundFeature, IMovementReaction, IActionReaction
{
    public int ReactionPriority => 0;

    public bool IsEligible(ICharacter ranger) => ranger.Actions.ReactionAvailable && ranger.Conditions?.AreReactionsBlocked() != true && FlankingRules.CanAttack(ranger);

    public bool Watches(ICharacter ranger, ICharacter foe) => WayfarerFeature.State(ranger).Prey == foe;

    public int GetReachTiles(ICharacter ranger) => MeleeThreatHelper.TryGetMeleeThreatReach(ranger, out int reach) ? reach : 1;

    bool IActionReaction.Answers(ActionReactionKind kind) => kind == ActionReactionKind.Manipulate;

    public bool ShouldAIUse(ICharacter ranger, ICharacter foe) => true;

    public ReactionPromptInfo GetPromptInfo(ICharacter ranger, ICharacter foe) => new() { Title = "Disrupt Prey", Style = ReactionPromptStyle.AttackPreview };

    public void Execute(ICharacter ranger, ICharacter mover, BeforeMoveEventArgs args)
        => Strike(ranger, mover, disrupts => { if (disrupts) args.Cancelled = true; }, () => args.Cancelled = true);

    public void Execute(ICharacter ranger, ICharacter actor, Action<bool> onResult)
        => Strike(ranger, actor, disrupts => onResult(disrupts && !Prevented(ranger, actor)), null);

    /// <summary>Whether a feature such as Steady Spellcasting keeps the action going.</summary>
    private bool Prevented(ICharacter ranger, ICharacter actor)
    {
        var disruption = new DisruptionContext { Target = actor, Source = ranger, Cause = DisruptionCause.ReactiveStrike, TriggeringAction = Owner(ranger).Reactions.TriggeringAction };
        actor.RuleEvents?.Publish(disruption);
        return disruption.Prevented;
    }

    private void Strike(ICharacter ranger, ICharacter foe, Action<bool> onComplete, Action? onKill)
    {
        if (!ranger.Actions.TryConsumeReaction()) { onComplete(false); return; }
        Owner(ranger).Reactions.ReactionStrike(ranger, foe, isReactiveStrike: true, onComplete: onComplete, onTargetKilled: onKill);
    }
}
