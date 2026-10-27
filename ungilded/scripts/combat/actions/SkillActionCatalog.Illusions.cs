using System.Collections.Generic;
using System.Linq;
using PF2e.Spellcasting.Illusions;
using PF2e.Spellcasting.Summoning.Extra;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    /// <summary>Seek aimed at illusions. Core's Seek looks for hidden creatures, so these chips are
    /// listed only while their own CanPerform holds.</summary>
    private static IEnumerable<SkillActionDefinition> IllusionDefinitions()
    {
        yield return new SkillActionDefinition
        {
            Id = new SeekIllusionsAction().ActionId, DisplayName = "Seek Illusions",
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self,
            Factory = () => new SeekIllusionsAction(),
            ShowWhen = actor => new SeekIllusionsAction().CanPerform(actor),
            NoTargetReason = _ => "No illusion within 30 feet",
        };
        yield return new SkillActionDefinition
        {
            Id = new ExamineIllusoryCreatureAction().ActionId, DisplayName = "Examine Creature",
            Kind = TargetingKind.SingleAny, Mode = SkillExecutionMode.Tile, TargetsAny = true,
            Factory = () => new ExamineIllusoryCreatureAction(),
            RangeTiles = _ => ExamineIllusoryCreatureAction.RangeFeet / MovementActions.FeetPerTile,
            TargetFilter = (_, actor) => target => new ExamineIllusoryCreatureAction().CanPerform(actor, target),
            ShowWhen = actor => CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(actor), actor, ExamineIllusoryCreatureAction.RangeFeet / MovementActions.FeetPerTile, true)
                .Concat(CombatantQuery.TargetsInRange(CombatantQuery.RegistryOf(actor), actor, ExamineIllusoryCreatureAction.RangeFeet / MovementActions.FeetPerTile, false))
                .Any(target => new ExamineIllusoryCreatureAction().CanPerform(actor, target)),
            NoTargetReason = _ => "No creature within 30 feet",
        };
    }
}
