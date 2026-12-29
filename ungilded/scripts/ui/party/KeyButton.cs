using System;
using Godot;

namespace Ungilded.UI;

/// <summary>A key and what it does. A click counts as the key.</summary>
public partial class KeyButton : HBoxContainer
{
    [Export] public StringName Action { get; set; } = "";
    [Export] public string Caption { get; set; } = "";

    public event Action<StringName>? Clicked;

    public override void _Ready()
    {
        var key = GetNode<Label>("%Key");
        var caption = GetNode<Label>("%Caption");
        caption.Text = Caption;
        caption.Visible = Caption.Length > 0;
        Settings.KeyBindings.Watch(this, () =>
        {
            key.Text = InputNames.KeyLabelFor(Action);
            Visible = key.Text.Length > 0;
        });
    }

    public override void _GuiInput(InputEvent e)
    {
        if (e is not InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true }) return;
        AcceptEvent();
        Clicked?.Invoke(Action);
    }
}
