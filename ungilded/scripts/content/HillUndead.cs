using System.Linq;
using PF2e.Core;
using PF2e.Data;

namespace Ungilded.Content;

/// <summary>
/// House rule for the Prologue's fight on Swing hill: its undead resist weapons and are immune to critical hits, so blades do
/// little to them. Everywhere else the same creatures stay as printed.
/// </summary>
public static class HillUndead
{
    /// <summary>Taken off the physical damage of each hit. A hit never drops below 0 damage.</summary>
    public const int PhysicalResistance = 10;

    /// <summary>A fresh combatant for a bestiary id, with the resistance and the immunity to critical hits, and without the printed weakness to slashing.</summary>
    public static PF2eCharacter Create(string creatureId, int teamId = 2)
    {
        var def = PrologueBestiary.Find(creatureId)
            ?? throw new System.Collections.Generic.KeyNotFoundException($"[HillUndead] Unknown creature id '{creatureId}'.");
        def.Weaknesses = (def.Weaknesses ?? System.Array.Empty<DamageAffinity>()).Where(w => w.Type != DamageType.Slashing).ToArray();
        def.Resistances = (def.Resistances ?? System.Array.Empty<DamageAffinity>())
            .Append(new DamageAffinity { Type = DamageType.Physical, Value = PhysicalResistance }).ToArray();
        def.KindImmunities = (def.KindImmunities ?? System.Array.Empty<string>()).Append(DamageKinds.CriticalHits).Distinct().ToArray();
        return CreatureFactory.Create(def, teamId);
    }
}
