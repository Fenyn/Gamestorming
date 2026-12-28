using System.Collections.Generic;
using System.Runtime.CompilerServices;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The movement half of the player action surface: Stride, Step and Crawl, plus the pathfinding queries
/// the UI highlights them with. Owns the tile/speed helpers (<see cref="ReachableTiles"/>,
/// <see cref="BuildRequest"/>, <see cref="SpeedInTiles"/>) that the skill executor reuses for
/// Shielded Stride and Sudden Charge.
/// </summary>
internal sealed class MovementActions
{
    internal const int FeetPerTile = 5;

    private readonly BattleGrid _grid;
    private readonly BattleEventEmitter _events;
    private readonly StepAction _step = new();
    private readonly StrideAction _stride;
    private readonly CrawlAction _crawl = new();

    /// <param name="stride">The Stride this surface spends, when it needs extra traits.</param>
    internal MovementActions(BattleGrid grid, BattleEventEmitter events, StrideAction? stride = null)
    {
        _grid = grid;
        _events = events;
        _stride = stride ?? new StrideAction();
        if (stride == null && events.Runtime is { } runtime) Surfaces.AddOrUpdate(runtime, this);
    }

    private static readonly ConditionalWeakTable<EncounterRuntime, MovementActions> Surfaces = new();

    /// <summary>The movement surface of the encounter, for an action that moves another creature.</summary>
    internal static MovementActions? Of(EncounterRuntime runtime) => Surfaces.TryGetValue(runtime, out var surface) ? surface : null;

    // ---------------------------------------------------------------- Queries

    /// <summary>Tiles reachable with a single Stride (unoccupied, creature fits).</summary>
    internal HashSet<PF2eVec> GetReachableTiles(ICharacter character)
        => ReachableTiles(character, SpeedInTiles(character));

    /// <summary>Adjacent tiles a Step can legally land on (unoccupied, fits).</summary>
    internal HashSet<PF2eVec> GetStepTiles(ICharacter character)
    {
        var result = new HashSet<PF2eVec>();
        foreach (var neighbor in _grid.GetNeighbors(character.GridPosition))
        {
            if (_step.CanPerformAt(character, neighbor, _grid))
                result.Add(neighbor);
        }
        if (result.Count > 0 && Ungilded.Rules.MonkStances.StepFeet(character) is > FeetPerTile and var feet)
            for (int x = -2; x <= 2; x++)
                for (int y = -2; y <= 2; y++)
                    if (LongStepRules.FindPath(character, new(character.GridPosition.x + x, character.GridPosition.y + y), feet, _grid) is { } path) result.Add(path[^1]);
        return result;
    }

    /// <summary>
    /// Core destination validation against this session's grid. Safe to install as the optional
    /// Step callback because this query does not invoke the callback again.
    /// </summary>
    internal string? StepBlockedReason(ICharacter actor, PF2eVec dest)
        => StepAction.GetDestinationBlockReason(actor, dest, _grid);

    internal List<PF2eVec>? GetPathTo(ICharacter character, PF2eVec dest)
    {
        int speed = SpeedInTiles(character);
        if (speed <= 0) return null;
        return Pathfinder.FindPath(_grid, character.GridPosition, dest, BuildRequest(character, speed));
    }

    // ---------------------------------------------------------------- Commands

    /// <summary>
    /// Stride to <paramref name="dest"/> (1 action). Mirrors AITurnExecutor.ExecuteMove EXACTLY,
    /// including the per-tile-exit movement-reaction publish (Reactive Strike). Set
    /// <paramref name="triggersReactions"/> false for reaction-free strides (Shielded Stride).
    /// </summary>
    internal async Task<ActionExecutionResult> ExecuteStride(ICharacter character, PF2eVec dest, bool triggersReactions = true)
    {
        if (MoveLegality.StrideBlockedReason(character) != null) return ActionExecutionResult.Rejected;
        if (!_stride.CanPerform(character)) return ActionExecutionResult.Rejected;
        return await Walk(character, dest, SpeedInTiles(character), "strides", triggersReactions, action: _stride);
    }

    internal Task<ActionExecutionResult> ExecuteReadiedStride(ICharacter actor, PF2eVec destination, StrideAction action)
        => MoveLegality.StrideBlockedReason(actor) != null || !action.CanPerform(actor)
            ? Task.FromResult(ActionExecutionResult.Rejected)
            : Walk(actor, destination, SpeedInTiles(actor), "strides", triggersReactions: true, action: action);

    /// <summary>Crawl to an adjacent tile (1 action, stays prone, provokes like any move action).</summary>
    internal async Task<ActionExecutionResult> ExecuteCrawl(ICharacter character, PF2eVec dest)
    {
        if (!_crawl.CanPerform(character)) return ActionExecutionResult.Rejected;
        return await Walk(character, dest, 1, "crawls", triggersReactions: true, action: _crawl);
    }

    /// <summary>
    /// Why the move bands are limited, in the hint line's words, or null when the actor may Stride.
    /// Reads the engine's condition gates, so it agrees with <see cref="ExecuteStride"/>.
    /// </summary>
    internal string? MoveRestriction(ICharacter character)
    {
        if (MoveLegality.StrideBlockedReason(character) == null) return null;
        if (PF2e.Mounted.MountedRules.IsRiding(character)) return "Mounted: Command an Animal to move";
        if (MoveLegality.IsImmobile(character))
            return character.Conditions?.HasCondition(Condition.Immobilized) == true
                ? "Immobilized: cannot move" : "Cannot move";
        return CanCrawl(character) ? "Prone: Crawl 5 ft or Stand" : "Prone: Stand to move";
    }

