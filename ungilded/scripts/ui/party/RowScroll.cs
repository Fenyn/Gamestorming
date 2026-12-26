using Godot;

namespace Ungilded.UI;

/// <summary>A window on a <see cref="PartyRowList"/> that keeps the lit row in view.</summary>
public partial class RowScroll : ScrollContainer
{
    private float _row;
    private int _most;

    public void Fit(int rows, int most, float rowHeight)
    {
        (_most, _row) = (most, rowHeight);
        CustomMinimumSize = new Vector2(0, Mathf.Min(rows, most) * rowHeight);
    }

    public void Reveal(int row)
    {
        int top = (int)(row * _row), page = (int)(_most * _row);
        if (top < ScrollVertical) ScrollTo(top);
        else if (top + _row > ScrollVertical + page) ScrollTo((int)(top + _row) - page);
    }

    /// <summary>Deferred: new rows give the scroll its range at the end of the frame.</summary>
    private void ScrollTo(int top) => SetDeferred(PropertyName.ScrollVertical, top);
}
