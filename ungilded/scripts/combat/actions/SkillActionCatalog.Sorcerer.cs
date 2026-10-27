using System;
using System.Collections.Generic;
using PF2e.Actions;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    /// <summary>Actions granted by Core sorcerer feats.</summary>
    private static IEnumerable<SkillActionDefinition> SorcererDefinitions()
    {
        yield return RogueTargetAction(() => new TapIntoBloodRecallKnowledgeAction(), true);
        yield return RogueTargetAction(() => new TapIntoBloodDemoralizeAction(), true);
        yield return RogueTargetAction(() => new TapIntoBloodRepositionAction(), true);
        yield return RogueTargetAction(() => new BleedOutAction(), true);
        yield return new SkillActionDefinition
        {
            Id = new TapIntoBloodStepAction().ActionId, GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.MoveTile,
            Factory = () => new TapIntoBloodStepAction(),
            MoveTiles = (skills, actor, action) => new(((TapIntoBloodStepAction)action).GetDestinations(actor, skills.Grid)),
            MoveTo = (skills, actor, action, dest) => skills.ExecuteBloodStep(actor, (TapIntoBloodStepAction)action, dest),
            NoTargetReason = actor => TapIntoBloodStepAction.MaxFeet(actor) <= 0
                ? "Requires a divine or occult bloodline and an active blood magic effect" : "No square to Step to",
        };
        yield return new SkillActionDefinition
        {
            Id = new AnointAllyAction().ActionId, GrantedOnly = true, SignaturePriority = 20,
            Kind = TargetingKind.SingleAlly, Mode = SkillExecutionMode.Tile, TargetsEnemies = false,
            Factory = () => new AnointAllyAction(), RangeTiles = _ => 1,
            TargetFilter = (_, actor) => target => AnointAllyAction.IsValidAlly(actor, target),
            NoTargetReason = _ => "No adjacent ally",
        };
        foreach (Func<BaseAction> factory in new Func<BaseAction>[]
        {
            () => new WidenSpellAction(), () => new BespellStrikesAction(), () => new SplitShotAction(),
            () => new DetonatingSpellAction(), () => new DivertingVortexAction(), () => new EnergyWardAction(),
            () => new SafeguardSpellAction(),
        })
            yield return new SkillActionDefinition
            {
                Id = factory().ActionId, GrantedOnly = true, SignaturePriority = 25,
                Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = factory,
                NoTargetReason = _ => "Requirements are not met",
            };
    }
}
