using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.MapGen.Dungeons;
using Ungilded.Terrain;

namespace Ungilded.Freeplay;

/// <summary>Deals what a trip can bring home over the rooms of its floor. Every material lies in a room with a fight: on its gathering
/// spots, or in its hidden find. Rooms without a fight hide gold only, but for the secret room of a grid. The same floor deals the same, whichever room is asked first.</summary>
public static class TripFinds
{
    private const int Salt = 7331;

    /// <summary>Hidden finds in a room with a fight and in one without.</summary>
    private const int FindsInFight = 1, FindsInQuiet = 2;

    /// <summary>On a grid, the least gold a hidden find is worth.</summary>
    private const int LeastGold = 3;

    private sealed record Spot(int Room, int Xp, RoomFind Find, DungeonFindState State);

    /// <param name="opened">The story ids that are open, so a tunnel found before stays open.</param>
    public static List<DungeonFindState> Deal(DungeonFloor floor, int room, TripPlace place, IReadOnlySet<string> opened)
    {
        var rng = new Random(FreeplayRun.Mix(floor.Rooms[0].Seed, floor.Rooms.Length, Salt));
        var dealt = new List<Spot>();
        var quiet = new List<Spot>();
        var guarded = new List<Spot>();
        var spare = new List<Spot>();
        var spots = new List<Spot>();
        var secret = new List<Spot>();
        for (int i = 0; i < floor.Rooms.Length; i++)
        {
            string id = floor.Rooms[i].RoomId;
            var pool = DungeonFinds.Pool(id).OrderBy(_ => rng.Next()).Where(find => find.Id != place.Tunnel?.Find).Select(find => Take(i, find)).ToList();
            if (floor.Rooms[i].MonsterXp > 0)
            {
                guarded.AddRange(pool.Take(FindsInFight));
                spare.AddRange(pool.Skip(FindsInFight));
                spots.AddRange((RoomDressing.For(id)?.Finds ?? new()).Where(find => find.Kind == RoomFindKind.Gather).Select(find => Take(i, find)));
            }
            else if (floor.Rooms[i].Role == DungeonRole.Secret) secret.AddRange(pool.Select(Shown));
            else if (!floor.OnGrid || floor.Rooms[i].Role == DungeonRole.Treasure) quiet.AddRange(pool.Take(floor.OnGrid ? FindsInFight : FindsInQuiet));
            if (place.Tunnel is { } tunnel && !opened.Contains(tunnel.Story) && DungeonFinds.Pool(id).FirstOrDefault(find => find.Id == tunnel.Find) is { } door)
            {
                var way = Take(i, door);
                way.State.Reward = DungeonReward.Tunnel;
                dealt.Add(way);
            }
        }
        guarded = guarded.OrderBy(_ => rng.Next()).ToList();
        spare = spare.OrderBy(_ => rng.Next()).ToList();
        int most = floor.Rooms.Max(one => one.MonsterXp);
        // One hidden find at the least is left for the gold.
        int forGold = quiet.Count > 0 ? 0 : 1;
        // The hardest fight's share goes first, while its spots are free.
        foreach (var material in place.Haul.OrderByDescending(material => material.Guard))
        {
            bool hardest = material.Guard == TripGuard.Hardest;
            int left = material.Count;
            if (material.Guard == TripGuard.Secret && secret.Count > 0)
            {
                Fill(secret[0], material.Items[rng.Next(material.Items.Length)], left);
                secret.RemoveAt(0);
                continue;
            }
            if (material.Found > 0 && guarded.Count > forGold)
            {
                Hide(guarded, material.Found);
                left -= material.Found;
            }
            if (left <= 0) continue;
            var fits = spots.Where(spot => material.Items.Contains(spot.Find.Material)).ToList();
            if (hardest && fits.MaxBy(Worth) is { } top) fits = fits.Where(spot => spot.Room == top.Room).ToList();
            var free = fits.Where(spot => spot.State.Item == null).ToList();
            // The hardest fight guards the most: its spots are always among those dealt, and get what does not divide evenly.
            var open = (free.Count > 0 ? free : fits).OrderByDescending(Hardest).ThenBy(Crowd).ThenBy(_ => rng.Next()).Take(left).OrderByDescending(spot => spot.Xp).ToList();
            for (int i = 0; i < open.Count; i++) Fill(open[i], open[i].Find.Material, left / open.Count + (i < left % open.Count ? 1 : 0));
            if (open.Count > 0) continue;
            if (guarded.Count > forGold) Hide(guarded, left);
            else if (spare.Count > 0) Hide(spare, left);
            else GD.PushWarning($"{place.Id} has no room for {left} {material.Items[0]}.");

            void Hide(List<Spot> finds, int count)
            {
                var find = hardest ? finds.MaxBy(Worth)! : finds.OrderBy(Crowd).First();
                finds.Remove(find);
                Fill(find, material.Items[rng.Next(material.Items.Length)], count);
            }
        }
        if (place.SecretGold > 0 && secret.Count > 0)
        {
            (secret[0].State.Reward, secret[0].State.Gold) = (DungeonReward.Gold, place.SecretGold);
            dealt.Add(secret[0]);
        }
        var hidden = quiet.Concat(guarded).OrderBy(_ => rng.Next());
        var gold = new Queue<Spot>(floor.OnGrid ? hidden.OrderBy(Crowd).Take(Math.Max(1, place.FindGold / LeastGold)) : hidden);
        for (int left = place.FindGold; gold.Count > 0;)
        {
            var spot = gold.Dequeue();
            int share = Math.Max(1, (int)Math.Ceiling(left / (gold.Count + 1.0)));
            (spot.State.Reward, spot.State.Gold) = (DungeonReward.Gold, share);
            left -= share;
            dealt.Add(spot);
        }
        return dealt.Where(spot => spot.Room == room).Select(spot => spot.State).ToList();

        // A grid names its hard fight, which others may match in XP.
        int Worth(Spot spot) => spot.Xp + (floor.Rooms[spot.Room].Hard ? most : 0);

        bool Hardest(Spot spot) => floor.OnGrid ? floor.Rooms[spot.Room].Hard : spot.Xp == most;

        // On a grid each fight gets something before one gets a second thing, and the boss, who pays anyway, comes last.
        int Crowd(Spot spot) => !floor.OnGrid ? 0 : dealt.Count(one => one.Room == spot.Room) * 2 + (spot.Room == floor.BossRoom ? 1 : 0);

        Spot Take(int room, RoomFind find) => new(room, floor.Rooms[room].MonsterXp, find, new() { Id = find.Id });

        // Who found the secret door has done the looking.
        Spot Shown(Spot spot)
        {
            spot.State.Looked = spot.State.Seen = true;
            return spot;
        }

        void Fill(Spot spot, string item, int count)
        {
            if (spot.State.Item == null) dealt.Add(spot);
            (spot.State.Reward, spot.State.Item) = (DungeonReward.Item, item);
            spot.State.Count += count;
        }
    }
}
