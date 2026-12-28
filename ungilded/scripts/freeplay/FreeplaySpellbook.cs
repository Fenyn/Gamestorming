using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.Spellcasting;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>Persistent replacements of existing spell slots, using executable game spells.</summary>
public static partial class FreeplaySpellbook
{
    private static readonly string[] UtilityIds = ["feat-haunting-hymn", "feat-caustic-blast", "feat-void-warp"];
    internal static List<SpellCastAction> Catalog()
    {
        PresetSpells.EnsureRegistered();
        var db = SpellDatabase.Instance;
        foreach (string id in UtilityIds)
            if (!db.Spells.Any(s => s.SpellId == id)) db.Spells.Add(UtilityCantrips.Get(id));
        SpellDatabase.Instance = db;
        return CantripCatalog(db).Concat(db.Spells.OfType<SpellCastAction>().Where(s => !s.SpellId.Contains("-rank-")
            && (PresetSpells.Get(s.SpellId) != null || UtilityIds.Contains(s.SpellId)) && !s.Spell.IsFocusSpell))
            .Concat(ExplorationCatalog()).Concat(CurriculumCatalog())
            .DistinctBy(BaseId).OrderBy(s => s.ActionName).ToList();
    }

    /// <summary>Whether the game can still make the spell that a save names.</summary>
    internal static bool Exists(string? id)
    {
        if (string.IsNullOrEmpty(id)) return true;
        string spell = id.Split("-rank-")[0];
        PresetSpells.EnsureRegistered();
        return PF2e.Spellcasting.Catalog.SpellCatalog.Has(spell) || PresetSpells.Get(spell) != null || UtilityIds.Contains(spell)
            || spell is Ungilded.Rules.ShatterMind.Id or Ungilded.Rules.ShatterMind.Amped || SpellDatabase.Instance.Spells.Any(known => known.SpellId == spell);
    }

    /// <summary>The catalog and the spells the hero's god grants.</summary>
    private static List<SpellCastAction> Catalog(PF2eCharacter hero)
    {
        var catalog = Catalog();
        if (RosterFeats.LessonSpell(hero) is { } taught && PF2e.Spellcasting.Catalog.SpellCatalog.TryCreate(taught, out var lesson))
            return catalog.Append(lesson).DistinctBy(BaseId).OrderBy(s => s.ActionName).ToList();
        if (Ungilded.Rules.StudiousSpells.Book(hero).ToList() is { Count: > 0 } studied)
            return catalog.Concat(studied).DistinctBy(BaseId).OrderBy(s => s.ActionName).ToList();
        if (hero.BuildChoices?.Deity is not { } god) return catalog;
        return catalog.Concat(god.GrantedSpells.Select(grant => grant.Spell).OfType<SpellCastAction>()).DistinctBy(BaseId)
            .OrderBy(s => s.ActionName).ToList();
    }

    private static List<SpellCastAction>? _exploration, _curriculum;

    /// <summary>Every school's curriculum cantrips and spells that Core implements, so any school's curriculum can be prepared.</summary>
    private static List<SpellCastAction> CurriculumCatalog()
        => _curriculum ??= PF2e.Classes.WizardSchoolCatalog.Ids.Select(PF2e.Classes.WizardSchoolCatalog.Get)
            .SelectMany(entry => entry.Branches.Prepend(entry))
            .SelectMany(entry => entry.CurriculumCantripIds.Concat(entry.CurriculumSpellIds.SelectMany(ids => ids)))
            .Distinct()
            .Select(id => PF2e.Spellcasting.Catalog.SpellCatalog.TryCreate(id, out var spell) ? spell : null)
            .Where(s => s?.Spell != null && !s.Spell.IsFocusSpell && s.Spell.Traditions is { Count: > 0 })
            .ToList()!;

    /// <summary>Core catalog spells with an exploration profile, cast on the map between nodes.</summary>
    private static List<SpellCastAction> ExplorationCatalog()
        => _exploration ??= PF2e.Spellcasting.Catalog.SpellCatalog.Ids
            .Where(id => !id.Contains("-rank-") && PF2e.Spellcasting.Exploration.ExplorationSpells.Profile(id) != null)
            .Select(PF2e.Spellcasting.Catalog.SpellCatalog.Create)
            .Where(s => s?.Spell != null && !s.Spell.IsFocusSpell && s.Spell.Traditions is { Count: > 0 })
            .ToList()!;

