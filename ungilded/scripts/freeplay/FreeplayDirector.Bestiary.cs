using System;
using System.Linq;
using PF2e.Data;
using Ungilded.Autoload;
using Ungilded.Knowledge;

namespace Ungilded.Freeplay;

/// <summary>The camp's view of freeplay's monster manual: every species met, with the fields
/// Recall Knowledge has revealed and "?" for the rest.</summary>
public partial class FreeplayDirector
{
    public void ShowBestiary(string? selectedId = null)
    {
        var journal = Session.Journal;
        var species = journal.Encountered;
        int complete = species.Count(s => journal.IsComplete(s.Id));
        OpenLibrary();
        _library.Open("Bestiary", $"Met {species.Count}     Complete {complete} / {species.Count}",
            species.Select(s => new LibraryLine(s.Id, s.Name, $"{journal.KnownCount(s.Id)} / {MonsterJournal.TotalFields}")).ToArray(), selectedId, Read);

        LibraryDetails Read(string id)
        {
            string name = species.First(s => s.Id == id).Name, known = $"Known {journal.KnownCount(id)} / {MonsterJournal.TotalFields}";
            var definition = DataManager.Instance.Creatures.FirstOrDefault(
                d => MonsterJournal.Key(d.CreatureId) == id || MonsterJournal.Key(d.CreatureName) == id);
            if (definition == null) return new(name, known, [], []);
            var stats = definition.StatBlock;
            LibraryFact Fact(CreatureKnowledgeField field) => new(KnowledgeRevealOrder.LabelFor(field),
                journal.IsFieldRevealed(id, field) ? CreatureFacts.Value(field, definition, stats) : CreatureFacts.Unknown);
            var level = new LibraryFact("Level", journal.IsComplete(id) ? stats.CreatureLevel.ToString() : CreatureFacts.Unknown);
            return new(name, known, FirstFacts.Select(Fact).Prepend(level).ToArray(),
                KnowledgeRevealOrder.Fields.Select(row => row.Field).Except(FirstFacts).OrderBy(field => Array.IndexOf(SecondFacts, field)).Select(Fact).ToArray());
        }
    }

    /// <summary>The order of the facts of a creature on its page.</summary>
    private static readonly CreatureKnowledgeField[]
        FirstFacts = [CreatureKnowledgeField.AC, CreatureKnowledgeField.MaxHP, CreatureKnowledgeField.Perception, CreatureKnowledgeField.Speeds, CreatureKnowledgeField.Traits],
        SecondFacts = [CreatureKnowledgeField.FortSave, CreatureKnowledgeField.RefSave, CreatureKnowledgeField.WillSave, CreatureKnowledgeField.Weaknesses,
            CreatureKnowledgeField.Resistances, CreatureKnowledgeField.Immunities, CreatureKnowledgeField.Strikes];
}
