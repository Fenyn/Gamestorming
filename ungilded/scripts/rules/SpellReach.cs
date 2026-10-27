using PF2e.Core;
using PF2e.Spellcasting;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>Authored class-spell identities and their Core range queries.</summary>
internal static class SpellReach
{
    internal static int ClassRange(ICharacter c, ClassActionSpec spec)
        => spec.Id is "lay-on-hands" or "clinging-ice" or "life-boost" or "amped-daze"
            ? ReachSpellRules.GetAdjustedRangeFeet(c, spec.Range * PF2eRules.FeetPerTile,
                spec.Id == "lay-on-hands" ? SpellRangeKind.Touch : SpellRangeKind.Distance) / PF2eRules.FeetPerTile
            : spec.Range;
}
