using PF2e.Core;
using Ungilded.Terrain;

namespace Ungilded.Combat;

public partial class CombatScene
{
    private GroundItems3D? _groundItems;

    /// <summary>Items released on the board show on their squares for the encounter's length.</summary>
    private void WatchGroundItems(EncounterRuntime? runtime, TerrainHeightMap? heights)
    {
        _groundItems ??= GetNode<GroundItems3D>("%GroundItems");
        _groundItems.Watch(runtime, heights);
    }

    /// <summary>How many items lie on the board. Dev spikes read it.</summary>
    public int GroundItemCount => _groundItems?.ItemCount ?? 0;
}
