using System.Collections.Generic;
using PF2e.Actions;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    private static IEnumerable<SkillActionDefinition> ClericDefinitions()
    {
        yield return new SkillActionDefinition
        {
            Id = "sustain-swear-oath", GrantedOnly = true, SignaturePriority = 30,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = () => new SwearOathSustainAction(),
            ShowWhen = actor => PF2e.Utilities.ReadyRules.CanRefundOath(actor),
            NoTargetReason = _ => "The readied trigger must not have occurred",
        };
        yield return FighterStrikeChoice("channel-smite", () => new ChannelSmiteAction());
        yield return FighterStrikeChoice("restorative-strike", () => new RestorativeStrikeAction());
        yield return new SkillActionDefinition
        {
            Id = "raise-symbol", GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = () => new RaiseSymbolAction(),
            NoTargetReason = _ => "Requires a wielded religious symbol",
        };
        yield return new SkillActionDefinition
        {
            Id = "cast-down", GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = () => new CastDownAction(),
            NoTargetReason = _ => "Requires Cast Down",
        };
        yield return new SkillActionDefinition
        {
            Id = "divine-infusion", GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = () => new DivineInfusionAction(),
            NoTargetReason = _ => "Requires Divine Infusion",
        };
    }
}
