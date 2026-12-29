using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Prepared;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>Wizard daily preparations, Spell Substitution, Spell Blending and the spellbook during a run.</summary>
public sealed partial class FreeplaySession
{
    /// <summary>Daily preparations are open after a rest until time passes, and never during an unresolved fight.</summary>
    public bool PreparationOpen => Progress.Run != null && !Run.Defeated && Run.Drafts.Count == 0
        && (Run.Current == null || Run.CurrentResolved)
        && Run.Hours * 60L + Run.PreparationMinutes == Run.PreparedAtMinute;

    /// <summary>Out-of-combat activities such as Spell Substitution and adding spells: no unresolved fight, no draft.</summary>
    public bool CanStudy => Progress.Run != null && !Run.Defeated && Run.Drafts.Count == 0
        && (Run.Current == null || Run.CurrentResolved);

    /// <summary>The hero exists and can act (<see cref="CanAct"/>): unconscious.json "You can't act".</summary>
    public bool HeroCanAct(string heroId) => Heroes.FirstOrDefault(h => h.Id == heroId) is { } hero && CanAct(hero);

    /// <summary><see cref="PreparationOpen"/> for a hero who can act.</summary>
    public bool PreparationOpenFor(string heroId) => PreparationOpen && HeroCanAct(heroId);

    /// <summary>Learn a Spell needs a merchant to sell the written spell.</summary>
    public bool CanLearnSpells => CanStudy && AtShop;

    /// <summary>End of a rest: the staff charge step the casting refresh leaves out, then open the preparations window.</summary>
    public void MarkDailyPreparations()
    {
        foreach (var hero in Heroes)
            if (Run.Party.FirstOrDefault(b => b.HeroId == hero.Id) is { } build) FreeplayWizardChassis.Prepare(hero, build);
        Run.PreparedAtMinute = Run.Hours * 60L + Run.PreparationMinutes;
    }

    /// <summary>Give each wizard in the party a stored book at the run's level, so later levels add free picks.</summary>
    private void EnsureWizardBooks()
    {
        foreach (var build in Run.Party.Where(b => b.WizardBook == null && FreeplayRoster.Find(b.HeroId).Class == "Wizard"))
            build.WizardBook = FreeplayPreparation.Default(PresetCharacters.BuildFreeplay(build, Run.LevelOf(build.HeroId)));
    }

    private sealed record WizardHero(PF2eCharacter Hero, FreeplayBuild Build);

    private WizardHero? Wizard(string heroId)
    {
        if (Progress.Run == null) return null;
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        var build = Run.Party.FirstOrDefault(b => b.HeroId == heroId);
        if (hero == null || build == null || !FreeplayPreparation.Applies(hero)) return null;
        build.WizardBook ??= FreeplayPreparation.Default(hero);
        return new(hero, build);
    }

    public FreeplayWizardBook? WizardBook(string heroId) => Wizard(heroId)?.Build.WizardBook;

    /// <summary>Prepare a spellbook spell in one slot while daily preparations are open. The hero is re-prepared at once.</summary>
    public bool PrepareSpell(string heroId, int rank, int slot, string spellId)
    {
        if (!PreparationOpenFor(heroId) || Wizard(heroId) is not ({ } hero, { } build)) return false;
        if (!FreeplaySpellbook.Assign(build, hero, rank, slot, spellId)) return false;
        Reprepare(hero, build);
        Notice = $"{hero.Name} prepared {FreeplayPreparation.Resolve(spellId)?.ActionName ?? spellId}";
        Capture(); return true;
    }

    /// <summary>Replace the Spell Blending trades while daily preparations are open.</summary>
    public bool SetSpellBlends(string heroId, IReadOnlyList<FreeplayBlend> blends)
    {
        if (!PreparationOpenFor(heroId) || Wizard(heroId) is not ({ } hero, { } build) || !hero.Spellcasting.HasSpellBlending) return false;
        var trades = blends.Select(b => new SpellBlendTrade { SacrificeRank = b.SacrificeRank, BonusRank = b.BonusRank }).ToList();
        if (!hero.Spellcasting.ValidateBlendTrades(trades)) return false;
        build.WizardBook!.Blends = blends.ToList();
        Reprepare(hero, build);
        Capture(); return true;
    }

