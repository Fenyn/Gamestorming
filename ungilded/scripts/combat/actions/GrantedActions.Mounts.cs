using System.Collections.Generic;
using System.Linq;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Mounted;

namespace Ungilded.Combat;

/// <summary>Mount and Dismount: one action, offered while an ally the actor could ride is on the board.</summary>
internal sealed partial class GrantedActions
{
    private const string AnimalTrait = "animal";
    private static readonly MountAction MountUp = new();

    private IEnumerable<Offer> MountOffers(ICharacter actor)
    {
        if (MountedRules.MountOf(actor) is { } mount)
        {
            yield return new Offer($"{Prefix}dismount", "Dismount", MountUp, Targeting.Tile)
            {
                Group = ActionMenuGroup.Skills, Pinned = true, Description = $"Get off {mount.Name} into a space next to it.",
                Tiles = () => MountedRules.DismountSpaces(_grid, actor),
                Blocked = () => Validation(MountUp, actor),
                Run = (_, area) => System.Threading.Tasks.Task.FromResult(
                    area == null ? PF2e.Actions.ActionExecutionResult.Rejected : MountUp.ExecuteDismount(actor, area.Origin)),
            };
            yield break;
        }
        if (Encounter(actor)?.World.Registry?.All.Any(c => Rideable(actor, c)) != true) yield break;
        yield return new Offer($"{Prefix}mount", MountUp.ActionName, MountUp, Targeting.Creature)
        {
            Group = ActionMenuGroup.Skills, Pinned = true,
            Description = "Climb onto a mount next to you. A mount is at least one size larger than its rider.",
            TargetOk = target => Rideable(actor, target),
            Run = (target, _) => MountUp.ExecuteWithResultAsync(actor, target!),
        };
    }

    /// <summary>An ally that carries riders: a mount companion, or an animal large enough.</summary>
    private static bool Rideable(ICharacter actor, ICharacter mount)
        => mount != actor && mount.TeamId == actor.TeamId && mount.Health?.IsAlive == true && mount.CreatureStats != null
            && (CompanionRules.For(mount)?.Profile.IsMount == true || mount.CreatureStats.Traits?.HasTraitById(AnimalTrait) == true)
            && PF2e.Grid.MovementRules.SizeOf(mount) > PF2e.Grid.MovementRules.SizeOf(actor);
}
