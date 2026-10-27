using System;
using System.Collections.Generic;
using PF2e.Core;
using PF2e.Data;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Fills one encounter's Core <see cref="EncounterLighting"/> from the lights on the board: the
/// look's ambient level, the lights its dressing placed (wall torches) and the lights units carry
/// (the Friend's lantern). Core works out every tile's light level and every concealed or hidden
/// state from these; the host only hands them over.
/// </summary>
public static class CombatLightSources
{
    /// <summary>The setup's level wins, then the look's, then darkness.</summary>
    public static LightLevel Ambient(LightLevel? setup, LightLevel? look) => setup ?? look ?? LightLevel.Darkness;

    /// <summary>Replace the encounter's lights and install its tile light provider. The lighting
    /// belongs to <paramref name="runtime"/> and ends with it.</summary>
    public static EncounterLighting Install(EncounterRuntime runtime, LightLevel ambient,
        IEnumerable<(PF2eVec Tile, LightSource Source)> placed, IEnumerable<(ICharacter Carrier, LightSource Source)> carried)
    {
        ArgumentNullException.ThrowIfNull(runtime);
        var lighting = EncounterLighting.For(runtime);
        lighting.Clear();
        lighting.Ambient = ambient;
        foreach (var (tile, source) in placed)
        {
            source.Tile = tile;
            lighting.Add(source);
        }
        foreach (var (carrier, source) in carried)
        {
            source.Carrier = carrier;
            lighting.Add(source);
        }
        lighting.Install();
        return lighting;
    }
}