    /// <summary>Staff Nexus: the rank of the prepared spell expended for staff charges; 0 expends none.</summary>
    public bool SetStaffCharge(string heroId, int rank)
    {
        if (!PreparationOpenFor(heroId) || Wizard(heroId) is not ({ } hero, { } build) || rank < 0 || rank > hero.Spellcasting.HighestSlotRank) return false;
        var choice = FreeplayWizardChassis.Choice(build);
        if (FreeplayWizardChassis.Thesis(choice) != ArcaneThesis.StaffNexus) return false;
        choice.StaffChargeRank = rank; build.Wizard = choice;
        Reprepare(hero, build);
        Capture(); return true;
    }

    /// <summary>Arcane bond: designate a held, worn or carried item as today's bonded item.</summary>
    public bool SetBondedItem(string heroId, string itemId)
    {
        if (!PreparationOpenFor(heroId) || Wizard(heroId) is not ({ } hero, { } build)) return false;
        if (FreeplayWizardChassis.BondCandidates(hero).All(item => item.ItemId != itemId)) return false;
        var choice = FreeplayWizardChassis.Choice(build);
        choice.BondedItem = itemId; build.Wizard = choice;
        FreeplayWizardChassis.Bond(hero, build);
        Capture(); return true;
    }

    /// <summary>Experimental Spellshaping: today's spellshape wizard feat. The hero is rebuilt to grant it.</summary>
    public bool SetDailySpellshape(string heroId, string optionId)
    {
        if (!PreparationOpenFor(heroId) || Wizard(heroId) is not ({ } hero, { } build)) return false;
        var choice = FreeplayWizardChassis.Choice(build);
        if (FreeplayWizardChassis.Thesis(choice) != ArcaneThesis.ExperimentalSpellshaping
            || FreeplayWizardChassis.DailySpellshapeOptions(hero.Stats.Level, build).All(o => o.Id != optionId)) return false;
        choice.DailySpellshapeFeat = optionId; build.Wizard = choice;
        Capture(); Rebuild(); Capture(); return true;
    }

    /// <summary>The feats Combat Flexibility offers a hero of the run, today's included.</summary>
    public IReadOnlyList<FreeplayOption> DailyFeats(string heroId)
        => FreeplayFlexibility.Options(Run.Party.First(b => b.HeroId == heroId), Run.LevelOf(heroId), Progress.OpenFor(heroId));

    /// <summary>Combat Flexibility: today's fighter feat, while daily preparations are open.</summary>
    public bool SetDailyFeat(string heroId, string optionId)
    {
        if (!PreparationOpenFor(heroId) || !FreeplayFlexibility.Applies(Heroes.First(h => h.Id == heroId))) return false;
        if (DailyFeats(heroId).All(option => option.Id != optionId)) return false;
        Run.Party.First(b => b.HeroId == heroId).DailyFeat = optionId;
        Capture(); Rebuild(); Capture(); return true;
    }

    /// <summary>Split Slot: prepare a second spell in one slot, or clear the split with a null id.</summary>
    public bool SetSplitSlot(string heroId, int rank, int slot, string? spellId)
    {
        if (!PreparationOpenFor(heroId) || Wizard(heroId) is not ({ } hero, { } build)) return false;
        var feature = hero.Features.FindFeatureAs<PF2e.RuleEvents.Features.SplitSlotFeature>();
        if (feature == null) return false;
        var book = build.WizardBook!;
        var previous = book.Split;
        book.Split = spellId == null ? null : new FreeplaySplit(rank, slot, FreeplayPreparation.BaseId(spellId));
        Reprepare(hero, build);
        if (spellId != null && feature.Current(hero) == null)
        {
            book.Split = previous; Reprepare(hero, build); return false;
        }
        Capture(); return true;
    }

    /// <summary>Redo daily preparations on the live hero: daily features, slots from the plan, then the staff charge.</summary>
    private static void Reprepare(PF2eCharacter hero, FreeplayBuild build)
    {
        PF2e.Utilities.DailyPreparationRules.Prepare(hero);
        PresetCharacters.RefreshFreeplayCasting(hero, build);
        FreeplayWizardChassis.Prepare(hero, build);
    }