    /// <summary>Spells that fill empty slots by default. Exploration spells wait for the player to pick them.</summary>
    private static IEnumerable<SpellCastAction> DefaultPool()
    {
        var exploration = ExplorationCatalog().Concat(CurriculumCatalog()).Select(s => s.SpellId).ToHashSet();
        return Catalog().Where(s => !exploration.Contains(s.SpellId) || PresetSpells.Get(s.SpellId) != null);
    }

    public static void FillSlots(PF2eCharacter hero, FreeplayBuild build)
    {
        var casting = hero.Spellcasting;
        if (casting == null) return;
        var pool = DefaultPool().Where(s => s.Spell.Traditions.Contains(casting.PrimaryTradition)).ToArray();
        foreach (var spell in pool.Where(s => s.Spell.IsCantrip && !WayfarerCasting.IsGiftId(hero, s.SpellId)))
        {
            if (casting.Cantrips.Count(s => !s.Spell.IsFocusSpell) >= casting.CantripCapacity) break;
            if (casting.Cantrips.All(s => BaseId(s) != spell.SpellId)) casting.Cantrips.Add(spell);
        }
        if (casting.IsPreparedCaster) return;
        for (int rank = 1; rank <= casting.HighestSlotRank; rank++)
        {
            foreach (var spell in pool.Where(s => !s.Spell.IsCantrip && s.Spell.SpellLevel <= rank && !WayfarerCasting.IsGiftId(hero, s.SpellId)))
            {
                var assigned = Assigned(hero, rank);
                if (assigned.Count >= casting.GetMaxSlots(rank) + WayfarerCasting.ExtraKnown(hero, rank)) break;
                if (assigned.Any(s => BaseId(s) == spell.SpellId)) continue;
                var learned = WayfarerCasting.Ranked(spell, rank);
                casting.LearnSpell(learned); casting.LeveledSpells.Add(learned);
            }
        }
    }

    public static List<SpellAction> Assigned(PF2eCharacter hero, int rank) => hero.Spellcasting == null ? new()
        : (rank == 0 ? hero.Spellcasting.Cantrips : hero.Spellcasting.LeveledSpells)
            .Where(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == rank).ToList();

    public static string BaseId(SpellAction spell) => spell.Spell.IsCantrip ? NormalizeCantripId(spell.SpellId)
        : spell.SpellId.Split("-rank-")[0];

    public static List<SpellCastAction> Eligible(PF2eCharacter hero, int rank, int slot)
        => Eligible(hero, rank, slot, Catalog(hero));

    private static List<SpellCastAction> Eligible(PF2eCharacter hero, int rank, int slot,
        IReadOnlyList<SpellCastAction> catalog)
    {
        var casting = hero.Spellcasting;
        var assigned = Assigned(hero, rank);
        if (casting == null || rank < 0 || rank > casting.HighestSlotRank
            || slot < 0 || slot >= assigned.Count || WayfarerCasting.IsGift(hero, assigned[slot])) return new();
        var others = assigned.Where((_, i) => i != slot).ToArray();
        bool curriculumCantripOnly = rank == 0 && casting.SchoolSlotSchool is { } cantripSchool
            && others.Count(cantripSchool.IsCurriculumSpell) < CurriculumCantripsRequired(hero);
        return catalog
            .Where(s => !curriculumCantripOnly || casting.SchoolSlotSchool!.IsCurriculumSpell(s))
            .Where(s => (rank == 0 ? s.Spell.IsCantrip : !s.Spell.IsCantrip && s.Spell.SpellLevel <= rank)
                && !WayfarerCasting.IsGiftId(hero, s.SpellId)
                && OnSpellList(hero, s, rank)
                && FreeplayPreparation.InBook(hero, s)
                && ((rank > 0 && casting.IsPreparedCaster) || others.All(o => BaseId(o) != s.SpellId))
                && (rank == 0 || casting.SchoolSlotSchool == null || casting.SchoolSlotSchool.IsCurriculumSpell(s)
                    || others.Count(o => !casting.SchoolSlotSchool.IsCurriculumSpell(o))
                        < casting.GetMaxSlots(rank) - casting.GetSchoolBonusSlots(rank)))
            .DistinctBy(s => s.SpellId).OrderBy(s => s.ActionName).ToList();
    }

    /// <summary>Prepared cantrips that must be curriculum cantrips: one for a wizard school with a curriculum.</summary>
    public static int CurriculumCantripsRequired(PF2eCharacter hero)
        => PF2e.Classes.ArcaneSchoolFeature.Get(hero)?.CurriculumCantripSlots ?? 0;

