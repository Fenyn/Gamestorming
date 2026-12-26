using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.AI;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

internal sealed partial class BrawlTrigger
{
    /// <summary>Burrows toward a square with every action of a turn, as the AI's own Burrow does.</summary>
    public Task Dig(ICharacter creature, PF2eVec to) => InFight(async () =>
    {
        Refresh(creature);
        await Execute(creature, new AIActionNode { Type = AIActionType.Move, Action = new BurrowAction(), ActionCost = FullTurn, Destination = to }, null);
    });
}
