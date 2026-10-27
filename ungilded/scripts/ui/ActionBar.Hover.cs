using Godot;

namespace Ungilded.UI;

/// <summary>The spell hover: a detail card right of the sub-menu while the pointer rests on a chip
/// that carries one. It stays while the pointer moves onto it, so its rulebook text can scroll.</summary>
public partial class ActionBar
{
    private Control _hover = null!;
    private ActionDetailCard _hoverCard = null!;
    private Timer _hoverGrace = null!;
    private ChipSpec? _hoveredChip;

    /// <summary>The hover panel, for capture spikes. Hidden while no chip with a card is hovered.</summary>
    public Control HoverPanel => _hover;

    private void WireHover()
    {
        _hover = GetNode<Control>("%ActionHover");
        _hoverCard = _hover.GetNode<ActionDetailCard>("%HoverCard");
        _hoverGrace = GetNode<Timer>("%HoverGrace");
        _hoverGrace.Timeout += OnHoverGraceEnded;
        _hover.Visible = false;
    }

    private void PresentHover(ChipSpec? spec)
    {
        _hoveredChip = spec;
        if (spec?.Card is { } card)
        {
            _hoverGrace.Stop();
            _hoverCard.Present(card);
            _hover.Visible = true;
        }
        else if (spec != null) HideHover();
        else if (_hover.Visible) _hoverGrace.Start();
    }

    private void OnHoverGraceEnded()
    {
        if (_hoveredChip != null || !_hover.Visible) return;
        if (_hover.GetGlobalRect().HasPoint(_hover.GetGlobalMousePosition())) _hoverGrace.Start();
        else HideHover();
    }

    private void HideHover()
    {
        _hoveredChip = null;
        _hoverGrace.Stop();
        _hover.Visible = false;
    }
}
