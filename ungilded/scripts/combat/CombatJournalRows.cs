using System.Collections.Generic;
using System.Linq;
using Ungilded.Knowledge;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>One species group in the combat journal: "Goblin Warrior", "A, B", "Known 3 of 12".</summary>
public sealed record JournalGroupView(string Name, string Letters, string KnownText, int Level, IReadOnlyList<JournalFact> Facts)
{
    /// <summary>Every fact is known.</summary>
    public bool Complete => Facts.Count > 0 && Facts.All(fact => fact.Known);

    public string LevelText => CreatureFacts.LevelText(Level, Complete);
}

/// <summary>Builds the combat journal from the creatures in the current fight, masked by the same
/// reveal check the inspect card and the forecast use.</summary>
internal static class CombatJournalRows
{
    /// <param name="knowledge">The encounter's journal; null shows every field.</param>
    internal static IReadOnlyList<JournalGroupView> Build(IEnumerable<ICharacter> enemies, EnemyLetters letters,
        ICreatureKnowledgeProvider? knowledge)
    {
        var groups = new List<JournalGroupView>();
        foreach (var group in enemies.Where(c => c.CreatureStats != null).GroupBy(letters.BaseNameFor))
        {
            var first = group.First();
            var stats = first.CreatureStats!;
            string? id = stats.KnowledgeId;
            var facts = CreatureFacts.Facts(stats.SourceDefinition, stats.Data,
                field => BestiaryGate.IsFieldKnown(knowledge, id, field));
            string marks = string.Join(", ", group.Select(letters.LetterFor).Where(l => l.Length > 0));
            groups.Add(new JournalGroupView(group.Key, marks, CreatureFacts.KnownText(facts), stats.Data.CreatureLevel, facts));
        }
        return groups;
    }

    /// <summary>How a log line of learned facts starts. The log keeps the AC in these.</summary>
    internal const string LearnedPrefix = "Journal: ";

    /// <summary>The log line for fields just learned: "Journal: Goblin Warrior  AC 16". A learned
    /// Name adds no pair; the line already names the species.</summary>
    internal static string LearnedLine(ICharacter target, string name, IEnumerable<CreatureKnowledgeField> fields)
    {
        var stats = target.CreatureStats!;
        var pairs = fields.Where(f => f != CreatureKnowledgeField.Name)
            .Select(f => CreatureFacts.Pair(f, stats.SourceDefinition, stats.Data, true)).ToArray();
        return pairs.Length == 0 ? $"{LearnedPrefix}{name}" : $"{LearnedPrefix}{name}  {string.Join("; ", pairs)}";
    }
}
