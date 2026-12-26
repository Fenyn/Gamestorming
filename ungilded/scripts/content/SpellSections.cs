using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using Ungilded.Freeplay;

namespace Ungilded.Content;

/// <summary>A spell in one section, and how many castings of it are ready where the caster prepares each one.</summary>
public sealed record BookSpell(SpellAction Spell, int? Ready);

/// <summary>One page of a hero's spells: the cantrips, a rank, the divine font or the focus spells.</summary>
/// <param name="Most">Slots or Focus Points when rested. Zero for cantrips.</param>
public sealed record SpellSection(string Name, int Left, int Most, IReadOnlyList<BookSpell> Spells);

public static class SpellSections
{
    private const int HighestRank = 10;

    public static IReadOnlyList<SpellSection> Of(ICharacter hero)
    {
        var sections = new List<SpellSection>();
        if (hero.Spellcasting is not { } casting) return sections;
        var leveled = casting.GetUniqueLeveledSpells();
        Add("Cantrips", 0, 0, casting.GetUniqueCantrips().Where(s => !s.Spell.IsFocusSpell).Select(s => new BookSpell(s, null)));
        for (int rank = 1; rank <= HighestRank; rank++)
        {
            int most = casting.GetMaxSlots(rank);
            if (most <= 0) continue;
            Add($"Rank {rank}", casting.GetCurrentSlots(rank), most, casting.IsPreparedCaster && hero is PF2eCharacter preparing
                ? FreeplayPreparation.Slots(preparing, rank).GroupBy(s => s.Spell.SpellId).Select(g => new BookSpell(g.First().Spell, g.Count(s => !s.Spent)))
                : leveled.Where(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == rank).Select(s => new BookSpell(s, null)));
        }
        if (casting.DivineFont is { MaxSlots: > 0 } font)
            Add("Font", font.CurrentSlots, font.MaxSlots, casting.GetCastableLeveledSpells().Where(s => font.FontSpellIdentity != null && font.FontSpellIdentity == s.Spell.Identity)
                .Take(1).Select(s => new BookSpell(s, null)));
        Add("Focus", casting.CurrentFocusPoints, casting.MaxFocusPoints,
            leveled.Concat(casting.GetUniqueCantrips()).Where(s => s.Spell.IsFocusSpell).Select(s => new BookSpell(s, null)));
        return sections;

        void Add(string name, int left, int most, IEnumerable<BookSpell> spells)
        {
            var list = spells.OrderBy(s => s.Spell.ActionName, StringComparer.Ordinal).ToList();
            if (list.Count > 0) sections.Add(new(name, left, most, list));
        }
    }
}