    /// <summary>True when the actor may Crawl now: prone, Speed 10 ft or more, not immobilized.</summary>
    internal bool CanCrawl(ICharacter character) => _crawl.CanPerform(character);

    /// <summary>The double Stride of Sudden Charge: up to 2x Speed along one path, provoking like a
    /// Stride. It spends no action; the charge action pays for itself. Reports rejection when no path exists.</summary>
    internal Task<ActionExecutionResult> ExecuteCharge(ICharacter character, PF2eVec dest)
        => Walk(character, dest, SpeedInTiles(character) * 2, "charges", triggersReactions: true, spendAction: false);

    private async Task<ActionExecutionResult> Walk(ICharacter character, PF2eVec dest, int speed, string verb, bool triggersReactions,
        bool spendAction = true, BaseAction? action = null)
    {
        using var featGuard=Ungilded.Rules.FeatEncounter.MovementGuard(character);
        if (speed <= 0) return ActionExecutionResult.Rejected;

        var request = BuildRequest(character, speed);
        request.IsStride = action is not CrawlAction;
        var path = Pathfinder.FindPath(_grid, character.GridPosition, dest, request);
        if (path == null || path.Count < 2) return ActionExecutionResult.Rejected;

        if (spendAction)
        {
            var commitment = (action ?? _stride).CommitCost(character);
            if (commitment != ActionCommitResult.Committed)
                return commitment == ActionCommitResult.Disrupted ? ActionExecutionResult.Disrupted : ActionExecutionResult.Rejected;
        }
        var result = await MovementExecutor.WalkAsync(_grid, character, path, _events.Emit,
            $"{character.Name} {verb} {(path.Count - 1) * FeetPerTile} ft", triggersReactions, true, null, null,
            PF2e.Data.MovementMode.Land, action is not CrawlAction);
        if (action is StrideAction && result == ActionExecutionResult.Completed && character.GridPosition == path[^1])
            await StrideEnd.CheckAsync(character, path[^2], _events);
        return result;
    }

    /// <summary>Step to an adjacent tile (1 action, no reactions).</summary>
    internal Task<ActionExecutionResult> ExecuteStep(ICharacter character, PF2eVec dest) => ExecuteStep(character, dest, _step);

    /// <summary>The Step of another action, such as one an ally grants.</summary>
    internal async Task<ActionExecutionResult> ExecuteStep(ICharacter character, PF2eVec dest, StepAction step)
    {
        var from = character.GridPosition;
        var legs = LongStepRules.FindPath(character, dest, Ungilded.Rules.MonkStances.StepFeet(character), _grid);
        step.Destination = legs?[0] ?? dest;
        var result = step.ExecuteWithResult(character, grid: _grid);
        if (result == ActionExecutionResult.Completed && legs is { Length: > 1 }) step.ExecuteSubordinate(character, legs[1], _grid);
        if (result != ActionExecutionResult.Completed)
            return result;

        await _events.EmitPositionSync(character, from, $"{character.Name} Steps");
        return ActionExecutionResult.Completed;
    }

    // ---------------------------------------------------------------- Helpers

    /// <summary>
    /// Tiles reachable within <paramref name="maxDistance"/> where the creature can legally stand
    /// (excludes the origin and unreachable/zero-cost entries; requires an action remaining).
    /// SkillActions.FindChargeTile keeps its own map walk — it needs the per-tile costs to pick the
    /// cheapest in-reach tile and deliberately considers the origin ("already in reach: stay put").
    /// </summary>
    internal HashSet<PF2eVec> ReachableTiles(ICharacter character, int maxDistance)
    {
        var result = new HashSet<PF2eVec>();
        if (maxDistance <= 0 || character.Actions == null || character.Actions.TotalActionsRemaining <= 0)
            return result;

        var map = Pathfinder.FindReachableTiles(_grid, BuildRequest(character, maxDistance));
        foreach (var kvp in map)
        {
            var tile = kvp.Key;
            if (tile == character.GridPosition || kvp.Value.Cost <= 0) continue;
            if (!_grid.CanCreatureFit(tile, character.TileWidth, ignore: character)) continue;
            result.Add(tile);
        }
        return result;
    }

    /// <summary>
    /// The mover's own request, as AITurnExecutor builds it. House rule (C-06): a mover two or more
    /// tiles wide may squeeze through a gap one size narrower at half Speed and is Squeezed inside it.
    /// </summary>
    internal static PathfindingRequest BuildRequest(ICharacter character, int maxDistance) => new()
    {
        Origin = character.GridPosition,
        MaxDistance = maxDistance,
        TileWidth = character.TileWidth,
        MaxStepUpElevations = 1,
        OriginTeamId = character.TeamId,
        Mover = character,
        IsStride = character.Conditions?.HasCondition(Condition.Prone) != true,
        CanSqueeze = character.TileWidth > 1,
    };

    /// <summary>Speed after armour, status penalties, Squeezed and bonuses, in whole tiles.</summary>
    internal static int SpeedInTiles(ICharacter character)
    {
        if (character.StatProvider == null && character.CreatureStats == null) return DefaultSpeedFeet / FeetPerTile;
        return StatsCalculator.GetEffectiveSpeed(character) / FeetPerTile;
    }

    /// <summary>Speed of a combatant with no stat source (bare test doubles).</summary>
    private const int DefaultSpeedFeet = 25;
}
