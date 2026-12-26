using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Hazards;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>What the room itself lets a creature do: push a column over, light gas.</summary>
internal sealed partial class GrantedActions
{
    private static IEnumerable<Offer> RoomOffers(ICharacter actor)
    {
        foreach (var action in EncounterHazards.Of(actor)?.ActionsFor(actor) ?? Enumerable.Empty<MonsterAbilityAction>())
        {
            if (action is ToppleAction push && push.Reaches(actor, actor.GridPosition))
                yield return RoomOffer(actor, push, new[] { push.Column.At }, () => push.Line(actor, actor.GridPosition));
            if (action is LightGasAction light && light.Reaches(actor, actor.GridPosition))
                yield return RoomOffer(actor, light, light.Gas.Tiles, () => light.Gas.Tiles.ToList());
        }
    }

    private static Offer RoomOffer(ICharacter actor, MonsterAbilityAction action, IReadOnlyList<PF2eVec> aims, System.Func<List<PF2eVec>> covers)
        => new($"{Prefix}room:{action.ActionId}:{aims[0].x},{aims[0].y}", action.ActionName, action, Targeting.Tile)
        {
            Group = ActionMenuGroup.Skills, Pinned = true, Description = action.Description,
            Tiles = () => aims, Covers = covers, Blocked = () => Validation(action, actor),
            Run = (_, _) => action.ExecuteWithResultAsync(actor),
        };
}
