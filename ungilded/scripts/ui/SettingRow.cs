using System;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// One line of the options: a caption on the left and a value on the right. The row with focus is
/// lit, and the pointer takes focus with it, so one row is lit at a time.
/// </summary>
public abstract partial class SettingRow : PanelContainer
{
    [Export] public string Caption { get; set; } = "";

    /// <summary>What the option does, shown under the list while the row is lit. Empty where the
    /// caption says it.</summary>
    [Export] public string Hint { get; set; } = "";

    [Export] public StringName RestVariation { get; set; } = "";
    [Export] public StringName LitVariation { get; set; } = "";
    [Export] public StringName CaptionVariation { get; set; } = "";
    [Export] public StringName CaptionLitVariation { get; set; } = "";

    /// <summary>Fires as the row is lit.</summary>
    public event Action<SettingRow>? Lit;

    protected Label ValueLabel { get; private set; } = null!;
    private Label _caption = null!;

    public string ValueText => ValueLabel.Text;

    public override void _Ready()
    {
        _caption = GetNode<Label>("%Caption");
        ValueLabel = GetNode<Label>("%Value");
        _caption.Text = Caption;
        MouseEntered += () => GrabFocus();
        FocusEntered += () => { Light(true); Lit?.Invoke(this); };
        FocusExited += () => Light(false);
        Light(false);
    }

    private void Light(bool lit)
    {
        ThemeTypeVariation = lit ? LitVariation : RestVariation;
        _caption.ThemeTypeVariation = ValueLabel.ThemeTypeVariation = lit ? CaptionLitVariation : CaptionVariation;
    }

    protected static bool IsClick(InputEvent e) => e is InputEventMouseButton { Pressed: true, ButtonIndex: MouseButton.Left };
}
