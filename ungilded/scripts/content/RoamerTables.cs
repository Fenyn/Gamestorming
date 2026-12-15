using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Content;

/// <summary>
/// The encounter tables a field roamer rolls. Each table is a weighted list of creature groups from
/// <see cref="PrologueBestiary"/>. A roamer rolls its group once, at spawn, from its stable seed
/// (<see cref="FieldEncounter.Roll"/>), and shows the group's <see cref="Strongest"/> creature on the
/// field. Each kind of rat debuts in its story fight: the Vicious Sewer Rat in Encounter 3, so only
/// <see cref="Deep"/> rolls one, and the Dire Sewer Rat in Encounter 4, so no table rolls one. The
/// order of <see cref="Names"/> is the order the screen tools and <c>RoamerMark.Table</c> use.
/// Plain data, no Godot types.
/// </summary>
public static class RoamerTables
{
    /// <summary>The junction, the collector walk and the antechamber, before Encounter 3: two or
    /// three Sewer Rats.</summary>
    public const string Rats = "rats";

    /// <summary>The cistern and the approach, after Encounter 3: a vicious rat in most packs.</summary>
    public const string Deep = "deep";

    /// <summary>The barrel and the sump, the first roamers: one or two Sewer Rats.</summary>
    public const string First = "first";

    public static readonly IReadOnlyList<string> Names = new[] { Rats, Deep, First };

    private sealed record Group(int Weight, string[] Creatures);

    private const string Rat = PrologueBestiary.SewerRatId;
    private const string Vicious = PrologueBestiary.ViciousSewerRatId;

    private static readonly Dictionary<string, Group[]> Tables = new()
    {
        [Rats] = new[]
        {
            new Group(5, new[] { Rat, Rat }),
            new Group(1, new[] { Rat, Rat, Rat }),
        },
        [Deep] = new[]
        {
            new Group(2, new[] { Rat, Vicious }),
            new Group(1, new[] { Rat, Rat, Vicious }),
            new Group(1, new[] { Rat, Rat, Rat }),
        },
        [First] = new[]
        {
            new Group(3, new[] { Rat }),
            new Group(2, new[] { Rat, Rat }),
        },
    };

    /// <summary>The table name at <paramref name="index"/> of <see cref="Names"/>.</summary>
    public static string Name(int index) => index >= 0 && index < Names.Count ? Names[index]
        : throw new ArgumentOutOfRangeException(nameof(index), index, $"Roamer tables are 0 to {Names.Count - 1} ({string.Join(", ", Names)}).");

    /// <summary>One group of creature ids, drawn by weight with <paramref name="rng"/>.</summary>
    public static IReadOnlyList<string> Roll(string table, Random rng)
    {
        var groups = Find(table);
        int total = 0;
        foreach (var group in groups) total += group.Weight;
        int pick = rng.Next(total);
        foreach (var group in groups)
        {
            pick -= group.Weight;
            if (pick < 0) return group.Creatures;
        }
        return groups[^1].Creatures;
    }

    /// <summary>The creature a group shows on the field: the highest level, then the most HP, then
    /// the most abilities; the first of equals.</summary>
    public static string Strongest(IReadOnlyList<string> creatures)
    {
        string best = creatures[0];
        var bestKey = Strength(best);
        foreach (var id in creatures.Skip(1))
        {
            var key = Strength(id);
            if (key.CompareTo(bestKey) <= 0) continue;
            best = id;
            bestKey = key;
        }
        return best;
    }

    private static (int Level, int Hp, int Abilities) Strength(string creatureId)
        => PrologueBestiary.Find(creatureId) is { } def
            ? (def.StatBlock.CreatureLevel, def.StatBlock.MaxHP, def.CreatureFeatures?.Length ?? 0)
            : (int.MinValue, 0, 0);

    /// <summary>Every creature id a table can roll.</summary>
    public static IReadOnlyCollection<string> Creatures(string table)
        => Find(table).SelectMany(g => g.Creatures).Distinct().ToArray();

    /// <summary>Smallest and largest group size a table rolls.</summary>
    public static (int Min, int Max) GroupSizes(string table)
    {
        int min = int.MaxValue, max = 0;
        foreach (var group in Find(table))
        {
            min = Math.Min(min, group.Creatures.Length);
            max = Math.Max(max, group.Creatures.Length);
        }
        return (min, max);
    }

    private static Group[] Find(string table) => Tables.TryGetValue(table, out var found) ? found
        : throw new KeyNotFoundException($"[RoamerTables] no table '{table}'; the tables are {string.Join(", ", Names)}.");
}
