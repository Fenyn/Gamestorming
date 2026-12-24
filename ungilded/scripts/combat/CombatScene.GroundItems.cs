using Godot;
using PF2e.Core;
using Ungilded.Terrain;

namespace Ungilded.Combat;

public partial class CombatScene
{
    private GroundItems3D? _groundItems;

    /// <summary>Items released on the board show on their squares for the encounter's length, in
    /// front of a living creature that stands on the same square.</summary>
    private void WatchGroundItems(EncounterRuntime? runtime, TerrainHeightMap? heights)
    {
        _groundItems ??= GetNode<GroundItems3D>("%GroundItems");
        _groundItems.Occupied = StandsOn;
        _groundItems.InPicture = LiesWithGear;
        _groundItems.Watch(runtime, heights);
    }

    /// <summary>True while <paramref name="owner"/> lies on <paramref name="square"/> in its downed picture,
    /// which has the weapon on the floor.</summary>
    private bool LiesWithGear(PF2e.Core.ICharacter owner, PF2e.Vector2Int square)
        => owner.GridPosition == square && _presenter != null && _presenter.TryGetUnit(owner.UniqueId, out var token)
            && token.Lying != LyingPose.None;

    /// <summary>True when a living combatant of the running fight covers <paramref name="square"/>.</summary>
    private bool StandsOn(PF2e.Vector2Int square)
    {
        if (_session == null) return false;
        foreach (var unit in System.Linq.Enumerable.Concat(_session.Team1, _session.Team2))
        {
            if (unit.Health?.IsDead == true) continue;
            var at = unit.GridPosition;
            if (square.x >= at.x && square.x < at.x + unit.TileWidth && square.y >= at.y && square.y < at.y + unit.TileWidth)
                return true;
        }
        return false;
    }

    /// <summary>How many items lie on the board. Dev spikes read it.</summary>
    public int GroundItemCount => _groundItems?.ItemCount ?? 0;

    /// <summary>Dev use: how many item icons are on screen.</summary>
    public int GroundIconCount => _groundItems?.IconCount ?? 0;

    /// <summary>Dev use: each drawn item's offset from its square's centre.</summary>
    public System.Collections.Generic.IReadOnlyList<Vector3> GroundItemOffsets
        => _groundItems?.Offsets ?? (System.Collections.Generic.IReadOnlyList<Vector3>)System.Array.Empty<Vector3>();

    /// <summary>Dev use: the world size of one pixel of a ground item's icon.</summary>
    public float GroundItemPixelSize => _groundItems?.PixelSize ?? 0;

    /// <summary>Dev use: the squares the drawn items lie on.</summary>
    public System.Collections.Generic.IEnumerable<PF2e.Vector2Int> GroundItemSquares
        => System.Linq.Enumerable.Select(_groundItems?.Drawn ?? System.Array.Empty<(object, PF2e.Vector2Int)>(), d => d.Square);
}
