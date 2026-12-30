using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.Core;
using PF2e.Data;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Combat;

namespace Ungilded.Freeplay;

/// <summary>The fights of a dungeon: who stands in a room, and the board when the party meets them there.</summary>
public static class DungeonFights
{
    public const int MostFoes = 6;

    /// <summary>Levels a creature can be under or over the danger of the floor.</summary>
    private const int LevelsUnder = 4, LevelsOver = 3;

    /// <summary>Share of a boss fight's XP that goes to the boss itself, at the least.</summary>
    private const double BossShare = 0.6;

    /// <summary>Steps between the party and the nearest monster, and where the middle of the monsters is at the least.</summary>
    private const int NearestFoe = 4, FoeMiddle = 6;

    /// <summary>The creatures an XP budget buys on this floor, by name, the strongest first.</summary>
    /// <param name="deepWater">The room has water to swim in. Fish and the like only come there.</param>
    /// <param name="pack">The only creatures that live here, by name, or null for any.</param>
    /// <param name="leader">The creature that leads them, by name, or null for a boss out of the pool.</param>
    /// <param name="most">The most creatures the room has space for.</param>
    public static List<string> Roll(DataManager data, string biome, int budget, int threat, string boss, Random rng, bool deepWater, string[]? pack = null, string? leader = null, int most = MostFoes)
    {
        var able = FreeplayEncounters.EligibleCreatures(data).Where(c => pack?.Contains(c.CreatureName) != false).Where(c => deepWater || c.CreatureTraits?.HasTraitById("aquatic") != true).ToArray();
        var pool = able.Where(c => c.StatBlock.CreatureLevel - threat is >= -LevelsUnder and <= LevelsOver).ToArray();
        if (pool.Length == 0) pool = able;
        int Xp(EnemyDefinition c) => EncounterXPCalculator.GetCreatureXP(c.StatBlock.CreatureLevel, threat);
        var foes = new List<EnemyDefinition>();
        int left = budget;
        if (leader != null && Find(data, leader) is { } named) Add(named);
        else if (boss.Length > 0)
        {
            var leaders = pool.Where(c => Xp(c) >= budget * BossShare && Xp(c) <= budget).ToArray();
            var themed = leaders.Where(c => Traits(boss).Any(t => c.CreatureTraits?.HasTraitById(t) == true)).ToArray();
            if (themed.Length > 0) leaders = themed;
            if (leaders.Length > 0) Add(RoomChoice.Pick(leaders, biome, rng));
        }
        int rest = leader != null ? left : budget;
        // One kind of creature often makes up most of a fight.
        EnemyDefinition? kind = null;
        while (foes.Count < most)
        {
            var fits = pool.Where(c => Xp(c) <= left && Xp(c) * most >= rest).ToArray();
            if (fits.Length == 0) break;
            if (kind == null || !fits.Contains(kind) || rng.Next(2) == 0) kind = RoomChoice.Pick(fits, biome, rng);
            Add(kind);
        }
        if (foes.Count == 0) foes.Add(pool.MinBy(Xp)!);
        return foes.OrderByDescending(c => c.StatBlock.CreatureLevel).Select(c => c.CreatureName).ToList();

        void Add(EnemyDefinition creature)
        {
            foes.Add(creature);
            left -= Xp(creature);
        }
    }

    private static string[] Traits(string boss) => boss == "iron" ? new[] { "humanoid", "construct" } : new[] { "animal", "beast" };

    public static EnemyDefinition? Find(DataManager data, string name) => data.Creatures.FirstOrDefault(c => c.CreatureName == name);

    /// <summary>The room the party stands in as a board, the party and the monsters where they met.</summary>
    public static CombatSetup Build(DataManager data, FreeplayRun run, MapLayout layout, IReadOnlyList<PF2eCharacter> party,
        IReadOnlyList<(ICharacter Rider, ICharacter Mount)> mounts)
    {
        var dungeon = run.Dungeon!;
        // An old save can hold a square that scenery has since been put on.
        if (!layout.IsWalkable(dungeon.FightAt.x, dungeon.FightAt.y)) dungeon.FightAt = Open(layout).OrderBy(at => Square(at - dungeon.FightAt)).First();
        var foes = dungeon.Here.Foes.Select(name => Find(data, name)).OfType<EnemyDefinition>().ToArray();
        if (foes.Length == 0) throw new InvalidOperationException("The room has no monsters.");
        // Nobody starts on a trap or in a column.
        var shut = (dungeon.Here.Hazards ?? new()).Where(hazard => !hazard.Done && hazard.Find().Spring != PF2e.Hazards.HazardSpring.Flame)
            .SelectMany(hazard => hazard.Tiles).Where(at => at != dungeon.FightAt).ToHashSet();
        var steps = RoomWalk.Steps(layout, shut, dungeon.FightAt);
        var near = steps.OrderBy(pair => pair.Value).ThenBy(pair => pair.Key.y).ThenBy(pair => pair.Key.x).Select(pair => pair.Key).ToList();
        var allies = near.Take(party.Count).ToList();
        if (allies.Count == 0) allies.Add(dungeon.FightAt);
        var middle = near.Where(at => steps[at] >= FoeMiddle).DefaultIfEmpty(near.Count > 0 ? near[^1] : dungeon.FoesAt)
            .OrderBy(at => DungeonPlaces.Far(at, dungeon.FoesAt)).First();
        int apart = foes.Any(foe => foe.StatBlock.CreatureSize >= CreatureSize.Large) ? 2 : 1;
        var places = new List<Vector2Int>();
        foreach (var at in near.Where(at => steps[at] >= NearestFoe).OrderBy(at => Square(at - middle)))
        {
            if (places.Count == foes.Length) break;
            if (places.All(other => DungeonPlaces.Far(other, at) >= apart)) places.Add(at);
        }
        if (places.Count == 0) places.Add(middle);
        return FreeplayEncounters.Field(data, run, run.Current!, party, mounts, layout, allies, foes, places, run.Threat);
    }

    private static IEnumerable<Vector2Int> Open(MapLayout layout) =>
        from y in Enumerable.Range(0, layout.Height) from x in Enumerable.Range(0, layout.Width) where layout.IsWalkable(x, y) select new Vector2Int(x, y);

    private static int Square(Vector2Int at) => at.x * at.x + at.y * at.y;
}
