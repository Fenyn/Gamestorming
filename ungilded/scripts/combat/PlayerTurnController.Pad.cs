using System;
using System.Collections.Generic;
using System.Linq;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>What the controller's cursor may point at in the current mode.</summary>
public sealed partial class PlayerTurnController
{
    /// <summary>Null while an action plays or the Delay slot is picked from the timeline.</summary>
    /// <param name="foes">The squares of the living foes, which an area visits.</param>
    public PadAim? AimForPad(IReadOnlyList<PF2eVec> foes)
    {
        if (_mode == PlayerTurnMode.SelectingDelaySlot) return null;
        bool choosing = _mode is PlayerTurnMode.SelectingFeatTarget or PlayerTurnMode.SelectingFeatDestination;
        if (_busy && !choosing) return null;
        var none = Array.Empty<PF2eVec>();
        if (_current == null || _mode == PlayerTurnMode.Idle)
            return new PadAim(_mode, PadAimKind.Look, _current?.GridPosition ?? foes.FirstOrDefault(), none, none, false);

        var home = (_featActor ?? _current).GridPosition;
        if (_mode is PlayerTurnMode.Moving or PlayerTurnMode.SelectingMove or PlayerTurnMode.SelectingFeatDestination)
            return new PadAim(_mode, PadAimKind.Square, home, none, none, CanChangeMoveLayer);

        bool skillArea = _mode == PlayerTurnMode.SelectingSkillTarget && _skillAreaAim;
        if (skillArea || _mode is PlayerTurnMode.SelectingAreaOrigin or PlayerTurnMode.SelectingAreaSquares)
        {
            var kind = _cornerAim ? PadAimKind.Corner : _pointAim ? PadAimKind.Point : PadAimKind.Square;
            return new PadAim(_mode, kind, home, foes, skillArea ? _skillTiles : _spellTiles, false);
        }

        IEnumerable<PF2eVec> targets = _mode == PlayerTurnMode.SelectingFeatTarget
            ? _featTargets.Values.Distinct().Select(c => c.GridPosition)
            : _aimed.Count > 0 ? _aimed.Select(c => c.GridPosition)
            : _mode == PlayerTurnMode.SelectingSkillTarget ? _skillTiles : _spellTiles;
        return new PadAim(_mode, PadAimKind.Square, home, targets.Distinct().ToList(), none, false);
    }
}
