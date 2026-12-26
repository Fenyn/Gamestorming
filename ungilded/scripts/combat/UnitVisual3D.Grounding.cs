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
        _hpBar.RestPosition = new Vector3(0f, _hpBarY + BoardPlateLift, 0f);
        _plate.Position = new Vector3(0f, _hpBarY, 0f);
        _dying.Position = new Vector3(0f, _hpBarY + BoardPlateLift, 0f);
        ConfigureMarkers();
    }
    /// <summary>How far beside its ally a creature with Swarming stands in the square they share.</summary>
    private const float SharedSquareOffset = 0.4f;

    /// <summary>Where a creature's body stands in <paramref name="tile"/>.</summary>
    public static Vector3 BodyPlace(ICharacter unit, PF2eVec tile, TerrainHeightMap height)
    {
        var place = GridSpace.CreatureBodyToWorld(tile, unit.TileWidth, height);
        if (unit.TileWidth == 1 && height.TreeFootY(tile) is { } foot) place.Y = foot;
        return JoinsAlly(unit, tile) ? place + new Vector3(SharedSquareOffset, 0f, 0f) : place;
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
        _ring.SetSurface(anchor, Character.TileWidth, height, board);
    }
}
