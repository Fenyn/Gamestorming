using Godot;

namespace Ungilded.UI;

/// <summary>The spell hover: a detail card while the pointer rests on a chip that carries one. It sits
/// right of the sub-menu where it fits, else above the sub-menu against the right margin, short until the
/// Details key is held. The wheel over the chip scrolls its rulebook text, and the card stays while
/// the pointer moves onto it.</summary>
public partial class ActionBar
{
    /// <summary>Pixels between the hover, the sub-menu and the screen edge.</summary>
    [Export] public float HoverGap { get; set; } = 8f;
    [Export] public float ScreenMargin { get; set; } = 16f;

    /// <summary>Pixels at the right of the screen that sub-menus and hovers keep clear, for the combat log.</summary>
    [Export] public float RightMargin { get; set; } = 16f;

    /// <summary>Width of the full card and of the short one.</summary>
    [Export] public float HoverWidth { get; set; } = 560f;
    [Export] public float ShortHoverWidth { get; set; } = 456f;

    /// <summary>Tallest the rulebook text draws beside the sub-menu, and above it.</summary>
    [Export] public float RulesHeightBeside { get; set; } = 380f;
    [Export] public float RulesHeightAbove { get; set; } = 156f;

    /// <summary>Pixels one wheel notch scrolls the rulebook text.</summary>
    [Export] public int WheelStep { get; set; } = 52;

    private Control _hover = null!;
    private ActionDetailCard _hoverCard = null!;
    private Timer _hoverGrace = null!;
    private Control _detailsHint = null!;
    private bool _detailsHeld;
    private ChipSpec? _hoveredChip;

    /// <summary>The hover panel, for capture spikes. Hidden while no chip with a card is hovered.</summary>
    public Control HoverPanel => _hover;

    private void WireHover()
    {
        _hover = GetNode<Control>("%ActionHover");
        _hoverCard = _hover.GetNode<ActionDetailCard>("%HoverCard");
        _detailsHint = _hover.GetNode<Control>("%DetailsHint");
        Settings.KeyBindings.Watch(this, () => _hover.GetNode<Label>("%DetailsKey").Text = InputNames.KeyLabelFor(InputNames.ForecastDetails));
        _hoverGrace = GetNode<Timer>("%HoverGrace");
        _hoverGrace.Timeout += OnHoverGraceEnded;
        _hover.Visible = false;
        _hover.MinimumSizeChanged += () => Callable.From(PlaceHover).CallDeferred();
        _flyout.ChipScrolled += notches => _hoverCard.ScrollRules(notches * WheelStep);
    }

    private void PlaceHover()
    {
        if (!IsInsideTree() || !_hover.Visible) return;
        var menu = _flyout.IsVisibleInTree() ? _flyout.GetGlobalRect() : _bar.GetGlobalRect();
        var size = _hover.GetCombinedMinimumSize();
        var origin = GetGlobalRect().Position;
        // Above the sub-menu the two share a right edge, unless the sub-menu is narrower than the card.
        float right = Mathf.Min(Size.X - RightMargin, Mathf.Max(menu.End.X - origin.X, _bar.GetGlobalRect().End.X - origin.X + HoverGap + size.X));
        bool beside = BesideFits(menu, size.X);
        float x = beside ? menu.End.X - origin.X + HoverGap : right - size.X;
        float bottom = beside ? menu.End.Y - origin.Y : menu.Position.Y - origin.Y - HoverGap;
        _hover.Size = size;
        _hover.Position = new Vector2(x, Mathf.Max(ScreenMargin, bottom - size.Y)).Round();
    }

    private bool BesideFits(Rect2 menu, float width)
        => menu.End.X - GetGlobalRect().Position.X + HoverGap + width <= Size.X - RightMargin;

    private void PresentHover(ChipSpec? spec)
    {
        _hoveredChip = spec;
        if (spec?.Card is { } card)
        {
            _hoverGrace.Stop();
            PresentCard(card);
        }
        else if (spec != null) HideHover();
        else if (_hover.Visible && _hoverGrace.IsInsideTree()) _hoverGrace.Start();
    }

    private void PresentCard(Ungilded.Data.ActionDetail card)
    {
        bool beside = BesideFits(_flyout.IsVisibleInTree() ? _flyout.GetGlobalRect() : _bar.GetGlobalRect(), HoverWidth);
        _detailsHeld = Input.IsActionPressed(InputNames.ForecastDetails);
        _hoverCard.Compact = !beside && !_detailsHeld;
        _hoverCard.RulesMaxHeight = beside ? RulesHeightBeside : RulesHeightAbove;
        _detailsHint.Visible = _hoverCard.Compact;
        _hover.CustomMinimumSize = new Vector2(_hoverCard.Compact ? ShortHoverWidth : HoverWidth, 0);
        _hoverCard.Present(card);
        _hover.Visible = true;
        Callable.From(PlaceHover).CallDeferred();
    }

    /// <summary>The Details key switches the card under the pointer between short and full.</summary>
    public override void _Process(double delta)
    {
        PadStep();
        if (!_hover.Visible || _hoverCard.Detail is not { } card) return;
        if (Input.IsActionPressed(InputNames.ForecastDetails) != _detailsHeld) PresentCard(card);
    }

    private void OnHoverGraceEnded()
    {
        if (_hoveredChip != null || !_hover.Visible) return;
        if (!Devices.InputDevice.PadActive && _hover.GetGlobalRect().HasPoint(_hover.GetGlobalMousePosition())) _hoverGrace.Start();
        else HideHover();
    }

    private void HideHover()
    {
        _hoveredChip = null;
        _hoverGrace.Stop();
        _hover.Visible = false;
    }
}
