using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.AI;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Dev;

internal sealed partial class BrawlTrigger
{
    private const int ArrivalGap = 3;

    /// <summary>Has the acting hero, or the creature itself, do what the reaction waits for.</summary>
    private async Task<string> Provoke(ICharacter creature, BrawlAbility ability, ICharacter target, BrawlRolls rolls)
    {
        var hero = Session.CurrentActor is { } actor && actor.TeamId != creature.TeamId ? actor : target;
        hero.Actions.RefillActions();
        switch (ability.Cue)
        {
            case BrawlCue.HeroStrikes:
                PlaceAt(creature, hero, gap: 0);
                Queue(rolls, attack: true);
                await Session.PlayerActions.ExecuteStrike(hero, creature);
                break;
            case BrawlCue.OwnStrike:
                PlaceAt(creature, target, gap: 0);
                var strike = creature.CreatureStats!.SourceDefinition.AvailableActions.OfType<StrikeAction>().FirstOrDefault(s => s.CanPerform(creature, target));
                if (strike == null) return "not used. No Strike reaches the target.";
                Queue(rolls, attack: true);
                await Execute(creature, Direct(strike, target), null);
                break;
            case BrawlCue.HeroLeaves:
                PlaceAt(creature, hero, gap: 0);
                Queue(rolls, attack: true);
                await Walk(hero, creature, away: true);
                break;
            case BrawlCue.HeroArrives:
                PlaceAt(creature, hero, ArrivalGap);
                Queue(rolls, attack: true);
                await Walk(hero, creature, away: false);
                break;
            case BrawlCue.Death:
                PlaceAt(creature, target, gap: 0);
                Queue(rolls, attack: true);
                await Kill(creature);
                return creature.Actions.ReactionAvailable ? "did not answer" : "used";
            case BrawlCue.TurnEnds:
                return "ending the turn";
            case BrawlCue.FailedEscape:
                return "press Grab, then Escape with the hero and critically fail";
            case BrawlCue.Trip:
                return "use the creature's Trip or Knockdown on the target";
            default:
                return "cast a spell with a save at the creature";
        }
        return creature.Actions.ReactionAvailable ? "did not answer" : "used";
    }

    private async Task Walk(ICharacter hero, ICharacter creature, bool away)
    {
        int Distance(PF2e.Vector2Int at) => AreaCalculator.GetPF2eDistance(at, hero.TileWidth, creature.GridPosition, creature.TileWidth);
        var tiles = Session.PlayerActions.GetReachableTiles(hero).Where(t => t != hero.GridPosition);
        var goal = away ? tiles.OrderByDescending(Distance) : tiles.OrderBy(Distance);
        foreach (var tile in goal.Take(1)) await Session.PlayerActions.ExecuteStride(hero, tile);
    }
}
