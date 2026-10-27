using System;
using PF2e.Core;
using PF2e.TurnManagement;

namespace Ungilded.Rules;

/// <summary>What a per-encounter feature binding reads from the turn manager it was bound to.</summary>
internal static class EncounterBinding
{
    /// <summary>The event channel of the runtime that owns <paramref name="turns"/>.</summary>
    internal static EncounterEvents Events(TurnManager turns)
    {
        ArgumentNullException.ThrowIfNull(turns);
        return turns.Runtime?.Events
            ?? throw new ArgumentException("The turn manager belongs to no encounter runtime.", nameof(turns));
    }
}
