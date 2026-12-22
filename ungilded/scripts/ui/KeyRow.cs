using System;
using Godot;
using Ungilded.Settings;

namespace Ungilded.UI;

/// <summary>One rebindable action and its key. A click or Enter asks for a new one.</summary>
public partial class KeyRow : SettingRow
{
    public event Action<KeyRow>? Pressed;

    public StringName Action { get; set; } = "";

    public override void _Ready()
    {
        base._Ready();
        KeyBindings.Watch(this, ShowKey);
    }

    public void ShowKey() => ValueLabel.Text = InputNames.KeyLabelFor(Action);

    public void ShowText(string text) => ValueLabel.Text = text;

    public void Press() => Pressed?.Invoke(this);

    public override void _GuiInput(InputEvent e)
    {
        if (!IsClick(e) && !e.IsActionPressed(InputNames.UiAccept)) return;
        AcceptEvent();
        Press();
    }
}
