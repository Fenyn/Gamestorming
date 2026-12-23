using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e;
using PF2e.Core;
using PF2e.Actions;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public sealed partial class PlayerTurnController
{
    /// <summary>
    /// Stride (or Crawl) one leg at a time to the plan's leg ends. The lifecycle checks sit BETWEEN
    /// legs, in the controller rather than the executor: a Reactive Strike can drop the mover on leg
    /// one, the turn can be handed to the AI, or the encounter can be torn down while a leg animates,
    /// and none of those may start the next leg. A condition gained mid-walk (tripped prone, grabbed)
    /// ends the chain before an illegal Stride; the executor refuses one as well. A leg that ends
    /// short ends the chain too, since the next leg's route assumed the planned tile.
    /// </summary>
    private async Task<ActionExecutionResult> WalkLegs(ICharacter actor, IReadOnlyList<PF2eVec> legs, MoveKind kind, int? layer = null)
    {
        var result = ActionExecutionResult.Rejected;
        for (int i = 0; i < legs.Count; i++)
        {
            var leg = legs[i];
            if (CancellationToken.IsCancellationRequested || !ReferenceEquals(_current, actor)
                || !CanAct(actor) || (actor.Actions?.TotalActionsRemaining ?? 0) <= 0
                || kind == MoveKind.Stride && _exec.MoveRestriction(actor) != null)
                return result == ActionExecutionResult.Rejected ? result : ActionExecutionResult.Disrupted;

            var legResult = kind switch
            {
                MoveKind.Crawl => await _exec.ExecuteCrawl(actor, leg),
                // A Burrow surfaces on its last leg only; earlier legs stay underground.
                MoveKind.Burrow => await _exec.ExecuteBurrow(actor, leg, layer == 0 && i == legs.Count - 1),
                MoveKind.Fly => await _exec.ExecuteFly(actor, leg, layer ?? actor.AltitudeFeet),
                MoveKind.Climb => await _exec.ExecuteClimb(actor, leg),
                _ => await _exec.ExecuteStride(actor, leg),
            };
            if (legResult != ActionExecutionResult.Completed)
                return legResult == ActionExecutionResult.Rejected && result != ActionExecutionResult.Rejected
                    ? ActionExecutionResult.Disrupted : legResult;
            result = ActionExecutionResult.Completed;
            if (actor.GridPosition != leg) return ActionExecutionResult.Disrupted;
        }
        return result;
    }

    /// <summary>
    /// Run one action to completion, then republish the bar. <c>async void</c> because it is called
    /// from UI event handlers, so the resumption after the await must prove the controller is still
    /// on the SAME turn: the encounter can end, the scene can reset, or the next turn can begin while
    /// the action animates. A changed <see cref="_current"/> or a cancelled encounter means the state
    /// this continuation would publish belongs to a turn that is over — drop it.
    /// </summary>
    private async void RunAction(Func<Task<ActionExecutionResult>> action, PlayerOrder order = default)
    {
        if (_busy || _current == null) return;
        var actor = _current;
        SetBusy(true);
        SetMode(PlayerTurnMode.Idle);
        ClearTransient();
        PublishState();

        try
        {
            BeforeCommand?.Invoke(order);
            if (await action() is ActionExecutionResult.Disrupted or ActionExecutionResult.Completed) _actedThisTurn = true;
            if (AfterAction != null && !CancellationToken.IsCancellationRequested) await AfterAction();
        }
        catch (OperationCanceledException)
        {
            // Encounter cancelled mid-action (scene exit / reset). Nothing left to publish.
            return;
        }
        catch (Exception e)
        {
            Log.Error($"[PlayerTurnController] action failed: {e.Message}");
        }

        if (CancellationToken.IsCancellationRequested || !ReferenceEquals(_current, actor))
            return;

        SetBusy(false);
        SettleControl();
        ActionCompleted?.Invoke();
        PublishState();
        if (DirectingCompanion) return;

        // The turn's owner decides the end of turn, also after an action its companion took.
        var owner = _current!;
        int remaining = owner.Actions?.TotalActionsRemaining ?? 0;
        if (!CanAct(owner) || remaining <= 0 && AutoEndTurn)
            EndTurnRequested?.Invoke();
    }

    internal async Task<PF2eVec?> RequestFeatDestination(ICharacter actor, ICharacter target,
        IReadOnlyList<PF2eVec> destinations)
    {
        if (destinations.Count == 0 || _featDestinationChoice != null || _featTargetChoice != null) return null;
        var previousActor = _current;
        var previousMode = _mode;
        bool previousBusy = _busy;
        _featDestinationTiles = new HashSet<PF2eVec>(destinations);
        _featActor = actor;
        var choice = new TaskCompletionSource<PF2eVec?>(TaskCreationOptions.RunContinuationsAsynchronously);
        _featDestinationChoice = choice;
        SetBusy(true);
        SetMode(PlayerTurnMode.SelectingFeatDestination);
        HighlightsChanged?.Invoke(_featDestinationTiles, HighlightKind.Move);
        TileHovered(_hoverTile);
        try
        {
            return await choice.Task.WaitAsync(CancellationToken);
        }
        catch (OperationCanceledException)
        {
            return null;
        }
        finally
        {
            if (ReferenceEquals(_featDestinationChoice, choice))
            {
                _featDestinationChoice = null;
                _featDestinationTiles.Clear();
                _featActor = null;
                HighlightsChanged?.Invoke(Array.Empty<PF2eVec>(), HighlightKind.None);
                AttackPreviewChanged?.Invoke(null);
                if (ReferenceEquals(_current, previousActor) && !CancellationToken.IsCancellationRequested)
                {
                    if (_mode == PlayerTurnMode.SelectingFeatDestination) SetMode(previousMode);
                    SetBusy(previousBusy);
                }
            }
        }
    }

    internal async Task<ICharacter> RequestFeatTarget(ICharacter actor, IReadOnlyList<ICharacter> targets)
    {
        if (!ReferenceEquals(_current, actor) || !_busy || targets.Count == 0
            || _featDestinationChoice != null || _featTargetChoice != null) return null!;
        _featTargets.Clear();
        _aimed.Clear();
        var tiles = new List<PF2eVec>();
        foreach (var target in targets)
        {
            _aimed.Add(target);
            for (int x = 0; x < target.TileWidth; x++)
            for (int y = 0; y < target.TileWidth; y++)
            {
                var tile = new PF2eVec(target.GridPosition.x + x, target.GridPosition.y + y);
                _featTargets[tile] = target;
                tiles.Add(tile);
            }
        }
        var choice = new TaskCompletionSource<ICharacter>(TaskCreationOptions.RunContinuationsAsynchronously);
        _featTargetChoice = choice;
        SetMode(PlayerTurnMode.SelectingFeatTarget);
        HighlightsChanged?.Invoke(tiles, HighlightKind.StrikeTarget);
        TileHovered(_hoverTile);
        try { return await choice.Task.WaitAsync(CancellationToken); }
        catch (OperationCanceledException) { return null!; }
        finally
        {
            if (ReferenceEquals(_featTargetChoice, choice))
            {
                _featTargetChoice = null;
                _featTargets.Clear();
                _aimed.Clear();
                HighlightsChanged?.Invoke(Array.Empty<PF2eVec>(), HighlightKind.None);
                AttackPreviewChanged?.Invoke(null);
                if (_mode == PlayerTurnMode.SelectingFeatTarget) SetMode(PlayerTurnMode.Idle);
            }
        }
    }
}
