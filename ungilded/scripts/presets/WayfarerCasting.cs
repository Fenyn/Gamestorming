using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Data;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Catalog;

namespace Ungilded.Presets;

internal static class WayfarerCasting
{
    internal static SpellcastingSource? Source(string name, int level, SpellcastingTradition? tradition = null)
    {
        if (name is "Barbarian" or "Monk" or "Ranger" or "Thaumaturge" or "Swashbuckler") return null;
        bool prepared = name is "Witch" or "Druid" or "Magus" or "Champion";
        return new SpellcastingSource
        {
            SourceName = $"{name} spellcasting", CastingType = prepared ? SpellcastingType.Prepared : SpellcastingType.Spontaneous,
            KnowledgeType = name == "Druid" ? SpellKnowledgeType.TraditionList : prepared ? SpellKnowledgeType.Spellbook : SpellKnowledgeType.Repertoire,
            Tradition = tradition is { } chosen && chosen != SpellcastingTradition.None ? chosen : name switch
            {
                "Witch" or "Druid" or "Summoner" or "Sorcerer" => SpellcastingTradition.Primal,
                "Champion" or "Oracle" => SpellcastingTradition.Divine,
                "Magus" => SpellcastingTradition.Arcane, _ => SpellcastingTradition.Occult,
            },
            SpellcastingAbility = name switch
            {
                "Witch" or "Magus" or "Psychic" => AbilityScore.Intelligence,
                "Druid" => AbilityScore.Wisdom, _ => AbilityScore.Charisma,
            },
            ProgressionFormula = SpellProgressionFormula.Explicit, ExplicitSlotsByRank = Slots(name, level),
            CantripsKnown = name == "Champion" ? 0 : 5,
            UsesSignatureSpells = name is "Sorcerer" or "Summoner" or "Bard" or "Oracle" or "Psychic",
        };
    }

    internal static int[] Slots(string name, int level)
    {
        int top = Math.Min(9, (Math.Max(1, level) + 1) / 2);
        var slots = new int[11];
        if (name == "Champion") return slots;
        for (int rank = 1; rank <= top; rank++)
        {
            bool unlocking = level == rank * 2 - 1;
            slots[rank] = name switch
            {
                "Psychic" or "Magus" or "Summoner" => unlocking ? 1 : 2,
                "Oracle" or "Sorcerer" => unlocking ? 3 : 4,
                _ => unlocking ? 2 : 3,
            };
        }
        return slots;
    }

    internal static void Configure(PF2eCharacter c, WayfarerSpec spec, bool fresh, bool keepPreparations = false)
    {
        var casting = c.Spellcasting;
        if (casting == null) return;
        casting.Sources[0].ExplicitSlotsByRank = Slots(spec.IntendedClass, c.Stats.Level);
        casting.RecalculateMaxSlots();
        var gifts = Gifts(c);
        foreach (var gift in gifts.Where(s => s.Spell.IsCantrip))
            if (!casting.Cantrips.Any(s => IsGift(c, s))) casting.Cantrips.Insert(0, gift);
        foreach (var id in spec.Cantrips)
        {
            var spell = PresetSpells.Get(id);
            if (spell != null && spell.Spell.Traditions.Contains(casting.PrimaryTradition)
                && !casting.Cantrips.Any(s => s.SpellId == spell.SpellId || SameSpell(s, spell))) casting.Cantrips.Add(spell);
        }
        var known = spec.Spells.Distinct().Select(PresetSpells.Get).Where(s => s != null).Cast<SpellCastAction>()
            .Where(s => s.Spell.Traditions.Contains(casting.PrimaryTradition) && !gifts.Any(g => SameSpell(g, s))).ToArray();
        if (casting.IsPreparedCaster)
        {
            var preparations = new List<SpellAction>();
            for (int rank = 1; rank <= 9; rank++)
            {
                var candidates = known.Where(s => s.Spell.SpellLevel <= rank).ToArray();
                if (candidates.Length == 0) continue;
                for (int slot = 0; slot < casting.GetMaxSlots(rank); slot++)
                {
                    var spell = PresetSpells.AtRank(candidates[slot % candidates.Length], rank);
                    casting.LearnSpell(spell);
                    preparations.Add(spell);
                }
            }
            if (!keepPreparations) casting.PrepareSpells(preparations);
        }
        else
        {
            var focus = casting.LeveledSpells.Where(s => s.Spell.IsFocusSpell).ToList();
            casting.LeveledSpells.Clear();
            foreach (var spell in gifts.Where(s => !s.Spell.IsCantrip && s.Spell.SpellLevel <= casting.HighestSlotRank)
                .Concat(known.Where(s => s.Spell.SpellLevel <= casting.HighestSlotRank)))
            {
                casting.LearnSpell(spell);
                casting.LeveledSpells.Add(spell);
            }
            casting.LeveledSpells.AddRange(focus);
        }
        RefreshSignatures(c);
        if (!fresh) return;
        Ungilded.Rules.WayfarerFeature.State(c).Cursebound=0;
        casting.RefillSlots();
        casting.RefillFocusPoints();
    }

    internal static string BaseId(SpellAction spell) => spell.SpellId.Split("-rank-")[0];