    /// <summary>Spell Substitution: 10 minutes to swap one unspent prepared spell for a spellbook spell at that slot's rank.</summary>
    public bool SubstituteSpell(string heroId, string preparedId, string spellId)
    {
        if (!CanStudy || !HeroCanAct(heroId) || Wizard(heroId) is not ({ } hero, _)) return false;
        var casting = hero.Spellcasting;
        var prepared = casting.LeveledSpells.FirstOrDefault(s => !s.Spell.IsFocusSpell && s.SpellId == preparedId);
        var source = FreeplayPreparation.Resolve(FreeplayPreparation.BaseId(spellId));
        if (prepared == null || source == null || source.Spell.SpellLevel > prepared.Spell.SpellLevel
            || !casting.Spellbook.Contains(source)) return false;
        int rank = prepared.Spell.SpellLevel;
        var replacement = source.Spell.SpellLevel == rank ? source : WayfarerCasting.Ranked(source, rank);
        if (casting.SchoolSlotSchool is { } school && PreparedSpellbook.IsCurriculum(school, source) && !school.IsCurriculumSpell(replacement))
            school.CurriculumSpells.Add(new LeveledSpellGrant { SpellRank = rank, Spell = replacement });
        if (!SpellSubstitutionRules.Substitute(hero, prepared, replacement)) return false;
        var resting = BeginIdleRest(hero);
        AdvanceClock(SpellSubstitutionRules.Duration); AdvanceEquipmentTime(SpellSubstitutionRules.Duration);
        EndIdleRest(resting, SpellSubstitutionRules.Duration);
        Notice = $"{hero.Name} swapped {prepared.ActionName} for {replacement.ActionName}";
        Capture(); return true;
    }

    /// <summary>Spells the hero could add with a free spellbook pick now.</summary>
    public IReadOnlyList<SpellCastAction> GrantableSpells(string heroId)
    {
        if (Wizard(heroId) is not ({ } hero, { } build)) return Array.Empty<SpellCastAction>();
        return LearnableCatalog(hero, build.WizardBook!).Where(s => FreeplayPreparation.CanGrant(build.WizardBook!, hero, s)).ToList();
    }

    /// <summary>Spells on the hero's tradition that the book lacks, up to the highest slot rank.</summary>
    public IReadOnlyList<SpellCastAction> LearnableSpells(string heroId)
        => Wizard(heroId) is ({ } hero, { } build) ? LearnableCatalog(hero, build.WizardBook!) : Array.Empty<SpellCastAction>();

    private static List<SpellCastAction> LearnableCatalog(PF2eCharacter hero, FreeplayWizardBook book)
        => FreeplaySpellbook.Catalog()
            .Where(s => s.Spell.Traditions.Contains(hero.Spellcasting.PrimaryTradition) && !FreeplayPreparation.Contains(book, s.SpellId)
                && (s.Spell.IsCantrip || s.Spell.SpellLevel <= WizardSpellbookRules.HighestRank(hero.Stats.Level))
                && !(s.Spell.IsCantrip && hero.Spellcasting.SchoolSlotSchool?.IsCurriculumSpell(s) == true))
            .OrderBy(s => s.Spell.IsCantrip ? 0 : s.Spell.SpellLevel).ThenBy(s => s.ActionName).ToList();

    /// <summary>Add a spell with one of the book's free picks (gained at 1st level and two per level after).</summary>
    public bool AddToSpellbook(string heroId, string spellId)
    {
        if (!CanStudy || !HeroCanAct(heroId) || Wizard(heroId) is not ({ } hero, { } build)) return false;
        var spell = GrantableSpells(heroId).FirstOrDefault(s => s.SpellId == spellId);
        if (spell == null) return false;
        if (spell.Spell.IsCantrip) build.WizardBook!.Cantrips.Add(spell.SpellId);
        else build.WizardBook!.Spells.Add(spell.SpellId);
        Capture(); Rebuild(); Capture();
        Notice = $"{hero.Name} added {spell.ActionName} to the spellbook";
        return true;
    }

