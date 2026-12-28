using System.Collections.Generic;
using Ungilded.Combat;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The FFT instruction pill at the top centre and the button hints along the bottom edge.
/// Renders a <see cref="CommandPrompt"/> and nothing else; the scene decides when to show it.
/// </summary>
public partial class CommandPromptView : Control
{
    [Export] public Control Pill { get; set; } = null!;
    [Export] public Label Instruction { get; set; } = null!;
    [Export] public HFlowContainer Hints { get; set; } = null!;

    public string InstructionText => Instruction.Text;
    public bool PillShown => Pill.Visible;

    private readonly List<string> _hintLabels = new();

    /// <summary>What each shown hint does ("Move", "Cancel"), in order; empty while hidden.</summary>
    public IReadOnlyList<string> HintLabels => _hintLabels;

    private CommandPrompt? _shown;

    public override void _Ready() => Settings.KeyBindings.Watch(this, () => Render(_shown));

    public void Render(CommandPrompt? prompt)
    {
        _shown = prompt;
        Visible = prompt != null;
        _hintLabels.Clear();
        if (prompt == null) return;
        Instruction.Text = prompt.Instruction;
        Pill.Visible = prompt.Instruction.Length > 0;
        foreach (var child in Hints.GetChildren())
        {
            Hints.RemoveChild(child);
            child.QueueFree();
        }
        foreach (var hint in prompt.Hints) AddHint(hint);
    }

    /// <summary>A keycap and its label share a box, so a row never breaks between them.</summary>
    private void AddHint(KeyHint hint)
    {
        _hintLabels.Add(hint.Label);
        string key = hint.IsAction ? string.Join(" ", System.Array.ConvertAll(hint.Key.Split('+'), k => InputNames.KeyLabelFor(k))) : hint.Key;
        var keycap = new PanelContainer { ThemeTypeVariation = ThemeNames.HintKeycap, MouseFilter = MouseFilterEnum.Ignore };
        keycap.AddChild(new Label
        {
            Text = hint.MouseButton.Length > 0 ? $"{hint.MouseButton} {key}" : key,
            ThemeTypeVariation = ThemeNames.HintKeycapLabel,
            MouseFilter = MouseFilterEnum.Ignore,
        });
        var pair = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore };
        pair.AddThemeConstantOverride("separation", Hints.GetThemeConstant("h_separation"));
        pair.AddChild(keycap);
        pair.AddChild(new Label { Text = hint.Label, ThemeTypeVariation = ThemeNames.HintRowLabel, MouseFilter = MouseFilterEnum.Ignore });
        Hints.AddChild(pair);
    }
}
