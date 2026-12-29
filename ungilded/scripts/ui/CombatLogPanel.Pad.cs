using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The log's breakdowns for the controller, which has no pointer to hover with.</summary>
public partial class CombatLogPanel
{
    /// <summary>The figures with a breakdown in the rows now listed, oldest first.</summary>
    public IEnumerable<(CombatLogEntryView Row, LogTip Tip)> ShownFigures()
        => _rows.Where(row => row.IsVisibleInTree()).SelectMany(row => row.Figures
            .Where(figure => figure.Area.End.Y <= row.OpenHeight + 1).Select(figure => (row, figure.Tip)))
            .Where(figure => Expanded || _scroll.GetGlobalRect().Intersects(AreaOf(figure.row, figure.Tip) ?? default));

    /// <summary>Where a figure is drawn, or null once its row was written again.</summary>
    public Rect2? AreaOf(CombatLogEntryView row, LogTip tip)
    {
        if (!IsInstanceValid(row) || !row.IsVisibleInTree()) return null;
        foreach (var figure in row.Figures)
            if (ReferenceEquals(figure.Tip, tip)) return new Rect2(row.GlobalPosition + figure.Area.Position, figure.Area.Size);
        return null;
    }

    /// <summary>Show a figure's breakdown and bring its row into view. Null hides it.</summary>
    public void Point(CombatLogEntryView? row, LogTip? tip)
    {
        if (row == null || tip == null)
        {
            HideTip();
            return;
        }
        if (_tipOwner == row && _tip.Visible) return;
        if (Expanded) _scroll.EnsureControlVisible(row);
        ShowTip(row, tip);
    }
}
