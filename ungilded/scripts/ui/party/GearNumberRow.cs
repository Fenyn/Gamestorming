using Godot;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>One number on the equipment page. While a piece of gear is pointed at, the old number stands beside the
/// new one, and the new one's colour says which is better.</summary>
public partial class GearNumberRow : HBoxContainer
{
    private Label _name = null!, _was = null!, _arrow = null!;
    private RollLabel _now = null!;

    public string Label => _name.Text;
    public string Shown => _was.Visible ? $"{_was.Text} → {_now.Target}" : _now.Target;

    public override void _Ready()
    {
        _name = GetNode<Label>("%Name");
        _was = GetNode<Label>("%Was");
        _arrow = GetNode<Label>("%Arrow");
        _now = GetNode<RollLabel>("%Now");
    }

    public void ShowValue(string label, string value, bool roll)
    {
        _name.Text = label;
        _was.Visible = _arrow.Visible = false;
        _now.ThemeTypeVariation = ThemeNames.PartyValue;
        _now.Set(value, roll);
    }

    public void ShowChange(GearChange change, bool roll = false)
    {
        _name.Text = change.Label;
        _was.Visible = _arrow.Visible = true;
        _was.Text = change.Was;
        _now.ThemeTypeVariation = change.Better switch { true => ThemeNames.PartyValueUp, false => ThemeNames.PartyValueDown, _ => ThemeNames.PartyValue };
        _now.Set(change.Now, roll);
    }
}
