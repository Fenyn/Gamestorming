using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Knowledge;
using Ungilded.Story;

namespace Ungilded.Tutorial.Encounters;

/// <summary>The party menu reads and changes the heroes the runner carries from fight to fight.</summary>
public partial class PrologueEncounterRunner : IPartySource
{
    private static readonly string[] SewerCreatures =
    {
        PrologueBestiary.SewerRatId, PrologueBestiary.DireSewerRatId, PrologueBestiary.SewerTyrantId,
    };

    /// <summary>Builds the heroes when no fight has yet, so a change made before the first fight holds.</summary>
    public IReadOnlyList<ICharacter> Party
    {
        get
        {
            EnsureHeroes();
            return new ICharacter[] { Player, Friend };
        }
    }

    public IReadOnlyList<JournalGroupView> KnownCreatures
        => SewerCreatures.Where(id => Journal.KnownCount(id) > 0).Select(id =>
        {
            var creature = PrologueBestiary.Find(id)!;
            var facts = CreatureFacts.Facts(creature, creature.StatBlock, fact => Journal.IsFieldRevealed(id, fact));
            return new JournalGroupView(creature.CreatureName, "", CreatureFacts.KnownText(facts), facts);
        }).ToList();
}
