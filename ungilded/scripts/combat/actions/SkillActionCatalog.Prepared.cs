using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Classes;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    /// <summary>Drain Bonded Item and its variants, granted by the Core Arcane Bond feature.</summary>
    private static IEnumerable<SkillActionDefinition> PreparedCastingDefinitions()
    {
        var factories = new List<Func<BaseAction>> { () => new DrainBondedItemAction(), () => new DrainFamiliarAction() };
        factories.AddRange(Enumerable.Range(1, 10).Select(rank => (Func<BaseAction>)(() => new UnifiedDrainBondedItemAction(rank))));
        foreach (var factory in factories)
            yield return new SkillActionDefinition
            {
                Id = factory().ActionId, GrantedOnly = true, SignaturePriority = 25,
                Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = factory,
                NoTargetReason = actor => DrainReason(actor),
            };
    }

    private static string DrainReason(PF2e.Core.ICharacter actor)
        => actor.Combat?.BondedItemActive == true ? "A drained spell is ready this turn"
            : actor.Spellcasting?.HasConsumedSpells != true ? "No spell cast today" : "Used today";
}
