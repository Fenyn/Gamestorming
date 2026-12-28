using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The room the log makes for the roll tray. The box keeps its size and its bottom edge while a row in it opens,
/// so the older lines slide up and out at the top. <see cref="RollTray"/> says how high the row stands.</summary>
public partial class CombatLogPanel
{
    private CombatLogEntryView? _trayRow;
    private float _trayHeight, _box, _shut;

    /// <summary>The row with the tray in it, or null.</summary>
    public CombatLogEntryView? TrayRow => IsInstanceValid(_trayRow) ? _trayRow : null;

    /// <summary>The newest action, at its last roll when it has one.</summary>
    public LogSpot? Newest => !IsInstanceValid(_action) ? null : new(_action!, _action!.Details.LastOrDefault(line => line.Roll != null) ?? _action.Title);

    /// <summary>From one row to the next, and from the last row to the inside of the border.</summary>
    public float RowGap => _entries.GetThemeConstant("separation");
    public float BottomGap => _shell.GetThemeStylebox("panel").GetMargin(Side.Bottom) - Frame;

    /// <summary>From a row up to the rule over it.</summary>
    public float RuleRise => RuleGap + RuleHeight;
    private float Frame => _shell.GetThemeStylebox("panel") is StyleBoxFlat flat ? flat.BorderWidthBottom : 0;

    /// <summary>The inside of the log's border, and the place its text has.</summary>
    public Rect2 InsideRect => _shell.GetGlobalRect().Grow(-Frame);
    public Rect2 TextRect => _scroll.GetGlobalRect();

    /// <summary>True when the tray's row is the last one shown.</summary>
    public bool TrayLast => TrayRow != null && Below == 0;

    /// <summary>Open the row of <paramref name="spot"/> at its line, and show the end of the log.</summary>
    public void OpenTray(LogSpot spot, float height)
    {
        // The box never gets smaller than it stood before the roll.
        if (TrayRow == null) _box = Expanded ? Settled() : Mathf.Min(Mathf.Max(Settled(), _scroll.CustomMinimumSize.Y), CompactMaxHeight);
        else if (_trayRow != spot.Row) CloseTray();
        (_trayRow, _shut) = (spot.Row, 0);
        spot.Row.OpenTray(spot.Line, height);
        spot.Row.Render(_format, Expanded);
        if (_tipOwner == spot.Row) HideTip();
        RefreshRows();
        SizeTray(height, 0);
        JumpToLatest();
    }

    /// <param name="shut">How far the tray has closed, 0 to 1.</param>
    public void SizeTray(float height, float shut)
    {
        if (TrayRow is not { } row) return;
        (_trayHeight, _shut) = (height, shut);
        row.SizeTray(height);
        _settle = 3;
    }

    public void CloseTray()
    {
        if (TrayRow is { } row)
        {
            row.OpenTray(null);
            row.Render(_format, Expanded);
            // The label measures its text a frame later; until then the row keeps the room.
            row.CustomMinimumSize = new Vector2(0, row.DrawnHeight);
            _settle = 3;
        }
        _trayRow = null;
        RefreshRows();
    }

    /// <summary>Where the text of the tray's row goes on screen, under the lines over it.</summary>
    public Rect2 TrayPlace
    {
        get
        {
            var text = TextRect;
            float bottom = text.End.Y - Below + TrayLift;
            // An opened log that is not full yet stands at its top.
            bool atTop = Expanded && _entries.GetCombinedMinimumSize().Y <= _scroll.Size.Y;
            if ((!_follow || atTop) && TrayRow is { } row) bottom = row.GetGlobalRect().Position.Y + row.OpenHeight + _trayHeight;
            return new(text.Position.X, bottom - _trayHeight, text.Size.X, _trayHeight);
        }
    }

    /// <summary>The height of the rows under the tray's.</summary>
    private float Below
    {
        get
        {
            float height = 0;
            for (int i = _entries.GetChildCount() - 1; i >= 0; i--)
            {
                var child = _entries.GetChild(i);
                if (child == _trayRow) break;
                if (child is Control { Visible: true } row) height += (row is CombatLogEntryView entry ? entry.DrawnHeight : row.Size.Y) + RowGap;
            }
            return height;
        }
    }

    /// <summary>How far the log stays short of its end, so rows under the tray never push it out at the top.</summary>
    private float TrayLift => Mathf.Clamp(Below + _trayHeight - (Expanded ? _scroll.Size.Y : TrayBox()), 0, Below);

    /// <summary>The height of the closed log's text with every shown row finished.</summary>
    private float Settled()
    {
        var shown = _rows.Where(row => row.Visible).ToList();
        return Mathf.Min(shown.Sum(row => row.DrawnHeight) + RowGap * Mathf.Max(0, shown.Count - 1), CompactMaxHeight);
    }

    private float TrayBox()
    {
        float open = Mathf.Max(_box, Mathf.Min(_trayHeight + (_trayRow?.OpenHeight ?? 0), CompactMaxHeight));
        return Mathf.Lerp(open, Settled(), _shut);
    }
}
