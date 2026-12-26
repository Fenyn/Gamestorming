using System;
using Godot;
using Ungilded.Content;

namespace Ungilded.UI;

/// <summary>One section of the spellbook in the strip across its top: the name over the slots left.</summary>
public partial class SpellTab : VBoxContainer
{
    public event Action? Clicked;

    public void Show(SpellSection section, bool lit)
    {
        var name = GetNode<Label>("%Name");
        name.Text = section.Name;
        name.ThemeTypeVariation = lit ? ThemeNames.PartyName : ThemeNames.PartyNameDim;
        GetNode<SlotPips>("%Pips").Show(section.Left, section.Most);
    }

    public override void _GuiInput(InputEvent e)
    {
        if (e is InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true }) Clicked?.Invoke();
    }
}
