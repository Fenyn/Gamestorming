using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

internal interface IReadiedDestinationAction
{
    PF2eVec? Destination { get; set; }
    IReadOnlyList<PF2eVec> Destinations(ICharacter actor);
}

internal sealed class ReadiedStrideAction(MovementActions movement, BattleGrid grid) : StrideAction, IReadiedDestinationAction
{
    public PF2eVec? Destination { get; set; }
    public override bool SupportsExplicitExecutionResults => true;
    public override bool CanPerform(ICharacter actor, ICharacter? target = null) => Destination.HasValue && base.CanPerform(actor, target)
        && MoveLegality.StrideBlockedReason(actor) == null;
    public IReadOnlyList<PF2eVec> Destinations(ICharacter actor)
    {
        if (MoveLegality.StrideBlockedReason(actor) != null) return [];
        var request = MovementActions.BuildRequest(actor, MovementActions.SpeedInTiles(actor));
        return Pathfinder.FindReachableTiles(grid, request).Where(pair => pair.Value.Cost > 0
            && grid.CanCreatureFit(pair.Key, actor.TileWidth, ignore: actor)).Select(pair => pair.Key).ToArray();
    }
    public override Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter? target = null)
        => Destination is { } destination ? movement.ExecuteReadiedStride(actor, destination, this)
            : Task.FromResult(ActionExecutionResult.Rejected);
}

internal sealed class ReadiedStepAction(BattleGrid grid, BattleEventEmitter events) : StepAction, IReadiedDestinationAction
{
    PF2eVec? IReadiedDestinationAction.Destination { get => Destination; set => Destination = value; }
    public override bool SupportsExplicitExecutionResults => true;
    public IReadOnlyList<PF2eVec> Destinations(ICharacter actor) => grid.GetNeighbors(actor.GridPosition)
        .Where(destination => CanPerformAt(actor, destination, grid)).ToArray();
    public override async Task<ActionExecutionResult> ExecuteWithResultAsync(ICharacter actor, ICharacter? target = null)
    {
        var from = actor.GridPosition;
        var result = await base.ExecuteWithResultAsync(actor, target);
        if (result == ActionExecutionResult.Completed) await events.EmitPositionSync(actor, from, $"{actor.Name} Steps");
        return result;
    }
}
