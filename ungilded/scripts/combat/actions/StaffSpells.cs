using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Classes;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>
/// Staff Nexus spells in the Spells menu. A staff copy shares its spell id with the prepared spell, so its menu id
/// carries a suffix that resolves back to the staff copy.
/// </summary>
internal static class StaffSpells
{
    private const string Suffix = "@staff";

    internal static bool IsStaffId(string spellId) => spellId.EndsWith(Suffix);

    internal static string MenuId(SpellAction spell) => spell.SpellId + Suffix;

    internal static MakeshiftStaff? Staff(ICharacter caster) => StaffNexusFeature.Get(caster)?.Staff(caster);

    internal static IEnumerable<SpellCastAction> Of(ICharacter caster) => Staff(caster)?.Spells ?? Enumerable.Empty<SpellCastAction>();

    internal static SpellCastAction? Find(ICharacter caster, string menuId)
        => Of(caster).FirstOrDefault(s => MenuId(s) == menuId);

    /// <summary>Why a staff spell cannot be cast now, or empty.</summary>
    internal static string Reason(ICharacter caster, SpellAction spell)
    {
        var staff = Staff(caster);
        if (staff == null) return "";
        if (!staff.IsHeld()) return "Hold the staff";
        return spell.Spell.IsCantrip || staff.Charges >= 1 ? "" : "No staff charges";
    }
}
