using System.Collections.Generic;

namespace Ungilded.Combat;

/// <summary>
/// UI-facing snapshot of a pending reaction prompt. Pure Ungilded data, built by
/// <see cref="ReactionPromptBuilder"/> from the engine's ReactionPromptContext.
/// </summary>
public sealed record ReactionPromptView
{
    public required string ReactorName { get; init; }

    /// <summary>Engine UniqueId of the reactor, so the HUD can frame its party chip and plate.</summary>
    public int ReactorId { get; init; }

    /// <summary>Engine UniqueId of the creature that set the reaction off, or null when none is known.</summary>
    public int? SourceId { get; init; }

    /// <summary>The reaction's display name ("Shield Block", "Reactive Strike").</summary>
    public required string ReactionName { get; init; }

    /// <summary>Prompt heading, "Shield Block?".</summary>
    public string Title { get; init; } = "";

    /// <summary>Label of the accept button: "Block", "Strike" or "Use".</summary>
    public string AcceptLabel { get; init; } = "Use";

    /// <summary>At most two compact numbers: before→after pairs or labelled values.</summary>
    public IReadOnlyList<FigureView> Figures { get; init; } = System.Array.Empty<FigureView>();

    /// <summary>What set the reaction off, one sentence: "Goblin C leaves Aldric's reach." Empty
    /// when the engine gives no trigger.</summary>
    public string Trigger { get; init; } = "";

    /// <summary>The consequence as full sentences. Shown on hover, or as the body when there are no figures.</summary>
    public string Description { get; init; } = "";

    /// <summary>A list prompt: one button per option replaces the accept button. Accepting writes the
    /// picked index to <see cref="Choice"/>; Skip leaves it at -1. Empty for a yes/no prompt.</summary>
    public IReadOnlyList<string> Options { get; init; } = System.Array.Empty<string>();

    /// <summary>Receives the picked option of a list prompt.</summary>
    public PromptChoice Choice { get; init; } = new();
}

/// <summary>The option picked on a list prompt; -1 until one is picked.</summary>
public sealed class PromptChoice
{
    public int Index { get; set; } = -1;
}
