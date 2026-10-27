using System.Collections.Generic;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Grid;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Builds the <see cref="MovePlan"/> the board shows while no action is selected: one band per
/// remaining action, each a single-Stride reachability pass seeded from the previous band's
/// standable tiles, plus the adjacent Step tiles laid over band 1. A prone actor gets one-tile
/// Crawl bands instead, and an immobile one gets none. A chosen layer gives Fly or Burrow bands
/// instead (<see cref="PlanLayer"/>). Queries only; the legs it yields execute through
/// <see cref="MovementActions"/> and <see cref="LayeredMovementActions"/>.
/// </summary>
internal sealed class MovementPlanner
{
    private readonly BattleGrid _grid;
    private readonly MovementActions _movement;
    private readonly LayeredMovementActions _layered;

    internal MovementPlanner(BattleGrid grid, MovementActions movement, LayeredMovementActions layered)
    {
        _grid = grid;
        _movement = movement;
        _layered = layered;
    }

    /// <summary>The plan for <paramref name="layerFeet"/>: null walks; any other value flies or
    /// burrows to that layer (see <see cref="LayeredMovementActions.Layers"/>).</summary>
    internal MovePlan Plan(ICharacter character, int? layerFeet = null)
    {
        if (ClimbRules.IsClimbing(character)) return PlanClimb(character);
        if (layerFeet.HasValue) return PlanLayer(character, layerFeet.Value);
        if (character.AltitudeFeet != 0) return MovePlan.Empty;
        int actions = character.Actions?.TotalActionsRemaining ?? 0;
        bool upright = MoveLegality.StrideBlockedReason(character) == null;
        if (!upright && !_movement.CanCrawl(character)) return MovePlan.Empty;
        var kind = upright ? MoveKind.Stride : MoveKind.Crawl;
        int speed = upright ? MovementActions.SpeedInTiles(character) : 1;
        if (actions <= 0 || speed <= 0) return MovePlan.Empty;

        var options = new Dictionary<PF2eVec, MoveOption>();
        var bands = new List<Dictionary<PF2eVec, PathEntry>>();
        var banded = new HashSet<PF2eVec> { character.GridPosition };
        var seeds = new List<PF2eVec> { character.GridPosition };

        for (int band = 1; band <= actions && seeds.Count > 0; band++)
        {
            var request = MovementActions.BuildRequest(character, speed);
            request.Origin = seeds[0];
            request.Origins = seeds;
            var map = Pathfinder.FindReachableTiles(_grid, request);

            var next = new List<PF2eVec>();
            foreach (var kvp in map)
            {
                var tile = kvp.Key;
                if (kvp.Value.Cost <= 0 || banded.Contains(tile)) continue;
                // Pass-through tiles (an ally's square) stay in the map for the next band's walk but
                // are not a place to stop, so they neither band nor seed.
                if (!_grid.CanCreatureFit(tile, character.TileWidth, ignore: character)) continue;
                banded.Add(tile);
                options[tile] = new MoveOption(band, kind);
                next.Add(tile);
            }
            bands.Add(map);
            seeds = next;
        }

        // A careful Step wins on any adjacent tile it is legal for: same cost, no reactions.
        foreach (var tile in _movement.GetStepTiles(character))
            options[tile] = new MoveOption(1, MoveKind.Step);

        // A cliff top no Stride reaches can be climbed with Athletics.
        foreach (var top in _layered.ClimbTops(character))
            options.TryAdd(top, new MoveOption(1, MoveKind.Climb));

        return new MovePlan(character.GridPosition, bands, options);
    }

    /// <summary>A climber hanging on a face can only Climb on toward its top.</summary>
    private MovePlan PlanClimb(ICharacter character)
    {
        if ((character.Actions?.TotalActionsRemaining ?? 0) <= 0) return MovePlan.Empty;
        var options = new Dictionary<PF2eVec, MoveOption>();
        foreach (var top in _layered.ClimbTops(character)) options[top] = new MoveOption(1, MoveKind.Climb);
        return new MovePlan(character.GridPosition, new List<Dictionary<PF2eVec, PathEntry>>(), options);
    }

