using System.Threading;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>Turn ends and HP changes on the battle event stream. The runner watches every combatant's
/// HP (SubscribeCharacter), and plays what no executor presents at the next flush.</summary>
public sealed partial class CombatSession
{
    /// <summary>
    /// End the current turn. Its end-of-turn effects (a persistent damage tick) play and can decide
    /// the encounter before the next creature's start-of-turn effects run; a death at that turn start
    /// (a failed recovery check) can decide it too. True when the encounter ended.
    /// </summary>
    private async Task<bool> EndTurnAsync(CancellationToken cancellationToken)
    {
        await _turnManager.FinishTurnAsync();
        await _runner.FlushAsync();
        if (await EndIfDecided(cancellationToken))
            return true;
        await ChooseCommitmentsAsync();
        _turnManager.AdvanceTurn();
        await _runner.FlushAsync();
        // The new turn has only started: its end-of-turn effects do not run if this ends the fight.
        return await EndIfDecided(cancellationToken, finishCurrentTurn: false);
    }

    /// <summary>
    /// The single victory gate: runs the end-of-encounter flow (EndEncounter, EncounterEnded event,
    /// <see cref="Finish"/>) exactly once. Prefers a result already latched by a mid-turn death,
    /// otherwise checks now. Returns true when the encounter ended.
    /// House rule (audit C2), as BattleSimulator.End: the end-of-turn effects of a turn the result
    /// interrupted still run, and they play before EncounterEnded, which drops anything still queued.
    /// The result stays the one decided here.
    /// </summary>
    private async Task<bool> EndIfDecided(CancellationToken cancellationToken, bool finishCurrentTurn = true)
    {
        var result = _pendingResult != BattleResult.InProgress
            ? _pendingResult
            : EvaluateEncounter();
        if (result == BattleResult.InProgress)
            return false;
        _pendingResult = result;

        if (finishCurrentTurn && _turnManager.IsEncounterActive && !_turnManager.CurrentTurnFinished)
        {
            await _turnManager.FinishTurnAsync();
            await _runner.FlushAsync();
        }
        if (result == BattleResult.Team1Wins) RestoreWithFreshBlood();
        if (_turnManager.IsEncounterActive)
            _turnManager.EndEncounter();
        await _runner.Emit(BattleEventType.EncounterEnded, description: result.ToString());
        await TutorialEncounterEnded(result, cancellationToken);
        Finish(result);
        return true;
    }

    /// <summary>Mark the HP change an event shows as presented, for an event the scene plays outside
    /// the runner, so the next flush does not play it again.</summary>
    public void ClaimPresented(BattleEvent evt) => _runner?.Claim(evt);

    /// <summary>Play the HP changes the engine recorded for <paramref name="target"/> now, one runner
    /// event each, for a host that changed HP at a pause point. Its conditions play at the next flush.</summary>
    public Task PresentPendingHealth(ICharacter target, ICharacter? source = null)
        => _runner == null ? Task.CompletedTask : AwaitEncounter(() => _runner.EmitPendingAsync(target, source));
}
