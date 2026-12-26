using Godot;
using Ungilded.UI;

namespace Ungilded.Audio;

/// <summary>Gives every button that enters the tree its press sound, and a tick when the pointer or a key moves onto it.</summary>
public partial class ButtonSounds : Node
{
    private const ulong KeyWindowMs = 60;
    private static readonly StringName Wired = "sound_wired";

    private ulong _keyAt;

    public override void _EnterTree() => GetTree().NodeAdded += OnNodeAdded;
    public override void _ExitTree() => GetTree().NodeAdded -= OnNodeAdded;

    public override void _Input(InputEvent e)
    {
        if (e is InputEventKey { Pressed: true } or InputEventJoypadButton { Pressed: true }) _keyAt = Time.GetTicksMsec();
    }

    private void OnNodeAdded(Node node)
    {
        // An option row sounds its own steps.
        if (node is not BaseButton button || button.Owner is OptionRow || button.HasMeta(Wired)) return;
        button.SetMeta(Wired, true);
        button.Pressed += () => SoundBoard.Instance?.Play("ui_press");
        button.MouseEntered += () => { if (!button.Disabled) SoundBoard.Instance?.Play("ui_focus"); };
        // Focus also moves by itself, as when a page opens.
        button.FocusEntered += () => { if (Time.GetTicksMsec() - _keyAt < KeyWindowMs) SoundBoard.Instance?.Play("ui_focus"); };
    }
}
