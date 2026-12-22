using System;
using System.Collections.Generic;

namespace Ungilded.Data;

public enum ActionUseKind { Action, Reaction, FreeAction, Passive }

public enum ActionDetailGroup { Context, Requirements, Targeting, Casting, Effect, Limits }

public sealed record ActionDetailField(string Label, string Value, ActionDetailGroup Group = ActionDetailGroup.Effect);

/// <summary>A presentation snapshot shared by feat, action and spell cards. No scene or engine objects.</summary>
public sealed record ActionDetail
{
    public string Id { get; init; } = "";
    public string Name { get; init; } = "";
    public bool IsGranted { get; init; }
    public ActionUseKind Use { get; init; }
    public int? ActionCost { get; init; }
    /// <summary>The fewest and most actions, when the player picks how many to spend.</summary>
    public (int Least, int Most)? CostRange { get; init; }
    public IReadOnlyList<string> Traits { get; init; } = Array.Empty<string>();
    public IReadOnlyList<ActionDetailField> Fields { get; init; } = Array.Empty<ActionDetailField>();
    public string Description { get; init; } = "";
    /// <summary>Cleaned rulebook text from the pack. Empty for actions that have none.</summary>
    public string RulesText { get; init; } = "";
}
