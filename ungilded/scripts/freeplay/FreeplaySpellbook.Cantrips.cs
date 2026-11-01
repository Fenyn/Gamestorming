using System.Collections.Generic;
using System.Linq;
using System.Runtime.CompilerServices;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Freeplay;

public static partial class FreeplaySpellbook
{
    private static readonly ConditionalWeakTable<SpellDatabase, List<SpellCastAction>> _cantripCatalogs = new();

    // The curated pool grants access to common and supported uncommon cantrips. Rare relic powers
    // and focus cantrips require their own grant, and never become ordinary spellbook selections.
    private static List<SpellCastAction> CantripCatalog(SpellDatabase database)
        => _cantripCatalogs.GetValue(database, db => db.Catalog().OfType<SpellCastAction>()
            .Where(spell => spell.Spell.IsCantrip && !spell.Spell.IsFocusSpell
                && spell.Spell.Traditions.Count > 0 && spell.Spell.Rarity != "rare")
            .DistinctBy(spell => spell.SpellId).ToList());

    /// <summary>Resolve saved cantrip aliases without changing leveled spell or font identities.</summary>
    public static string NormalizeCantripId(string id)
    {
        string baseId = id.Split("-rank-")[0];
        string? canonical = SpellCatalog.Resolve(baseId);
        if (canonical == null) return baseId;
        var spell = SpellDatabase.Instance?.GetById(canonical);
        return (spell ?? SpellCatalog.Create(canonical)).Spell.IsCantrip ? canonical : baseId;
    }
}
