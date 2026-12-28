using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;

namespace Ungilded.Freeplay;

/// <summary>One thing the party can use in a room: a key chest, a lever, the camp and so on. <see cref="Link"/> is the door a
/// key or lever opens, or -1.</summary>
public readonly record struct DungeonThing(string Kind, int Link = -1)
{
    public const string Treasure = "treasure", Key = "key", Lever = "lever", Camp = "camp", Shop = "shop", Retraining = "retraining", Wounded = "wounded";

    public string Id => Link < 0 ? Kind : $"{Kind}{Link}";
}

/// <summary>Where the monsters, the things and the stairs of a room stand. The same each time for the room's seed.</summary>
public sealed class DungeonPlaces
{
    /// <summary>Steps between a door and anything that stands in the room, and squares between two things.</summary>
    private const int DoorRoom = 4, Apart = 4;

    /// <summary>Steps past which being farther from the doors no longer counts.</summary>
    private const int FarEnough = 12;

    /// <summary>Squares between a thing and a find.</summary>
    private const int FindRoom = 3;

    public Vector2Int Foes { get; private init; }
    public IReadOnlyDictionary<string, Vector2Int> At { get; private init; } = new Dictionary<string, Vector2Int>();

    /// <param name="layout">The room with every door open that the floor uses.</param>
    /// <param name="names">The things and stairs to place, the most important first.</param>
    /// <param name="finds">Squares of finds, which the things keep clear of.</param>
    public static DungeonPlaces Of(MapLayout layout, DungeonRoom room, IEnumerable<string> names,
        IReadOnlyCollection<Vector2Int>? finds = null)
    {
        var doors = room.Doors.Where(door => door.Used).SelectMany(door => RoomWalk.Squares(door.Exit, layout.Width, layout.Height)).ToArray();
        var steps = RoomWalk.Steps(layout, doors);
        // A floor's lower start room can have no door of its own but the stairs, and then its party start is the way in.
        if (steps.Count == 0) steps = RoomWalk.Steps(layout, layout.DeploymentZones[0].CornerA);
        var rng = new Random(room.Seed);
        var open = steps.Keys.Where(at => IsPlain(layout, at)).OrderBy(at => at.y).ThenBy(at => at.x)
            .Select(at => (At: at, Steps: steps[at], Beside: Beside(layout, at), Roll: rng.NextDouble())).ToList();
        if (open.Count == 0) open = steps.Select(pair => (At: pair.Key, Steps: pair.Value, Beside: 0, Roll: 0.0)).ToList();

        var taken = new List<Vector2Int>();
        var things = new HashSet<Vector2Int>();
        var way = doors.FirstOrDefault(steps.ContainsKey, layout.DeploymentZones[0].CornerA);
        // Nothing may cut a part of the room off from the doors.
        bool KeepsPaths(string name, Vector2Int at)
        {
            var shut = things.Concat(Under(name, at)).ToHashSet();
            return RoomWalk.Steps(layout, shut, way).Count == steps.Keys.Count(square => !shut.Contains(square));
        }
        Vector2Int Take(string name, Func<(Vector2Int At, int Steps, int Beside, double Roll), double> score)
        {
            // Rooms too small for the distances still get everything, each on its own square.
            var ranked = open.Where(s => !taken.Contains(s.At)).OrderByDescending(s => (s.Steps >= DoorRoom ? 800 : 0)
                + (taken.All(other => Far(other, s.At) >= Apart) ? 400 : 0) + score(s)).Select(s => s.At).ToList();
            var best = ranked.Where(at => KeepsPaths(name, at)).Append(ranked[0]).First();
            taken.Add(best);
            return best;
        }

        // The monsters hold the middle, the things stand out of the way.
        var foes = Take("", s => Math.Min(s.Steps, FarEnough) - s.Beside * 3 + s.Roll * 3);
        var at = new Dictionary<string, Vector2Int>();
        foreach (string name in names)
        {
            at[name] = Take(name, s => Math.Min(s.Steps, FarEnough) + (s.Beside is > 0 and < 4 ? 8 : 0) + s.Roll * 3 + (HasFront(layout, s.At) ? 200 : 0)
                + InView(layout, s.At) * 30 + (Under(name, s.At).Any(square => ByObject(layout, square)) ? 0 : 250)
                + (finds?.Any(find => Far(find, s.At) < FindRoom) == true ? -700 : 0)
                + (name == DungeonThing.Shop && !HoldsGoods(layout, s.At) ? -600 : 0));
            things.UnionWith(Under(name, at[name]));
        }
        return new DungeonPlaces { Foes = foes, At = at };
    }

