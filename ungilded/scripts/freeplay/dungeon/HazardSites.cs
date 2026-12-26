using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.Hazards;
using PF2e.MapGen;
using PF2e.MapGen.Dungeons;

namespace Ungilded.Freeplay;

/// <summary>A room as a hazard's place is chosen in it.</summary>
/// <param name="Layout">The room with every door open that the floor uses.</param>
/// <param name="Kept">Squares of things, stairs, finds and monsters.</param>
/// <param name="Clear">Metres from the middle of a square to the nearest piece of the dressing.</param>
public sealed record HazardGround(MapLayout Layout, DungeonRoom Room, Vector2Int Foes, IReadOnlyCollection<Vector2Int> Kept,
    HashSet<Vector2Int> Under, Func<Vector2Int, float> Clear)
{
    /// <summary>Metres from the middle of a square within which a piece of the dressing lies on it.</summary>
    private const float PieceReach = 0.7f;

    /// <summary>Nothing of the dressing is on the square.</summary>
    public bool IsBare(Vector2Int at) => Clear(at) > PieceReach;
}

/// <summary>Finds a place for a hazard: on the party's way where it springs, with a way round it.</summary>
public static class HazardSites
{
    /// <summary>Steps from a door, and squares from anything else that stands in the room.</summary>
    private const int DoorRoom = 4, Apart = 3;

    /// <summary>Squares a dart flies.</summary>
    private const int ShortestShot = 2, LongestShot = 6;

    /// <summary>Squares from a wall at which no tree hangs over a snare.</summary>
    private const int ClearOfTrees = 2;

    /// <summary>Squares of a gas pocket at the least, of the nine, with nothing on them.</summary>
    private const int LeastGas = 6;

    /// <summary>Metres kept clear round the crack that gas comes from.</summary>
    private const float CrackClear = 1.1f;

    /// <summary>Ways a column has to be able to fall.</summary>
    private const int LeastFalls = 3;

    private static readonly Vector2Int[] Sides = { new(-1, 0), new(0, -1), new(1, 0), new(0, 1) };

    /// <summary>The sides whose wall faces the camera.</summary>
    private static readonly Vector2Int[] FacingWalls = { new(-1, 0), new(0, -1) };

    private readonly record struct Place(Vector2Int At, List<Vector2Int> Tiles, Vector2Int Toward, int Reach, double Score);

