using System.Collections.Generic;
using PF2e.Core;
using Ungilded.Combat;

namespace Ungilded.Story;

/// <summary>What the party menu shows and changes: the heroes the next fight will use, and the
/// creatures the party has learned something about.</summary>
public interface IPartySource
{
    /// <summary>The live heroes in party order.</summary>
    IReadOnlyList<ICharacter> Party { get; }

    /// <summary>One entry per creature with at least one known fact.</summary>
    IReadOnlyList<JournalGroupView> KnownCreatures { get; }
}
