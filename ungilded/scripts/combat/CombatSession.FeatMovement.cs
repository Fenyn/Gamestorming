using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public sealed partial class CombatSession
{
    private sealed record FeatStep(StrikeContext Strike, ICharacter Mover, IReadOnlyList<PF2eVec> Path);
    private readonly List<FeatStep> _pendingFeatSteps = new();

    // A strike counts only while this session owns its world and fights its attacker.
    private bool OwnsStrike(StrikeContext? strike)
        => OwnsWorld && strike?.Attacker is { } attacker
            && (_team1.Contains(attacker) || _team2.Contains(attacker) || _scope!.Registry.All.Contains(attacker));

    private void QueueFeatStep(StrikeContext strike, PF2eVec from, PF2eVec to)
    {
        if (!OwnsStrike(strike)) return;
        // Player skill commands already synchronize the positions they change.
        if (_playerActionDepth > 0 && strike.SourceAction is not StrikeAction) return;
        _pendingFeatSteps.Add(new FeatStep(strike, strike.Defender, new[] { from, to }));
    }
    private void QueueRogueMovement(StrikeContext strike, ICharacter actor, IReadOnlyList<PF2eVec> path)
    {
        if (strike == null || path.Count < 2 || !OwnsStrike(strike)) return;
        if (_playerActionDepth > 0 && strike.SourceAction is not StrikeAction) return;
        _pendingFeatSteps.Add(new FeatStep(strike, actor, path.ToArray()));
    }
    private async Task PresentFeatSteps(BattleEvent evt)
    {
        bool boundary = evt.Type is BattleEventType.ActionUsed or BattleEventType.TurnEnded or BattleEventType.TurnStarted or BattleEventType.EncounterEnded;
        if (!boundary && evt.Type != BattleEventType.DamageDealt) return;
        foreach (var step in _pendingFeatSteps.ToArray())
        {
            if (!boundary && !(evt.Target == step.Strike.Defender && (evt.Damage == null || ReferenceEquals(evt.Damage, step.Strike.DamageResult)))) continue;
            _pendingFeatSteps.Remove(step);
            var actor = step.Mover;
            await _runner.Emit(new BattleEvent { Type = BattleEventType.MovementStarted, Source = actor });
            for (int i = 1; i < step.Path.Count; i++)
                await _runner.Emit(new BattleEvent { Type = BattleEventType.MovementStep, Source = actor, Path = new() { step.Path[i - 1], step.Path[i] } });
            await _runner.Emit(new BattleEvent { Type = BattleEventType.MovementCompleted, Source = actor });
        }
    }
}
