using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.MapGen;
using PF2e.MapGen.Biomes;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Content;

/// <summary>
/// The board of a <see cref="FieldEncounter"/>: a layout from the biome generator, a sewer at
/// <see cref="Width"/> by <see cref="Height"/> or open woodland at <see cref="OpenSize"/> a side, seeded by the encounter,
/// or the authored room of <see cref="RoamerTables.RoomOf"/>. The pack stands on the enemy
/// zone. The heroes start <see cref="NearestStart"/> to <see cref="FarthestStart"/> steps from the
/// nearest creature, on the side of the party zone, so both groups share the opening view. In a sewer a brazier
/// stands free on the plain floor tile nearest the ground between them, off the shortest walks
/// between the two groups where the board allows. It blocks movement (not sight or effect), so its
/// tile keeps the heroes' start band and leaves no floor cut off. The same seed gives the same board.
/// </summary>
public static class FieldBattles
{
    public const int Width = 14;
    public const int Height = 11;

    /// <summary>Tiles on each side of a board under the open sky.</summary>
    public const int OpenSize = 18;

    /// <summary>The heroes' start, in steps over walkable tiles from the nearest creature of the pack
    /// (a diagonal step counts one and may not cut a wall's corner). The straight distance, diagonals
    /// counting one, is never under <see cref="NearestStart"/> either.</summary>
    public const int NearestStart = 4;
    public const int FarthestStart = 6;

    /// <summary>The start the heroes take when the board offers it.</summary>
    private const int PreferredStart = 5;

    /// <summary>"rat_1" .. "rat_n".</summary>
    public static string RatAnchor(int n) => $"rat_{n}";

    public static PrologueBattle Build(FieldEncounter encounter)
    {
        string biomeId = RoamerTables.BiomeOf(encounter.Table);
        bool sewer = biomeId == SewerBoard.BiomeId;
        var biome = MapGenRegistry.GetBiome(biomeId);
        string room = RoamerTables.RoomOf(encounter.Table);
        var layout = room.Length > 0 ? MapGenerator.GenerateRoom(room, encounter.Seed) : sewer ? MapGenerator.GenerateValidated(biomeId, encounter.Seed, biome.DefaultParams.WithSize(Width, Height)) : OpenBoard(biome, encounter.Seed);
        var party = DeploymentPlanner.GetAnchors(layout, 0, 2);
        var pack = DeploymentPlanner.GetAnchors(layout, 1, encounter.Creatures.Count);
        if (party.Count == 0 || pack.Count == 0)
        {
            // A board too small for its zones: take the biome's own size.
            layout = MapGenerator.GenerateValidated(biomeId, encounter.Seed);
            party = DeploymentPlanner.GetAnchors(layout, 0, 2);
            pack = DeploymentPlanner.GetAnchors(layout, 1, encounter.Creatures.Count);
        }
        if (PartyNear(layout, pack) is { } near) party = near;

        var anchors = new Dictionary<string, PF2eVec>
        {
            [PrologueBattle.PlayerAnchor] = At(party, 0),
            [PrologueBattle.FriendAnchor] = At(party, 1),
        };
        var spawns = new List<PrologueSpawn>(encounter.Creatures.Count);
        for (int i = 0; i < encounter.Creatures.Count; i++)
        {
            anchors[RatAnchor(i + 1)] = At(pack, i);
            spawns.Add(new PrologueSpawn(RatAnchor(i + 1), encounter.Creatures[i]));
        }
        return new PrologueBattle
        {
            Id = $"field_{encounter.Id}",
            Layout = layout,
            Halo = null,
            BiomeId = biomeId,
            LookId = sewer ? "" : RoamerTables.OpenLook,
            DayShare = encounter.DayShare,
            Anchors = anchors,
            Enemies = spawns,
            Braziers = sewer && BrazierBetween(layout, party, pack) is { } brazier ? new[] { brazier } : Array.Empty<PF2eVec>(),
        };
    }

    /// <summary>Boards tried for one with <see cref="LevelStone"/>.</summary>
    private const int OpenTries = 60;
    private const int OpenSeedStep = 7919;

