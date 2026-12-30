using Ungilded.Terrain;
using Godot;
using PF2e.Core;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    private int _renderedWidth;
    private PF2e.Data.CreatureSize _renderedSize;

    private PF2e.Data.CreatureSize CurrentSize => Character.StatProvider?.Size ?? PF2e.Data.CreatureSize.Medium;

    /// <summary>Follow a size change (a polymorph form, Enlarge): the body scales by
    /// <see cref="TokenSizeScale"/>, and the ring, pick column and markers by the footprint.</summary>
    public void RefreshSize(TerrainHeightMap height)
    {
        var size = CurrentSize;
        if (_renderedWidth <= 0 || _renderedWidth == Character.TileWidth && _renderedSize == size || ShapeAhead) return;
        float ratio = TokenSizeScale.For(size) / TokenSizeScale.For(_renderedSize);
        _sprite.Scale *= ratio; _hpBarY *= ratio; _renderedWidth = Character.TileWidth; _renderedSize = size;
        _ring.SetFootprint(Character.TileWidth);
        PlaceOverBody(); PlaceOnGround(Character.GridPosition, height);
    }

    /// <summary>Put the pick column, the bar, the name and the markers at the body's present height.</summary>
    private void PlaceOverBody()
    {
        _pick.Configure(Character.TileWidth, _hpBarY);
        PlacePlates();
        ConfigureMarkers();
    }
    /// <summary>How far beside its ally a creature with Swarming stands in the square they share.</summary>
    private const float SharedSquareOffset = 0.4f;

    /// <summary>Where a creature's body stands in <paramref name="tile"/>.</summary>
    public static Vector3 BodyPlace(ICharacter unit, PF2eVec tile, TerrainHeightMap height)
    {
        if (BodySquares(unit, tile) is { } squares) return GridSpace.SquaresToWorld(squares, height);
        var place = GridSpace.CreatureBodyToWorld(tile, unit.TileWidth, height);
        if (unit.TileWidth == 1 && height.TreeFootY(tile) is { } foot) place.Y = foot;
        return JoinsAlly(unit, tile) ? place + new Vector3(SharedSquareOffset, 0f, 0f) : place;
    }

    /// <summary>The open squares of a gap or a narrow path it stands in, or null when it has its whole space.</summary>
    private static System.Collections.Generic.List<PF2eVec>? BodySquares(ICharacter unit, PF2eVec tile)
        => unit.TileWidth > 1 && unit.AltitudeFeet == 0 && CharacterEncounter.GridOf(unit) is { } grid
            ? PF2e.Grid.NarrowPlaces.BodySquares(grid, tile, unit.TileWidth) : null;

    /// <summary>The space in a gap or on a narrow path that the body stands in or walks through, or null.</summary>
    public PF2eVec? NarrowAt { get; private set; }

    /// <inheritdoc cref="BillboardSpriteAnimator.Nearer"/>
    public float Nearer
    {
        get => _sprite.Nearer;
        set => _sprite.Nearer = value;
    }

    /// <summary>Before a step to <paramref name="anchor"/>. A step out of a narrow place keeps the place until it ends.</summary>
    public void ReadyFor(PF2eVec anchor)
    {
        if (BodySquares(Character, anchor) != null) NarrowAt = anchor;
    }

    private static bool JoinsAlly(ICharacter unit, PF2eVec tile)
    {
        if (unit.Features?.HasFeature<SwarmingFeature>() != true || CharacterEncounter.GridOf(unit) is not { } grid) return false;
        foreach (var other in grid.OccupantsAt(tile, unit.AltitudeFeet))
            if (other != unit && other.TeamId == unit.TeamId && other.Features?.HasFeature<SwarmingFeature>() == true) return true;
        return false;
    }

    /// <summary>Draw the body at a low supporting surface; the rules anchor remains on Character.
    /// Called at spawn and each completed movement segment, including authoritative reconciliation.</summary>
    public void PlaceOnGround(PF2eVec anchor, TerrainHeightMap height)
    {
        Position = BodyPlace(Character, anchor, height);
        // The board's transform is this token's global transform with its own local one taken out.
        var board = IsInsideTree() ? GlobalTransform * Transform.AffineInverse() : Transform3D.Identity;
        var squares = BodySquares(Character, anchor);
        NarrowAt = squares != null ? anchor : null;
        _ring.SetSurface(anchor, Character.TileWidth, height, board, squares);
    }
}
