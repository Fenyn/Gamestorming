using System;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.Actions;
using PF2e.Classes;
using PF2e.Spellcasting.Prepared;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private async Task CheckWizardPreparationAsync()
    {
        CheckWizardIntegration();
        var level1 = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick" }, 1);
        var book = FreeplayPreparation.Default(level1);
        var tally = FreeplayPreparation.Tally(book, level1);
        Check("Wizard default spellbook fits the level 1 allowance", tally.Fits && book.Cantrips.Count == WizardSpellbookRules.StartingCantrips
            && tally.GeneralUsed + tally.CurriculumUsed.Sum() == book.Spells.Count && book.Spells.Count >= 4);
        var curriculum = FreeplayPreparation.CurriculumCantrips(level1).Select(s => s.SpellId).ToHashSet();
        Check("Wizard spellbook holds only book spells and curriculum cantrips", level1.Spellcasting.Spellbook
            .All(s => FreeplayPreparation.Contains(book, s.SpellId) || curriculum.Contains(s.SpellId)));
        Check("One prepared cantrip is a curriculum cantrip", curriculum.Count == 0
            || level1.Spellcasting.Cantrips.Any(c => curriculum.Contains(c.SpellId)));

        var level3 = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "fenwick" }, 3);
        var casting = level3.Spellcasting;
        Check("Every wizard preparation comes from the spellbook", casting.LeveledSpells.Where(s => !s.Spell.IsFocusSpell)
            .All(s => PreparedSpellbook.SpellbookBase(casting, s) != null));
        Check("Wizard slots are full at level 3", Enumerable.Range(1, casting.HighestSlotRank)
            .All(r => FreeplaySpellbook.Assigned(level3, r).Count == casting.GetMaxSlots(r)));
        Check("Wizard slot choices come from the spellbook", FreeplaySpellbook.Eligible(level3, 1, 0)
            .All(s => FreeplayPreparation.InBook(level3, s) && casting.Spellbook.Any(b => FreeplaySpellbook.BaseId(b) == s.SpellId)));

        var progress = new FreeplayProgress { StartingLevel = 3 };
        var session = new FreeplaySession(progress, Rules);
        session.Start(2601);
        var run = session.Run;
        var wizard = session.Heroes.First(h => h.Id == "fenwick");
        Check("A run stores the wizard's spellbook", run.Party.First(b => b.HeroId == "fenwick").WizardBook != null);
        Check("Daily preparations are open when a run starts", session.PreparationOpen);

        string slotTwo = FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(wizard, 2)[0]);
        var rankTwo = FreeplaySpellbook.Eligible(wizard, 2, 0).First(s => s.Spell.SpellLevel == 1 && s.SpellId != slotTwo);
        Check("Prepare puts a heightened spellbook spell in a rank 2 slot", session.PrepareSpell("fenwick", 2, 0, rankTwo.SpellId)
            && FreeplaySpellbook.BaseId(FreeplaySpellbook.Assigned(session.Heroes.First(h => h.Id == "fenwick"), 2)[0]) == rankTwo.SpellId);
        var outside = FreeplaySpellbook.Catalog().FirstOrDefault(s => !s.Spell.IsCantrip && s.Spell.SpellLevel == 1
            && s.Spell.Traditions.Contains(PF2e.Data.SpellcastingTradition.Arcane) && !FreeplayPreparation.Contains(run.Party.First(b => b.HeroId == "fenwick").WizardBook!, s.SpellId));
        Check("A spell outside the spellbook cannot be prepared", outside == null || !session.PrepareSpell("fenwick", 1, 0, outside.SpellId));

        var hasBlending = wizard.Spellcasting.HasSpellBlending;
        int cantrips = wizard.Spellcasting.Cantrips.Count;
        if (hasBlending)
        {
            Check("Spell Blending trades a rank 1 slot for two cantrips", session.SetSpellBlends("fenwick", new[] { new FreeplayBlend(1, 0) })
                && session.Heroes.First(h => h.Id == "fenwick").Spellcasting.Cantrips.Count == cantrips + 2);
            Check("An illegal blend is refused", !session.SetSpellBlends("fenwick", new[] { new FreeplayBlend(1, 9) }));
        }

        wizard = session.Heroes.First(h => h.Id == "fenwick");
        var cast = wizard.Spellcasting.LeveledSpells.First(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == 2);
        wizard.Spellcasting.ConsumePreparedSpell(cast);
        session.Capture();
        var store = new FreeplaySave(ProjectSettings.GlobalizePath(SavePath));
        store.Write(progress);
        var resumed = new FreeplaySession(store.Load(), Rules);
        var loaded = resumed.Heroes.First(h => h.Id == "fenwick");
        Check("A spent preparation stays spent after save and load", loaded.Spellcasting.ConsumedPreparedSpells.Any(s => s.SpellId == cast.SpellId)
            && loaded.Spellcasting.LeveledSpells.Count(s => s.Spell.SpellLevel == 2 && !s.Spell.IsFocusSpell) == wizard.Spellcasting.LeveledSpells.Count(s => s.Spell.SpellLevel == 2 && !s.Spell.IsFocusSpell));
        Check("A heightened preparation survives save and load", loaded.Spellcasting.ConsumedPreparedSpells
            .Concat(loaded.Spellcasting.LeveledSpells).Any(s => FreeplaySpellbook.BaseId(s) == rankTwo.SpellId && s.Spell.SpellLevel == 2));

        var drain = ArcaneBondFeature.Get(loaded)?.GrantedActions.OfType<DrainBondedItemAction>().FirstOrDefault();
        System.Collections.Generic.List<SpellEntryView> entries;
        bool canDrain;
        using (resumed.Exploration.Enter())
        {
            canDrain = drain != null && drain.CanPerform(loaded);
            entries = SpellEntryFactory.GetSpellEntries(loaded, (_, _) => new TargetingPlan());
        }
        Check("Drain Bonded Item is offered after a spell is cast", canDrain && SkillActionCatalog.IdForGrantedAction(drain!) == "drain-bonded-item");
        bool fullySpent = loaded.Spellcasting.GetPreparedCount(cast) == 0;
        Check("A fully spent preparation shows as spent in the spell menu", !fullySpent
            || entries.Any(e => e.SpellId == cast.SpellId && e.SlotsText == "spent" && !e.Castable));

        Check("Preparation closes once the clock moves", resumed.Travel(resumed.Run.Frontier[0].Id) && !resumed.PreparationOpen
            && !resumed.PrepareSpell("fenwick", 1, 0, rankTwo.SpellId));
        resumed.Run.CurrentResolved = true; resumed.Run.Continue();
        resumed.Rest(false);
        var rested = resumed.Heroes.First(h => h.Id == "fenwick");
        Check("Rest refills preparations and reopens daily preparations", resumed.PreparationOpen
            && rested.Spellcasting.ConsumedPreparedSpells.Count == 0 && !DrainBondedItemAction.UsedToday(rested));

        var substitution = resumed.Run.Party.First(b => b.HeroId == "fenwick");
        var choice = FreeplayWizardChassis.Choice(substitution); choice.Thesis = "spell-substitution"; substitution.Wizard = choice;
        resumed.Capture(); resumed.Rebuild();
        var swapper = resumed.Heroes.First(h => h.Id == "fenwick");
        var swap = swapper.Spellcasting.LeveledSpells.Where(s => !s.Spell.IsFocusSpell && s.Spell.SpellLevel == 1)
            .SelectMany(p => PreparedSpellbook.PreparableAt(swapper.Spellcasting, 1).Select(o => (Prepared: p, Other: o)))
            .FirstOrDefault(pair => SpellSubstitutionRules.CanSubstitute(swapper, pair.Prepared, pair.Other));
        var prepared = swap.Prepared; var other = swap.Other;
        long before = resumed.Run.Hours * 60L + resumed.Run.PreparationMinutes;
        Check("Spell Substitution swaps a prepared spell in 10 minutes", swapper.Spellcasting.HasSpellSubstitution && other != null && prepared != null
            && resumed.SubstituteSpell("fenwick", prepared.SpellId, other.SpellId)
            && resumed.Run.Hours * 60L + resumed.Run.PreparationMinutes == before + 10
            && swapper.Spellcasting.LeveledSpells.Any(s => s.SpellId == other.SpellId));

        Enter(resumed, FreeplayNodeKind.Merchant, 2701); resumed.Run.Gold = 100;
        var learnable = resumed.LearnableSpells("fenwick").FirstOrDefault(s => !s.Spell.IsCantrip);
        if (learnable != null)
        {
            var result = resumed.LearnSpell("fenwick", learnable.SpellId, d20: 20);
            Check("Learn a Spell adds a paid spell to the book", result is { Learned: true }
                && resumed.WizardBook("fenwick")!.Learned.Contains(learnable.SpellId) && resumed.Run.Gold < 100
                && resumed.Heroes.First(h => h.Id == "fenwick").Spellcasting.Spellbook.Any(s => s.SpellId == learnable.SpellId));
        }
        resumed.Run.Level = 4; resumed.Capture(); resumed.Rebuild();
        var grant = resumed.GrantableSpells("fenwick").FirstOrDefault();
        Check("A new level gives free spellbook picks", grant != null && resumed.AddToSpellbook("fenwick", grant.SpellId)
            && FreeplayPreparation.Contains(resumed.WizardBook("fenwick")!, grant.SpellId));

        if (Headless) return;
        string directory = OS.GetEnvironment("UNGILDED_SHOT_DIRECTORY");
        if (string.IsNullOrEmpty(directory)) return;
        store.Write(new FreeplayProgress { StartingLevel = 3 });
        var screen = FreeplayScene.Instantiate<FreeplayDirector>();
        screen.SavePath = SavePath; AddChild(screen);
        await WaitSeconds(1);
        screen.ShowWizardSchool("fenwick"); await WaitSeconds(.5f);
        SaveViewportCapture(directory.PathJoin("freeplay_wizard_school.png"), new(1600, 900));
        screen.ShowWizardThesis("fenwick"); await WaitSeconds(.5f);
        SaveViewportCapture(directory.PathJoin("freeplay_wizard_thesis.png"), new(1600, 900));
        screen.ShowSpellbook("fenwick"); await WaitSeconds(.5f);
        screen.ShowCampWizardBook("fenwick"); await WaitSeconds(.5f);
        SaveViewportCapture(directory.PathJoin("freeplay_camp_wizard_book.png"), new(1600, 900));
        screen.Embark(); await WaitSeconds(.5f);
        screen.ShowPreparation("fenwick"); await WaitSeconds(.5f);
        SaveViewportCapture(directory.PathJoin("freeplay_preparation.png"), new(1600, 900));
        screen.ShowWizardSpellbook("fenwick"); await WaitSeconds(.5f);
        SaveViewportCapture(directory.PathJoin("freeplay_wizard_spellbook.png"), new(1600, 900));
        screen.Session.Abandon(); screen.QueueFree();
        await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
    }
}
