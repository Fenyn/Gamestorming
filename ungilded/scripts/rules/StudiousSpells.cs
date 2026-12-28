using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Rules;

/// <summary>The magus's Studious Spells with Laughing Shadow at level 7.</summary>
internal static class StudiousSpells
{
    internal const string Id = "studious-spells";
    private static readonly string[] Ids = ["gecko-grip", "blur"];

    /// <summary>True while the magus's last action this turn was one of the studious spells.</summary>
    internal static bool JustCast(ICharacter? magus) => magus != null && magus.Combat?.HasActedThisTurn == true
        && SpellCastHistory.LastAction(magus)?.SpellId is { } cast && Ids.Contains(cast.Split("-rank-")[0]) && Presets.RosterFeats.Has(magus, Id);

    /// <summary>The studious spells the magus's spellbook holds.</summary>
    internal static IEnumerable<SpellCastAction> Book(ICharacter magus)
    {
        if (!Presets.RosterFeats.Has(magus, Id)) yield break;
        foreach (string id in Ids)
            if (SpellCatalog.TryCreate(id, out var spell)) yield return spell;
    }
}
