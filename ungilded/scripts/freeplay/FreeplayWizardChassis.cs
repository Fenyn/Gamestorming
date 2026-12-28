using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Actions;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.Spellcasting.Catalog;
using Ungilded.Data;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

/// <summary>A wizard's level 1 choices: arcane school and branch, arcane thesis, and the feats or staff spells they pick.</summary>
public sealed class FreeplayWizardChoice
{
    public string School { get; set; } = WizardSchoolCatalog.BattleMagic;
    public string? Branch { get; set; }
    public string Thesis { get; set; } = "spell-blending";
    /// <summary>Unified magical theory: the freeplay option id of the extra 1st-level wizard feat.</summary>
    public string? SchoolFeat { get; set; }
    /// <summary>Experimental Spellshaping: the 1st-level spellshape feat option id.</summary>
    public string? SpellshapeFeat { get; set; }
    /// <summary>Experimental Spellshaping from 4th level: today's spellshape feat option id.</summary>
    public string? DailySpellshapeFeat { get; set; }
    /// <summary>Staff Nexus: the staff's cantrip and 1st-rank spell ids.</summary>
    public string? StaffCantrip { get; set; }
    public string? StaffSpell { get; set; }
    /// <summary>Staff Nexus: rank of the prepared spell expended at daily preparations; 0 expends none.</summary>
    public int StaffChargeRank { get; set; }
    /// <summary>Arcane bond: the item id designated at daily preparations. Null bonds the main-hand weapon.</summary>
    public string? BondedItem { get; set; }

    public FreeplayWizardChoice Copy() => (FreeplayWizardChoice)MemberwiseClone();
}

/// <summary>Freeplay wiring for the Core wizard chassis (<see cref="WizardChassis"/>).</summary>
public static class FreeplayWizardChassis
{
    /// <summary>The School of Magical Technologies teaches spells the game may not use.</summary>
    private const string ClosedSchool = "magical-technologies";
    public static readonly string[] Schools = WizardSchoolCatalog.Ids.Where(id => id != ClosedSchool).ToArray();
    public static readonly string[] Theses = ArcaneThesisCatalog.All.Select(ArcaneThesisCatalog.IdOf).ToArray();
    private const string Hero = "fenwick";

    /// <summary>The saved choice with unknown ids replaced by defaults.</summary>
    public static FreeplayWizardChoice Choice(FreeplayBuild build)
    {
        var choice = build.Wizard?.Copy() ?? new FreeplayWizardChoice();
        if (!Schools.Contains(choice.School)) choice.School = WizardSchoolCatalog.BattleMagic;
        var entry = WizardSchoolCatalog.Get(choice.School);
        if (entry.FindBranch(choice.Branch) == null) choice.Branch = entry.RequiresBranch ? entry.Branches[0].Id : null;
        if (!ArcaneThesisCatalog.TryParse(choice.Thesis, out _)) choice.Thesis = "spell-blending";
        return choice;
    }

    public static ArcaneThesis Thesis(FreeplayWizardChoice choice)
        => ArcaneThesisCatalog.TryParse(choice.Thesis, out var thesis) ? thesis : ArcaneThesis.SpellBlending;

    public static PF2e.Classes.ClassDefinition Class(FreeplayBuild build, int level)
    {
        var choice = Choice(build);
        var thesis = Thesis(choice);
        var core = new WizardChassisChoice
        {
            School = choice.School, Branch = choice.Branch, Thesis = thesis,
            ResolveSpell = id => PresetSpells.Get(id) ?? (SpellCatalog.TryCreate(id, out var core) ? core : null),
            SchoolBonusFeat = Factory(choice.SchoolFeat, SchoolFeatOptions(level)),
            SpellshapeFeat = thesis == ArcaneThesis.ExperimentalSpellshaping ? Factory(choice.SpellshapeFeat, SpellshapeOptions()) : null,
            DailySpellshapeFeat = thesis == ArcaneThesis.ExperimentalSpellshaping ? Factory(choice.DailySpellshapeFeat, DailySpellshapeOptions(level, build, choice)) : null,
            StaffCantrip = thesis == ArcaneThesis.StaffNexus ? StaffSpell(choice.StaffCantrip ?? DefaultStaffCantrip, cantrip: true) : null,
            StaffSpell = thesis == ArcaneThesis.StaffNexus ? StaffSpell(choice.StaffSpell ?? DefaultStaffSpell, cantrip: false) : null,
        };
        return PresetClasses.BuildWizard(core);
    }

    /// <summary>Daily preparation steps the chassis leaves to the host: Staff Nexus charges.</summary>
    public static void Prepare(PF2eCharacter hero, FreeplayBuild build)
    {
        var nexus = StaffNexusFeature.Get(hero);
        int rank = Choice(build).StaffChargeRank;
        if (nexus == null || rank < 1 || hero.Spellcasting == null) return;
        var spell = hero.Spellcasting.LeveledSpells.LastOrDefault(s => s?.Spell != null && !s.Spell.IsFocusSpell
            && !s.Spell.IsCantrip && s.Spell.SpellLevel == rank);
        if (spell != null) nexus.Expend(hero, spell);
    }

