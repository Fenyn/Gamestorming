using System;
using System.Threading.Tasks;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>The end of a Stride or Leap: other creatures may answer with a reaction spell
/// (Propulsive Breeze). Core raises the offer only when the host calls it.</summary>
internal static class StrideEnd
{
    /// <param name="lastFrom">The square the mover left on its last step.</param>
    internal static async Task CheckAsync(ICharacter mover, PF2eVec lastFrom, BattleEventEmitter events)
    {
        var end = mover.GridPosition;
        var direction = new PF2eVec(Math.Sign(end.x - lastFrom.x), Math.Sign(end.y - lastFrom.y));
        await ReactionManager.CheckStrideEndReactions(mover, direction);
        // A spell that moved the mover (a push along its line) needs the board to follow.
        await events.EmitPositionSync(mover, end);
    }
}
