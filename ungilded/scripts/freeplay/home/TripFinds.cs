using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.MapGen.Dungeons;
using Ungilded.Terrain;

namespace Ungilded.Freeplay;

/// <summary>Deals what a trip can bring home over the rooms of its floor: materials on the gathering spots, the rest of them and
/// the gold in the hidden finds. The same floor deals the same, whichever room is asked first.</summary>
public static class TripFinds
{
    private const int Salt = 7331;

    /// <summary>Hidden finds in a room with a fight and in one without.</summary>
    private const int FindsInFight = 1, FindsInQuiet = 2;

    private sealed record Spot(int Room, RoomFind Find, DungeonFindState State);

    /// <param name="opened">The story ids that are open, so a tunnel found before stays open.</param>
    public static List<DungeonFindState> Deal(DungeonFloor floor, int room, TripPlace place, IReadOnlySet<string> opened)
    {
        var rng = new Random(FreeplayRun.Mix(floor.Rooms[0].Seed, floor.Rooms.Length, Salt));
        var dealt = new List<Spot>();
        var hidden = new List<Spot>();
        var spots = new List<Spot>();
        for (int i = 0; i < floor.Rooms.Length; i++)
        {
            string id = floor.Rooms[i].RoomId;
            spots.AddRange((RoomDressing.For(id)?.Finds ?? new()).Where(find => find.Kind == RoomFindKind.Gather).Select(find => Take(i, find)));
            int count = floor.Rooms[i].MonsterXp > 0 ? FindsInFight : FindsInQuiet;
            foreach (var find in DungeonFinds.Pool(id).OrderBy(_ => rng.Next()).Where(find => find.Id != place.Tunnel?.Find).Take(count).ToList()) hidden.Add(Take(i, find));
            if (place.Tunnel is { } tunnel && !opened.Contains(tunnel.Story) && DungeonFinds.Pool(id).FirstOrDefault(find => find.Id == tunnel.Find) is { } door)
            {
                var way = Take(i, door);
                way.State.Reward = DungeonReward.Tunnel;
                dealt.Add(way);
            }
        }
        var free = new Queue<Spot>(hidden.OrderBy(_ => rng.Next()));
        foreach (var material in place.Haul)
        {
            int left = material.Count;
            // One hidden find at the least is left for the gold.
            if (material.Found > 0 && free.Count > 1)
            {
                Fill(free.Dequeue(), material.Items[rng.Next(material.Items.Length)], material.Found);
                left -= material.Found;
            }
            var open = spots.Where(spot => material.Items.Contains(spot.Find.Material)).OrderBy(_ => rng.Next()).Take(left).ToList();
            if (open.Count == 0)
            {
                if (left > 0 && free.Count > 1) Fill(free.Dequeue(), material.Items[rng.Next(material.Items.Length)], left);
                continue;
            }
            for (int i = 0; i < open.Count; i++) Fill(open[i], open[i].Find.Material, left / open.Count + (i < left % open.Count ? 1 : 0));
        }
        for (int left = place.FindGold; free.Count > 0;)
        {
            var spot = free.Dequeue();
            int gold = Math.Max(1, (int)Math.Ceiling(left / (free.Count + 1.0)));
            (spot.State.Reward, spot.State.Gold) = (DungeonReward.Gold, gold);
            left -= gold;
            dealt.Add(spot);
        }
        return dealt.Where(spot => spot.Room == room).Select(spot => spot.State).ToList();

        static Spot Take(int room, RoomFind find) => new(room, find, new() { Id = find.Id });

        void Fill(Spot spot, string item, int count)
        {
            (spot.State.Reward, spot.State.Item, spot.State.Count) = (DungeonReward.Item, item, count);
            dealt.Add(spot);
        }
    }
}
