using Ungilded.Terrain;

namespace Ungilded.Combat;

public partial class CombatScene
{
    private SpellZoneMesh3D? _spellZones;

    /// <summary>The spell zone footprints of <paramref name="session"/> draw on the same board surface
    /// as the bands and the grid overlay.</summary>
    private void ShowSpellZones(CombatSession session, TerrainHeightMap heights)
    {
        if (_spellZones == null)
        {
            _spellZones = GetNode<SpellZoneMesh3D>("%SpellZones");
            var auras = GetNode<AuraFieldView>("%AuraFields");
            _spellZones.DrawnElsewhere = zone => auras.Shows(zone) || IsHazardDrawn(zone);
            _spellZones.EdgeOnly = zone => _session?.Hazards?.HazardOf(zone) != null;
        }
        _spellZones.SetHeightMap(heights);
        _spellZones.Bridge = session.SpellZones;
    }
}