    /// <summary>The squares a thing or stairs stands on. The stairs' house reaches over its sides, and the merchant's chest
    /// stands on the square beside.</summary>
    public static IEnumerable<Vector2Int> Under(string name, Vector2Int at)
        => name is DungeonRun.Up or DungeonRun.Down ? new[] { at, at + Vector2Int.left, at + Vector2Int.right }
            : name == DungeonThing.Shop ? new[] { at, at + Vector2Int.left } : new[] { at };

    /// <summary>Level, empty ground beside the merchant for the chest, and no refuse or web that would reach over it.</summary>
    private static bool HoldsGoods(MapLayout layout, Vector2Int at)
    {
        var goods = at + Vector2Int.left;
        return IsPlain(layout, goods) && layout.GetElevation(goods.x, goods.y) == layout.GetElevation(at.x, at.y)
            && Around(goods).All(near => !layout.IsInBounds(near.x, near.y) || (layout.GetFeatures(near.x, near.y) & ~(SquareFeature.SolidRock | SquareFeature.ClosedExit)) == SquareFeature.None);
    }

    private static IEnumerable<Vector2Int> Around(Vector2Int at)
        => Enumerable.Range(0, 9).Select(i => new Vector2Int(at.x + i % 3 - 1, at.y + i / 3 - 1));

    /// <summary>How many squares toward the camera hold no wall or tree that hides this one.</summary>
    private static int InView(MapLayout layout, Vector2Int at)
        => Toward.Count(step => layout.IsInBounds(at.x + step.x, at.y + step.y) && layout.GetTile(at.x + step.x, at.y + step.y) != TileRole.Wall);

    /// <summary>A boulder, a tree or the like on a square next to this one, which would look like the thing to use.</summary>
    internal static bool ByObject(MapLayout layout, Vector2Int at)
        => Around(at).Any(near => layout.IsInBounds(near.x, near.y)
            && (layout.GetTile(near.x, near.y) == TileRole.Cover || (layout.GetFeatures(near.x, near.y) & (SquareFeature.Object | SquareFeature.Tree)) != SquareFeature.None));

    private static readonly Vector2Int[] Toward = { new(1, 1), new(1, 2), new(2, 1), new(2, 2), new(3, 3) };

    public static int Far(Vector2Int a, Vector2Int b) => Math.Max(Math.Abs(a.x - b.x), Math.Abs(a.y - b.y));

    /// <summary>Level ground with nothing on it.</summary>
    internal static bool IsPlain(MapLayout layout, Vector2Int at)
        => layout.IsInBounds(at.x, at.y) && layout.GetTile(at.x, at.y) is TileRole.Ground && (layout.GetFeatures(at.x, at.y) & ~SquareFeature.SolidRock) == SquareFeature.None
            && layout.GetCornerHeights(at.x, at.y).IsFlat;

    /// <summary>Room for the party on the camera's side of a square, where a stair lets it out.</summary>
    private static bool HasFront(MapLayout layout, Vector2Int at)
        => IsPlain(layout, at + new Vector2Int(0, 1)) && IsPlain(layout, at + new Vector2Int(0, 2))
            && layout.GetElevation(at.x, at.y) == layout.GetElevation(at.x, at.y + 1) && layout.GetElevation(at.x, at.y) == layout.GetElevation(at.x, at.y + 2);

    /// <summary>Squares next to this one that nobody can stand on.</summary>
    private static int Beside(MapLayout layout, Vector2Int at)
    {
        int count = 0;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
                if (!RoomWalk.CanStand(layout, new Vector2Int(at.x + dx, at.y + dy))) count++;
        return count;
    }
}
