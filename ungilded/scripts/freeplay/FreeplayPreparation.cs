using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Prepared;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>
/// The wizard's spellbook and daily preparations in freeplay. The book limits what the slots can hold; the slot
/// picks themselves stay in <see cref="FreeplayBuild.Spells"/>, shared with the spellbook screen.
/// </summary>
public static class FreeplayPreparation
{
    private static readonly string[] PreferredCantrips =
        { PresetSpells.ElectricArcId, PresetSpells.IgnitionId, PresetSpells.FrostbiteId, PresetSpells.DazeId };
    private static readonly string[] PreferredSpells =
        { PresetSpells.BreatheFireId, PresetSpells.ForceBarrageId, PresetSpells.FearId, PresetSpells.FireballId };

    /// <summary>Whether this hero prepares from a wizard spellbook.</summary>
    public static bool Applies(ICharacter? hero)
        => hero?.Spellcasting is { IsPreparedCaster: true, KnowledgeType: SpellKnowledgeType.Spellbook }
           && FreeplayRoster.Has(hero.Id) && FreeplayRoster.Find(hero.Id).Class == "Wizard";

    public static FreeplayWizardBook Book(FreeplayBuild build, PF2eCharacter hero) => build.WizardBook ?? Default(hero);

    public static string BaseId(string id) => FreeplaySpellbook.NormalizeCantripId(id);

    /// <summary>The spell for a saved id: a base spell, or its heightened copy for a "-rank-N" id.</summary>
    public static SpellCastAction? Resolve(string id)
    {
        if (string.IsNullOrEmpty(id)) return null;
        string baseId = BaseId(id);
        var spell = PresetSpells.Get(baseId) ?? FreeplaySpellbook.Catalog().FirstOrDefault(s => s.SpellId == baseId)
            ?? PresetDeities.FindGrantedSpell(baseId);
        if (spell == null) return null;
        int suffix = id.LastIndexOf("-rank-", StringComparison.Ordinal);
        if (suffix < 0 || !int.TryParse(id[(suffix + 6)..], out int rank) || rank <= spell.Spell.SpellLevel) return spell;
        return WayfarerCasting.Ranked(spell, rank);
    }

    private static IEnumerable<SpellCastAction> Catalog(PF2eCharacter hero)
        => FreeplaySpellbook.Catalog().Where(s => s.Spell.Traditions.Contains(hero.Spellcasting.PrimaryTradition));

    /// <summary>Spellbook entries for the Core allowance count.</summary>
    public static List<SpellbookEntry> Entries(FreeplayWizardBook book)
        => book.Cantrips.Concat(book.Spells).Select(Resolve).Where(s => s != null)
            .Select(s => new SpellbookEntry(s!, SpellbookEntrySource.Granted))
            .Concat(book.Learned.Select(Resolve).Where(s => s != null).Select(s => new SpellbookEntry(s!, SpellbookEntrySource.Learned)))
            .ToList();

    public static SpellbookTally Tally(FreeplayWizardBook book, PF2eCharacter hero)
        => WizardSpellbookRules.Tally(Entries(book), hero.Stats.Level, hero.Spellcasting.SchoolSlotSchool, ExtraFirstRank(hero));

    /// <summary>Extra 1st-rank spellbook picks: one for the school of unified magical theory (chassis ruling).</summary>
    public static int ExtraFirstRank(PF2eCharacter hero)
        => PF2e.Classes.ArcaneSchoolFeature.Get(hero)?.IsUnifiedMagicalTheory == true ? 1 : 0;

    public static bool CanGrant(FreeplayWizardBook book, PF2eCharacter hero, SpellAction spell)
        => WizardSpellbookRules.CanGrant(Entries(book), spell, hero.Stats.Level, hero.Spellcasting.SchoolSlotSchool, ExtraFirstRank(hero));

    public static bool Contains(FreeplayWizardBook book, string id)
    {
        string baseId = BaseId(id);
        return book.Cantrips.Concat(book.Spells).Concat(book.Learned).Any(known => BaseId(known) == baseId);
    }

