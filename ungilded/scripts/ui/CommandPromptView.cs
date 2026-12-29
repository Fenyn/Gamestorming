using System.Collections.Generic;
using System.Linq;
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

    /// <summary>The controller's buttons for a hint, mouse hints included. In a fight the right
    /// stick turns the camera, so the shoulders are free for targets. Empty when it has none.</summary>
    private static string PadKey(KeyHint hint)
    {
        if (PadInstead.TryGetValue(hint.Key, out var tokens)) return Join(tokens);
        return hint.IsAction ? Join(hint.Key.Split('+')) : "";

        static string Join(string[] keys) => string.Join(" ", keys.Select(k => InputNames.KeyLabelFor(k)).Where(k => k.Length > 0).Distinct());
    }

    private static readonly Dictionary<string, string[]> PadInstead = new()
    {
        ["LMB"] = new[] { InputNames.Confirm },
        ["RMB"] = new[] { InputNames.Decline },
        [$"{InputNames.RotateLeft}+{InputNames.RotateRight}"] = new[] { "pad:RightStick" },
        ["Wheel"] = new[] { InputNames.ZoomOut, InputNames.ZoomIn },
    };

    /// <summary>A keycap and its label share a box, so a row never breaks between them.</summary>
    private void AddHint(KeyHint hint)
    {
        string key = Devices.InputDevice.PadActive ? PadKey(hint)
            : hint.IsAction ? string.Join(" ", System.Array.ConvertAll(hint.Key.Split('+'), k => InputNames.KeyLabelFor(k))) : hint.Key;
        if (key.Length == 0 || hint.PadOnly && !Devices.InputDevice.PadActive) return;
        _hintLabels.Add(hint.Label);
        var keycap = new PanelContainer { ThemeTypeVariation = ThemeNames.HintKeycap, MouseFilter = MouseFilterEnum.Ignore };
        keycap.AddChild(new Label
        {
            Text = hint.MouseButton.Length > 0 && !Devices.InputDevice.PadActive ? $"{hint.MouseButton} {key}" : key,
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
