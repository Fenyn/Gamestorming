using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Fly, Burrow and Climb commands and the layer-aware move plan.</summary>
public sealed partial class PlayerActionExecutor
{
    /// <summary>The layers the move command can target (see <see cref="LayeredMovementActions.Layers"/>).</summary>
    public IReadOnlyList<int?> GetMoveLayers(ICharacter character)
        => Query(() => _layered.Layers(character));

    /// <summary>The move plan ending at <paramref name="layerFeet"/>; null walks.</summary>
    public MovePlan GetMovePlan(ICharacter character, int? layerFeet)
        => Query(() => _planner.Plan(character, layerFeet));

    /// <summary>Fly to <paramref name="dest"/>, ending <paramref name="altitudeFeet"/> up (1 action).</summary>
    public Task<ActionExecutionResult> ExecuteFly(ICharacter character, PF2eVec dest, int altitudeFeet)
        => Flushed(() => _layered.ExecuteFly(character, dest, altitudeFeet));

    /// <summary>Burrow to <paramref name="dest"/>, surfacing there when <paramref name="surface"/> (1 action).</summary>
    public Task<ActionExecutionResult> ExecuteBurrow(ICharacter character, PF2eVec dest, bool surface)
        => Flushed(() => _layered.ExecuteBurrow(character, dest, surface));

    /// <summary>Climb with Athletics toward the face whose top is <paramref name="top"/> (1 action).</summary>
    public Task<ActionExecutionResult> ExecuteClimb(ICharacter character, PF2eVec top)
        => Flushed(() => _layered.ExecuteClimb(character, top));
}