    /// <summary>
    /// The default book: the preferred cantrips, then other cantrips on the tradition, up to 10; curriculum spells;
    /// the preferred spells; then the highest-rank spells on the tradition while the allowance has room.
    /// </summary>
    public static FreeplayWizardBook Default(PF2eCharacter hero)
    {
        var book = new FreeplayWizardBook();
        var casting = hero.Spellcasting;
        if (casting == null) return book;
        var school = casting.SchoolSlotSchool;
        int level = hero.Stats.Level;
        var catalog = Catalog(hero).ToList();

        foreach (var spell in PreferredCantrips.Select(Resolve).Where(s => s != null)
                     .Concat(catalog.Where(s => s.Spell.IsCantrip).OrderBy(s => s.ActionName)))
        {
            if (book.Cantrips.Count >= WizardSpellbookRules.StartingCantrips) break;
            if (!spell!.Spell.IsCantrip || school?.IsCurriculumSpell(spell) == true || book.Cantrips.Contains(spell.SpellId)) continue;
            if (spell.Spell.Traditions.Contains(casting.PrimaryTradition)) book.Cantrips.Add(spell.SpellId);
        }

        var entries = new List<SpellbookEntry>();
        void Grant(SpellCastAction? spell)
        {
            if (spell?.Spell == null || spell.Spell.IsCantrip || book.Spells.Contains(spell.SpellId)
                || !spell.Spell.Traditions.Contains(casting.PrimaryTradition)
                || !WizardSpellbookRules.CanGrant(entries, spell, level, school, ExtraFirstRank(hero))) return;
            entries.Add(new SpellbookEntry(spell, SpellbookEntrySource.Granted));
            book.Spells.Add(spell.SpellId);
        }
        for (int rank = 1; school != null && rank <= WizardSpellbookRules.HighestRank(level); rank++)
        {
            foreach (string id in school.CurriculumIdsAtRank(rank)) Grant(Resolve(id));
            foreach (var grant in school.CurriculumSpells.Where(g => g.SpellRank == rank && g.Spell != null).ToList())
                Grant(Resolve(BaseId(grant.Spell.SpellId)));
        }
        foreach (string id in PreferredSpells) Grant(Resolve(id));
        for (int rank = WizardSpellbookRules.HighestRank(level); rank >= 1; rank--)
            foreach (var spell in catalog.Where(s => !s.Spell.IsCantrip && s.Spell.SpellLevel == rank).OrderBy(s => s.ActionName))
                Grant(spell);
        return book;
    }

    /// <summary>Whether a spell may fill this hero's slots: always for other casters, from the book for a wizard.</summary>
    public static bool InBook(PF2eCharacter hero, SpellAction spell)
    {
        if (!Applies(hero) || spell?.Spell == null) return true;
        string id = BaseId(spell.SpellId);
        return hero.Spellcasting.Spellbook.Any(known => BaseId(known.SpellId) == id);
    }

