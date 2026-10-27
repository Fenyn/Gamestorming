using System.Collections.Generic;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Reuses reachability within one synchronous target scan. Discard after that scan;
/// the next query and execution recompute from current movement, terrain and occupancy.
/// </summary>
internal sealed class ChargeReachabilityQuery
{
    private readonly BattleGrid _grid;
    private readonly ICharacter _actor;
    private readonly int _reach;
    private readonly int _span;
    private readonly EncounterSpatial? _spatial;
    private Dictionary<PF2eVec, PathEntry>? _map;

    internal int MapBuildCount { get; private set; }

    /// <param name="spatial">The encounter's spatial providers; null reads the caller's.</param>
    internal ChargeReachabilityQuery(BattleGrid grid, ICharacter actor, EncounterSpatial? spatial = null)
    {
        _grid = grid;
        _actor = actor;
        _spatial = spatial;
        var weapon = WeaponAttackCalculator.ResolveWeapon(actor);
        _reach = weapon.IsMelee ? weapon.GetRangeInTiles() : 1;
        _span = MovementActions.SpeedInTiles(actor) * 2;
    }

    internal PF2eVec? FindDestination(ICharacter target)
    {
        if (Reaches(_actor.GridPosition, target)) return _actor.GridPosition;
        if (_span <= 0) return null;
        if (_map == null)
        {
            _map = Pathfinder.FindReachableTiles(_grid, MovementActions.BuildRequest(_actor, _span));
            MapBuildCount++;
        }

        PF2eVec? best = null;
        int bestCost = int.MaxValue;
        foreach (var (tile, entry) in _map)
        {
            if (entry.Cost <= 0 || !_grid.CanCreatureFit(tile, _actor.TileWidth, ignore: _actor)) continue;
            if (!Reaches(tile, target) || entry.Cost >= bestCost) continue;
            bestCost = entry.Cost;
            best = tile;
        }
        return best;
    }

    private bool Reaches(PF2eVec tile, ICharacter target)
    {
        var elevation = (_spatial ?? EncounterRuntime.Of(_actor)?.Spatial)?.GetTileElevation;
        int gap = elevation == null ? 0
            : System.Math.Abs(elevation(tile) - elevation(target.GridPosition)) / TileCornerHeights.UnitsPerElevation;
        return ReachRules.IsWithinReach(tile, _actor.TileWidth, target.GridPosition, target.TileWidth, _reach, gap);
    }
}
