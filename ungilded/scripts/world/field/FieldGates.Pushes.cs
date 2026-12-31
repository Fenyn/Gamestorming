using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>
/// One answer for each push against a shut seam. Its wall is several <see cref="FieldGate"/> tiles with
/// the seam's exit behind them, and one push reaches all of them.
/// </summary>
public partial class FieldGates
{
    /// <summary>Shut seams that have answered the push the leader still makes.</summary>
    private readonly HashSet<(string Screen, string Exit)> _pushed = new();

    /// <summary>True the first time the leader tries this exit since it last stood clear of its wall.
    /// An exit with no wall answers every try.</summary>
    internal bool IsNewPush(string screen, string exitId) => !IsPushed(screen, exitId) || _pushed.Add((screen, exitId));

    private void EndPush(FieldGate gate)
    {
        if (!IsPushed(gate.ScreenId, gate.ExitId)) _pushed.Remove((gate.ScreenId, gate.ExitId));
    }

    private bool IsPushed(string screen, string exitId) =>
        _gates.Concat(_stays).Any(g => g.LeaderInside && g.ScreenId == screen && g.ExitId == exitId);
}
