using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.UI;

/// <summary>The rolls that come down from the center of the screen into their lines.</summary>
public partial class CombatLogPanel
{
    /// <summary>The newest action, at its last roll when it has one.</summary>
    public LogSpot? Newest => !IsInstanceValid(_action) ? null : new(_action!, _action!.Details.LastOrDefault(line => line.Roll != null) ?? _action.Title);

    /// <summary>Keep a whole action out of the log while the board is busy with the one before it.</summary>
    public void SetWaiting(CombatLogEntryView row, bool waiting)
    {
        if (!IsInstanceValid(row) || row.Waiting == waiting) return;
        row.Waiting = waiting;
        RefreshRows();
        _settle = 3;
    }

    /// <summary>The line that follows a roll once the board has played it; null takes it back.</summary>
    public void Expect(LogSpot spot, LogDetail? coming)
    {
        if (IsInstanceValid(spot.Row)) spot.Row.Expect(spot.Line, coming);
    }

    /// <summary>Take back every expected line whose event never came.</summary>
    public void ForgetExpected()
    {
        foreach (var row in _rows.Where(row => row.ExpectsAny && row.Flying.Count == 0))
        {
            row.ForgetExpected();
            row.Render(_format, Expanded);
        }
    }

    /// <summary>A result leaves for its line: show the end of the log and keep the line's room.</summary>
    public void Launch(LogSpot spot)
    {
        if (!IsInstanceValid(spot.Row)) return;
        spot.Row.Flying.Add(spot.Line);
        Places(spot);
        RefreshRows();
        if (_tipOwner == spot.Row) HideTip();
        JumpToLatest();
    }

    /// <summary>Where the words of the finished entry stand, from the entry's top left.</summary>
    public IReadOnlyList<LogPlace> Places(LogSpot spot)
    {
        if (!IsInstanceValid(spot.Row)) return Array.Empty<LogPlace>();
        var places = spot.Row.Landing(_format, Expanded, out bool grown);
        if (grown)
        {
            RefreshRows();
            _settle = 3;
        }
        return places;
    }

    /// <summary>The result has touched down: print its line.</summary>
    public void Land(LogSpot spot)
    {
        if (!IsInstanceValid(spot.Row)) return;
        spot.Row.Land(spot.Line);
        spot.Row.Render(_format, Expanded);
        RefreshRows();
        spot.Row.EndReserve();
        _settle = 3;
    }
}
