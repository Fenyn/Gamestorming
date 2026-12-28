using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Reactions;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>The swashbuckler's finishers and low-level class feats.</summary>
internal static class SwashbucklerFeats
{
    private const string Parry = "extravagant-parry", Unbalancing = "unbalancing-finisher";

    internal static readonly IReadOnlyList<FeatActionSpec> Actions =
    [
        new(Parry, "Extravagant Parry", 1, "Gain +1 circumstance AC until your next turn, or +2 with a free hand or a parry weapon. A Strike that misses you gives you panache until the end of your next turn.")
        {
            Allowed = (actor, _) => HoldsOneHanded(actor) && !SpellEffects.Has(actor, Parry),
            Choose = (_, _, actor, _) => FeatActions.Ready(() => SpellEffects.Apply(new SpellEffectDefinition
            {
                Id = Parry, Name = "Extravagant Parry", Duration = SpellEffectDuration.UntilCasterTurnStart,
                Grants =
                {
                    new ModifierGrant(StatType.AC, ModifierType.Circumstance, 1, (effect, _) => HoldsOneHanded(effect.Owner)),
                    new ModifierGrant(StatType.AC, ModifierType.Circumstance, 2, (effect, _) => HoldsOneHanded(effect.Owner) && ParriesWell(effect.Owner)),
                },
            }, actor, actor)),
            Badge = actor => SpellEffects.Has(actor, Parry) ? "Active" : "",
        },
        new(Unbalancing, "Unbalancing Finisher", 1, "Spend panache on a melee Strike with your finisher damage. If it hits and deals damage, the foe is off-guard until the end of your next turn.")
        {
            Reach = FeatActions.MeleeReach, Traits = ["finisher"],
            Allowed = (actor, _) => CanFinish(actor),
            Strike = (action, _, _) => new StrikeRequest { Source = action },
            Choose = (action, _, actor, target) => FeatActions.Ready(_ => Finish(actor, target, action, onHit: hit =>
            {
                if (hit.DamageResult?.TotalDamage > 0 && target.Health.IsAlive)
                    target.Conditions?.AddCondition(ConditionDatabase.Instance.OffGuard, duration: 2, source: actor, durationTypeOverride: DurationType.SourceTurnEnd);
            })),
            Badge = actor => WayfarerFeature.State(actor) is var state && state.FinisherUsed ? "Spent" : state.Panache ? "Panache" : "No Panache",
        },
        new("even-the-odds", "Even the Odds", 0, "At the start of your turn, while foes flank you, gain panache until the end of this turn. Once per fight.")
        {
            UsesPerEncounter = 1,
            Allowed = (actor, _) => !actor.Combat.HasActedThisTurn && !WayfarerFeature.State(actor).Panache && IsFlanked(actor),
            Choose = (_, _, actor, _) => FeatActions.Ready(() => Panache.Set(actor, true, temporary: true, turns: 0)),
        },
    ];

    internal static bool CanFinish(ICharacter actor) => WayfarerFeature.State(actor) is { Panache: true, FinisherUsed: false };

    /// <summary>Whether the action is a finisher, for the precision damage a forecast shows.</summary>
    internal static bool IsFinisher(BaseAction? action)
        => action is ClassAction { Spec.Id: "confident-finisher" } || action is FeatAction feat && feat.Spec.Traits.Contains("finisher");

    /// <summary>The Strike of a finisher. It spends panache, and no more attacks follow this turn.</summary>
    internal static async Task<ActionExecutionResult> Finish(ICharacter actor, ICharacter target, BaseAction action,
        Action<StrikeContext>? onHit = null, Func<StrikeContext, Task>? onFailure = null)
    {
        var state = WayfarerFeature.State(actor);
        state.ResolvingFinisher = true; state.FinisherKilled = false;
        try
        {
            StrikeContext? failed = null;
            var result = await StrikeExecution.ResolveAsync(done => StrikeResolver.ExecuteStrike(actor, target, action, onHit: strike => { Impress(actor, target); onHit?.Invoke(strike); },
                onMiss: strike => { if (strike.Degree == DegreeOfSuccess.Failure) failed = strike; }, onComplete: done));
            if (failed != null && onFailure != null) await onFailure(failed);
            return result;
        }
        finally
        {
            Panache.Set(actor, state.FinisherKilled && Presets.RosterFeats.Has(actor, FinishingFollowThrough.Id));
            state.ResolvingFinisher = false; state.FinisherUsed = true;
        }
    }

    internal const string Exemplary = "exemplary-finisher";

    /// <summary>Exemplary Finisher of the braggart (level 9): a finisher that hits ends the foe's immunity to Demoralize.</summary>
    private static void Impress(ICharacter actor, ICharacter target)
    {
        string immunity = "demoralize-" + actor.UniqueId;
        if (!Presets.RosterFeats.Has(actor, Exemplary) || !TemporaryImmunityRules.IsImmune(target, immunity)) return;
        var left = TemporaryImmunityRules.Capture(target);
        left.Remove(immunity);
        TemporaryImmunityRules.Restore(target, left);
    }

    private static bool HoldsOneHanded(ICharacter actor) => Held(actor).Any();

    private static IEnumerable<WeaponInstance> Held(ICharacter actor) => HeldWeaponRules.Find(actor, weapon => weapon.Hands == HandRequirement.OneHand);

    private static bool ParriesWell(ICharacter actor) => actor.Appendages?.HasFreeHand == true || Held(actor).Any(weapon => weapon.HasParry);

    private static bool IsFlanked(ICharacter actor) => EncounterRuntime.Of(actor) is { } runtime
        && runtime.World.Registry.All.Any(foe => foe.TeamId != actor.TeamId && foe.Health?.IsAlive == true && FlankingRules.IsFlanking(actor, foe, runtime.World.Registry.All));

