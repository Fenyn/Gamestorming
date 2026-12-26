using System.Collections.Generic;
using PF2e.Core;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>The party menu shows and treats only the heroes who are there. Fights and saves keep both.</summary>
public partial class PrologueEncounterRunner : IPartyOfOne
{
    public bool Alone { get; set; }

    private IReadOnlyList<ICharacter> Present => Alone ? new[] { Party[0] } : Party;

    IReadOnlyList<ICharacter> IPartySource.Party => Present;
}
