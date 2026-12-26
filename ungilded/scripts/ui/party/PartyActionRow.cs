using Godot;

namespace Ungilded.UI;

/// <summary>An action's row, with how often it can be used beside a symbol at the right. The symbol takes the colour of
/// the number, and the mouse over either shows the rule.</summary>
public partial class PartyActionRow : PartyRow
{
    private TextureRect _symbol = null!;

    public string Rule { get => GetNode<Control>("%Uses").TooltipText; set => GetNode<Control>("%Uses").TooltipText = value; }

    public override void _Ready()
    {
        _symbol = GetNode<TextureRect>("%Symbol");
        base._Ready();
    }

    protected override void Paint()
    {
        base.Paint();
        _symbol?.SetSelfModulate(GetNode<Label>("%Count").GetThemeColor("font_color"));
    }
}
