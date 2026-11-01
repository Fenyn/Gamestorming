using System;
using System.Collections.Generic;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Burst aiming. A burst starts at a grid intersection, so its aim point is a corner: corner (x, y) is the minimum
/// corner of square (x, y). The board reports the intersection nearest the pointer; a hover or click on a square
/// aims at that corner when it touches the square and is legal, else at the square's first legal corner.
/// </summary>
public sealed partial class PlayerTurnController
{
    /// <summary>The grid intersection nearest the pointer, or null off the board.</summary>
    private PF2eVec? _hoverCorner;

    /// <summary>True while the pending area is a burst, aimed at a grid intersection.</summary>
    private bool _cornerAim;

    /// <summary>The corner the aimed burst starts at; null when no burst aims or the pointer has no legal corner.</summary>
    public event Action<PF2eVec?>? AimCornerChanged;

    /// <summary>The pointer's ground point, in grid units, or null off the board.</summary>
    private PF2e.Vector2? _hoverPoint;

    /// <summary>True while the pending area is a cone or line, aimed at the pointer's exact point.</summary>
    private bool _pointAim;

    /// <summary>The pointer's ground point moved. A cone or line follows it within the hovered square.</summary>
    public void PointHovered(PF2e.Vector2? point) => _exec.Run(() =>
    {
        _hoverPoint = point;
        if (_pointAim) Hover(_hoverTile);
    });

    /// <summary>The exact point a cone or line aims at when <paramref name="tile"/> is hovered or clicked: the pointer's
    /// ground point when it lies in that square, else null (the square's centre).</summary>
    private PF2e.Vector2? PointFor(PF2eVec tile)
        => _pointAim && _hoverPoint is { } p && AreaTemplates.SquareOf(p).Equals(tile) ? p : null;

    /// <summary>The intersection nearest the pointer changed. Null means the pointer left the board.</summary>
    public void CornerHovered(PF2eVec? corner) => _exec.Run(() =>
    {
        if (Equals(_hoverCorner, corner)) return;
        _hoverCorner = corner;
        if (_cornerAim) Hover(_hoverTile);
    });

    /// <summary>The aim point a hover or click on <paramref name="tile"/> picks from <paramref name="legal"/>: the tile
    /// itself, or for a burst the legal corner of the tile nearest the pointer. Null when there is none.</summary>
    private PF2eVec? AimFor(PF2eVec tile, HashSet<PF2eVec> legal)
    {
        if (!_cornerAim) return legal.Contains(tile) ? tile : null;
        if (_hoverCorner is { } pointer && Touches(tile, pointer) && legal.Contains(pointer)) return pointer;
        foreach (var corner in TileCorners(tile))
            if (legal.Contains(corner)) return corner;
        return null;
    }

    /// <summary>The squares to highlight for a set of legal aim points: the points themselves, or for a burst every
    /// square that touches a legal corner.</summary>
    private IReadOnlyCollection<PF2eVec> AimHighlight(HashSet<PF2eVec> legal)
    {
        if (!_cornerAim) return legal;
        var squares = new HashSet<PF2eVec>();
        foreach (var corner in legal) squares.UnionWith(AreaTemplates.CornerSquares(corner));
        return squares;
    }

    private static bool Touches(PF2eVec tile, PF2eVec corner)
        => corner.x >= tile.x && corner.x <= tile.x + 1 && corner.y >= tile.y && corner.y <= tile.y + 1;

    private static IEnumerable<PF2eVec> TileCorners(PF2eVec tile)
    {
        yield return tile;
        yield return new PF2eVec(tile.x + 1, tile.y);
        yield return new PF2eVec(tile.x, tile.y + 1);
        yield return new PF2eVec(tile.x + 1, tile.y + 1);
    }

    private void ShowAimCorner(PF2eVec? corner)
    {
        if (_cornerAim) AimCornerChanged?.Invoke(corner);
    }

    private void ClearCornerAim()
    {
        bool shown = _cornerAim;
        _cornerAim = false;
        _pointAim = false;
        if (shown) AimCornerChanged?.Invoke(null);
    }
}
