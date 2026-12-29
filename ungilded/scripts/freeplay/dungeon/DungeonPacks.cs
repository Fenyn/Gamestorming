using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Data;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Data;

namespace Ungilded.Freeplay;

/// <summary>Deals the packs of a place over the fights of a grid floor. No pack comes twice before each has come once, and one that suits
/// a room comes there more often. The same floor deals the same, whichever room is asked first.</summary>
public static class DungeonPacks
{
    private const int Salt = 4409;

    /// <summary>How often a pack is dealt to a room that suits none of it, one that suits a trait, and one made for a creature of it.</summary>
    private static readonly int[] Weights = { 1, 3, 9 };

    /// <summary>Rolls of a fight. The one that spends the most of its XP counts.</summary>
    private const int Rolls = 40;

    public static string[] For(DataManager data, DungeonFloor floor, int room, string[][] packs, int level)
    {
        var rng = new Random(FreeplayRun.Mix(floor.Rooms[0].Seed, floor.Rooms.Length, Salt));
        var left = packs.ToList();
        // A room with little space goes first, because few packs fit it.
        var fights = Enumerable.Range(0, floor.Rooms.Length).Where(i => floor.Rooms[i].MonsterXp > 0 && floor.Rooms[i].Role != DungeonRole.Boss)
            .OrderBy(_ => rng.Next()).OrderByDescending(i => floor.Rooms[i].MostFoes > 0);
        foreach (int at in fights)
        {
            var place = floor.Rooms[at];
            if (left.Count == 0) left = packs.ToList();
            var able = left.Where(Fits).ToList();
            if (able.Count == 0) able = packs.Where(Fits).ToList();
            if (able.Count == 0) able = left;
            var weights = able.Select(pack => Weights[Suits(data, pack, place)]).ToList();
            int roll = rng.Next(weights.Sum()), pick = 0;
            while (roll >= weights[pick]) roll -= weights[pick++];
            if (at == room) return able[pick];
            left.Remove(able[pick]);

            bool Fits(string[] pack) => Spends(data, pack, place, level) && (!pack.Any(name => IsWet(data, name)) || Suits(data, pack, place) > 0);
        }
        return packs[0];
    }

    /// <summary>The creatures of a pack for a fight: the best of some rolls, so little of the XP is left over.</summary>
    public static List<string> Roll(DataManager data, string biome, int budget, int threat, Random rng, bool deepWater, string[] pack, int most)
        => Enumerable.Range(0, Rolls).Select(_ => DungeonFights.Roll(data, biome, budget, threat, "", rng, deepWater, pack, null, most)).ToList()
            .MaxBy(foes => foes.Sum(name => Xp(data, name, threat)) is var spent && spent <= budget ? spent : 0)!;

    private static int Xp(DataManager data, string name, int threat)
        => DungeonFights.Find(data, name) is { } creature ? EncounterXPCalculator.GetCreatureXP(creature.StatBlock.CreatureLevel, threat) : 0;

    private static int Suits(DataManager data, string[] pack, DungeonRoom room)
        => RoomCatalog.Suits(RoomCatalog.All[room.RoomId], pack.Select(name => Who(data, name)).ToList());

    /// <summary>Creatures of the water, who only stand in a room made for them.</summary>
    private static bool IsWet(DataManager data, string name)
        => DungeonFights.Find(data, name)?.CreatureTraits is { } traits && (traits.HasTraitById("aquatic") || traits.HasTraitById("amphibious"));

    private static (string, Func<string, bool>) Who(DataManager data, string name)
        => (CreatureSlug.Normalize(name), trait => DungeonFights.Find(data, name)?.CreatureTraits?.HasTraitById(trait) == true);

    /// <summary>Whether the pack can spend all the XP of a room with no more creatures than it has space for.</summary>
    private static bool Spends(DataManager data, string[] pack, DungeonRoom room, int level)
    {
        int most = room.MostFoes > 0 ? room.MostFoes : DungeonFights.MostFoes;
        var worth = pack.Select(name => Xp(data, name, level)).Where(xp => xp > 0).ToArray();
        var sums = new HashSet<int> { 0 };
        for (int i = 0; i < most; i++) sums.UnionWith(sums.SelectMany(sum => worth.Select(xp => sum + xp)).Where(sum => sum <= room.MonsterXp).ToList());
        return sums.Contains(room.MonsterXp);
    }
}
