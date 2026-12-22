namespace Ungilded.Combat;

/// <summary>The acting hero's actions this turn, for the row on top of the command menu.</summary>
public sealed record TurnActionsView
{
    /// <summary>Normal actions: the ones left, the ones spent, and the ones a condition took.</summary>
    public int Ready { get; init; }
    public int Spent { get; init; }
    public int Lost { get; init; }

    /// <summary>Extra actions from quickened and the like. The rules spend and lose them first.</summary>
    public int ExtraReady { get; init; }
    public int ExtraSpent { get; init; }
    public int ExtraLost { get; init; }

    /// <summary>Whether an extra action can pay for a Stride, a Strike, or anything else.</summary>
    public bool ExtraStrides { get; init; }
    public bool ExtraStrikes { get; init; }
    public bool ExtraAnything { get; init; }

    /// <summary>The condition that changed the count ("Slowed 1"), or "".</summary>
    public string Note { get; init; } = "";
    public string NoteHover { get; init; } = "";

    public ReactionMark Reaction { get; init; }
}
