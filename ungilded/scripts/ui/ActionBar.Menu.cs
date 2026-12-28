using Godot;

namespace Ungilded.UI;

/// <summary>Placement of the command menu beside the hero card, and its open state.</summary>
public partial class ActionBar
{
    /// <summary>The hero card the menu sits beside, bottom edges flush. The menu follows the card
    /// when it grows (conditions, resources) or hides.</summary>
    [Export] public Control? DockCard { get; set; }

    /// <summary>Pixels between the card and the menu.</summary>
    [Export] public float SideGap { get; set; } = 8f;

    /// <summary>Margins (left, bottom) the menu keeps from the screen edges while the card is
    /// hidden: clear of the timeline on the left and the unit cards along the bottom.</summary>
    [Export] public Vector2 FallbackMargins { get; set; } = new(232, 198);

    private void WireDock()
    {
        _stack.MinimumSizeChanged += Redock;
        Resized += Redock;
        VisibilityChanged += Redock;
        Redock();
        WireColumn();
        if (DockCard == null) return;
        DockCard.Resized += Redock;
        DockCard.VisibilityChanged += Redock;
    }

    /// <summary>Put the menu right of the card on its bottom line, a sub-menu opening to its
    /// right. The menu and an open sub-menu share a bottom edge, so a long sub-menu grows upward.
    /// Deferred, so it reads the card after its own layout pass.</summary>
    private void Redock() => Callable.From(PlaceBesideCard).CallDeferred();

    private void PlaceBesideCard()
    {
        if (!IsInsideTree()) return;
        var size = _stack.GetCombinedMinimumSize();
        _stack.Size = size;
        // The menu is the stack's first column and bottom-aligned, so the stack's left and bottom
        // edges are the menu's. The stack's position is local to this full-screen control.
        Vector2 bottomLeft = DockCard is { } card && card.IsVisibleInTree()
            ? card.GetGlobalRect().End - GetGlobalRect().Position + new Vector2(SideGap, 0)
            : new Vector2(FallbackMargins.X, Size.Y - FallbackMargins.Y);
        // Whole pixels, so the pixel font lands on the screen grid and stays crisp.
        _stack.Position = new Vector2(bottomLeft.X, bottomLeft.Y - size.Y).Round();
        PlaceAimPanel();
        QueueColumn();
    }

    /// <summary>FFT style: the menu closes while the player picks a tile or a target, and opens
    /// again on cancel or when the action ends. While it is closed only Move, Confirm and Esc answer.</summary>
    public void SetMenuShown(bool shown)
    {
        _stack.Visible = shown;
        _aimPanel.Visible = !shown;
        if (!shown) CloseFlyout();
    }

    public bool MenuShown => _stack.Visible;

    /// <summary>The global rect covering the menu and its open sub-menu, for HUD parts that keep
    /// off it (tutorial tips, the reaction prompt). Empty while the menu is not shown.</summary>
    public Rect2 MenuRect
    {
        get
        {
            if (!_bar.IsVisibleInTree()) return new Rect2();
            var rect = _bar.GetGlobalRect();
            return _flyout.IsVisibleInTree() ? rect.Merge(_flyout.GetGlobalRect()) : rect;
        }
    }

    /// <summary>The global rect of the action row above the hero card. Empty while the menu shows instead.</summary>
    public Rect2 AimRect => _aimPanel.IsVisibleInTree() ? _aimPanel.GetGlobalRect() : new Rect2();
}
