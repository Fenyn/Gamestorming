using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.Spellcasting.Effects;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>The thaumaturge's low-level class feats.</summary>
internal static class ThaumaturgeFeats
{
    internal const string Disharmony = "divine-disharmony";
    private const int Range = 12, FaithfulBonus = 2;
    private static readonly string[] Faithful = ["celestial", "fiend", "monitor"];

    internal static readonly IReadOnlyList<FeatActionSpec> Actions =
    [
        new(Disharmony, "Divine Disharmony", 1, "Roll Deception or Intimidation against a foe's Will DC, at +2 against celestials, fiends, monitors and divine casters. On a success it is off-guard to your attacks this turn, on a critical success until the end of your next turn.")
        {
            Traits = ["divine", "esoterica", "manipulate"], Reach = _ => Range,
            Options = actor => new[] { Skill.Deception, Skill.Intimidation }.OrderByDescending(skill => Modifier(actor, skill))
                .Select(skill => new ActionOption(skill.ToString(), skill.ToString(), $"{Modifier(actor, skill):+0;-0} against Will DC")).ToList(),
            Allowed = (actor, target) => target == null || !SpellEffects.On(target).Any(effect => effect.Definition.Id == Disharmony && effect.Caster == actor),
            Choose = (action, _, actor, target) => FeatActions.Ready(_ => Clash(actor, target, action)),
        },
    ];

    private static int Modifier(ICharacter actor, Skill skill) => SkillCalculator.CalculateSkillBonus(actor, skill);

    private static async Task<ActionExecutionResult> Clash(ICharacter actor, ICharacter target, FeatAction action)
    {
        var check = await SkillCheckResolver.ResolveAsync(actor, target, Enum.Parse<Skill>(action.Option!), SavingThrow.Will, hasAttackTrait: false, action,
            circumstanceModifier: IsFaithful(target) ? FaithfulBonus : 0, circumstanceSource: "Devoted to a god");
        SkillCheckResolver.EmitLogEntry(check, actor, target);
        if (check.Degree >= DegreeOfSuccess.Success)
            SpellEffects.Apply(new SpellEffectDefinition
            {
                Id = Disharmony, Name = "Divine Disharmony", Harmful = true,
                Duration = check.Degree == DegreeOfSuccess.CriticalSuccess ? SpellEffectDuration.UntilCasterNextTurnEnd : SpellEffectDuration.UntilCasterTurnEnd,
            }, target, actor);
        return ActionExecutionResult.Completed;
    }

    private static bool IsFaithful(ICharacter target)
        => Faithful.Any(trait => target.CreatureStats?.Traits?.HasTraitById(trait) == true) || target.Spellcasting?.PrimaryTradition == SpellcastingTradition.Divine;
}

/// <summary>Divine Disharmony: the foe is off-guard to the thaumaturge's attacks, and to nobody else's.</summary>
public sealed class DivineDisharmonyFeat : CharacterFeature, IUnconditionalOffGuardSource
{
    public bool MakesTargetOffGuard(ICharacter target, ICharacter attacker)
        => target != null && SpellEffects.On(target).Any(effect => effect.Definition.Id == ThaumaturgeFeats.Disharmony && effect.Caster == attacker);
}
