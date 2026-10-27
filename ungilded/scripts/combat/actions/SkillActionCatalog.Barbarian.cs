using System;
using System.Collections.Generic;
using PF2e.Actions;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    private static IEnumerable<SkillActionDefinition> BarbarianDefinitions()
    {
        foreach (Func<BaseAction> factory in new Func<BaseAction>[] { () => new ShakeItOffAction(), () => new SecondWindRageAction(), () => new BashingChargeAction(), () => new GhostWranglerAction(),
            () => new InnerStrengthAction(), () => new SpiritsInterferenceAction(), () => new GiantsStatureAction(), () => new InstinctAreaAction(false), () => new InstinctAreaAction(true) })
            yield return new SkillActionDefinition { Id = factory().ActionId, GrantedOnly = true, Kind = TargetingKind.SelfArea,
                Mode = SkillExecutionMode.Self, Factory = factory, NoTargetReason = _ => "Requirements are not met", SignaturePriority = 20 };
        yield return RogueTargetAction(() => new FuriousFinishAction(), true);
        yield return RogueTargetAction(() => new FuriousFinishAction(true), true);
        yield return RogueTargetAction(() => new FormFollowUpStrikeAction(false), true);
        yield return RogueTargetAction(() => new FormFollowUpStrikeAction(true), true);
        yield return RogueTargetAction(() => new OversizedThrowAction(), true);
        yield return RogueTargetAction(() => new MageHunterAction(), true);
        yield return RogueTargetAction(() => new PF2e.Actions.SkillActions.RepositionAction(), false);
        yield return RogueTargetAction(() => new FormStrikeAction(), false, actor => PF2e.Utilities.TransformationRules.Attacks(actor).Count > 0);
        foreach (var kind in Enum.GetValues<PF2e.Utilities.JumpKind>())
            yield return new SkillActionDefinition { Id = new JumpAction(kind).ActionId, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
                Factory = () => new JumpAction(kind), NoTargetReason = _ => "No jump destination" };
        foreach (var mode in new[] { PF2e.Data.MovementMode.Climb, PF2e.Data.MovementMode.Swim })
            yield return new SkillActionDefinition { Id = new SpeedMovementAction(mode).ActionId, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
                Factory = () => new SpeedMovementAction(mode), ShowWhen = actor => PF2e.Utilities.StatsCalculator.GetEffectiveSpeed(actor, mode) > 0,
                NoTargetReason = _ => "No movement destination" };
        yield return new SkillActionDefinition { Id = "force-open", Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new ForceOpenAction(), ShowWhen = actor => new ForceOpenAction().CanPerform(actor), NoTargetReason = _ => "No adjacent obstacle" };
    }
}
