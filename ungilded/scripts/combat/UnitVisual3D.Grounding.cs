using Ungilded.Terrain;
using Godot;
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
        if (_renderedWidth <= 0 || _renderedWidth == Character.TileWidth && _renderedSize == size) return;
        float ratio = TokenSizeScale.For(size) / TokenSizeScale.For(_renderedSize);
        _sprite.Scale *= ratio; _hpBarY *= ratio; _renderedWidth = Character.TileWidth; _renderedSize = size;
        _pick.Configure(Character.TileWidth, _hpBarY);
        _ring.SetFootprint(Character.TileWidth);
        _hpBar.RestPosition = new Vector3(0f, _hpBarY + BoardPlateLift, 0f);
        _plate.Position = new Vector3(0f, _hpBarY, 0f);
        _dying.Position = new Vector3(0f, _hpBarY + BoardPlateLift, 0f);
        ConfigureMarkers(); PlaceOnGround(Character.GridPosition, height);
    }
    /// <summary>Draw the body at a low supporting surface; the rules anchor remains on Character.
    /// Called at spawn and each completed movement segment, including authoritative reconciliation.</summary>
    public void PlaceOnGround(PF2eVec anchor, TerrainHeightMap height)
    {
        Position = GridSpace.CreatureBodyToWorld(anchor, Character.TileWidth, height);
        // The board's transform is this token's global transform with its own local one taken out.
        var board = IsInsideTree() ? GlobalTransform * Transform.AffineInverse() : Transform3D.Identity;
        _ring.SetSurface(anchor, Character.TileWidth, height, board);
    }
}
