using PF2e.Actions;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Data;

/// <summary>The Cantrip Expansion picks that are not hero presets. Numbers and riders come from the Core catalog.</summary>
internal static class UtilityCantrips
{
    internal static SpellCastAction Get(string id)
    {
        var spell = SpellCatalog.Create(id);
        // The freeplay spellbook and saved selections key these cantrips by their feat-* ids.
        spell.SpellId = id;
        return spell;
    }
}
