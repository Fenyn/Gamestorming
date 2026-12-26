using PF2e.Hazards;
using PF2e.Spellcasting.Zones;
using Ungilded.Hazards;
using Ungilded.Terrain;

namespace Ungilded.Combat;

public partial class CombatScene
{
    /// <summary>Stand the room's hazards on the board.</summary>
    private void ShowHazards(CombatSetup setup, TerrainHeightMap heights)
    {
        var view = GetNode<HazardBoardView>("%RoomHazards");
        view.Lay(setup.Hazards, heights);
        _presenter.Hazards = view;
    }

    /// <summary>The board does not mark a hazard nobody has seen, and rubble has stones of its own.</summary>
    private bool IsHazardDrawn(SpellZone zone)
        => zone.Definition.Key == EncounterHazards.RubbleKey || _session?.Hazards?.HazardOf(zone) is { Seen: false };
}