    /// <summary>A place for the hazard, or null when the room has none.</summary>
    public static DungeonHazardState? Find(HazardKind kind, int level, HazardGround ground)
    {
        var layout = ground.Layout;
        var doors = ground.Room.Doors.Where(door => door.Used).Select(door => RoomWalk.Squares(door.Exit, layout.Width, layout.Height).ToArray()).ToList();
        var fromDoors = doors.Select(door => RoomWalk.Steps(layout, ground.Under, door)).Where(steps => steps.Count > 0).ToList();
        if (fromDoors.Count == 0) return null;
        var toFoes = RoomWalk.Steps(layout, ground.Under, ground.Foes);
        var rng = new Random(ground.Room.Seed ^ kind.Id.Length);
        var open = fromDoors[0].Keys.Where(at => fromDoors.All(steps => steps.GetValueOrDefault(at, 0) >= DoorRoom) && DungeonPlaces.IsPlain(layout, at) && ground.IsBare(at)
            && ground.Kept.All(kept => DungeonPlaces.Far(kept, at) >= Apart)).OrderBy(at => at.y).ThenBy(at => at.x).ToList();

        // Steps a walk between two doors, or from a door to the monsters, gets longer by when it goes over this square.
        var ends = fromDoors.Append(toFoes).ToList();
        var walks = (from a in ends from b in ends where a != b && a.Keys.Any(b.ContainsKey)
            select (From: a, To: b, Long: a.Where(pair => b.ContainsKey(pair.Key)).Min(pair => pair.Value + b[pair.Key]))).ToList();
        int Aside(Vector2Int at) => walks.Where(walk => walk.From.ContainsKey(at) && walk.To.ContainsKey(at))
            .Select(walk => walk.From[at] + walk.To[at] - walk.Long).DefaultIfEmpty(layout.Width).Min();

        bool Level(Vector2Int a, Vector2Int b) => RoomWalk.CanStand(layout, b) && layout.GetCornerHeights(b.x, b.y).IsFlat && layout.GetElevation(a.x, a.y) == layout.GetElevation(b.x, b.y);
        bool HasWayRound(List<Vector2Int> tiles)
        {
            var shut = ground.Under.Concat(tiles).ToHashSet();
            return RoomWalk.Steps(layout, shut, doors[0]).Count == fromDoors[0].Keys.Count(at => !shut.Contains(at));
        }

        IEnumerable<Place> Places(Vector2Int at)
        {
            double score = -Aside(at) * 2 + rng.NextDouble() * 3;
            var alone = new List<Vector2Int> { at };
            switch (kind.Id)
            {
                case HazardKind.DartPlate:
                    foreach (var side in FacingWalls)
                    {
                        int reach = 1;
                        while (reach <= LongestShot && Level(at, at + side * reach)) reach++;
                        var wall = at + side * reach;
                        if (reach is >= ShortestShot and <= LongestShot && IsPlainWall(layout, wall) && ground.IsBare(wall) && ground.IsBare(wall - side)) yield return new(at, alone, side, reach, score - reach * 0.5);
                    }
                    break;
                case HazardKind.Snare:
                    if (!WallWithin(layout, at, ClearOfTrees)) yield return new(at, alone, FacingWalls[rng.Next(FacingWalls.Length)], 1, score);
                    break;
                case HazardKind.GasPocket:
                    var patch = Enumerable.Range(0, 9).Select(i => at + new Vector2Int(i % 3 - 1, i / 3 - 1)).Where(tile => Level(at, tile) && !ground.Under.Contains(tile)).ToList();
                    if (ground.Clear(at) >= CrackClear && patch.Count(ground.IsBare) >= LeastGas)
                        yield return new(at, patch, Vector2Int.zero, 0, score + patch.Sum(tile => Math.Min(ground.Clear(tile), 1.5f)) * 2);
                    break;
                case HazardKind.CrackedColumn:
                    int falls = Sides.Count(side => Enumerable.Range(1, RoomHazard.FallLength).All(i => Level(at, at + side * i)));
                    int far = DungeonPlaces.Far(at, ground.Foes);
                    if (falls >= LeastFalls && !DungeonPlaces.ByObject(layout, at)) yield return new(at, alone, Vector2Int.zero, 0, falls * 2 - Math.Abs(far - RoomHazard.FallLength) * 1.5 + rng.NextDouble() * 3);
                    break;
            }
        }

        foreach (var place in open.SelectMany(Places).OrderByDescending(place => place.Score))
            if (HasWayRound(place.Tiles))
                return new() { Kind = kind.Id, Level = level, At = place.At, Tiles = place.Tiles, Toward = place.Toward, Reach = place.Reach, Seen = kind.Spring == HazardSpring.Push };
        return null;
    }

    private static bool WallWithin(MapLayout layout, Vector2Int at, int far)
        => Enumerable.Range(-far, 2 * far + 1).Any(x => Enumerable.Range(-far, 2 * far + 1).Any(y =>
            !layout.IsInBounds(at.x + x, at.y + y) || layout.GetTile(at.x + x, at.y + y) == TileRole.Wall));

    private static bool IsPlainWall(MapLayout layout, Vector2Int at)
        => layout.IsInBounds(at.x, at.y) && layout.GetTile(at.x, at.y) == TileRole.Wall && (layout.GetFeatures(at.x, at.y) & ~SquareFeature.SolidRock) == SquareFeature.None;
}
