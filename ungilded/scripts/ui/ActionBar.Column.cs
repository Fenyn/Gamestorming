using Godot;

namespace Ungilded.UI;

/// <summary>The decision slot left of the combat log, over the key hints. It moves above an open sub-menu
/// that would cover it.</summary>
public partial class ActionBar
{
    /// <summary>The slot's centre line, in pixels from the right edge of the screen. 0 leaves the slot where the scene puts it.</summary>
    [Export] public float SlotCentre { get; set; }

    /// <summary>The slot's bottom edge, in pixels from the bottom of the screen, while no sub-menu is open.</summary>
    [Export] public float SlotBottom { get; set; }

    private bool _columnQueued;

    private void WireColumn()
    {
        if (SlotCentre == 0) return;
        float half = (Decision.OffsetRight - Decision.OffsetLeft) / 2;
        Decision.AnchorLeft = Decision.AnchorRight = 1;
        Decision.OffsetLeft = SlotCentre - half;
        Decision.OffsetRight = SlotCentre + half;
        _flyout.ItemRectChanged += QueueColumn;
        _flyout.VisibilityChanged += QueueColumn;
        QueueColumn();
    }

    /// <summary>Deferred, so it reads the sub-menu after its own layout pass.</summary>
    private void QueueColumn()
    {
        if (_columnQueued || SlotCentre == 0) return;
        _columnQueued = true;
        Callable.From(PlaceColumn).CallDeferred();
    }

    private void PlaceColumn()
    {
        _columnQueued = false;
        if (!IsInsideTree()) return;
        float bottom = SlotBottom;
        if (_flyout.IsVisibleInTree() && _flyout.GetGlobalRect().End.X > Decision.GetGlobalRect().Position.X)
            bottom = Mathf.Min(bottom, _flyout.GetGlobalRect().Position.Y - GetGlobalRect().End.Y - SideGap);
        if (Decision.OffsetBottom == bottom && Decision.OffsetTop == bottom) return;
        Decision.OffsetTop = bottom;
        Decision.OffsetBottom = bottom;
    }
}