    /// <summary>The spell at another rank. Every rank copy shares one Identity, so Core treats them as one repertoire spell.</summary>
    internal static SpellCastAction Ranked(SpellCastAction spell, int rank)
    {
        spell.Spell.Identity ??= new SpellIdentity { SpellName = spell.ActionName };
        var copy = PresetSpells.AtRank(spell, rank);
        copy.Spell.Identity ??= spell.Spell.Identity;
        return copy;
    }

    private static bool SameSpell(SpellAction a, SpellAction b) => Canonical(BaseId(a)) == Canonical(BaseId(b));
    private static string Canonical(string id) => SpellCatalog.Resolve(id) ?? id;

    /// <summary>The spells a class feature adds by rank, cantrip first: the battle mystery, and the Silent Whisper mind.</summary>
    private static readonly Dictionary<string, string?[]> ClassGifts = new()
    {
        ["Oracle"] = ["shield", "sure-strike", "telekinetic-maneuver"], ["Psychic"] = [null, null, "stupefy", "heroism"],
    };

    /// <summary>The spell the hero's bloodline, mystery or mind grants at a rank, or null.</summary>
    private static string? GiftId(ICharacter c, int rank)
    {
        if (SorcererBloodlineFeature.Get(c) is { } bloodline)
            return rank <= BloodlineDefinition.MaxGiftRank ? bloodline.Bloodline.GetGiftSpellId(rank, bloodline.Choice) : null;
        return Ungilded.Rules.WayfarerFeature.Find(c)?.Class is { } name && ClassGifts.TryGetValue(name, out var gifts) && rank < gifts.Length ? gifts[rank] : null;
    }

    /// <summary>A psychic knows its mind's spell besides one spell for each slot.</summary>
    internal static int ExtraKnown(ICharacter c, int rank)
        => Ungilded.Rules.WayfarerFeature.Find(c)?.Class == "Psychic" && GiftId(c, rank) != null ? 1 : 0;

    /// <summary>The gift spells up to the highest slot rank, cantrip first. Gifts ignore the tradition.</summary>
    internal static List<SpellCastAction> Gifts(PF2eCharacter c)
    {
        var result = new List<SpellCastAction>();
        if (c.Spellcasting == null) return result;
        int top = c.Spellcasting.HighestSlotRank;
        for (int rank = 0; rank <= Math.Min(top, BloodlineDefinition.MaxGiftRank); rank++)
        {
            string? id = GiftId(c, rank);
            if (string.IsNullOrEmpty(id) || ResolveGift(id) is not { } spell) continue;
            if (rank > 0 && spell.Spell.SpellLevel < rank) spell = Ranked(spell, rank);
            result.Add(spell);
        }
        return result;
    }

    private static SpellCastAction? ResolveGift(string id)
    {
        if (SpellDatabase.Instance?.GetById(id) is SpellCastAction spell) return spell;
        return SpellCatalog.TryCreate(id, out var created) ? created : null;
    }

    /// <summary>True when the spell is a gift spell at its rank.</summary>
    internal static bool IsGift(ICharacter c, SpellAction spell)
    {
        if (spell?.Spell == null || spell.Spell.IsFocusSpell) return false;
        if (spell.SpellId == Ungilded.Rules.ShatterMind.Id) return true;
        string? gift = GiftId(c, spell.Spell.SpellLevel);
        return !string.IsNullOrEmpty(gift) && Canonical(gift) == Canonical(BaseId(spell));
    }

    /// <summary>True when the spell id, or the Core spell it aliases, is one of the bloodline's gift spells at any rank.</summary>
    internal static bool IsGiftId(ICharacter c, string spellId)
    {
        string canonical = Canonical(spellId.Split("-rank-")[0]);
        return Enumerable.Range(0, BloodlineDefinition.MaxGiftRank + 1).Any(rank => GiftId(c, rank) is { Length: > 0 } id && Canonical(id) == canonical);
    }

    /// <summary>
    /// Signature spells for each rank with slots: the saved pick when it is in the repertoire at that rank,
    /// otherwise the gift spell, otherwise the first repertoire spell of the rank.
    /// </summary>
    internal static Func<ICharacter, IEnumerable<SpellAction>> SignatureSelector(Func<int, string?>? picks) => c => Select(c, picks);

    private static IEnumerable<SpellAction> Select(ICharacter c, Func<int, string?>? picks)
    {
        var casting = c.Spellcasting;
        if (casting == null) yield break;
        for (int rank = 1; rank <= 10; rank++)
        {
            if (casting.GetMaxSlots(rank) <= 0) continue;
            var candidates = casting.LeveledSpells.Where(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == rank).ToArray();
            string? id = picks?.Invoke(rank);
            var chosen = candidates.FirstOrDefault(s => id != null && BaseId(s) == id)
                ?? candidates.FirstOrDefault(s => IsGift(c, s)) ?? candidates.FirstOrDefault();
            if (chosen != null) yield return chosen;
        }
    }

    internal static void RefreshSignatures(ICharacter c)
    {
        foreach (var feature in c.Features?.ActiveFeatures.OfType<SignatureSpellsFeature>() ?? Enumerable.Empty<SignatureSpellsFeature>())
            feature.RefreshSelections(c);
    }
}
