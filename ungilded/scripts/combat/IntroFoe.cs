using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Combat;

/// <summary>One kind in an encounter intro's foe list: the name the board shows, how many stand on
/// the board, and whether the party had met none of them before this fight. Plain data.</summary>
public sealed record IntroFoe(string Name, int Count, bool IsNew)
{
    /// <summary>The name, with "×n" after it for more than one.</summary>
    public string Label => Count > 1 ? $"{Name} ×{Count}" : Name;

    /// <summary>One entry per shown name, in board order. A kind is the name the board shows, so two
    /// stat blocks that share a name stay one entry; it is new when <paramref name="met"/> knows none
    /// of the knowledge ids behind it (<c>CreatureStatBlock.KnowledgeId</c>, the key the journal
    /// lists a species under).</summary>
    public static IReadOnlyList<IntroFoe> From(IEnumerable<(string KnowledgeId, string Name)> foes, Func<string, bool> met)
        => foes.GroupBy(f => f.Name)
            .Select(g => new IntroFoe(g.Key, g.Count(), !g.Any(f => met(f.KnowledgeId))))
            .ToArray();

    /// <summary>The list as one line: "Sewer Rat ×2, Dire Sewer Rat".</summary>
    public static string Title(IEnumerable<IntroFoe> foes) => string.Join(", ", foes.Select(f => f.Label));
}
