using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.Knowledge;
using Ungilded.UI;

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
        CampDetail("Bestiary", $"{species.Count} met", true);
        CampHeading(_assembly.Left, "Progress");
        CampFields(_assembly.Left, new("Met", species.Count.ToString()), new DetailFieldValue("Complete", $"{complete} / {species.Count}"));
        CampContext(_assembly.Middle, "Creatures");
        var selected = species.FirstOrDefault(s => s.Id == selectedId);
        if (selected.Id == null && species.Count > 0) selected = species[0];
        var group = new ButtonGroup();
        foreach (var entry in species)
        {
            var row = entry;
            _assembly.AddChoice(_assembly.Middle, row.Name, $"Known {journal.KnownCount(row.Id)} / {MonsterJournal.TotalFields}",
                journal.IsComplete(row.Id) ? "Complete" : "", row.Id == selected.Id, group, () => Guard(() => Preview(row.Id, row.Name)));
        }
        if (selected.Id != null) Preview(selected.Id, selected.Name);

        void Preview(string id, string name)
        {
            ClearCampPreview();
            CampHeading(_assembly.Right, name);
            var definition = DataManager.Instance.Creatures.FirstOrDefault(
                d => MonsterJournal.Key(d.CreatureId) == id || MonsterJournal.Key(d.CreatureName) == id);
            CampFields(_assembly.Right, new("Known", $"{journal.KnownCount(id)} / {MonsterJournal.TotalFields}"));
            if (definition == null) return;
            _assembly.Right.AddChild(new HSeparator());
            var stats = definition.StatBlock;
            var fields = KnowledgeRevealOrder.Fields.Select(row => new DetailFieldValue(row.Label,
                journal.IsFieldRevealed(id, row.Field) ? CreatureFacts.Value(row.Field, definition, stats) : CreatureFacts.Unknown)).ToArray();
            CampFields(_assembly.Right, new("Level", journal.IsComplete(id) ? stats.CreatureLevel.ToString() : CreatureFacts.Unknown), fields);
        }
    }
}
