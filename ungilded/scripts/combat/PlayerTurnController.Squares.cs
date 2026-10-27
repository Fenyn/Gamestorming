using System;
using System.Collections.Generic;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>SquaresAim spells (Grease): the player picks contiguous squares one at a time, then confirms.</summary>
public sealed partial class PlayerTurnController
{
    private readonly List<PF2eVec> _chosenSquares = new();
    private int _squareCount;

    /// <summary>Squares chosen and squares the cast takes, while a SquaresAim spell aims (0, 0 when the pick ends).</summary>
    public event Action<int, int>? SquaresChanged;

    /// <summary>The squares chosen so far, in the order they were picked.</summary>
    public IReadOnlyList<PF2eVec> ChosenSquares => _chosenSquares;

    private void BeginSquares(TargetingPlan plan)
    {
        _spellTiles = plan.Tiles;
        _squareCount = plan.SquareCount;
        _chosenSquares.Clear();
        SetMode(PlayerTurnMode.SelectingAreaSquares);
        HighlightsChanged?.Invoke(_spellTiles, HighlightKind.AreaOrigin);
        SquaresChanged?.Invoke(0, _squareCount);
    }

    /// <summary>Preview the chosen squares plus the hovered one when it could join them.</summary>
    private void HoverSquares(PF2eVec? pos)
    {
        var shown = new List<PF2eVec>(_chosenSquares);
        if (pos is { } tile && _spellTiles.Contains(tile) && ContiguousSquares.CanAdd(_chosenSquares, tile, _squareCount))
            shown.Add(tile);
        AreaPreviewChanged?.Invoke(shown);
        AttackPreviewChanged?.Invoke(_exec.GetSpellSquaresPreview(_current!, _pendingSpellId, _pendingVariant, shown));
    }

    /// <summary>A chosen square leaves when the rest stay joined; a lit square joins when it touches the set.</summary>
    private void ClickSquare(PF2eVec pos)
    {
        if (_chosenSquares.Contains(pos))
        {
            if (!ContiguousSquares.CanRemove(_chosenSquares, pos)) return;
            _chosenSquares.Remove(pos);
        }
        else if (_spellTiles.Contains(pos) && ContiguousSquares.CanAdd(_chosenSquares, pos, _squareCount))
            _chosenSquares.Add(pos);
        else return;
        SquaresChanged?.Invoke(_chosenSquares.Count, _squareCount);
        HoverSquares(pos);
    }

    private void ConfirmSquares()
    {
        if (_chosenSquares.Count != _squareCount) return;
        var squares = _chosenSquares.ToArray();
        var actor = _current!;
        string id = _pendingSpellId;
        int variant = _pendingVariant;
        int? rank = _pendingSlotRank;
        RunAction(() => _exec.ExecuteCastSquares(actor, id, variant, squares, rank));
    }

    private void ClearSquares()
    {
        _chosenSquares.Clear();
        _squareCount = 0;
        SquaresChanged?.Invoke(0, 0);
    }
}
