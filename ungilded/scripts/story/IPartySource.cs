using System.Collections.Generic;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Content;

namespace Ungilded.Story;

/// <summary>What the party menu shows and changes: the heroes the next fight will use, and the
/// creatures the party has learned something about.</summary>
public interface IPartySource
{
    /// <summary>The live heroes in party order.</summary>
    IReadOnlyList<ICharacter> Party { get; }

    /// <summary>The levels a hero has gained and has waiting, or null for one who gains none.</summary>
    HeroLevels? LevelsOf(ICharacter hero);

    /// <summary>The party can change what it wears. False hides the equipment page.</summary>
    bool CanChangeGear { get; }

    /// <summary>What the party can do between fights.</summary>
    FieldActions Actions { get; }

    /// <summary>One entry per creature with at least one known fact.</summary>
    IReadOnlyList<JournalGroupView> KnownCreatures { get; }
}