    /// <summary>Panache for a foe's miss, from Flashy Dodge or Extravagant Parry.</summary>
    internal static void Missed(ICharacter swashbuckler) => Panache.Set(swashbuckler, true, temporary: true);
}

/// <summary>Extravagant Parry's second half: a Strike that misses the parrying swashbuckler gives panache.</summary>
public sealed class ExtravagantParryFeat : SubscribedFeature<AttackResolvedContext>
{
    protected override int SubscriptionPriority => RuleEventPriority.Final;
    protected override IRuleEventHandler<AttackResolvedContext> CreateHandler(ICharacter character) => new Handler(character);

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<AttackResolvedContext>
    {
        public void HandleEvent(AttackResolvedContext attack)
        {
            if (attack.Target == owner && attack.Strike != null && attack.Degree <= DegreeOfSuccess.Failure && SpellEffects.Has(owner, "extravagant-parry"))
                SwashbucklerFeats.Missed(owner);
        }
    }
}

/// <summary>Flashy Dodge: Nimble Dodge, and panache when the attack misses.</summary>
public sealed class FlashyDodgeFeat : SubscribedFeature<AttackResolvedContext>, IContextDefenseReaction
{
    public int ReactionPriority => 10;
    protected override int SubscriptionPriority => RuleEventPriority.Final;
    protected override IRuleEventHandler<AttackResolvedContext> CreateHandler(ICharacter character) => new Handler(character);

    public bool CanReact(ICharacter defender, StrikeContext attack)
        => defender != null && attack is { Cancelled: false } && attack.Defender == defender && FlankingRules.CanAct(defender)
            && RoguePerceptionRules.CanSee(defender, attack.Attacker) && defender.Actions.ReactionAvailable
            && defender.Conditions?.AreReactionsBlocked() != true && defender.Conditions?.HasCondition(Condition.Encumbered) != true;

    public int GetACBonus(ICharacter defender) => 2;
    public bool ShouldAIUse(ICharacter defender, StrikeContext attack) => true;
    public ReactionPromptInfo GetPromptInfo(ICharacter defender, StrikeContext attack, int bonus) => new()
        { Title = "Flashy Dodge", Description = $"+{bonus} circumstance AC against this attack ({attack.TargetAC} to {attack.TargetAC + bonus}).", Style = ReactionPromptStyle.YesNo };
    public void OnAccepted(ICharacter defender) => defender.Actions.TryConsumeReaction();
    public void OnAccepted(ICharacter defender, StrikeContext attack) { if (TryGetHandler<Handler>(defender, out var handler)) handler.Dodged = attack.Attacker; }

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<AttackResolvedContext>
    {
        internal ICharacter? Dodged;

        public void HandleEvent(AttackResolvedContext attack)
        {
            if (attack.Target != owner || attack.Attacker != Dodged) return;
            Dodged = null;
            if (attack.Degree <= DegreeOfSuccess.Failure) SwashbucklerFeats.Missed(owner);
        }
    }
}

/// <summary>Charmed Life: +2 to one save, and panache when it succeeds.</summary>
public sealed class CharmedLifeFeat : SubscribedFeature<DegreeAdjustmentContext>, ISaveReaction
{
    private const int LeastCharisma = 14;

    public override IEnumerable<string> AdditionalPrerequisiteLabels => ["Charisma +2"];
    protected override string? AdditionalCharacterPrerequisiteError(ICharacter character) => character.Stats?.Charisma >= LeastCharisma ? null : "Requires Charisma +2";

    protected override int SubscriptionPriority => RuleEventPriority.Final;
    protected override IRuleEventHandler<DegreeAdjustmentContext> CreateHandler(ICharacter character) => new Handler(character);

    public bool CanReact(ICharacter saver, BaseAction source) => saver.Actions.ReactionAvailable && saver.Conditions?.AreReactionsBlocked() != true;
    public int GetSaveBonus(ICharacter saver) => 2;
    public bool ShouldAIUse(ICharacter saver, BaseAction source) => true;
    public ReactionPromptInfo GetPromptInfo(ICharacter saver, int bonus) => new()
        { Title = "Charmed Life", Description = $"+{bonus} circumstance to this save. If it succeeds, you gain panache until the end of your next turn.", Style = ReactionPromptStyle.YesNo };
    public void OnAccepted(ICharacter saver)
    {
        if (saver.Actions.TryConsumeReaction() && TryGetHandler<Handler>(saver, out var handler)) handler.Charmed = true;
    }

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<DegreeAdjustmentContext>
    {
        internal bool Charmed;

        public void HandleEvent(DegreeAdjustmentContext roll)
        {
            if (!Charmed || roll.Actor != owner || roll.CheckType != DegreeCheckType.SavingThrow) return;
            Charmed = false;
            if (roll.AdjustedDegree >= DegreeOfSuccess.Success) Panache.Set(owner, true, temporary: true);
        }
    }
}

/// <summary>Finishing Follow-Through: a finisher that brings its target to 0 HP gives panache.</summary>
public sealed class FinishingFollowThrough : SubscribedFeature<ReducedToZeroContext>
{
    internal const string Id = "finishing-follow-through";
    protected override int SubscriptionPriority => RuleEventPriority.Normal;
    protected override IRuleEventHandler<ReducedToZeroContext> CreateHandler(ICharacter character) => new Handler(character);

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<ReducedToZeroContext>
    {
        public void HandleEvent(ReducedToZeroContext fall)
        {
            var state = WayfarerFeature.State(owner);
            if (fall.Source == owner && state.ResolvingFinisher) state.FinisherKilled = true;
        }
    }
}
