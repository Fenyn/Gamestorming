using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Core;
using PF2e.Data;
using PF2e.MapGen.Dungeons;
using PF2e.Utilities;
using Ungilded.Terrain;

namespace Ungilded.Freeplay;

public sealed partial class FreeplaySession
{
    /// <summary>The DC of a find on the floor the party is on (GM Core, DCs by level).</summary>
    public int FindDc => PF2eRules.GetDCByLevel(FindLevel);

    /// <summary>The danger of the floor without what rests add, so that a find is worth the same whenever the party gets there.</summary>
    private int FindLevel => Math.Max(1, Run.PlaceLevel ?? Run.StartingLevel + Run.Dungeon!.Floor);

    /// <summary>Deal the finds of the room the party is in, once.</summary>
    public void DealFinds()
    {
        var dungeon = Run.Dungeon!;
        dungeon.Here.Finds ??= Place is { } place ? TripFinds.Deal(dungeon.CurrentFloor, dungeon.Room, place, Progress.Stories)
            : DungeonFinds.Deal(dungeon.CurrentFloor, dungeon.Room, FindLevel, Rules.PotionCost);
    }

    /// <summary>The materials still to gather in a room of the floor the party is on, for the map. Hidden finds stay out of it.</summary>
    public IReadOnlyList<string> HarvestIn(int room)
    {
        if (Place is not { } place) return [];
        var dungeon = Run.Dungeon!;
        var spots = RoomDressing.For(dungeon.CurrentFloor.Rooms[room].RoomId)?.Finds.Where(find => find.Kind == RoomFindKind.Gather).Select(find => find.Id).ToHashSet() ?? [];
        return (dungeon.State(dungeon.Floor, room).Finds ?? TripFinds.Deal(dungeon.CurrentFloor, room, place, Progress.Stories))
            .Where(find => !find.Done && spots.Contains(find.Id)).Select(find => find.Item).OfType<string>().Distinct().ToList();
    }

    /// <summary>One look for a hidden find. The best of the party's Perception checks counts.</summary>
    public bool Spot(DungeonFindState find)
    {
        find.Looked = true;
        int dc = FindDc;
        var rng = new Random(FreeplayRun.Mix(Run.Dungeon!.CurrentRoom.Seed, find.Id.Length, find.Gold + 61));
        find.Seen = Heroes.Where(CanAct).ToList().Any(hero => rng.Next(1, 21) + StatsCalculator.CalculatePerception(hero) >= dc);
        return find.Seen;
    }

    /// <summary>One hero tries a skill on a find. The caller shows the roll and then takes what <see cref="TakeFind"/> gives.</summary>
    public async Task<SkillCheckResult> TryFind(DungeonFindState find, PF2eCharacter hero, Skill skill)
    {
        // The engine's dice belong to a runtime, and no fight provides one here.
        using var runtime = new EncounterRuntime();
        using var binding = runtime.Enter();
        var result = await SkillCheckResolver.ResolveVsDCAsync(hero, skill, FindDc, false);
        if (result.Degree is DegreeOfSuccess.Failure or DegreeOfSuccess.CriticalFailure) find.Failed.Add(hero.Id);
        if (result.Degree == DegreeOfSuccess.CriticalFailure) Run.Dungeon!.Noise++;
        Capture();
        return result;
    }

    /// <summary>Take what a find holds and return its name.</summary>
    public string TakeFind(DungeonFindState find, bool critical)
    {
        if (find.Done) return "";
        find.Done = true;
        string got = "";
        if (find.Reward is DungeonReward.Item or DungeonReward.Tunnel)
        {
            got = find.Reward == DungeonReward.Item ? BringItem(find, critical) : OpenTunnel();
            ShareFinds();
            Capture();
            return got;
        }
        if (find.Reward == DungeonReward.Hint) got = Hint();
        if (find.Reward == DungeonReward.Potion || find.Reward == DungeonReward.Hint && got.Length == 0)
        {
            Run.Potions++;
            got = "Healing potion";
        }
        int gold = find.Reward == DungeonReward.Gold ? find.Gold : 0;
        if (critical) gold += Math.Max(1, (int)Math.Round((gold > 0 ? gold : Rules.PotionCost) * DungeonFinds.CriticalShare));
        Run.Gold += gold;
        if (gold > 0) got = got.Length > 0 ? $"{got} · {gold} gold" : $"{gold} gold";
        ShareFinds();
        Capture();
        return got;
    }

    /// <summary>Mark something the party does not know yet on the floor's map: a secret door first, then the room of a key or a
    /// lever. Empty when there is nothing left to mark.</summary>
    private string Hint()
    {
        var dungeon = Run.Dungeon!;
        int secret = Enumerable.Range(0, dungeon.CurrentFloor.Links.Length).FirstOrDefault(link => !dungeon.OnMap(dungeon.Floor, link), -1);
        if (secret >= 0)
        {
            dungeon.Chart(dungeon.Floor, secret);
            return "Secret door on the map";
        }
        var held = dungeon.CurrentFloor.Locks.FirstOrDefault(l => dungeon.IsShut(dungeon.Floor, l.Link) && !dungeon.HasKey(dungeon.Floor, l.Link)
            && !dungeon.State(dungeon.Floor, l.OpenedFrom).Seen && !dungeon.Marked.Contains(DungeonRun.RoomId(dungeon.Floor, l.OpenedFrom)));
        if (held == null) return "";
        dungeon.Marked.Add(DungeonRun.RoomId(dungeon.Floor, held.OpenedFrom));
        return held.Kind == DungeonLockKind.Key ? "Key on the map" : "Lever on the map";
    }
}
