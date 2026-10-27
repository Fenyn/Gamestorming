using System.Collections.Generic;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

public sealed partial class CombatSession
{
    /// <summary>This encounter's lights, or null before <see cref="Setup"/>.</summary>
    public EncounterLighting? Lighting => _runtime == null ? null : EncounterLighting.For(_runtime);

    /// <summary>Hand the board's lights to Core (see <see cref="CombatLightSources"/>).</summary>
    public EncounterLighting? InstallLighting(LightLevel ambient,
        IEnumerable<(PF2eVec Tile, LightSource Source)> placed, IEnumerable<(ICharacter Carrier, LightSource Source)> carried)
        => _runtime == null ? null : CombatLightSources.Install(_runtime, ambient, placed, carried);

    /// <summary>The light level at <paramref name="tile"/>, bright light before setup.</summary>
    public LightLevel LightAt(PF2eVec tile) => Lighting?.LevelAt(tile) ?? LightLevel.BrightLight;
}
