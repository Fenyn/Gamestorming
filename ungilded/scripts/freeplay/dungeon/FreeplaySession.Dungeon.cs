using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;
using PF2e.Utilities;
using Ungilded.Autoload;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>The rules of a run through a dungeon. Using a place in a room makes it the run's current node, so everything that
/// asks for a shop, a camp or a fight works as it did on the route.</summary>
public sealed partial class FreeplaySession
{
    /// <summary>Rest points of a long rest at a camp and anywhere else.</summary>
    private const int CampRestPoints = 1, OpenRestPoints = 2;

    public void StartDungeon(int seed, int floors, int rooms, string theme = "")
    {
        if (Progress.Run != null) throw new InvalidOperationException("An expedition is already active.");
        CommitParty();
        Progress.Run = FreeplayRun.StartDungeon(Progress, seed, floors, rooms, theme);
        SetRetraining();
        Rebuild();
        Capture();
        Notice = "";
    }

    public bool RunIsOld => Progress.Run is { Defeated: false } run && (run.Dungeon?.Stands() != true || Trip != null && !Trip.HasPlace(run.Haul?.Place));

    /// <summary>A run that can't go on, from before the dungeons or from rooms that have changed since, ends as a return.</summary>
    public bool ReturnOldRun()
    {
        if (!RunIsOld) return false;
        Run.Drafts.Clear();
        Bank(80);
        Close("Returned");
        return true;
    }

    /// <summary>The party goes into a room by one of its exits.</summary>
    public void EnterRoom(int floor, int room, string exit, DungeonKit kit)
    {
        var dungeon = Run.Dungeon!;
        if (dungeon.Here.Visits > 0 && (dungeon.Floor, dungeon.Room) != (floor, room) && WayOut(dungeon, floor, room, exit) != dungeon.Door) PassKnownHazards();
        (dungeon.Floor, dungeon.Room, dungeon.Door) = (floor, room, exit);
        var state = dungeon.Here;
        var data = dungeon.CurrentRoom;
        var rng = new Random(FreeplayRun.Mix(data.Seed, state.Visits, 31));
        bool first = !state.Seen;
        List<string> Roll(int budget, string boss)
        {
            if (boss.Length > 0 && Place?.Boss is { Exact: true } fixedFoes) return fixedFoes.Pack.Prepend(fixedFoes.Name).ToList();
            var layout = data.Build();
            bool deep = Enumerable.Range(0, layout.Width * layout.Height).Any(i => layout.Holds(i % layout.Width, i / layout.Width, SquareFeature.DeepWater));
            int most = data.MostFoes > 0 ? data.MostFoes : DungeonFights.MostFoes;
            if (first && boss.Length == 0 && dungeon.CurrentFloor.OnGrid && Place?.PacksOn(floor) is { } dealt)
                return DungeonPacks.Roll(DataManager.Instance, data.BiomeId, budget, Run.Threat, rng, deep, DungeonPacks.For(DataManager.Instance, dungeon.CurrentFloor, room, dealt, Place.Level), most);
            return DungeonFights.Roll(DataManager.Instance, data.BiomeId, budget, Run.Threat, boss, rng, deep,
                boss.Length > 0 && Place?.Boss is { } waits ? waits.Pack : Place?.PacksOn(floor) is { } packs ? packs[rng.Next(packs.Length)] : null,
                boss.Length > 0 ? Place?.Boss?.Name : null, most);
        }
        state.Seen = true;
        state.Visits++;
        if (first)
        {
            var time = TimeSpan.FromMinutes(kit.RoomMinutes);
            AdvanceClock(time);
            AdvanceEquipmentTime(time);
            if (data.MonsterXp > 0)
                state.Foes = Roll(data.MonsterXp, data.Role == DungeonRole.Boss ? BossOf(data) : "");
        }
        else if (state.Foes.Count == 0 && data.Role is DungeonRole.Fight or DungeonRole.Treasure && rng.NextDouble() < kit.WandererChance + dungeon.Noise * kit.NoiseChance)
        {
            state.Foes = Roll(EncounterXPCalculator.GetDifficultyBudget(PF2e.Data.EncounterDifficulty.Trivial, Heroes.Count), "");
            dungeon.Noise = 0;
        }
        DealFinds();
        DealHazards(kit);
        Capture();
    }

