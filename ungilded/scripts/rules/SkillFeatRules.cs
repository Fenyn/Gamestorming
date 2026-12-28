using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Contexts;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.Rules;

/// <summary>Bon Mot: Diplomacy against a foe's Will DC. The foe's Perception and Will saves drop for a minute.</summary>
public sealed class BonMotAction : SkillActionBase
{
    internal const string Text = "Roll Diplomacy against the Will DC of a foe within 30 feet that shares a language with you. Success: -2 status to its Perception and Will saves for 1 minute, or -3 on a critical success. Critical failure: you take the -2 penalty.";
    private const string Id = "bon-mot";
    internal const int Range = 6;

    public BonMotAction()
    {
        ActionId = Id; ActionName = "Bon Mot"; Description = Text; ActionCostCount = 1; RequiresTarget = true; TargetMode = TargetMode.Enemies;
        Traits = new TraitCollection(new[] { "auditory", "concentrate", "emotion", "linguistic", "mental" }
            .Select(trait => new TraitDefinition { TraitId = trait, DisplayName = char.ToUpperInvariant(trait[0]) + trait[1..] }).ToArray());
    }

    protected override Skill UsedSkill => Skill.Diplomacy;
    protected override SavingThrow? TargetedSave => SavingThrow.Will;
    protected override bool HasAttackTrait => false;
    protected override string GetLogVerb() => "aims a Bon Mot at";
    public override bool IsRedundantAgainst(ICharacter target) => target != null && SpellEffects.Has(target, Id);

    public override bool CanPerform(ICharacter actor, ICharacter target = null!) => base.CanPerform(actor, target)
        && (target == null || target.TeamId != actor.TeamId && target.Health?.IsAlive == true && ReachRules.IsWithinReach(actor, target, Range)
            && CoverHelper.HasLineOfEffectBetween(actor, target) && LanguageRules.Share(actor, target));

    protected override DegreeEffectTable BuildDegreeEffects(ICharacter actor, ICharacter target) => new DegreeEffectTable()
        .Add(DegreeOfSuccess.CriticalSuccess, PreviewEffect.Fact("-3 Will and Perception")).Add(DegreeOfSuccess.Success, PreviewEffect.Fact("-2 Will and Perception"))
        .Add(DegreeOfSuccess.CriticalFailure, PreviewEffect.Fact("-2 Will and Perception", EffectSubject.Actor));

    protected override void ApplyOutcome(ICharacter actor, ICharacter target, DegreeOfSuccess degree, SkillCheckResult result)
    {
        if (degree == DegreeOfSuccess.CriticalFailure) { Distract(actor, actor, 2); return; }
        if (degree == DegreeOfSuccess.Failure) return;
        // The next Bon Mot that lands ends the penalty of an earlier critical failure.
        foreach (var own in SpellEffects.On(actor).Where(effect => effect.Definition.Id == Id && effect.Caster == actor).ToArray()) SpellEffects.End(own);
        if (!EffectImmunityLog.Blocks(target, this)) Distract(actor, target, degree == DegreeOfSuccess.CriticalSuccess ? 3 : 2);
    }

    private static void Distract(ICharacter actor, ICharacter target, int penalty) => SpellEffects.Apply(new SpellEffectDefinition
    {
        Id = Id, Name = "Bon Mot", Harmful = true, Duration = SpellEffectDuration.Minutes, DurationValue = 1,
        Grants = { new ModifierGrant(StatType.Will, ModifierType.Status, -penalty), new ModifierGrant(StatType.Perception, ModifierType.Status, -penalty) },
    }, target, actor);
}

/// <summary>No Cause for Alarm: Diplomacy against the Will DC of each frightened creature nearby on the hero's side.</summary>
internal static class NoCauseForAlarm
{
    internal const string Id = "no-cause-for-alarm";
    private const int Range = 2;

    internal static readonly FeatActionSpec Spec = new(Id, "No Cause for Alarm", 3,
        "Roll Diplomacy against the Will DC of yourself and each frightened ally within 10 feet. Success lowers frightened by 1, a critical success by 2. Once per ally in a fight.")
    {
        Traits = ["auditory", "concentrate", "emotion", "linguistic", "mental"],
        Allowed = (actor, _) => Alarmed(actor).Any(),
        Choose = (action, _, actor, _) => FeatActions.Ready(_ => Calm(actor, action)),
        Autobattle = _ => false,
    };

    private static IEnumerable<ICharacter> Alarmed(ICharacter actor) => (CombatantQuery.RegistryOf(actor)?.All ?? []).Where(ally => ally.TeamId == actor.TeamId
        && ally.Health?.IsAlive == true && ally.Conditions?.HasCondition(Condition.Frightened) == true
        && (ally == actor || ReachRules.IsWithinReach(actor, ally, Range)) && !TemporaryImmunityRules.IsImmune(ally, Id));

    private static async Task<ActionExecutionResult> Calm(ICharacter actor, FeatAction action)
    {
        foreach (var ally in Alarmed(actor).ToArray())
        {
            var check = await SkillCheckResolver.ResolveAsync(actor, ally, Skill.Diplomacy, SavingThrow.Will, hasAttackTrait: false, action);
            SkillCheckResolver.EmitLogEntry(check, actor, ally);
            TemporaryImmunityRules.Apply(ally, Id, TimeSpan.FromHours(1));
            if (check.Degree >= DegreeOfSuccess.Success)
                ally.Conditions!.ReduceCondition(ConditionDatabase.Instance.Frightened, check.Degree == DegreeOfSuccess.CriticalSuccess ? 2 : 1);
        }
        return ActionExecutionResult.Completed;
    }
}

/// <summary>Stifle Flames: the flat check that ends persistent fire damage is five easier.</summary>
public sealed class StifleFlamesFeat : SubscribedFeature<PersistentRecoveryContext>
{
    internal const string Id = "stifle-flames";
    private const int Easier = 5;
    protected override int SubscriptionPriority => RuleEventPriority.Bonus;
    protected override IRuleEventHandler<PersistentRecoveryContext> CreateHandler(ICharacter character) => new Handler(character);

    private sealed class Handler(ICharacter owner) : IRuleEventHandler<PersistentRecoveryContext>
    {
        public void HandleEvent(PersistentRecoveryContext check)
        {
            if (check.Creature == owner && check.Type == DamageType.Fire) check.Modifiers.Add(ModifierType.Untyped, Easier, "Stifle Flames");
        }
    }
}
