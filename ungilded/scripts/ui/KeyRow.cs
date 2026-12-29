using System;
using Godot;
using Ungilded.Devices;
using Ungilded.Settings;

namespace Ungilded.UI;

/// <summary>One rebindable action, with its key or its controller button. A click or Accept asks for
/// a new one.</summary>
public partial class KeyRow : SettingRow
{
    public event Action<KeyRow>? Pressed;

    public StringName Action { get; set; } = "";

    /// <summary>The row shows the controller's button.</summary>
    public bool Pad { get; private set; }

    private bool _asking;

    public override void _Ready()
    {
        base._Ready();
        KeyBindings.Watch(this, () => { if (!_asking) ShowKey(); });
    }

    /// <summary>Show the action's key or button. The row hides where the device has none to change.</summary>
    public void ShowDevice(bool pad)
    {
        Pad = pad;
        Visible = KeyBindings.CanRebind(Action, pad);
        ShowKey();
    }

    public void ShowKey()
    {
        _asking = false;
        ValueLabel.Text = Pad ? PadGlyphs.Text(KeyBindings.ButtonOf(Action)) : InputNames.KeyName(Action);
    }

    public void ShowText(string text)
    {
        _asking = true;
        ValueLabel.Text = text;
    }

    public void Press() => Pressed?.Invoke(this);

    public override void _GuiInput(InputEvent e)
    {
        if (!IsClick(e) && !e.IsActionPressed(InputNames.UiAccept)) return;
        AcceptEvent();
        Press();
    }
}