    /// <summary>The first woodland board from the encounter's seed on whose stone lies level: on a slope the generator's walls
    /// and ruins stretch into ramps. The first board of all when none does.</summary>
    private static MapLayout OpenBoard(BiomeDefinition biome, int seed)
    {
        var size = biome.DefaultParams.WithSize(OpenSize, OpenSize);
        MapLayout? first = null;
        for (int i = 0; i < OpenTries; i++)
        {
            var board = MapGenerator.GenerateValidated(biome.Id, unchecked(seed + i * OpenSeedStep), size);
            if (LevelStone(board)) return board;
            first ??= board;
        }
        return first!;
    }

    /// <summary>True when every stone tile is flat and stands no more than a block over the tiles beside it.</summary>
    private static bool LevelStone(MapLayout board)
    {
        for (int y = 0; y < board.Height; y++)
            for (int x = 0; x < board.Width; x++)
            {
                if (board.GetSurface(x, y) != SurfaceType.Stone) continue;
                var at = board.GetCornerHeights(x, y);
                if (at.MinHeight != at.MaxHeight) return false;
                foreach (var (nx, ny) in new[] { (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1) })
                    if (board.IsInBounds(nx, ny) && at.MaxHeight - board.GetCornerHeights(nx, ny).MinHeight > PF2e.Grid.TileCornerHeights.UnitsPerElevation) return false;
            }
        return true;
    }

    /// <summary>Steps from <paramref name="from"/> over walkable tiles, none of
    /// <paramref name="blocked"/> (a battle's braziers), to the nearest tile of
    /// <paramref name="sources"/>, or null when none is reachable.</summary>
    public static int? StepsTo(MapLayout layout, IReadOnlyList<PF2eVec> sources, PF2eVec from, IReadOnlyCollection<PF2eVec>? blocked = null)
        => Steps(layout, sources, blocked).TryGetValue(from, out int steps) ? steps : null;

    /// <summary>Two walkable tiles side by side in the start band, nearest the party zone; null when the
    /// board has none.</summary>
    private static List<PF2eVec>? PartyNear(MapLayout layout, IReadOnlyList<PF2eVec> pack)
    {
        if (pack.Count == 0) return null;
        var steps = Steps(layout, pack);
        var home = ZoneCentre(layout, 0);
        var band = steps
            .Where(s => s.Value >= NearestStart && s.Value <= FarthestStart && Straight(s.Key, pack) >= NearestStart)
            .Select(s => s.Key)
            .OrderBy(t => Math.Abs(steps[t] - PreferredStart))
            .ThenBy(t => Square(t.x - home.x) + Square(t.y - home.y))
            .ThenBy(t => t.y).ThenBy(t => t.x)
            .ToList();
        if (band.Count < 2) return null;
        var player = band[0];
        var friend = band.Skip(1).FirstOrDefault(t => Step(layout, player, t), band[1]);
        return new List<PF2eVec> { player, friend };
    }

    /// <summary>Squared tiles a brazier on a shortest walk between the groups counts as farther from
    /// the middle, so one just beside the walk wins over one on it.</summary>
    private const float OnWalkPenalty = 4f;