    /// <summary>
    /// Fly or Burrow bands ending at <paramref name="layerFeet"/>. Band 1 is one action's routes,
    /// layer change included, so it can contain the actor's own space (a straight climb, a dive, a
    /// hover or surfacing in place). Later bands continue level in the end layer from band 1's
    /// spaces. A burrower surfaces on its last leg only, so later bands seed from spaces it can stay
    /// underground in.
    /// </summary>
    private MovePlan PlanLayer(ICharacter character, int layerFeet)
    {
        int actions = character.Actions?.TotalActionsRemaining ?? 0;
        bool burrow = layerFeet < 0 || character.AltitudeFeet < 0;
        bool surface = burrow && layerFeet == 0;
        if (actions <= 0 || (burrow ? !_layered.CanBurrow(character) : !_layered.CanFly(character))) return MovePlan.Empty;
        var kind = burrow ? MoveKind.Burrow : MoveKind.Fly;
        int speed = burrow ? BurrowRules.BurrowSpeedTiles(character) : FlightRules.FlySpeedTiles(character);
        int travelLayer = burrow ? -BurrowRules.DepthFeet : layerFeet;

        var first = burrow ? _layered.BurrowRoutes(character, surface) : _layered.FlyRoutes(character, layerFeet);
        var stay = surface ? _layered.BurrowRoutes(character, false) : first;
        var firstRequest = burrow ? BurrowRequest(character, speed, new[] { character.GridPosition })
            : FlightRules.ReachabilityRequest(character, System.Math.Max(character.AltitudeFeet, layerFeet), speed);
        var bands = new List<Dictionary<PF2eVec, PathEntry>> { Pathfinder.FindReachableTiles(_grid, firstRequest) };
        var options = new Dictionary<PF2eVec, MoveOption>();
        foreach (var tile in first.Keys) options[tile] = new MoveOption(1, kind);

        var seeds = new List<PF2eVec>(stay.Keys);
        var banded = new HashSet<PF2eVec>(options.Keys) { character.GridPosition };
        banded.UnionWith(seeds);
        for (int band = 2; band <= actions && seeds.Count > 0; band++)
        {
            var request = burrow ? BurrowRequest(character, speed, seeds)
                : FlightRules.ReachabilityRequest(character, travelLayer, speed);
            request.Origin = seeds[0];
            request.Origins = seeds;
            var map = Pathfinder.FindReachableTiles(_grid, request);
            var next = new List<PF2eVec>();
            foreach (var kvp in map)
            {
                if (kvp.Value.Cost <= 0 || banded.Contains(kvp.Key)) continue;
                if (!options.ContainsKey(kvp.Key) && FlightRules.CanEndAt(_grid, character, kvp.Key, layerFeet))
                    options[kvp.Key] = new MoveOption(band, kind);
                if (!FlightRules.CanEndAt(_grid, character, kvp.Key, travelLayer)) continue;
                banded.Add(kvp.Key);
                next.Add(kvp.Key);
            }
            bands.Add(map);
            seeds = next;
        }
        return new MovePlan(character.GridPosition, bands, options, layerFeet);
    }

    private static PathfindingRequest BurrowRequest(ICharacter character, int speed, IReadOnlyList<PF2eVec> seeds) => new()
    {
        Origin = seeds[0], Origins = seeds, Mover = character, TileWidth = character.TileWidth,
        OriginTeamId = character.TeamId, MaxDistance = speed, MovementMode = PF2e.Data.MovementMode.Burrow,
        LayerAltitudeFeet = -BurrowRules.DepthFeet, MaxStepUpElevations = int.MaxValue,
        InitialParity = character.Combat?.DiagonalParity ?? 0,
    };
}
