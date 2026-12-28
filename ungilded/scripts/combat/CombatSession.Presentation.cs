using System;
using System.Collections.Generic;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;

namespace Ungilded.Combat;

/// <summary>
/// The presenter shim, the strikes no executor presents, and the Recall Knowledge reveals that wait
/// for their roll.
///
/// <para><b>Strikes.</b> The runtime's <see cref="EncounterEvents.StrikeResolved"/> reports every resolved
/// strike. A strike an executor claimed is its own. So is a strike with no source action (the
/// Ungilded Strike executor resolves its Strikes that way) and a bomb throw (the bomb executor
/// plays every throw). Every other strike is the session's: a reaction, or a strike by the side
/// whose turn it is not (Retributive Strike), plays at once, as the engine drains it; a strike by
/// the acting side (Sudden Charge, a flurry, a feat strike, an AI feat strike) waits and
/// plays, one per result with its degree, before the next event of that action.</para>
///
/// <para><b>Outcomes.</b> Every HP change, death and condition is a typed outcome with an engine
/// sequence number (<see cref="CombatOutcome"/>). The runner attaches the outcomes an event shows
/// and presents each outcome once, so a skill executor's damage and a strike the session played
/// cannot both show. Queued strikes play in outcome order: before an event that carries an
/// outcome, only the strikes the engine resolved up to that outcome play.</para>
/// </summary>
public sealed partial class CombatSession
{
    private readonly List<StrikeContext> _queuedStrikes = new();
    private bool _playingQueuedStrikes;

    private readonly List<(ICharacter Actor, ICharacter Target, DegreeOfSuccess Degree)> _pendingReveals = new();

    /// <summary>True while this session's scope owns its runtime's world. False after teardown.</summary>
    private bool OwnsWorld => _scope != null && _runtime != null && ReferenceEquals(_runtime.World.Registry, _scope.Registry);

    private void OnStrikeResolved(ResolvedStrikeEvent strike)
    {
        if (!OwnsWorld) return;
        var runtime = _runtime!;
        var ctx = strike.Context;
        if (ctx?.Attacker == null || ctx.Defender == null) return;
        _watch?.NoteStrike(ctx);
        if (strike.PresentedByExecutor || runtime.Events.WasStrikePresented(ctx)
            || ctx.SourceAction == null || ctx.SourceAction is ThrowBombAction) return;

        if (ctx.SourceAction.IsReaction || CurrentActor is not { } actor || ctx.Attacker.TeamId != actor.TeamId)
            runtime.Lifetime.Track(PresentStrikeAsync(ctx, null));
        else
            _queuedStrikes.Add(ctx);
    }

    /// <summary>The roll, then the hit with its degree. <paramref name="flushed"/> is the runner's own
    /// DamageDealt for this strike when the flush reached it first: it gains the strike's attacker and
    /// degree instead of a second DamageDealt.</summary>
    private async Task PresentStrikeAsync(StrikeContext ctx, BattleEvent? flushed)
    {
        _runtime!.Events.RecordStrikePresented(ctx);
        string action = ctx.ActionName ?? ctx.SourceAction?.ActionName ?? "Strike";
        var attack = new BattleEvent
        {
            Type = BattleEventType.AttackRolled,
            Source = ctx.Attacker,
            Target = ctx.Defender,
            Degree = ctx.Degree,
            Description = $"{ctx.Attacker.Name} uses {action} against {ctx.Defender.Name}"
        }.WithStrike(ctx);
        attack.Set(RollDirector.StrikeKey, ctx);
        await _runner.Emit(attack);
        if (!ctx.Hit || ctx.DamageResult == null || ctx.SuppressDamageDelivery) return;

        int damage = ctx.DamageResult.TotalDamage;
        if (flushed != null)
        {
            flushed.Source = ctx.Attacker;
            flushed.Degree = ctx.Degree;
            return;
        }
        await _runner.Emit(new BattleEvent
        {
            Type = BattleEventType.DamageDealt,
            Source = ctx.Attacker,
            Target = ctx.Defender,
            IntValue = damage,
            DamageType = ctx.DamageResult.DamageType,
            Degree = ctx.Degree,
            Damage = ctx.DamageResult,
            Description = $"{ctx.Defender.Name} takes {damage} damage"
        });
    }

    /// <summary>Play the queued strikes before <paramref name="next"/>. When <paramref name="next"/>
    /// shows an outcome, only the strikes the engine resolved up to that outcome play; the rest wait
    /// for a later event. Not re-entered by the events those strikes emit, so the strikes keep their
    /// order.</summary>
    private async Task PlayQueuedStrikes(BattleEvent next)
    {
        if (_playingQueuedStrikes || _queuedStrikes.Count == 0) return;
        _playingQueuedStrikes = true;
        try
        {
            long? limit = next.Outcome?.Sequence;
            while (_queuedStrikes.Count > 0)
            {
                var ctx = _queuedStrikes[0];
                if (limit is long last && StrikeOrder(ctx) > last) break;
                _queuedStrikes.RemoveAt(0);
                // An executor that records its strike after presenting it owns it.
                if (_runtime!.Events.WasStrikePresented(ctx)) continue;
                bool flushed = next.Type == BattleEventType.DamageDealt && next.Damage != null
                    && ReferenceEquals(next.Damage, ctx.DamageResult);
                await PresentStrikeAsync(ctx, flushed ? next : null);
            }
        }
        finally
        {
            _playingQueuedStrikes = false;
        }
    }

