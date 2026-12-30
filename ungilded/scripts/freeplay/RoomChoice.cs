using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.MapGen;
using PF2e.MapGen.Biomes;
using PF2e.Utilities;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Freeplay;

/// <summary>Matches creatures to boards: which creatures a theme draws, which of its boards they meet the party on, and
/// where on that board they start.</summary>
public static class RoomChoice
{
    /// <summary>The themes a Freeplay road can lead to.</summary>
    public static readonly string[] Themes = { "sewer", "forest", "cave", "snow", "crypt", "swamp", "desert", "tomb" };

    /// <summary>How much more often a theme draws a creature that one of its rooms is made for, and one that a room of another theme is made for.</summary>
    private const double HomeWeight = 4, ElsewhereWeight = 0.5;

    /// <summary>The share of fights in an authored room, by how well the best room of the theme suits a creature
    /// (<see cref="RoomTemplate.Suits"/>). The others get a generated board. A theme without generated boards always uses a room.</summary>
    private static readonly double[] RoomShare = { 0.25, 0.5, 0.8 };

    public static double Weight(EnemyDefinition creature, string theme)
    {
        var made = RoomCatalog.MadeFor(CreatureSlug.Normalize(creature.CreatureName));
        return made.Length == 0 ? 1 : made.Any(room => room.BiomeId == theme) ? HomeWeight : ElsewhereWeight;
    }

    public static EnemyDefinition Pick(IReadOnlyList<EnemyDefinition> creatures, string theme, Random rng)
    {
        double roll = rng.NextDouble() * creatures.Sum(c => Weight(c, theme));
        foreach (var creature in creatures)
            if ((roll -= Weight(creature, theme)) < 0) return creature;
        return creatures[^1];
    }

    public static MapLayout? Board(string theme, IReadOnlyList<EnemyDefinition> creatures, Random rng, int seed)
    {
        var who = creatures.Select(c => (CreatureSlug.Normalize(c.CreatureName),
            (Func<string, bool>)(trait => c.CreatureTraits?.HasTraitById(trait) == true))).ToList();
        int suits = RoomCatalog.InTheme(theme).Select(room => RoomCatalog.Suits(room, who)).DefaultIfEmpty(0).Max();
        bool generated = MapGenRegistry.GetBiome(theme)?.RoomsOnly == false;
        return !generated || rng.NextDouble() < RoomShare[suits]
            ? RoomCatalog.Pick(theme, rng, who) is { } room ? MapGenerator.GenerateRoom(room, seed) : null
            : MapGenerator.GenerateValidated(theme, seed);
    }

    /// <summary>Where a creature starts: a creature of the water in the deep, one that lies in wait at the nearest place to do it,
    /// anyone else at <paramref name="anchor"/>.</summary>
    public static PF2eVec Start(MapLayout layout, ICharacter creature, PF2eVec anchor, ISet<PF2eVec> taken)
    {
        if (Home(layout, creature, taken) is not { } home) return anchor;
        var best = anchor;
        int near = int.MaxValue;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                int far = Math.Max(Math.Abs(x - anchor.x), Math.Abs(y - anchor.y));
                if (far >= near || !home(x, y) || !Fits(layout, x, y, creature.TileWidth) || taken.Contains(new PF2eVec(x, y))) continue;
                (best, near) = (new PF2eVec(x, y), far);
            }
        taken.Add(best);
        if (HidesIn(creature) is var cover and not SquareFeature.None && Nook(layout, best.x, best.y, cover, taken) is { } nook) taken.Add(nook);
        return best;
    }

    private static Func<int, int, bool>? Home(MapLayout layout, ICharacter creature, ISet<PF2eVec> taken) => LurkRules.KindOf(creature) switch
    {
        LurkKind.Web => (x, y) => layout.Holds(x, y, SquareFeature.Web),
        LurkKind.Mound => (x, y) => layout.GetPlantTerrain(x, y) || layout.Holds(x, y, SquareFeature.Refuse),
        LurkKind.RefusePile => (x, y) => layout.Holds(x, y, SquareFeature.Refuse),
        LurkKind.Tree or LurkKind.Object => (x, y) => Nook(layout, x, y, HidesIn(creature), taken) != null,
        _ => CreatureLifeRules.HasTrait(creature, "aquatic") ? (x, y) => layout.Holds(x, y, SquareFeature.DeepWater)
            : creature.Features?.GetFeatureById(WebRules.WebSenseId) != null ? (x, y) => layout.Holds(x, y, SquareFeature.Web) : null,
    };

    private static bool Fits(MapLayout layout, int x, int y, int width) => CreatureSizeHelper.GetOccupiedTiles(new PF2eVec(x, y), width)
        .All(at => layout.IsWalkable(at.x, at.y) && !layout.Holds(at.x, at.y, SquareFeature.Object))
        && LedgeRules.StandsLevel(new PF2eVec(x, y), width, at => layout.GetCornerHeights(at.x, at.y));

    private static SquareFeature HidesIn(ICharacter creature) => LurkRules.KindOf(creature) switch
    {
        LurkKind.Tree => SquareFeature.Tree,
        LurkKind.Object => SquareFeature.Object,
        _ => SquareFeature.None,
    };

    /// <summary>The tree or object next to a square that nobody else hides in.</summary>
    private static PF2eVec? Nook(MapLayout layout, int x, int y, SquareFeature feature, ISet<PF2eVec> taken)
        => CreatureSizeHelper.GetOccupiedTiles(new PF2eVec(x - 1, y - 1), 3).Where(at => layout.Holds(at.x, at.y, feature) && !layout.Holds(at.x, at.y, SquareFeature.Covered) && !taken.Contains(at))
            .OrderBy(at => at.y).ThenBy(at => at.x).Select(at => (PF2eVec?)at).FirstOrDefault();
}