    /// <summary>The plain floor tile, not a start tile, nearest the ground between the two groups,
    /// one off every shortest walk between them first. The brazier blocks movement, so a tile only
    /// counts when, with it blocked, every hero still starts in the band and every floor tile the
    /// heroes reached they still reach. Null on a board with none.</summary>
    private static PF2eVec? BrazierBetween(MapLayout layout, IReadOnlyList<PF2eVec> party, IReadOnlyList<PF2eVec> pack)
    {
        if (party.Count == 0 || pack.Count == 0) return null;
        float mx = (Mean(party, t => t.x) + Mean(pack, t => t.x)) / 2f;
        float my = (Mean(party, t => t.y) + Mean(pack, t => t.y)) / 2f;
        var fromParty = Steps(layout, party);
        var fromPack = Steps(layout, pack);
        int walk = party.Select(t => fromPack.GetValueOrDefault(t, int.MaxValue)).Min();
        var starts = party.Concat(pack).ToHashSet();
        var tiles = new List<(PF2eVec Tile, float Score)>();
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                var tile = new PF2eVec(x, y);
                if (layout.GetTile(x, y) != TileRole.Ground || starts.Contains(tile)) continue;
                if (!fromParty.TryGetValue(tile, out int a) || !fromPack.TryGetValue(tile, out int b)) continue;
                float score = Square(x + 0.5f - mx) + Square(y + 0.5f - my) + (a + b == walk ? OnWalkPenalty : 0f);
                tiles.Add((tile, score));
            }
        foreach (var (tile, _) in tiles.OrderBy(t => t.Score).ThenBy(t => t.Tile.y).ThenBy(t => t.Tile.x))
            if (KeepsBoard(layout, party, pack, tile, fromParty.Count)) return tile;
        return null;
    }

    /// <summary>With <paramref name="brazier"/> blocked, every hero still starts
    /// <see cref="NearestStart"/> to <see cref="FarthestStart"/> steps from the pack, and the heroes
    /// still reach every tile they reached before but that one.</summary>
    private static bool KeepsBoard(MapLayout layout, IReadOnlyList<PF2eVec> party, IReadOnlyList<PF2eVec> pack,
        PF2eVec brazier, int reached)
    {
        var blocked = new[] { brazier };
        var fromPack = Steps(layout, pack, blocked);
        if (!party.All(t => fromPack.TryGetValue(t, out int s) && s >= NearestStart && s <= FarthestStart)) return false;
        return Steps(layout, party, blocked).Count == reached - 1;
    }

    /// <summary>Steps from every walkable tile but <paramref name="blocked"/> to the nearest source:
    /// eight ways, no corner cut.</summary>
    private static Dictionary<PF2eVec, int> Steps(MapLayout layout, IReadOnlyList<PF2eVec> sources, IReadOnlyCollection<PF2eVec>? blocked = null)
    {
        var steps = new Dictionary<PF2eVec, int>();
        var open = new Queue<PF2eVec>();
        foreach (var source in sources)
            if (steps.TryAdd(source, 0)) open.Enqueue(source);
        while (open.Count > 0)
        {
            var at = open.Dequeue();
            for (int dy = -1; dy <= 1; dy++)
                for (int dx = -1; dx <= 1; dx++)
                {
                    var next = new PF2eVec(at.x + dx, at.y + dy);
                    if ((dx == 0 && dy == 0) || steps.ContainsKey(next) || !Step(layout, at, next, blocked)) continue;
                    steps[next] = steps[at] + 1;
                    open.Enqueue(next);
                }
        }
        return steps;
    }

    /// <summary>One step from <paramref name="from"/> to the neighbouring <paramref name="to"/>: both
    /// walkable, and a diagonal with both tiles it passes walkable.</summary>
    private static bool Step(MapLayout layout, PF2eVec from, PF2eVec to, IReadOnlyCollection<PF2eVec>? blocked = null)
    {
        if (Math.Max(Math.Abs(to.x - from.x), Math.Abs(to.y - from.y)) != 1) return false;
        return Walkable(layout, to, blocked) && (to.x == from.x || to.y == from.y
            || Walkable(layout, new PF2eVec(to.x, from.y), blocked) && Walkable(layout, new PF2eVec(from.x, to.y), blocked));
    }

    private static bool Walkable(MapLayout layout, PF2eVec t, IReadOnlyCollection<PF2eVec>? blocked = null)
        => layout.IsInBounds(t.x, t.y) && layout.IsWalkable(t.x, t.y) && (blocked == null || !blocked.Contains(t));

    /// <summary>Straight distance to the nearest source, diagonals counting one.</summary>
    private static int Straight(PF2eVec from, IReadOnlyList<PF2eVec> sources)
        => sources.Min(s => Math.Max(Math.Abs(s.x - from.x), Math.Abs(s.y - from.y)));

    private static PF2eVec ZoneCentre(MapLayout layout, int team)
    {
        if (DeploymentPlanner.FindZone(layout, team) is not { } zone) return new PF2eVec(layout.Width / 2, layout.Height / 2);
        return new PF2eVec((zone.CornerA.x + zone.CornerB.x) / 2, (zone.CornerA.y + zone.CornerB.y) / 2);
    }

    private static float Mean(IReadOnlyList<PF2eVec> tiles, Func<PF2eVec, int> axis) => (float)tiles.Average(axis);

    private static int Square(int v) => v * v;

    private static float Square(float v) => v * v;

    /// <summary>The i-th anchor, or the last one when the zone is short; the setup spreads a stacked
    /// anchor onto the nearest free tiles.</summary>
    private static PF2eVec At(List<PF2eVec> anchors, int index) =>
        anchors.Count == 0 ? default : anchors[System.Math.Min(index, anchors.Count - 1)];
}