    /// <summary>A queued strike's engine position: its damage outcome, else its resolution.</summary>
    private long StrikeOrder(StrikeContext ctx)
        => _runner.OutcomeFor(ctx.DamageResult)?.Sequence ?? _runner.Events.OutcomeFor(ctx)?.Sequence ?? 0;

    /// <summary>Player actions running now. A player command presents its own position changes.</summary>
    private int _playerActionDepth;

    /// <summary>Runs inside the executor's async command method, so the execution frame lasts until
    /// that command and its presentation finish.</summary>
    private void OnPlayerActionStarting()
    {
        _playerActionDepth++;
        _ = _runner.Events.BeginExecution();
    }

    private async Task OnPlayerActionFinishedAsync()
    {
        if (_playerActionDepth > 0) _playerActionDepth--;
        if (_queuedStrikes.Count > 0)
            await PlayQueuedStrikes(new BattleEvent { Type = BattleEventType.ActionUsed });
        ReleaseReveals(null);
        CompleteReadiedTurnRequest();
        HandOffToAiIfDue();
    }

    private void QueueReveal(ICharacter actor, ICharacter target, DegreeOfSuccess degree)
        => _pendingReveals.Add((actor, target, degree));

    /// <summary>Take one queued reveal out, for a view that shows it with its own roll.</summary>
    internal bool TakeReveal(ICharacter actor, ICharacter target, DegreeOfSuccess degree)
        => _pendingReveals.Remove((actor, target, degree));

    /// <summary>Hand the queued reveals of <paramref name="actor"/> (null: everyone) to the scene.</summary>
    private void ReleaseReveals(ICharacter? actor)
    {
        for (int i = 0; i < _pendingReveals.Count;)
        {
            var reveal = _pendingReveals[i];
            if (actor != null && !ReferenceEquals(reveal.Actor, actor)) { i++; continue; }
            _pendingReveals.RemoveAt(i);
            RecallKnowledgeLearned?.Invoke(reveal.Target, reveal.Degree);
        }
    }

    private void ClearPresentationQueues()
    {
        _queuedStrikes.Clear();
        _pendingReveals.Clear();
        _pendingFeatSteps.Clear();
        _playerActionDepth = 0;
    }

    /// <summary>
    /// Presenter shim: plays the queued strikes, forwards the event to the real presentation sink,
    /// then evaluates the result after a death or damage. If the encounter is decided mid-turn, it
    /// latches the result and unblocks any in-progress player turn so the turn loop reaches its single
    /// end-of-encounter gate at once; the AI plan stops through <c>AITurnExecutor.ShouldStop</c>. The
    /// victory flow itself still fires exactly once, from the loop's gate.
    /// </summary>
    private async Task OnBattleEvent(BattleEvent evt)
    {
        var runtime = _runtime!;
        using var binding = runtime.Enter();
        ReconcileOccupancy();
        await runtime.Lifetime.AwaitAsync(() => PlayQueuedStrikes(evt.Get(BattleEventKeys.Before, evt)));
        if (_watch != null) await runtime.Lifetime.AwaitAsync(() => _watch.BeforeEvent(evt));
        if (_presenter != null)
            await runtime.Lifetime.AwaitAsync(() => _presenter(evt));
        runtime.Lifetime.ThrowIfCancellationRequested();
        EventPresented?.Invoke(evt);
        runtime.Lifetime.ThrowIfCancellationRequested();
        if (_watch != null) await runtime.Lifetime.AwaitAsync(() => _watch.AfterEvent(evt));

        await PresentFeatSteps(evt);
        // A Recall Knowledge reveal waits for the check's roll: the actor's ActionUsed, or a turn edge.
        if (evt.Type == BattleEventType.ActionUsed && evt.Source != null) ReleaseReveals(evt.Source);
        else if (evt.Type is BattleEventType.TurnEnded or BattleEventType.TurnStarted or BattleEventType.EncounterEnded)
            ReleaseReveals(null);

        // Dying emits no CreatureDied, so damage is watched as well as deaths.
        if ((evt.Type == BattleEventType.CreatureDied || evt.Type == BattleEventType.DamageDealt)
            && !_finished
            && _pendingResult == BattleResult.InProgress)
        {
            var result = EvaluateEncounter();
            if (result != BattleResult.InProgress)
            {
                _pendingResult = result;
                _playerTurnTcs?.TrySetResult(PlayerTurnResolution.EndTurn);
            }
        }
    }
}
