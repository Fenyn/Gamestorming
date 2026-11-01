using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

internal static partial class SkillActionCatalog
{
    /// <summary>Actions granted by Core wizard feats. Widen Spell, Bespell Strikes and Reach Spell are listed with the sorcerer and general feats.</summary>
    private static IEnumerable<SkillActionDefinition> WizardDefinitions()
    {
        foreach (Func<BaseAction> factory in new Func<BaseAction>[]
        {
            () => new ConcealSpellAction(), () => new NonlethalSpellAction(), () => new EnergyAblationAction(),
            () => new ExplosiveArrivalAction(), () => new CallWizardlyToolsAction(), () => new SustainSpellProtectionArrayAction(),
        })
            yield return new SkillActionDefinition
            {
                Id = factory().ActionId, GrantedOnly = true, SignaturePriority = 25,
                Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.Self, Factory = factory,
                NoTargetReason = _ => "Requirements are not met",
            };
        yield return new SkillActionDefinition
        {
            Id = SpellProtectionArrayFeature.Id, GrantedOnly = true, SignaturePriority = 25,
            Kind = TargetingKind.SelfArea, Mode = SkillExecutionMode.MoveTile,
            Factory = () => new SpellProtectionArrayAction(),
            MoveTiles = (skills, actor, _) => ArrayCenters(skills, actor),
            MoveTo = (_, actor, action, dest) => ((SpellProtectionArrayAction)action).ExecuteAtAsync(actor, ArrayCorner(dest)),
            NoTargetReason = _ => "No square within 30 feet",
        };
    }

    /// <summary>The picked square is the north-west square of the circle: the burst starts at its south-east corner.</summary>
    private static PF2eVec ArrayCorner(PF2eVec square) => new(square.x + 1, square.y + 1);

    /// <summary>Squares whose circle starts at a corner within 30 feet.</summary>
    private static HashSet<PF2eVec> ArrayCenters(SkillActions skills, PF2e.Core.ICharacter actor)
    {
        int reach = SpellProtectionArray.RangeFeet / MovementActions.FeetPerTile + actor.TileWidth;
        var origin = actor.GridPosition;
        return Enumerable.Range(-reach, 2 * reach + 1)
            .SelectMany(dx => Enumerable.Range(-reach, 2 * reach + 1).Select(dy => new PF2eVec(origin.x + dx, origin.y + dy)))
            .Where(tile => SpellProtectionArray.InRange(actor, ArrayCorner(tile)) && skills.Grid?.HasTile(tile) != false).ToHashSet();
    }
}
