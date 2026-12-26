using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Content;

/// <summary>What a roamer does about a party it has not fought: hunt it on sight, warn it first and charge only when it comes
/// closer, or sleep until it comes close.</summary>
public enum RoamerNature { Hunts, Warns, Sleeps }

/// <param name="Pose">The clip of its art it warns with, or sleeps in. One asleep on the ground shows its first picture. Empty stands as usual.</param>
/// <param name="Cries">Whether its voice sounds as it begins to warn or lets go of its perch.</param>
/// <param name="Wake">For one that hangs from a perch: the clip from asleep to flying.</param>
public sealed record RoamerTemper(RoamerNature Nature, string Pose = "", bool Cries = false, string Wake = "")
{
    public static readonly RoamerTemper Hunter = new(RoamerNature.Hunts);
}

/// <summary>
/// The encounter tables a field roamer rolls. Each table is a weighted list of creature groups from
/// <see cref="PrologueBestiary"/>. A roamer rolls its group once, at spawn, from its stable seed
/// (<see cref="FieldEncounter.Roll"/>), and shows the group's <see cref="Strongest"/> creature on the
/// field. No table rolls a Vicious Sewer Rat, whose bleed breaks <see cref="PrologueBestiary.RatDamageDie"/>,
/// or a Dire Sewer Rat, which first appears in Encounter 4. The
/// order of <see cref="Names"/> is the order the screen tools and <c>RoamerMark.Table</c> use.
/// Plain data, no Godot types.
/// </summary>
public static class RoamerTables
{
    /// <summary>The junction, the collector walk and the antechamber, before Encounter 3: two or
    /// three Sewer Rats.</summary>
    public const string Rats = "rats";

    /// <summary>The approach: two or three Sewer Rats, three more often than in <see cref="Rats"/>.</summary>
    public const string Deep = "deep";

    /// <summary>The barrel and the sump, the first roamers: one or two Sewer Rats.</summary>
    public const string First = "first";

    /// <summary>The Meadows by day, on a board of open woodland (<see cref="BiomeOf"/>).</summary>
    public const string Sprigjacks = "sprigjacks";
    public const string Vipers = "vipers";
    public const string Wolf = "wolf";

    /// <summary>The Old Road, the Beast den and the Old graveyard.</summary>
    public const string Grindylow = "grindylow";
    public const string Boar = "boar";
    public const string Bat = "bat";
    public const string DireWolf = "dire_wolf";

    public static readonly IReadOnlyList<string> Names = new[] { Rats, Deep, First, Sprigjacks, Vipers, Wolf, Grindylow, Boar, Bat, DireWolf };

    /// <summary>The time of day on those boards. The field's own is in scenes/world/outer_stage.tscn.</summary>
    public const string OpenLook = "meadow_day";

    /// <summary>The biome of the board a table's fights are on.</summary>
    public static string BiomeOf(string table) => table is Rats or Deep or First ? SewerBoard.BiomeId : "forest";

    /// <summary>The authored board (<see cref="PF2e.MapGen.RoomCatalog"/>) that a table's fights are on, or "" for one from the generator.</summary>
    public static string RoomOf(string table) => table == Bat ? "old_graveyard" : "";

    private sealed record Group(int Weight, string[] Creatures);

    private const string Rat = PrologueBestiary.SewerRatId;

    private static readonly Dictionary<string, Group[]> Tables = new()
    {
        [Rats] = new[]
        {
            new Group(5, new[] { Rat, Rat }),
            new Group(1, new[] { Rat, Rat, Rat }),
        },
        [Deep] = new[]
        {
            new Group(1, new[] { Rat, Rat }),
            new Group(1, new[] { Rat, Rat, Rat }),
        },
        [First] = new[]
        {
            new Group(3, new[] { Rat }),
            new Group(2, new[] { Rat, Rat }),
        },
        [Sprigjacks] = new[] { new Group(1, new[] { PrologueBestiary.SprigjackId, PrologueBestiary.SprigjackId }) },
        [Vipers] = new[] { new Group(1, new[] { PrologueBestiary.ViperId, PrologueBestiary.ViperId }) },
        [Wolf] = new[] { new Group(1, new[] { PrologueBestiary.WolfId }) },
        [Grindylow] = new[] { new Group(1, new[] { PrologueBestiary.GrindylowId }) },
        [Boar] = new[] { new Group(1, new[] { PrologueBestiary.BoarId }) },
        [Bat] = new[] { new Group(1, new[] { PrologueBestiary.GiantBatId }) },
        [DireWolf] = new[] { new Group(1, new[] { PrologueBestiary.DireWolfId }) },
    };

    private static readonly Dictionary<string, RoamerTemper> Tempers = new()
    {
        [Wolf] = new(RoamerNature.Warns, Cries: true),
        [Boar] = new(RoamerNature.Warns, "refuse", Cries: true),
        [Bat] = new(RoamerNature.Sleeps, "roost", Cries: true, Wake: "wake"),
    };

    /// <summary>How the creatures of <paramref name="table"/> take the party's coming. A table with no entry hunts.</summary>
    public static RoamerTemper TemperOf(string table) => Tempers.TryGetValue(table, out var temper) ? temper : RoamerTemper.Hunter;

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