    /// <summary>
    /// Load the book into the hero and prepare every slot from it. A saved pick that the book or the slot cannot
    /// hold falls back to the slot's current spell, then to the book's highest-rank spells.
    /// </summary>
    public static void Apply(PF2eCharacter hero, FreeplayBuild build)
    {
        if (!Applies(hero)) return;
        FreeplayWizardChassis.Bond(hero, build);
        var casting = hero.Spellcasting;
        var book = Book(build, hero);
        var cantrips = book.Cantrips.Select(Resolve).Where(s => s?.Spell?.IsCantrip == true).Cast<SpellCastAction>().DistinctBy(s => s.SpellId).ToList();
        var spells = book.Spells.Concat(book.Learned).Select(Resolve).Where(s => s?.Spell != null && !s.Spell.IsCantrip)
            .Cast<SpellCastAction>().DistinctBy(s => s.SpellId).ToList();
        foreach (var spell in spells) spell.Spell.Identity ??= new SpellIdentity { SpellName = spell.ActionName };
        var curriculumCantrips = CurriculumCantrips(hero).Where(c => cantrips.All(b => b.SpellId != c.SpellId)).ToList();
        cantrips.AddRange(curriculumCantrips);
        casting.Spellbook.Clear();
        casting.Spellbook.AddRange(cantrips);
        casting.Spellbook.AddRange(spells);
        casting.PreparedSpellResolver = id => Resolve(id);

        if (book.Blends != null)
        {
            var trades = book.Blends.Select(b => new SpellBlendTrade { SacrificeRank = b.SacrificeRank, BonusRank = b.BonusRank }).ToList();
            if (casting.HasSpellBlending && casting.ValidateBlendTrades(trades)) casting.SetBlendTrades(trades);
            else casting.ClearBlendTrades();
        }

        PrepareCantrips(hero, build, cantrips, PF2e.Classes.ArcaneSchoolFeature.Get(hero)?.CurriculumCantripSlots ?? 0);
        var preparations = new List<SpellAction>();
        for (int rank = 1; rank <= 10; rank++)
            preparations.AddRange(PrepareRank(hero, build, spells, rank));
        if (!casting.PrepareSpells(preparations))
            GD.PushError($"[Freeplay] {hero.Name}: spellbook preparations were rejected.");
        if (book.Split is { } split && SplitPair(hero, spells, split) is { } pair)
            hero.Features.FindFeatureAs<PF2e.RuleEvents.Features.SplitSlotFeature>()?.TryPrepare(hero, pair.First, pair.Second);
    }

    /// <summary>The spell in the split slot and the second spell at the slot's rank, or null when either is missing.</summary>
    private static (SpellAction First, SpellAction Second)? SplitPair(PF2eCharacter hero, List<SpellCastAction> book, FreeplaySplit split)
    {
        var first = FreeplaySpellbook.Assigned(hero, split.Rank).ElementAtOrDefault(split.Slot);
        var source = book.FirstOrDefault(s => s.SpellId == BaseId(split.SpellId) && s.Spell.SpellLevel <= split.Rank);
        if (first == null || source == null) return null;
        return (first, source.Spell.SpellLevel == split.Rank ? source : WayfarerCasting.Ranked(source, split.Rank));
    }

    /// <summary>Curriculum cantrips the school teaches. They need no spellbook pick.</summary>
    public static List<SpellCastAction> CurriculumCantrips(PF2eCharacter hero)
    {
        var school = hero.Spellcasting?.SchoolSlotSchool;
        if (school == null || !school.HasCurriculum) return new();
        return school.CurriculumCantripIds.Select(Resolve)
            .Concat(school.CurriculumCantrips.Select(c => Resolve(c.SpellId)))
            .Where(s => s?.Spell?.IsCantrip == true).Cast<SpellCastAction>().DistinctBy(s => s.SpellId).ToList();
    }

    /// <summary>
    /// Fill the cantrip capacity from the book and the curriculum cantrips, keeping as many curriculum cantrips as
    /// the school's extra cantrip requires.
    /// </summary>
    private static void PrepareCantrips(PF2eCharacter hero, FreeplayBuild build, List<SpellCastAction> pool, int required)
    {
        var casting = hero.Spellcasting;
        var school = casting.SchoolSlotSchool;
        var current = casting.Cantrips.ToList();
        int capacity = PreparedSpellbook.CantripCapacity(casting);
        var chosen = new List<SpellAction>();
        bool Curriculum(SpellAction spell) => school?.IsCurriculumSpell(spell) == true;
        bool Usable(SpellAction? spell) => spell != null && pool.Any(b => b.SpellId == BaseId(spell.SpellId))
            && chosen.All(c => BaseId(c.SpellId) != BaseId(spell.SpellId));
        SpellAction? Pooled(string id) => pool.FirstOrDefault(b => b.SpellId == BaseId(id));
        for (int slot = 0; slot < capacity; slot++)
        {
            var pick = build.Spells.FirstOrDefault(p => p.Rank == 0 && p.Slot == slot);
            SpellAction? spell = pick != null ? Pooled(pick.SpellId) : null;
            if (!Usable(spell)) spell = slot < current.Count ? Pooled(current[slot].SpellId) : null;
            if (!Usable(spell)) spell = pool.FirstOrDefault(s => Usable(s) && !Curriculum(s)) ?? pool.FirstOrDefault(Usable);
            if (spell == null) break;
            chosen.Add(spell);
        }
        for (int index = chosen.Count - 1; index >= 0 && chosen.Count(Curriculum) < required; index--)
        {
            if (Curriculum(chosen[index])) continue;
            var replacement = pool.FirstOrDefault(s => Curriculum(s) && chosen.All(c => BaseId(c.SpellId) != s.SpellId));
            if (replacement == null) break;
            chosen[index] = replacement;
        }
        casting.Cantrips.Clear();
        casting.Cantrips.AddRange(chosen);
    }

