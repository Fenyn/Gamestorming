using System.Linq;
using Godot;
using PF2e.Classes;
using PF2e.Spellcasting.Catalog;
using PF2e.Spellcasting.Prepared;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

/// <summary>Wizard integration checks: slots, curricula, old saves, bonded item, camp book and the thesis prep flows.</summary>
public partial class FreeplaySpike
{
    private void CheckWizardIntegration()
    {
        Check("Wizard has no level 1 class feat slot", !FreeplayOptions.Slots("fenwick", 6)
            .Any(s => s.Level == 1 && s.Kind == FreeplayOptions.Class));
        var slotMismatches = FreeplayRoster.All.Select(h => h.Class).Distinct().Where(cls =>
        {
            string file = System.IO.Path.Combine(Ungilded.Autoload.DataManager.ResolvePackPath(), "classes", cls.ToLowerInvariant() + ".json");
            using var doc = System.Text.Json.JsonDocument.Parse(System.IO.File.ReadAllText(file));
            var packLevels = doc.RootElement.GetProperty("system").GetProperty("classFeatLevels").GetProperty("value")
                .EnumerateArray().Select(e => e.GetInt32()).Where(l => l <= 20);
            var hero = FreeplayRoster.All.First(h => h.Class == cls).Id;
            var slotLevels = FreeplayOptions.Slots(hero, 20).Where(s => s.Kind == FreeplayOptions.Class).Select(s => s.Level);
            return !packLevels.SequenceEqual(slotLevels);
        }).ToList();
        Check($"Class feat slot levels match each class pack{(slotMismatches.Count > 0 ? $" (wrong: {string.Join(", ", slotMismatches)})" : "")}",
            slotMismatches.Count == 0);
        var oldSave = new FreeplayBuild { HeroId = "flick", Picks = new() { new FreeplayPick(1, FreeplayOptions.Class, "reach-spell"),
            new FreeplayPick(2, FreeplayOptions.Class, "cantrip-expansion") } };
        Check("Old Sorcerer save drops its level 1 class pick and keeps the rest", FreeplayPickRepair.Repair(oldSave) == 1
            && oldSave.Picks.Single().Level == 2);

        var catalog = FreeplaySpellbook.Catalog().Select(s => s.SpellId).ToHashSet();
        var missing = WizardSchoolCatalog.Ids.Select(WizardSchoolCatalog.Get).SelectMany(e => e.Branches.Prepend(e))
            .SelectMany(e => e.CurriculumCantripIds.Concat(e.CurriculumSpellIds.Take(3).SelectMany(ids => ids)))
            .Distinct().Where(id => SpellCatalog.Has(id) && !catalog.Contains(id)).ToList();
        Check($"Every school's curriculum spells are in the freeplay catalog{(missing.Count > 0 ? $" (missing {string.Join(", ", missing)})" : "")}",
            missing.Count == 0);

        var plain = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick" }, 3);
        var expanded = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick",
            Picks = new() { new FreeplayPick(2, FreeplayOptions.Class, "cantrip-expansion") } }, 3);
        Check("Wizard prepares 5 cantrips plus the curriculum cantrip, 2 more with Cantrip Expansion",
            plain.Spellcasting.Cantrips.Count == 6 && expanded.Spellcasting.Cantrips.Count == 8);
        var school = plain.Spellcasting.SchoolSlotSchool!;
        int only = plain.Spellcasting.Cantrips.Count(school.IsCurriculumSpell) == 1
            ? plain.Spellcasting.Cantrips.FindIndex(school.IsCurriculumSpell) : -1;
        Check("The last curriculum cantrip can only be replaced by a curriculum cantrip", only >= 0
            && FreeplaySpellbook.Eligible(plain, 0, only).All(school.IsCurriculumSpell));

        string legacyPath = ProjectSettings.GlobalizePath("user://wizint_legacy_save.json");
        var legacy = new FreeplayProgress { StartingLevel = 6 };
        legacy.Unlocked.Add("spell-penetration");
        legacy.BuildFor("fenwick").Picks.AddRange(new[] { new FreeplayPick(1, FreeplayOptions.Class, "reach-spell"),
            new FreeplayPick(6, FreeplayOptions.Class, "spell-penetration"), new FreeplayPick(4, FreeplayOptions.Class, "advanced-school-spell"),
            new FreeplayPick(2, FreeplayOptions.Class, "widen-spell-fenwick") });
        var store = new FreeplaySave(legacyPath);
        store.Write(legacy);
        FreeplayProgress? loaded = null;
        try { loaded = store.Load(); } catch (System.Exception) { }
        Check("An old save drops legacy and level 1 wizard picks and keeps the rest", loaded != null
            && loaded.BuildFor("fenwick").Picks.Select(p => p.Option).SequenceEqual(new[] { "widen-spell-fenwick" })
            && !loaded.Unlocked.Contains("spell-penetration"));
        System.IO.File.Delete(legacyPath);

        var camp = new FreeplaySession(new FreeplayProgress { StartingLevel = 3 }, Rules);
        var campBook = camp.CampWizardBook("fenwick");
        var removable = campBook?.Book.Spells.FirstOrDefault();
        Check("Camp spellbook: a free pick can be taken back and spent again", removable != null
            && camp.CampRemoveFromSpellbook("fenwick", removable) && camp.CampGrantableSpells("fenwick").Any(s => s.SpellId == removable)
            && camp.CampAddToSpellbook("fenwick", removable) && camp.Progress.BuildFor("fenwick").WizardBook!.Spells.Contains(removable));
        camp.Start(2611);
        Check("A run starts with the camp spellbook", camp.Run.Party.First(b => b.HeroId == "fenwick").WizardBook!.Spells
            .SequenceEqual(camp.Progress.BuildFor("fenwick").WizardBook!.Spells));
        var bondHero = camp.Heroes.First(h => h.Id == "fenwick");
        var bondItem = FreeplayWizardChassis.BondCandidates(bondHero).LastOrDefault();
        Check("The bonded item is chosen during daily preparations", bondItem != null && camp.SetBondedItem("fenwick", bondItem.ItemId)
            && PF2e.RuleEvents.Features.WizardBondedItem.Get(camp.Heroes.First(h => h.Id == "fenwick"))?.ItemId == bondItem.ItemId);
        camp.Abandon();

        CheckStaffNexusFlow();
        CheckExperimentalSpellshapingFlow();
        CheckSplitSlotFlow();
    }

    private FreeplaySession WizardRun(int level, string thesis, int seed, params FreeplayPick[] picks)
    {
        var progress = new FreeplayProgress { StartingLevel = level };
        var build = progress.BuildFor("fenwick");
        build.Wizard = new FreeplayWizardChoice { Thesis = thesis };
        build.Picks.AddRange(picks);
        var session = new FreeplaySession(progress, Rules);
        session.Start(seed);
        return session;
    }

    private static PF2e.Core.PF2eCharacter Fenwick(FreeplaySession session) => session.Heroes.First(h => h.Id == "fenwick");

    private void CheckStaffNexusFlow()
    {
        var session = WizardRun(3, "staff-nexus", 2621);
        int rankTwo = Fenwick(session).Spellcasting.LeveledSpells.Count(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == 2);
        Check("Staff Nexus: expending a rank 2 spell at preparations gives 2 charges", session.SetStaffCharge("fenwick", 2)
            && StaffNexusFeature.Get(Fenwick(session))?.Staff(Fenwick(session))?.Charges == 2
            && Fenwick(session).Spellcasting.LeveledSpells.Count(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == 2) == rankTwo - 1);
        var hero = Fenwick(session);
        System.Collections.Generic.List<SpellEntryView> entries;
        using (session.Exploration.Enter()) entries = SpellEntryFactory.GetSpellEntries(hero, (_, _) => new TargetingPlan());
        var staff = entries.Where(e => e.SpellId.EndsWith("@staff")).ToList();
        Check("Staff Nexus: the staff's cantrip and spell are in the Spells menu", staff.Any(e => e.IsCantrip && e.SlotsText == "staff") && staff.Any(e => !e.IsCantrip && e.SlotsText == "staff 2"));
        session.Abandon();
    }

    private void CheckExperimentalSpellshapingFlow()
    {
        var session = WizardRun(4, "experimental-spellshaping", 2631);
        var options = FreeplayWizardChassis.DailySpellshapeOptions(4, session.Run.Party.First(b => b.HeroId == "fenwick"));
        Check("Experimental Spellshaping: the daily list leaves out the thesis's first feat", options.Count > 0
            && options.All(o => o.Id != FreeplayWizardChassis.EffectiveOption(null, FreeplayWizardChassis.SpellshapeOptions())));
        Check("Experimental Spellshaping: a daily feat is granted by default", Fenwick(session).Features.ActiveFeatures
            .OfType<ExperimentalSpellshapingFeature>().FirstOrDefault()?.DailyFeatFor(Fenwick(session)) != null);
        var other = options.Skip(1).FirstOrDefault() ?? options.FirstOrDefault();
        string? Today() => Fenwick(session).Features.ActiveFeatures.OfType<ExperimentalSpellshapingFeature>().FirstOrDefault()
            ?.DailyFeatFor(Fenwick(session))?.FeatureId;
        Check("Experimental Spellshaping: the daily feat is chosen at daily preparations", other != null
            && session.SetDailySpellshape("fenwick", other.Id) && Today() == other.Factory().FeatureId);
        session.Travel(session.Run.Frontier[0].Id);
        var first = options.First();
        Check("Experimental Spellshaping: the daily feat is locked once time passes", !session.SetDailySpellshape("fenwick", first.Id));
        session.Run.CurrentResolved = true; session.Run.Continue();
        session.Rest(false);
        bool open = session.PreparationOpen, set = open && session.SetDailySpellshape("fenwick", first.Id);
        Check($"Experimental Spellshaping: a rest reopens the daily feat choice (open {open}, set {set}, today {Today()}, wanted {first.Factory().FeatureId})",
            set && Today() == first.Factory().FeatureId);
        session.Abandon();
    }

    private void CheckSplitSlotFlow()
    {
        var session = WizardRun(6, "spell-blending", 2641, new FreeplayPick(6, FreeplayOptions.Class, "split-slot"));
        var hero = Fenwick(session);
        var feature = hero.Features.FindFeatureAs<PF2e.RuleEvents.Features.SplitSlotFeature>();
        var first = FreeplaySpellbook.Assigned(hero, 1).FirstOrDefault();
        var second = first == null ? null : PreparedSpellbook.PreparableAt(hero.Spellcasting, 1)
            .FirstOrDefault(s => FreeplaySpellbook.BaseId(s) != FreeplaySpellbook.BaseId(first));
        Check("Split Slot: a rank 1 slot holds a second spellbook spell", feature != null && second != null
            && session.SetSplitSlot("fenwick", 1, 0, second.SpellId) && feature.Current(Fenwick(session)) != null
            && FreeplayPreparation.Slots(Fenwick(session), 1).Count == Fenwick(session).Spellcasting.GetMaxSlots(1) + 1);
        Check("Split Slot: clearing the split restores the slot count", session.SetSplitSlot("fenwick", 1, 0, null)
            && FreeplayPreparation.Slots(Fenwick(session), 1).Count == Fenwick(session).Spellcasting.GetMaxSlots(1));
        session.Abandon();
    }
}
