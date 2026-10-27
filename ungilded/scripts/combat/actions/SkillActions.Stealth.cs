using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

internal sealed partial class SkillActions
{
    private async Task<(ActionExecutionResult Result, PF2eVec PresentedPosition)> ExecuteSneak(SneakAction action, ICharacter actor, ICharacter target)
    {
        var position = actor.GridPosition;
        async Task Present(BattleEvent evt)
        {
            await _events.Emit(evt);
            if (evt.Type == BattleEventType.MovementCompleted && evt.Source == actor) position = actor.GridPosition;
        }
        var result = await action.ExecuteSelectionAsync(actor, target, Present);
        return (result, position);
    }
}
