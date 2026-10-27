using Ungilded.Terrain;

namespace Ungilded.Combat;

public partial class CombatScene
{
    private SpellZoneMesh3D? _spellZones;

    /// <summary>The spell zone footprints of <paramref name="session"/> draw on the same board surface
    /// as the bands and the grid overlay.</summary>
    private void ShowSpellZones(CombatSession session, TerrainHeightMap heights)
    {
        _spellZones ??= GetNode<SpellZoneMesh3D>("%SpellZones");
        _spellZones.SetHeightMap(heights);
        _spellZones.Bridge = session.SpellZones;
    }
}
