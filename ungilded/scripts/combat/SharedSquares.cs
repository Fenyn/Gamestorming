using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Grid;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Which creature a square means when a swarm shares it with another, or a rider sits on a mount. The creature whose sprite the pointer is on wins, or
/// the one the switch key chose; an action that can only target one of them takes that one. A square with one creature
/// answers as the grid does.
/// </summary>
public sealed class SharedSquares
{
    private readonly BattleGrid _grid;
    private PF2eVec? _tile;
    private ICharacter? _chosen;

    public SharedSquares(BattleGrid grid) => _grid = grid;

    /// <summary>The pointer is on <paramref name="tile"/>, over the sprite of <paramref name="creature"/> or over the ground (null).</summary>
    public void Point(PF2eVec? tile, ICharacter? creature)
    {
        if (!Equals(tile, _tile)) _chosen = null;
        _tile = tile;
        if (creature != null) _chosen = creature;
    }

    /// <summary>The living creatures on the ground of a square that more than one shares; empty for any other square.</summary>
    public IReadOnlyList<ICharacter> On(PF2eVec tile)
    {
        var living = _grid.OccupantsAt(tile).SelectMany(WithRider).Where(c => c.Health?.IsDead != true).ToList();
        return living.Count > 1 ? living : Array.Empty<ICharacter>();
    }

    /// <summary>A rider is off the grid and stands wherever its mount does.</summary>
    private static IEnumerable<ICharacter> WithRider(ICharacter c)
        => PF2e.Mounted.MountedRules.RiderOf(c) is { } rider ? new[] { rider, c } : new[] { c };

    /// <summary>The creature a square means. <paramref name="wanted"/> is what the chosen action can target; null for any creature.</summary>
    public ICharacter? At(PF2eVec tile, Func<ICharacter, bool>? wanted = null)
    {
        var here = On(tile);
        if (here.Count == 0) return _grid.GetGroundOccupant(tile);
        var able = wanted == null ? here : here.Where(wanted).ToList();
        if (able.Count == 0) able = here;
        return _chosen != null && able.Contains(_chosen) ? _chosen : able[0];
    }

    /// <summary>Chooses the next creature of the square under the pointer. False when there is no other one to choose.</summary>
    public bool Switch(Func<ICharacter, bool>? wanted = null)
    {
        if (_tile is not { } tile) return false;
        var able = On(tile).Where(c => wanted == null || wanted(c)).ToList();
        if (able.Count < 2) return false;
        _chosen = able[(able.IndexOf(At(tile, wanted)!) + 1) % able.Count];
        return true;
    }
}
