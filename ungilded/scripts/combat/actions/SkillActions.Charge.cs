using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>Sudden Charge: the double Stride through the movement executor, then the engine's Strike,
/// presented here.</summary>
internal sealed partial class SkillActions
{
    /// <summary>The encounter the executor runs in. Null reads the runner's services.</summary>
    internal EncounterRuntime? Runtime { get; init; }

    /// <summary>The executor's runner. Null with a null runtime reads the caller's services.</summary>
    internal BattleRunner? Runner { get; init; }

    /// <summary>The executor's runtime, else the emitter runner's runtime.</summary>
    private EncounterRuntime? Encounter => Runtime ?? Runner?.Runtime ?? _events.Runtime;

    private EncounterEvents Channel => Encounter?.Events ?? _events.Channel;

    /// <summary>Sudden Charge against the foe occupying <paramref name="tile"/>.</summary>
    internal Task<ActionExecutionResult> ExecuteSuddenChargeTile(ICharacter actor, PF2eVec tile)
    {
        var target = Shared.At(tile, GetSkillTargets(actor, "sudden-charge").Creatures.Contains);
        if (target == null || target.Health == null || target.Health.IsDead)
            return Task.FromResult(ActionExecutionResult.Rejected);
        return ExecuteSuddenCharge(actor, target);
    }

    /// <summary>
    /// Sudden Charge (2 actions, Flourish): Stride twice, then Strike a foe in reach. The double
    /// Stride walks the Stride loop at 2x Speed without spending an action, so it provokes, passes
    /// the tutorial movement gate and resolves falls like any Stride. The engine action pays the
    /// 2 actions and marks Flourish before movement, then resolves its Strike once. A foe with
    /// no tile in reach is refused before anything is spent.
    /// </summary>
    internal async Task<ActionExecutionResult> ExecuteSuddenCharge(ICharacter actor, ICharacter target)
    {
        var action = new SuddenChargeAction();
        if (Ungilded.Rules.ClassAction.Restriction(actor,action)!=null || !action.CanPerform(actor, target)) return ActionExecutionResult.Rejected;
        if (target.Health == null || target.Health.IsDead) return ActionExecutionResult.Rejected;
        if (FindChargeTile(actor, target) is not { } dest) return ActionExecutionResult.Rejected;

        var commitment = action.CommitCost(actor);
        if (commitment != ActionCommitResult.Committed)
            return commitment == ActionCommitResult.Disrupted ? ActionExecutionResult.Disrupted : ActionExecutionResult.Rejected;
        actor.Combat?.MarkFlourishUsed();
        if (dest != actor.GridPosition && await _movement.ExecuteCharge(actor, dest) != ActionExecutionResult.Completed)
            return ActionExecutionResult.Disrupted;

        if (!CanStillAct(actor)) return ActionExecutionResult.Disrupted;

        StrikeContext? strike = null;
        void Capture(ResolvedStrikeEvent e) { if (ReferenceEquals(e.Context?.SourceAction, action)) strike = e.Context; }
        var channel = Channel;
        channel.StrikeResolved += Capture;
        ActionExecutionResult result;
        try
        {
            // Awaited: the strike may prompt a reaction.
            using (channel.ClaimStrikes(actor, action))
                result = await action.ResolveAfterMovementWithResultAsync(actor, target);
        }
        finally { channel.StrikeResolved -= Capture; }

        if (result == ActionExecutionResult.Completed)
        {
            await _events.Emit(new BattleEvent
            {
                Type = BattleEventType.ActionUsed,
                Source = actor,
                Target = target,
                Description = $"{actor.Name} charges {target.Name}"
            });

            if (strike != null) await _events.EmitStrike(actor, target, strike);
        }
        return result;
    }

    private static bool CanStillAct(ICharacter actor) => actor.Health?.IsAlive == true
        && actor.Conditions?.HasCondition(PF2e.Conditions.Condition.Unconscious) != true;

    /// <summary>One reachability map for all candidates in a synchronous targeting query.</summary>
    internal System.Func<ICharacter, bool> CreateChargeTargetFilter(ICharacter actor)
    {
        var query = new ChargeReachabilityQuery(_grid, actor, Runtime?.Spatial);
        return target => query.FindDestination(target) != null;
    }

    private PF2eVec? FindChargeTile(ICharacter actor, ICharacter target)
        => new ChargeReachabilityQuery(_grid, actor, Runtime?.Spatial).FindDestination(target);

    /// <summary>The square the host moves <paramref name="actor"/> to before the action's Strike, so the forecast
    /// reads flanking, cover, range and light from there: the Sudden Charge square and the Dimensional Assault
    /// landing. Null for an action that Strikes from where the actor stands or lets Core pick the square.</summary>
    internal PF2eVec? StrikeOrigin(ICharacter actor, BaseAction action, ICharacter target) => action switch
    {
        SuddenChargeAction => FindChargeTile(actor, target),
        Ungilded.Rules.ClassAction { Spec.Id: "dimensional-assault" } => Ungilded.Rules.ClassAction.TeleportDestination(Encounter, actor, target),
        _ => null,
    };
}