    private static List<SpellAction> PrepareRank(PF2eCharacter hero, FreeplayBuild build, List<SpellCastAction> book, int rank)
    {
        var casting = hero.Spellcasting;
        int max = casting.GetMaxSlots(rank);
        var result = new List<SpellAction>();
        if (max <= 0) return result;
        var school = casting.SchoolSlotSchool;
        var preparable = book.Where(s => s.Spell.SpellLevel <= rank).OrderByDescending(s => s.Spell.SpellLevel).ToList();
        if (preparable.Count == 0) return result;
        var current = casting.LeveledSpells.Where(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == rank).ToList();
        int unrestricted = PreparedSpellbook.UnrestrictedSlots(casting, rank);

        var bases = new List<SpellCastAction?>();
        for (int slot = 0; slot < max; slot++)
        {
            var pick = build.Spells.FirstOrDefault(p => p.Rank == rank && p.Slot == slot);
            var spell = pick != null ? preparable.FirstOrDefault(s => s.SpellId == BaseId(pick.SpellId)) : null;
            spell ??= slot < current.Count ? preparable.FirstOrDefault(s => s.SpellId == BaseId(current[slot].SpellId)) : null;
            bases.Add(spell);
        }
        int fill = 0;
        for (int slot = 0; slot < max; slot++)
            bases[slot] ??= preparable[fill++ % preparable.Count];
        if (school != null)
        {
            var curriculum = preparable.Where(s => PreparedSpellbook.IsCurriculum(school, s)).ToList();
            for (int slot = max - 1; slot >= 0 && bases.Count(s => s != null && !PreparedSpellbook.IsCurriculum(school, s)) > unrestricted; slot--)
                if (!PreparedSpellbook.IsCurriculum(school, bases[slot]!))
                    bases[slot] = curriculum.FirstOrDefault();
        }
        foreach (var spell in bases.Where(s => s != null))
        {
            var prepared = spell!.Spell.SpellLevel == rank ? spell : WayfarerCasting.Ranked(spell, rank);
            if (school != null && PreparedSpellbook.IsCurriculum(school, spell) && !school.IsCurriculumSpell(prepared))
                school.CurriculumSpells.Add(new LeveledSpellGrant { SpellRank = rank, Spell = prepared });
            result.Add(prepared);
        }
        return result;
    }

    /// <summary>The prepared spells of a rank as the hero holds them now: unspent first, then cast ones.</summary>
    public static List<(SpellAction Spell, bool Spent)> Slots(PF2eCharacter hero, int rank)
    {
        var casting = hero.Spellcasting;
        if (casting == null) return new();
        if (rank == 0) return casting.Cantrips.Select(c => (c, false)).ToList();
        var ready = casting.LeveledSpells.Where(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == rank && !casting.IsBondedItemRestored(s))
            .Select(s => (s, false));
        var spent = casting.ConsumedPreparedSpells.Where(s => s.Spell.SpellLevel == rank).Select(s => (s, true));
        int split = hero.Features.FindFeatureAs<PF2e.RuleEvents.Features.SplitSlotFeature>()?.Current(hero) is { } pair
            && pair.First.Spell.SpellLevel == rank ? 1 : 0;
        return ready.Concat(spent).Take(Math.Max(casting.GetMaxSlots(rank), 0) + split).ToList();
    }
}