    public static List<SpellCastAction> Pool(PF2eCharacter hero, int rank)
    {
        var catalog = Catalog(hero);
        return Enumerable.Range(0, Assigned(hero, rank).Count)
            .SelectMany(slot => Eligible(hero, rank, slot, catalog))
            .DistinctBy(s => s.SpellId).OrderBy(s => s.ActionName).ToList();
    }

    private static bool OnSpellList(PF2eCharacter hero, SpellCastAction spell, int rank)
        => spell.Spell.Traditions.Contains(hero.Spellcasting.PrimaryTradition) || RosterFeats.LessonSpell(hero) == spell.SpellId || hero.BuildChoices?.Deity?.GrantedSpells
            .Any(grant => grant.SpellRank <= rank && BaseId(grant.Spell) == spell.SpellId) == true;

    public static bool CanAssign(PF2eCharacter hero, int rank, int slot, string id)
    {
        if (rank == 0) id = NormalizeCantripId(id);
        var assigned = Assigned(hero, rank);
        return slot >= 0 && slot < assigned.Count && BaseId(assigned[slot]) != id
            && Eligible(hero, rank, slot).Any(s => s.SpellId == id);
    }

    public static bool Assign(FreeplayBuild build, PF2eCharacter hero, int rank, int slot, string id)
    {
        if (rank == 0) id = NormalizeCantripId(id);
        if (build.HeroId != hero.Id || !CanAssign(hero, rank, slot, id)) return false;
        var existing = build.Spells.Where(s => s.Rank == rank && s.Slot == slot).ToArray();
        if (existing.Length == 1 && existing[0].SpellId == id) return false;
        build.Spells.RemoveAll(s => s.Rank == rank && s.Slot == slot);
        build.Spells.Add(new(rank, slot, id)); return true;
    }

    /// <summary>Save the signature spell for a rank. Returns false when it is already the saved pick.</summary>
    public static bool SetSignature(FreeplayBuild build, int rank, string id)
    {
        if (rank < 1 || build.Signatures.Any(s => s.Rank == rank && s.SpellId == id)) return false;
        build.Signatures.RemoveAll(s => s.Rank == rank);
        build.Signatures.Add(new(rank, id)); return true;
    }

    public static void Apply(PF2eCharacter hero, FreeplayBuild build)
    {
        var casting = hero.Spellcasting;
        if (casting == null) return;
        var catalog = Catalog(hero);
        foreach (var group in build.Spells.GroupBy(p => p.Rank))
        {
            int rank = group.Key;
            var desired = Assigned(hero, rank);
            foreach (var pick in group)
            {
                string id = rank == 0 ? NormalizeCantripId(pick.SpellId) : pick.SpellId;
                if (pick.Slot < 0 || pick.Slot >= desired.Count || WayfarerCasting.IsGift(hero, desired[pick.Slot])
                    || WayfarerCasting.IsGiftId(hero, id)) continue;
                var original = catalog.FirstOrDefault(s => s.SpellId == id
                    && OnSpellList(hero, s, rank)
                    && (rank == 0 ? s.Spell.IsCantrip : !s.Spell.IsCantrip && s.Spell.SpellLevel <= rank));
                if (original == null) continue;
                SpellCastAction spell = rank == 0 ? original : WayfarerCasting.Ranked(original, rank);
                if (casting.SchoolSlotSchool is { } school && school.IsCurriculumSpell(original) && !school.IsCurriculumSpell(spell))
                    school.CurriculumSpells.Add(new LeveledSpellGrant { SpellRank = rank, Spell = spell });
                desired[pick.Slot] = spell;
            }
            if ((rank == 0 || !casting.IsPreparedCaster) && desired.Select(BaseId).Distinct().Count() != desired.Count) continue;
            if (rank > 0 && casting.SchoolSlotSchool is { } curriculum
                && desired.Count(s => !curriculum.IsCurriculumSpell(s)) > casting.GetMaxSlots(rank) - casting.GetSchoolBonusSlots(rank)) continue;
            var list = rank == 0 ? casting.Cantrips : casting.LeveledSpells;
            var replacements = list.ToList(); int slot = 0;
            for (int i = 0; i < list.Count; i++)
                if (!list[i].Spell.IsFocusSpell && list[i].Spell.SpellLevel == rank) replacements[i] = desired[slot++];
            foreach (var spell in desired) casting.LearnSpell(spell);
            if (rank > 0 && casting.IsPreparedCaster)
            {
                if (!casting.PrepareSpells(replacements)) throw new System.InvalidOperationException("Invalid spell assignment.");
            }
            else { list.Clear(); list.AddRange(replacements); }
        }
    }
}
