using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.Core;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    private static IEnumerable<SkillActionDefinition> RogueDefinitions()
    {
        foreach (var definition in RogueFeatCatalog.Definitions)
            foreach (var factory in definition.Actions)
            {
                // Shared fighter actions already have targeting and execution metadata.
                if (factory() is HaftStrikerStanceAction or HaftStrikeAction) continue;
                yield return factory() is FanesFourberieAction or DrawPlayingCardAction or MasqueradeOfSeasonsAction or PoisonWeaponAction or ScoundrelsSurpriseAction ? new SkillActionDefinition
                { Id = factory().ActionId, GrantedOnly = true, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = factory,
                    NoTargetReason = _ => "No eligible equipment" } : RogueTargetAction(factory, true);
            }
        yield return RogueTargetAction(() => new FeintAction { Description = "Deception against an adjacent foe's Perception DC. Success makes it off-guard to your next melee attack this turn; critical success lasts through your next turn." }, false);
        yield return RogueTargetAction(() => new StealAction(), false, actor => new StealAction().CanPerform(actor));
        yield return ItemSelfAction(() => new DrawCarriedItemAction());
        yield return ItemSelfAction(() => new StowHeldItemAction());
        yield return ItemSelfAction(() => new SneakAction());
        yield return ItemSelfAction(() => new ClearDazzlingDiversionAction());
        yield return ItemSelfAction(() => new ApplyPoisonAction());
    }
    private static SkillActionDefinition RogueTargetAction(Func<BaseAction> factory, bool granted, Func<ICharacter, bool>? show = null) => new()
    {
        Id = factory().ActionId, GrantedOnly = granted, Kind = TargetingKind.SingleEnemy, Mode = SkillExecutionMode.Tile,
        Factory = factory, RangeTiles = _ => AnyRange, ShowWhen = show,
        TargetsAny = factory() is SabotageAction,
        TargetFilter = (_, actor) => target => factory().CanPerform(actor, target),
        NoTargetReason = _ => "No eligible target", SignaturePriority = granted ? 20 : 0,
    };
    private static SkillActionDefinition ItemSelfAction(Func<BaseAction> factory) => new()
    {
        Id = factory().ActionId, Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
        Factory = factory, ShowWhen = actor => factory().CanPerform(actor), NoTargetReason = _ => "No eligible item",
    };
}