    /// <summary>The exit of the room the party is in that leads to another room's <paramref name="exit"/>.</summary>
    private static string WayOut(DungeonRun dungeon, int floor, int room, string exit)
    {
        if (exit is DungeonRun.Up or DungeonRun.Down) return exit == DungeonRun.Up ? DungeonRun.Down : DungeonRun.Up;
        int link = dungeon.Layout.Floors[floor].Rooms[room].Doors[int.Parse(exit[1..])].Link;
        return link < 0 ? "" : DungeonRun.DoorId(dungeon.Beyond(floor, link, room).Door);
    }

    private static string BossOf(DungeonRoom room) => room.Seed % 2 == 0 ? "iron" : "wild";

    /// <summary>Make a place in the room the run's current node.</summary>
    public void Use(FreeplayNodeKind kind)
    {
        var dungeon = Run.Dungeon!;
        var room = dungeon.CurrentRoom;
        Run.Current = new(dungeon.NodeId, kind, 0, room.BiomeId, BossOf(room));
        bool fight = kind is FreeplayNodeKind.Battle or FreeplayNodeKind.Boss;
        Run.CurrentResolved = !fight;
        Notice = string.Join(" · ", ArriveWithSpells());
        Capture();
    }

    /// <summary>The party meets the monsters of the room.</summary>
    public void Meet(Vector2Int party, Vector2Int foes)
    {
        var dungeon = Run.Dungeon!;
        (dungeon.FightAt, dungeon.FoesAt) = (party, foes);
        bool boss = dungeon.CurrentRoom.Role == DungeonRole.Boss && !dungeon.Here.Cleared;
        Use(boss ? FreeplayNodeKind.Boss : FreeplayNodeKind.Battle);
    }

    /// <summary>The monsters of the room are gone for good.</summary>
    private void ClearRoom()
    {
        if (Run.Dungeon is not { } dungeon) return;
        var state = dungeon.Here;
        state.Cleared = true;
        PassKnownHazards();
        state.Wins++;
        state.Foes.Clear();
    }

    /// <summary>Open the room's treasure and return what was in it.</summary>
    public string OpenTreasure()
    {
        var state = Run.Dungeon!.Here;
        if (state.Looted) return "";
        state.Looted = true;
        Use(FreeplayNodeKind.Treasure);
        int gold = Place?.ChestGold ?? 15 + Run.Threat * 5;
        Run.Gold += gold;
        Notice = $"{gold} gold";
        // Where a boss waits, the gear is the boss's.
        if (Place == null) UnlockBlueprint();
        else if (Place.Boss == null) OpenChestGear();
        if (Place != null) FindKey(Place);
        string found = Notice;
        ShareFinds();
        Continue();
        Capture();
        return found;
    }

    /// <summary>The party opens a secret door.</summary>
    public void OpenSecret(int link)
    {
        Run.Dungeon!.Find(Run.Dungeon.Floor, link);
        if (Trip != null) Home.Firsts.Add(First("secret"));
        Capture();
    }

    /// <summary>One look for a secret door. The best of the party's Perception checks counts.</summary>
    public bool Search(int link, int dc)
    {
        var dungeon = Run.Dungeon!;
        var rng = new Random(FreeplayRun.Mix(dungeon.CurrentRoom.Seed, dungeon.Here.Visits, link));
        bool found = Heroes.Where(CanAct).ToList().Any(hero => rng.Next(1, 21) + StatsCalculator.CalculatePerception(hero) >= dc);
        if (found) dungeon.Notice(dungeon.Floor, link);
        return found;
    }

    private void CountRest(bool campsite)
    {
        if (Run.Dungeon is { } dungeon) dungeon.RestPoints += campsite ? CampRestPoints : OpenRestPoints;
    }
}
