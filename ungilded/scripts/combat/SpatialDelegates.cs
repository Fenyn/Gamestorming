using System;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;

namespace Ungilded.Combat;

/// <summary>
/// Configures an encounter's spatial providers. Flanking uses <see cref="FlankingRules"/> with the
/// captured combatant registry. The five <see cref="CoverHelper"/> seams get Core's
/// <see cref="GridSpatialRules"/> on a grid with terrain in it, and open stubs on a flat board.
/// </summary>
public static class SpatialDelegates
{
    /// <summary>
    /// Install the spatial delegates for <paramref name="grid"/> on <paramref name="spatial"/>.
    ///
    /// <para>A flat board keeps the open stubs. On a flat board the terrain branches of
    /// <see cref="GridSpatialRules"/> cannot fire, but its creature-cover branch can: an intervening
    /// living creature grants lesser cover. Wiring it there changes the AC of flat-board attacks and
    /// every outcome after them. <see cref="GridSpatialRules.HasSpatialFeatures"/> decides, so
    /// <see cref="BattleGrid.CreateFlat"/> boards stay unchanged and generated layouts get the full
    /// rule, creature cover included.</para>
    /// </summary>
    /// <returns>
    /// A handle that removes exactly the delegates this call installed on the captured service.
    /// Disposal does not resolve the ambient runtime. Each release checks delegate identity.
    /// </returns>
    /// <param name="registry">The encounter's combatants for flanking. Null keeps Core's own flanking test.</param>
    public static IDisposable Wire(BattleGrid grid, EncounterSpatial spatial, CombatantRegistry? registry = null)
    {
        ArgumentNullException.ThrowIfNull(grid);
        ArgumentNullException.ThrowIfNull(spatial);
        // OffGuardHelper invokes this callback as (target, attacker), the order FlankingRules takes.
        Func<ICharacter, ICharacter, bool> flanking = registry != null
            ? (target, attacker) => FlankingRules.IsFlanking(target, attacker, registry.All)
            : FlankingRules.IsFlankingAttacker;
        Func<ICharacter, ICharacter, CoverLevel> cover;
        Func<ICharacter, bool> adjacentCover;
        Func<ICharacter, ICharacter, bool> lineOfSight;
        Func<PF2e.Vector2Int, PF2e.Vector2Int, bool> lineOfEffect;
        Func<PF2e.Vector2Int, ICharacter, ICharacter, CoverLevel> tileCover;

        if (GridSpatialRules.HasSpatialFeatures(grid))
        {
            var terrain = new GridSpatialRules(grid);
            cover = terrain.GetPositionalCover;
            adjacentCover = terrain.IsAdjacentToTerrainCover;
            lineOfSight = terrain.HasLineOfSight;
            lineOfEffect = terrain.HasLineOfEffect;
            tileCover = terrain.GetTileCover;
        }
        else
        {
            // Set explicitly, not left null, so a previous terrain encounter's delegates never leak in.
            cover = (attacker, defender) => CoverLevel.None;
            adjacentCover = _ => false;
            lineOfSight = (a, b) => true;
            lineOfEffect = (a, b) => true;
            tileCover = (tile, defender, attacker) => CoverLevel.None;
        }

        spatial.IsFlankingAttacker = flanking;
        spatial.GetPositionalCover = cover;
        spatial.IsAdjacentToTerrainCover = adjacentCover;
        spatial.HasLineOfSight = lineOfSight;
        spatial.HasLineOfEffect = lineOfEffect;
        spatial.GetTileCover = tileCover;

        return new Handle(spatial, flanking, cover, adjacentCover, lineOfSight, lineOfEffect, tileCover);
    }

    /// <summary>Releases the six delegates one <see cref="Wire"/> call installed, and only those.</summary>
    private sealed class Handle : IDisposable
    {
        private readonly EncounterSpatial _spatial;
        private readonly Func<ICharacter, ICharacter, bool> _flanking;
        private readonly Func<ICharacter, ICharacter, CoverLevel> _cover;
        private readonly Func<ICharacter, bool> _adjacentCover;
        private readonly Func<ICharacter, ICharacter, bool> _lineOfSight;
        private readonly Func<PF2e.Vector2Int, PF2e.Vector2Int, bool> _lineOfEffect;
        private readonly Func<PF2e.Vector2Int, ICharacter, ICharacter, CoverLevel> _tileCover;
        private bool _disposed;

        public Handle(
            EncounterSpatial spatial,
            Func<ICharacter, ICharacter, bool> flanking,
            Func<ICharacter, ICharacter, CoverLevel> cover,
            Func<ICharacter, bool> adjacentCover,
            Func<ICharacter, ICharacter, bool> lineOfSight,
            Func<PF2e.Vector2Int, PF2e.Vector2Int, bool> lineOfEffect,
            Func<PF2e.Vector2Int, ICharacter, ICharacter, CoverLevel> tileCover)
        {
            _spatial = spatial;
            _flanking = flanking;
            _cover = cover;
            _adjacentCover = adjacentCover;
            _lineOfSight = lineOfSight;
            _lineOfEffect = lineOfEffect;
            _tileCover = tileCover;
        }

        public void Dispose()
        {
            if (_disposed) return;
            _disposed = true;

            if (ReferenceEquals(_spatial.IsFlankingAttacker, _flanking))
                _spatial.IsFlankingAttacker = null;
            if (ReferenceEquals(_spatial.GetPositionalCover, _cover))
                _spatial.GetPositionalCover = null;
            if (ReferenceEquals(_spatial.IsAdjacentToTerrainCover, _adjacentCover))
                _spatial.IsAdjacentToTerrainCover = null;
            if (ReferenceEquals(_spatial.HasLineOfSight, _lineOfSight))
                _spatial.HasLineOfSight = null;
            if (ReferenceEquals(_spatial.HasLineOfEffect, _lineOfEffect))
                _spatial.HasLineOfEffect = null;
            if (ReferenceEquals(_spatial.GetTileCover, _tileCover))
                _spatial.GetTileCover = null;
        }
    }
}