    /// <summary>
    /// Camp (no run): the wizard's saved book and a hero built from it at the starting level. A run copies the saved
    /// book; without one it uses the default book.
    /// </summary>
    public (PF2eCharacter Hero, FreeplayWizardBook Book)? CampWizardBook(string heroId)
    {
        if (Progress.Run != null || !Progress.Heroes.Contains(heroId)) return null;
        var hero = PresetCharacters.BuildFreeplay(Progress.PreviewBuild(heroId), HeroState.Level(heroId));
        if (!FreeplayPreparation.Applies(hero)) return null;
        return (hero, FreeplayPreparation.Book(Progress.PreviewBuild(heroId), hero));
    }

    /// <summary>Camp: spells a free pick can add to the saved book.</summary>
    public IReadOnlyList<SpellCastAction> CampGrantableSpells(string heroId)
        => CampWizardBook(heroId) is ({ } hero, { } book)
            ? LearnableCatalog(hero, book).Where(s => FreeplayPreparation.CanGrant(book, hero, s)).ToList()
            : Array.Empty<SpellCastAction>();

    /// <summary>Camp: add a spell to the saved book with a free pick.</summary>
    public bool CampAddToSpellbook(string heroId, string spellId)
    {
        if (CampWizardBook(heroId) is not ({ } hero, { } book)) return false;
        var spell = CampGrantableSpells(heroId).FirstOrDefault(s => s.SpellId == spellId);
        if (spell == null) return false;
        if (spell.Spell.IsCantrip) book.Cantrips.Add(spell.SpellId); else book.Spells.Add(spell.SpellId);
        return SetCampBook(heroId, book);
    }

    private bool SetCampBook(string heroId, FreeplayWizardBook book)
    {
        var build = Progress.PreviewBuild(heroId); build.WizardBook = book.Copy();
        return Progress.SetBuild(build);
    }

    /// <summary>Camp: take a free-pick spell out of the saved book, which returns the pick.</summary>
    public bool CampRemoveFromSpellbook(string heroId, string spellId)
    {
        if (CampWizardBook(heroId) is not (_, { } book)) return false;
        return (book.Cantrips.Remove(spellId) || book.Spells.Remove(spellId)) && SetCampBook(heroId, book);
    }

    /// <summary>Whether a failed attempt at this spell still waits for a higher party level.</summary>
    public bool LearnBlocked(string heroId, string spellId)
        => WizardBook(heroId)?.Failed.Any(f => f.SpellId == spellId && f.Level >= Run.LevelOf(heroId)) == true;

    /// <summary>Learn a Spell at a merchant: pay for materials and roll the tradition's skill. Returns null when it cannot start.</summary>
    public LearnSpellResult? LearnSpell(string heroId, string spellId, int? d20 = null)
    {
        if (!CanLearnSpells || Wizard(heroId) is not ({ } hero, { } build)) return null;
        var spell = LearnableSpells(heroId).FirstOrDefault(s => s.SpellId == spellId);
        if (spell == null || LearnBlocked(heroId, spellId)) return null;
        int rank = spell.Spell.IsCantrip ? 0 : spell.Spell.SpellLevel;
        if (Run.Gold < LearnSpellRules.Cost(rank) || !LearnSpellRules.CanAttempt(hero, spell)) return null;
        LearnSpellResult? result;
        using (Exploration.Enter()) result = LearnSpellRules.Attempt(hero, spell, d20);
        if (result == null) return null;
        Run.Gold -= result.Cost;
        var book = build.WizardBook!;
        if (result.Learned) book.Learned.Add(spell.SpellId);
        else { book.Failed.RemoveAll(f => f.SpellId == spell.SpellId); book.Failed.Add(new(spell.SpellId, Run.LevelOf(heroId))); }
        var resting = BeginIdleRest(hero);
        AdvanceClock(result.Time); AdvanceEquipmentTime(result.Time);
        EndIdleRest(resting, result.Time);
        Notice = $"{hero.Name} {(result.Learned ? "learned" : "failed to learn")} {spell.ActionName} · {result.Degree} · {result.Cost} gold";
        Capture(); Rebuild(); Capture();
        return result;
    }
}
