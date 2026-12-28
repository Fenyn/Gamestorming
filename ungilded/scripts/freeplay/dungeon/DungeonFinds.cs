using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json.Serialization;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using Ungilded.Terrain;

namespace Ungilded.Freeplay;

/// <summary>What a find holds. <see cref="Item"/> and <see cref="Tunnel"/> only turn up on trips from home.</summary>
public enum DungeonReward { Gold, Potion, Hint, Item, Tunnel }

/// <summary>A find dealt to a room, and what the party did about it. Saved with the room.</summary>
public sealed class DungeonFindState
{
    public string Id { get; set; } = "";
    public DungeonReward Reward { get; set; }
    public int Gold { get; set; }
    /// <summary>The stash item of a <see cref="DungeonReward.Item"/>, and how many.</summary>
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingNull)] public string? Item { get; set; }
    [JsonIgnore(Condition = JsonIgnoreCondition.WhenWritingDefault)] public int Count { get; set; }
    /// <summary>The party has looked for it, and seen it.</summary>
    public bool Looked { get; set; }
    public bool Seen { get; set; }
    public bool Done { get; set; }
    /// <summary>Heroes who failed at it. They get no second try on this floor.</summary>
    public List<string> Failed { get; set; } = new();
}

/// <summary>Deals the finds of a floor from the pools of its rooms. The same seed deals the same finds, whichever room is asked first.</summary>
public static class DungeonFinds
{
    /// <summary>What one more hero adds to a party's currency at each level, in gold (GM Core, party treasure by level). A floor is
    /// a level of danger, so the finds of a floor share the sum of its level.</summary>
    private static readonly int[] ExtraHeroGold = { 10, 18, 30, 50, 80, 125, 180, 250, 350, 500 };

    /// <summary>Share of the sum that is dealt. The rest pays for critical successes.</summary>
    private const double Dealt = 0.9;

    /// <summary>A critical success finds this much more gold.</summary>
    public const double CriticalShare = 0.5;

    private const double PotionChance = 0.2, HintChance = 0.25;
    private const int Salt = 5077;

    public static int FloorGold(int level) => ExtraHeroGold[Math.Clamp(level, 1, ExtraHeroGold.Length) - 1];

    /// <summary>How many hidden finds a room gets.</summary>
    private static int Count(DungeonRoom room, bool entrance, Random rng)
    {
        if (entrance) return rng.Next(2);
        return room.Role switch
        {
            DungeonRole.Treasure => 0,
            DungeonRole.Camp or DungeonRole.Shop or DungeonRole.Retraining => 1,
            _ => room.Doors.Count(door => door.Used) == 1 ? 2 : 1,
        };
    }

    /// <summary>The finds of one room of a floor.</summary>
    /// <param name="level">The danger of the floor.</param>
    public static List<DungeonFindState> Deal(DungeonFloor floor, int room, int level, int potionCost)
    {
        var dealt = new List<(int Room, DungeonFindState Find, double Weight)>();
        bool hints = floor.Locks.Length > 0 || floor.Links.Any(link => link.Secret);
        for (int i = 0; i < floor.Rooms.Length; i++)
        {
            var rng = new Random(FreeplayRun.Mix(floor.Rooms[i].Seed, i, Salt));
            int count = Count(floor.Rooms[i], i == floor.StartRoom, rng);
            var pool = Pool(floor.Rooms[i].RoomId).OrderBy(_ => rng.Next()).Take(count);
            foreach (var find in pool)
            {
                double roll = rng.NextDouble();
                var reward = roll < PotionChance ? DungeonReward.Potion : hints && roll < PotionChance + HintChance ? DungeonReward.Hint : DungeonReward.Gold;
                dealt.Add((i, new() { Id = find.Id, Reward = reward }, 0.6 + rng.NextDouble() * 0.8));
            }
        }
        double left = FloorGold(level) * Dealt;
        foreach (var (_, find, _) in dealt.Where(d => d.Find.Reward == DungeonReward.Potion))
        {
            if (left >= potionCost) left -= potionCost;
            else find.Reward = DungeonReward.Gold;
        }
        double weights = dealt.Where(d => d.Find.Reward == DungeonReward.Gold).Sum(d => d.Weight);
        foreach (var (_, find, weight) in dealt.Where(d => d.Find.Reward == DungeonReward.Gold))
            find.Gold = Math.Max(1, (int)(left * weight / weights));
        return dealt.Where(d => d.Room == room).Select(d => d.Find).ToList();
    }

    public static IEnumerable<RoomFind> Pool(string roomId)
        => RoomDressing.For(roomId)?.Finds.Where(find => find.Kind is RoomFindKind.Search or RoomFindKind.Use) ?? Enumerable.Empty<RoomFind>();
}
