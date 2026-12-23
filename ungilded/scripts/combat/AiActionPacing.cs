using System.Threading;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>One pause per AI action cue, never per movement tile or damage target.</summary>
internal static class AiActionPacing
{
    internal static bool IsActionCue(BattleEventType type) => type is
        BattleEventType.MovementStarted or BattleEventType.AttackRolled or
        BattleEventType.SpellCast or BattleEventType.ActionUsed or BattleEventType.ShieldRaised;

    /// <summary>A forced move is part of the action that caused it, so it gets no pause.</summary>
    internal static Task Wait(Godot.SceneTree? tree, BattleEvent evt, bool playerControlled, float seconds, CancellationToken token)
        => !playerControlled && IsActionCue(evt.Type) && !evt.Get(BattleEventKeys.ForcedMove, false) && seconds > 0
            ? PausableDelay.Wait(tree, seconds, token) : Task.CompletedTask;
}
