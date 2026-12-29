using System.Collections.Generic;

namespace Ungilded.Combat;

/// <summary>One button hint along the bottom edge: the key (an input action, several joined by
/// "+" to share one keycap, or a literal such as "LMB" when <see cref="IsAction"/> is false) and
/// what it does. <see cref="MouseButton"/> shares the keycap ahead of the key ("RMB Esc").
/// <see cref="PadOnly"/> hints show while the controller is in use.</summary>
public readonly record struct KeyHint(string Key, string Label, bool IsAction = true, string MouseButton = "", bool PadOnly = false);

/// <summary>What the FFT-style prompts say in one turn mode: the instruction pill at the top
/// centre (empty hides it) and the button hints along the bottom.</summary>
public sealed record CommandPrompt(string Instruction, IReadOnlyList<KeyHint> Hints);

/// <summary>
/// The per-mode table behind the instruction pill and the button-hint row. One entry per
/// <see cref="PlayerTurnMode"/>; plain data, so a wording change never touches the HUD code.
/// </summary>
public static class CommandPrompts
{
    private const string Click = "LMB";
    private const string RightClick = "RMB";

    private static readonly KeyHint Rotate = new($"{Ungilded.UI.InputNames.RotateLeft}+{Ungilded.UI.InputNames.RotateRight}", "Rotate");
    private static readonly KeyHint Zoom = new("Wheel", "Zoom", IsAction: false);
    private static readonly KeyHint Cancel = new(Ungilded.UI.InputNames.UiCancel, "Cancel", MouseButton: RightClick);

    /// <summary>Held while a forecast shows: every ledger at once.</summary>
    private static readonly KeyHint Details = new(Ungilded.UI.InputNames.ForecastDetails, "Details");

    private static readonly KeyHint NextTarget = new(Ungilded.UI.InputNames.NextTarget, "Next target", PadOnly: true);

    private static readonly CommandPrompt Idle = new("", new[]
    {
        new KeyHint(Ungilded.UI.InputNames.Move, "Move"),
        new KeyHint(Ungilded.UI.InputNames.Look, "Look", PadOnly: true),
        new KeyHint(Ungilded.UI.InputNames.NextTarget, "Panels", PadOnly: true),
        Rotate, Zoom,
        new KeyHint(Ungilded.UI.InputNames.Focus, "Centre"),
        new KeyHint(Ungilded.UI.InputNames.Overview, "Overview"),
        new KeyHint(Ungilded.UI.InputNames.Help, "Help"),
    });

    private static readonly IReadOnlyDictionary<PlayerTurnMode, CommandPrompt> Table =
        new Dictionary<PlayerTurnMode, CommandPrompt>
        {
            [PlayerTurnMode.Idle] = Idle,
            [PlayerTurnMode.Moving] = new("Move", new[] { new KeyHint(Click, "Move here", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingMove] = new("Move", new[] { new KeyHint(Click, "Move here", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingStrike] = new("Strike", new[] { Details, NextTarget, new KeyHint(Click, "Strike", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingSpellTarget] = new("Cast", new[] { Details, NextTarget, new KeyHint(Click, "Cast", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingSpellTargets] = new("Cast", new[] { Details, NextTarget, new KeyHint(Click, "Add target", false), new KeyHint(Ungilded.UI.InputNames.ConfirmSet, "Cast"), Cancel }),
            [PlayerTurnMode.SelectingAreaOrigin] = new("Cast", new[] { Details, NextTarget, new KeyHint(Click, "Cast", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingAreaSquares] = new("Cast", new[] { Details, NextTarget, new KeyHint(Click, "Add or remove square", false), new KeyHint(Ungilded.UI.InputNames.ConfirmSet, "Cast"), Cancel, Rotate }),
            [PlayerTurnMode.SelectingSkillTarget] = new("Skill", new[] { Details, NextTarget, new KeyHint(Click, "Use", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingDelaySlot] = new("Delay", new[] { new KeyHint(Click, "Act after", false), Cancel }),
            [PlayerTurnMode.SelectingBombTarget] = new("Throw", new[] { Details, NextTarget, new KeyHint(Click, "Throw", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingFeatDestination] = new("Destination", new[] { Details, new KeyHint(Click, "Choose", false), Cancel, Rotate }),
            [PlayerTurnMode.SelectingFeatTarget] = new("Target", new[] { Details, NextTarget, new KeyHint(Click, "Choose", false), Cancel, Rotate }),
        };

    public static CommandPrompt For(PlayerTurnMode mode) => Table.TryGetValue(mode, out var prompt) ? prompt : Idle;

    private static readonly KeyHint Layer = new($"{Ungilded.UI.InputNames.LayerUp}+{Ungilded.UI.InputNames.LayerDown}", "Height");

    private static readonly KeyHint OtherCreature = new(Ungilded.UI.InputNames.SwitchCreature, "Other creature");

    /// <param name="canSwitch">The pointer is on a square two creatures share, and either can be chosen.</param>
    public static CommandPrompt For(PlayerTurnMode mode, int? layerFeet, bool canChangeLayer, bool canSwitch)
    {
        var prompt = For(mode, layerFeet, canChangeLayer);
        return canSwitch ? prompt with { Hints = new List<KeyHint>(prompt.Hints) { OtherCreature } } : prompt;
    }

    /// <summary>The Moving prompt for an actor with more than one move layer: the pill names the
    /// layer (walk, burrow, ground, or the altitude a Fly ends at) and a hint row adds the layer keys.</summary>
    public static CommandPrompt For(PlayerTurnMode mode, int? layerFeet, bool canChangeLayer)
    {
        if (mode != PlayerTurnMode.Moving || !canChangeLayer) return For(mode);
        string instruction = layerFeet switch
        {
            null => "Move",
            < 0 => "Burrow",
            0 => "Ground",
            { } feet => $"Fly {feet} ft",
        };
        return new CommandPrompt(instruction, new[] { new KeyHint(Click, "Move here", false), Layer, Cancel, Rotate });
    }
}