    /// <summary>Items the wizard can designate as the bonded item: held, worn and carried items.</summary>
    public static IReadOnlyList<PF2e.Equipment.ItemInstance> BondCandidates(PF2eCharacter hero)
    {
        var equipment = hero.Equipment;
        if (equipment == null) return [];
        return new PF2e.Equipment.ItemInstance?[] { equipment.MainHandWeapon, equipment.OffHandWeapon, equipment.EquippedShield, equipment.WornArmor }
            .Concat(equipment.CarriedItems).OfType<PF2e.Equipment.ItemInstance>().DistinctBy(item => item.ItemId).ToList();
    }

    /// <summary>Arcane bond: designate the saved bonded item. Improved Familiar Attunement has no bonded item.</summary>
    public static void Bond(PF2eCharacter hero, FreeplayBuild build)
    {
        if (ArcaneBondFeature.Get(hero) == null || ImprovedFamiliarAttunementFeature.Get(hero) != null) return;
        string? id = Choice(build).BondedItem;
        if (id != null && BondCandidates(hero).FirstOrDefault(item => item.ItemId == id) is { } item)
            PF2e.RuleEvents.Features.WizardBondedItem.Set(hero, item);
    }

    /// <summary>Options the chassis grants this hero; drafts leave them out.</summary>
    public static bool Granted(PF2eCharacter hero, FreeplayOption option)
    {
        if (hero.Stats.CharacterClass?.ClassName != "Wizard") return false;
        string id = option.Factory().FeatureId;
        var school = ArcaneSchoolFeature.Get(hero)?.BonusFeatFor(hero);
        var shaping = hero.Features.ActiveFeatures.OfType<ExperimentalSpellshapingFeature>().FirstOrDefault();
        bool familiar = ImprovedFamiliarAttunementFeature.Get(hero) != null && id == PF2e.RuleEvents.Features.FamiliarFeature.Id;
        return familiar || school?.FeatureId == id || shaping?.FirstFeatFor(hero)?.FeatureId == id || shaping?.DailyFeatFor(hero)?.FeatureId == id;
    }

    // ── Feat choices ──

    private static IEnumerable<FreeplayOption> WizardClassFeats() => FreeplayOptions.All.Where(option => option.Slot == FreeplayOptions.Class
        && option.Heroes.Contains(Hero) && option.Factory().Category != FeatureCategory.ClassFeature);

    /// <summary>Unified magical theory: 1st-level wizard feats.</summary>
    public static IReadOnlyList<FreeplayOption> SchoolFeatOptions(int level) => WizardClassFeats().Where(option => option.Level == 1).ToList();

    /// <summary>Experimental Spellshaping: 1st-level spellshape wizard feats.</summary>
    public static IReadOnlyList<FreeplayOption> SpellshapeOptions() => WizardClassFeats()
        .Where(option => option.Level == 1 && ArcaneThesisCatalog.IsFirstSpellshapeChoice(option.Factory().FeatureId)).ToList();

    /// <summary>
    /// Experimental Spellshaping daily feat: spellshape wizard feats up to half the level. Empty below 4th level.
    /// With a build, feats the wizard already has (the thesis's first feat, drafted feats) are left out.
    /// </summary>
    public static IReadOnlyList<FreeplayOption> DailySpellshapeOptions(int level, FreeplayBuild? build = null, FreeplayWizardChoice? choice = null)
    {
        var owned = new HashSet<string>();
        if (build != null)
        {
            choice ??= Choice(build);
            owned.UnionWith(build.Picks.Select(pick => pick.Option));
        }
        if (choice != null && EffectiveOption(choice.SpellshapeFeat, SpellshapeOptions()) is { } first) owned.Add(first);
        return WizardClassFeats().Where(option => !owned.Contains(option.Id)
            && ArcaneThesisCatalog.IsDailySpellshapeChoice(option.Factory().FeatureId, option.Level, level)).ToList();
    }

    private static Func<CharacterFeature>? Factory(string? optionId, IReadOnlyList<FreeplayOption> options)
    {
        var option = options.FirstOrDefault(o => o.Id == optionId) ?? options.FirstOrDefault();
        return option == null ? null : option.Factory;
    }

    public static string? EffectiveOption(string? optionId, IReadOnlyList<FreeplayOption> options)
        => (options.FirstOrDefault(o => o.Id == optionId) ?? options.FirstOrDefault())?.Id;

    // ── Staff Nexus ──

    public const string DefaultStaffCantrip = "telekinetic-projectile";
    public const string DefaultStaffSpell = "force-barrage";

    private static SpellCastAction? StaffSpell(string id, bool cantrip)
    {
        var spell = PresetSpells.Get(id) ?? (SpellCatalog.TryCreate(id, out var core) ? core : null);
        if (spell?.Spell == null || spell.Spell.IsFocusSpell) return null;
        return cantrip == spell.Spell.IsCantrip && (cantrip || spell.Spell.SpellLevel == 1) ? spell : null;
    }

