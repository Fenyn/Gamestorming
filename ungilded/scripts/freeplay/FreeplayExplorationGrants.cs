using System.Collections.Generic;
using System.Linq;
using PF2e.Spellcasting.Exploration;

namespace Ungilded.Freeplay;

/// <summary>What exploration records do when the party reaches a freeplay node. One entry per spell id.</summary>
public static class FreeplayExplorationGrants
{
    /// <summary>Nodes that hold magic for Detect Magic: treasure and the merchant's runes.</summary>
    public static bool HasMagic(FreeplayNodeKind kind) => kind is FreeplayNodeKind.Treasure or FreeplayNodeKind.Merchant;

    /// <summary>Travels until the frontier offers an exit, counted from the node the party stands on.</summary>
    public static int NodesToExit(int step)
    {
        int ahead = ((3 - step) % 4 + 4) % 4;
        return ahead == 0 ? 4 : ahead;
    }

    public static IReadOnlyList<string> Arrival(IEnumerable<ExplorationRecord> records, FreeplayRun run)
    {
        var node = run.Current;
        if (node == null) return [];
        var lines = new List<string>();
        var ids = records.Select(r => r.SpellId).ToHashSet();
        if (ids.Contains("detect-magic")) lines.Add(HasMagic(node.Kind) ? "Detect Magic: magic here" : "Detect Magic: no magic");
        if (ids.Contains("know-the-way")) lines.Add($"Know the Way: exit in {run.Dungeon?.CurrentRoom.Depth ?? NodesToExit(run.Step)}");
        return lines;
    }
}
