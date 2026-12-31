namespace Ungilded.World;

/// <summary>Whether the party of a field may act. Only the <see cref="FieldSegment"/> changes it.</summary>
public sealed class PartyHold
{
    /// <summary>True while the host holds the party for a beat.</summary>
    public bool Held { get; internal set; }

    /// <summary>True while a jump, a climb or a parking runs.</summary>
    public bool Moving { get; internal set; }

    public bool Blocked => Held || Moving;
}