    /// <summary>Staff spell choices from the hero's spellbook: cantrips, or 1st-rank spells.</summary>
    public static IReadOnlyList<SpellCastAction> StaffSpellOptions(PF2eCharacter hero, bool cantrip)
    {
        var casting = hero.Spellcasting;
        if (casting == null) return [];
        var pool = cantrip ? casting.Cantrips.Concat(casting.Spellbook) : casting.Spellbook;
        return pool.OfType<SpellCastAction>().Where(s => s.Spell != null && !s.Spell.IsFocusSpell && s.Spell.IsCantrip == cantrip
                && (cantrip || s.Spell.SpellLevel == 1) && !s.SpellId.Contains(PF2e.Spellcasting.WizardSchoolDefinition.RankCopySuffix))
            .GroupBy(s => s.SpellId).Select(g => g.First()).OrderBy(s => s.ActionName).ToList();
    }

    // ── Text ──

    public static string SchoolName(string school) => WizardSchoolCatalog.Has(school) ? WizardSchoolCatalog.Get(school).DisplayName : school;

    public static string Label(FreeplayBuild build)
    {
        var choice = Choice(build);
        var entry = WizardSchoolCatalog.Get(choice.School);
        string name = entry.DisplayName.Replace("School of ", "");
        return entry.FindBranch(choice.Branch) is { } branch ? $"{name} ({branch.DisplayName})" : name;
    }

    public static string ThesisName(string thesis) => ArcaneThesisCatalog.TryParse(thesis, out var t) ? ArcaneThesisCatalog.Name(t) : thesis;

    public static string ThesisDescription(string thesis) => ArcaneThesisCatalog.TryParse(thesis, out var t) ? ArcaneThesisCatalog.Summary(t) : "";

    /// <summary>Hover for a school: school spell and curriculum for ranks 0-3, or what replaces the curriculum.</summary>
    public static string SchoolDescription(string school, string? branch = null)
    {
        var entry = WizardSchoolCatalog.Get(school);
        var definition = WizardSchoolCatalog.Definition(school, branch);
        string focus = $"School spell: {SpellName(entry.InitialSpellId)}.";
        if (!entry.HasCurriculum)
            return $"{focus} No curriculum. An extra 1st-level wizard feat, and Drain Bonded Item once per day for each spell rank.";
        var lines = new List<string> { focus, $"Curriculum cantrips: {Names(definition.CurriculumCantripIds)}." };
        for (int rank = 1; rank <= 3; rank++) lines.Add($"Rank {rank}: {Names(definition.CurriculumIdsAtRank(rank))}.");
        return string.Join("\n", lines);
    }

    public static string BranchDescription(string school, string branch)
    {
        var entry = WizardSchoolCatalog.Get(school).FindBranch(branch);
        if (entry == null) return "";
        return $"Adds cantrip {Names(entry.CurriculumCantripIds)}. Rank 1: {Names(entry.CurriculumSpellIds[0])}. Rank 2: {Names(entry.CurriculumSpellIds[1])}. Rank 3: {Names(entry.CurriculumSpellIds[2])}.";
    }

    private static string Names(IEnumerable<string> ids) => string.Join(", ", ids.Select(SpellName));

    public static string SpellName(string? id) => id != null && PresetSpells.Get(id) is { } spell ? spell.ActionName
        : id != null && SpellCatalog.TryCreate(id, out var core) ? core.ActionName
        : string.Join(' ', (id ?? "").Split('-').Select(w => w.Length == 0 ? w : char.ToUpperInvariant(w[0]) + w[1..]));

    public static bool Same(FreeplayWizardChoice a, FreeplayWizardChoice b) => a.School == b.School && a.Branch == b.Branch
        && a.Thesis == b.Thesis && a.SchoolFeat == b.SchoolFeat && a.SpellshapeFeat == b.SpellshapeFeat
        && a.DailySpellshapeFeat == b.DailySpellshapeFeat && a.StaffCantrip == b.StaffCantrip && a.StaffSpell == b.StaffSpell
        && a.StaffChargeRank == b.StaffChargeRank && a.BondedItem == b.BondedItem;

    /// <summary>A copy of the build with a new wizard choice; picks that no longer qualify are dropped.</summary>
    public static FreeplayBuild Change(FreeplayBuild build, FreeplayWizardChoice choice)
    {
        var replacement = build.Copy(); replacement.Wizard = choice.Copy();
        replacement.Picks.Clear();
        foreach (var pick in build.Picks.OrderBy(pick => pick.Level))
        {
            var actor = PresetCharacters.BuildFreeplay(replacement, pick.Level);
            if (FreeplayOptions.Eligible(replacement, new(pick.Level, pick.Slot), actor).Any(option => option.Id == pick.Option)) replacement.Picks.Add(pick);
        }
        return replacement;
    }
}
