using System;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.Presets;
using PF2e.Core;

namespace Ungilded.Dev;

public partial class FreeplaySpike : SpikeBase
{
    [Export] public PackedScene FreeplayScene { get; set; } = null!;
    [Export] public string SavePath { get; set; } = "";
    [Export] public string ShotPath { get; set; } = "";
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);
    protected override async Task RunSpikeAsync(DataManager data)
    {
        if (OS.GetEnvironment("UNGILDED_CLERIC_INFUSION_ONLY") == "1")
        {
            CheckClericInfusionAccess(); await CheckClericExclusionPrompt(); CheckClericTreatment(); return;
        }
        if (OS.GetEnvironment("UNGILDED_WIZARD_PREP_ONLY") == "1") { await CheckWizardPreparationAsync(); return; }
        if (OS.GetEnvironment("UNGILDED_DISEASES_ONLY") == "1") { await DiseaseChecks(data); return; }
        if (OS.GetEnvironment("UNGILDED_SALVE_ONLY") == "1") { await SalveChecks(); return; }
        await CheckWizardPreparationAsync();
        CheckWizardChassis();
        CheckMinorMagicRunChoices();
        CheckBarbarianCompletion();
        CheckClericFoundations();
        CheckClericDomains();
        CheckClericDoctrines();
        CheckEmblazonArmament();
        CheckClericChannelAccess();
        CheckClericInfusionAccess();
        CheckClericTreatment();
        CheckSacredGround();
        CheckClericAlternateAccess();
        CheckClericSharedAccess();
        CheckClericFaith();
        CheckClericFaithCompletion();
        await CheckFalseFaithAsync();
        await CheckClericExclusionPrompt();
        CheckSorcererBloodlineSave();
        CheckRogueEquipmentPersistence();
        CheckAnticipateAmbushTravel();
        CheckCombatRewardPreviews();
        CheckPartyLevelCurve();
        await CheckExplorationSpellsAsync();
        CheckLastingSpellSave();
        foreach (var option in FreeplayOptions.All)
        {
            string rules = option.Description;
            Check($"{option.Id} has readable rules", !string.IsNullOrWhiteSpace(rules)
                && !rules.Contains("authored class feat", StringComparison.OrdinalIgnoreCase)
                && !rules.Contains("rules card", StringComparison.OrdinalIgnoreCase)
                && !rules.Contains("@UUID[") && !rules.Contains("@Check[")
                && !rules.Contains("<p>") && !rules.Contains("<strong>"));
        }
        string nimbleDodge = FreeplayOptions.Find("nimble-dodge").Description;
        Check("Nimble Dodge states reaction, trigger, bonus and duration", nimbleDodge.Contains("Reaction")
            && nimbleDodge.Contains("creature attacks") && nimbleDodge.Contains("+2 circumstance AC")
            && nimbleDodge.Contains("against that attack") && nimbleDodge.Contains("encumbered"));
        Check("Reflexive Shield describes both the save bonus and its Shield Block trigger", FreeplayOptions.Find("reflexive-shield").Description.Contains("Reflex saves")
            && FreeplayOptions.Find("reflexive-shield").Description.Contains("regardless of damage type"));
        var progress = new FreeplayProgress();
        Check("six starter classes", progress.Heroes.SetEquals(new[] { "player", "arkus", "elara", "flick", "fenwick", "tharr" }));
        Check("one character per class", FreeplayRoster.All.Select(h => h.Class).Distinct().Count() == FreeplayRoster.All.Count);
        foreach (var h in FreeplayRoster.All)
        {
            var build = new FreeplayBuild { HeroId = h.Id, Weapon = h.Weapon };
            foreach (int level in new[] { 1, 2, 5, 10 })
            {
                var hero = PresetCharacters.BuildFreeplay(build, level);
                Check($"{h.Class} level {level}: HP and class, no preset feats", hero.Stats.Level == level && hero.Health.MaxHP > 0
                    && hero.Features.ChosenFeats.Count == 0 && hero.Features.FreeArchetypeFeats.Count == 0);
            }
        }
        foreach (string casterId in new[] { "fenwick", "flick" })
        {
            var build = new FreeplayBuild { HeroId = casterId,
                Picks = new() { new FreeplayPick(2, FreeplayOptions.Class, "cantrip-expansion") } };
            var expanded = PresetCharacters.BuildFreeplay(build, 3);
            build.Picks.Clear();
            var baseline = PresetCharacters.BuildFreeplay(build, 3);
            Check($"{casterId} Cantrip Expansion adds two character-owned slots",
                expanded.Spellcasting.CantripCapacity == baseline.Spellcasting.CantripCapacity + 2);
            int school = PF2e.Classes.ArcaneSchoolFeature.Get(baseline)?.CurriculumCantripSlots ?? 0;
            Check($"{casterId} reconfiguration restores base cantrip capacity",
                baseline.Spellcasting.CantripCapacity == baseline.Spellcasting.Sources.Sum(s => s.CantripsKnown) + school
                && expanded.Spellcasting.Sources.Sum(s => s.CantripsKnown) + school == baseline.Spellcasting.CantripCapacity);
        }
        var session = new FreeplaySession(progress, Rules);
        session.Start(1701);
        Check("four-player party starts at level one", session.Heroes.Count == 4 && session.Heroes.All(h => h.Stats.Level == 1));
        var duplicate = new FreeplayProgress { Party = new() { "player", "player", "elara", "tharr" } };
        bool rejected = false;
        try { FreeplayRun.Start(duplicate, 1); } catch (InvalidOperationException) { rejected = true; }
        Check("duplicate party rejected", rejected);
        var originalNodes = session.Run.Frontier.ToArray();
        session.Run.GenerateFrontier();
        Check("frontier stable", originalNodes.SequenceEqual(session.Run.Frontier));
        Check("invalid destinations spend no time", !session.Travel(-100) && session.Run.Hours == 0);

        var first = session.Run.Frontier.First(n => n.Kind == FreeplayNodeKind.Battle);
        session.Travel(first.Id);
        var setup = FreeplayEncounters.Build(data, session.Run, session.Heroes);
        Check("generated combat has four heroes and enemies", setup.Party.Count == 4 && setup.Enemies.Count > 0);
        Check("unresolved battle blocks travel", !session.Run.Continue() && !session.Travel(first.Id));
        session.Heroes[0].Health.SetCurrentHP(2);
        session.ResolveCombat(true);
        Check("victory banks roster progress without changing starting level", progress.Points == 1 && progress.StartingLevel == 1 && progress.Experience == 40);
        int points = progress.Points;
        session.ResolveCombat(true);
        Check("repeated completion cannot duplicate rewards", progress.Points == points);
        Check("first victory raises the party to level two", session.Run.Level == 2 && session.Run.Experience == 0
            && progress.StartingLevel == 1 && session.Heroes.All(h => h.Stats.Level == 2));
        Check("leveling preserves missing HP", session.Heroes[0].Health.CurrentHP < session.Heroes[0].Health.MaxHP);
        Check("draft blocks travel", session.PrepareDraft() != null && !session.Run.Continue());
        var draftStore = new FreeplaySave(ProjectSettings.GlobalizePath(SavePath));
        draftStore.Write(progress);
        var draftReload = new FreeplaySession(draftStore.Load(), Rules);
        Check("reload preserves exact draft offer", draftReload.PrepareDraft()!.Options.SequenceEqual(session.PrepareDraft()!.Options));

        bool sawLocked = false;
        while (session.PrepareDraft() is { } draft)
        {
            var options = draft.Options.ToArray();
            Check("draft has one to three distinct choices", options.Length is >= 1 and <= 3 && options.Distinct().Count() == options.Length);
            Check("draft cannot reroll", options.SequenceEqual(session.PrepareDraft()!.Options));
            Check("choice outside offer rejected", !session.Choose("does-not-exist"));
            string pick = options.FirstOrDefault(o => !progress.Unlocked.Contains(o)) ?? options[0];
            bool locked = !progress.Unlocked.Contains(pick); sawLocked |= locked;
            session.Choose(pick, pick == "minor-magic" ? FreeplayMinorMagic.Default() : null);
            Check("temporary picks do not become permanent unlocks", !locked || !progress.Unlocked.Contains(pick));
        }
        Check("draft can offer locked options", sawLocked);
        Check("build choices survive reconstruction", session.Run.Party.All(b =>
            b.Picks.All(p => session.Heroes.First(h => h.Id == b.HeroId).Features.ActiveFeatures.Any(f => f.FeatureId.Replace('_','-') == p.Option))));
        Check("retraining outside node rejected", !session.Retrain("player", "lunge"));
        Check("shop purchase outside node rejected", !session.BuyPotion());
        session.Run.Continue();
        int day = session.Run.Day; int hours = session.Run.Hours;
        session.Rest(false);
        Check("rest restores resources and advances time", session.Run.Hours == hours + 8 && session.Heroes.All(h => h.Health.IsFullHealth));

        // Force authored node kinds to exercise their services without depending on map luck.
        int blueprintsBefore = progress.Blueprints.Count + progress.ArmorBlueprints.Count;
        var equipmentBeforeTreasure = session.Run.Party.Select(b => (b.Weapon, b.Armor, b.OffHand)).ToArray();
        Enter(session, FreeplayNodeKind.Treasure, 700);
        Check("weapon or armor blueprint granted without equipment", progress.Blueprints.Count + progress.ArmorBlueprints.Count == blueprintsBefore + 1
            && session.Run.Party.Select(b => (b.Weapon, b.Armor, b.OffHand)).SequenceEqual(equipmentBeforeTreasure));
        session.Run.Continue();
        Enter(session, FreeplayNodeKind.Merchant, 701); session.Run.Gold = 100;
        Check("gold purchases consumables", session.BuyPotion() && session.Run.Potions == 1 && session.Run.Gold == 96);
        session.Heroes[0].Health.SetCurrentHP(1);
        Check("consumable heals and is spent", session.Drink("player") && session.Heroes[0].Health.CurrentHP > 1 && session.Run.Potions == 0);
        Check("gold purchases weapon without blueprint", session.BuyWeapon("player", "greatsword") && session.Run.Party[0].Weapon == "greatsword");
        Check("two-handed purchase equips the requested weapon", session.Heroes[0].Equipment.MainHandWeapon.WeaponDef.ItemName == "Greatsword");
        Check("potency rune changes the equipped weapon", session.BuyRune("player") && session.Heroes[0].Equipment.MainHandWeapon.PotencyBonus == 1);
        int goldBeforeRune = session.Run.Gold;
        Check("striking rune requires level four", !session.BuyRune("player") && session.Run.Gold == goldBeforeRune);
        session.Run.Continue();
        Enter(session, FreeplayNodeKind.Boss, 702); session.ResolveCombat(true);
        Check("specific boss permanently unlocks reward", progress.Unlocked.Contains("quick-shield-block"));
        while (session.PrepareDraft() is { } d) session.Choose(d.Options[0], d.Options[0] == "minor-magic" ? FreeplayMinorMagic.Default() : null);
        session.Run.Continue(); Enter(session, FreeplayNodeKind.Retraining, 704);
        var retraining = session.Run.Party[0].Copy(); var replaced = retraining.Picks[^1]; retraining.Picks.RemoveAt(retraining.Picks.Count - 1);
        var replacement = FreeplayOptions.Eligible(retraining, new(replaced.Level, replaced.Slot), PresetCharacters.BuildFreeplay(retraining, replaced.Level))
            .First(o => o.Id != replaced.Option);
        int missingHp = session.Heroes[0].Health.MaxHP - session.Heroes[0].Health.CurrentHP;
        Check("retraining node changes the selected feat", session.Retrain("player", replacement.Id)
            && session.Run.Party[0].Picks[^1].Option == replacement.Id && session.Run.Current == null);
        Check("retraining preserves damage and runes", session.Heroes[0].Health.MaxHP - session.Heroes[0].Health.CurrentHP == missingHp
            && session.Heroes[0].Equipment.MainHandWeapon.PotencyBonus == 1);
        Check("retraining node cannot be reused", !session.Retrain("player", replaced.Option));
        session.Capture();

        string path = ProjectSettings.GlobalizePath(SavePath);
        var store = new FreeplaySave(path); store.Write(progress);
        var loaded = store.Load(); var resumed = new FreeplaySession(loaded, Rules);
        Check("save preserves progression and run state", loaded.Points == progress.Points && resumed.Run.Seed == session.Run.Seed
            && resumed.Run.Party[0].Weapon == "greatsword" && resumed.Run.Resources["player"].Hp == session.Run.Resources["player"].Hp);
        Check("banked unlocks survive defeat", DefeatKeepsProgress(resumed));
        progress.Bank(5000, 0, Rules.StartingLevelXp, Rules.MaxLevel);
        Check("starting level unlocks independently", progress.StartingLevel > 1 && session.Run.Level < 10);
        Enter(session, FreeplayNodeKind.Exit, 703);
        int beforeReturn = progress.Points; session.Finish(true);
        Check("return grants bonus and clears expedition", progress.Run == null && progress.Points > beforeReturn);
        Check("abandon keeps banked progress and clears expedition", AbandonKeepsProgress(session));
        CheckCastingResources();
        store.Write(progress);

        if (!Headless)
        {
            var screen = FreeplayScene.Instantiate<FreeplayDirector>();
            screen.SavePath = SavePath; AddChild(screen);
            await WaitSeconds(1);
            SaveViewportCapture(ShotPath.PathJoin("freeplay_roster.png"), new(1600, 900));
            screen.Embark(); await WaitSeconds(1);
            SaveViewportCapture(ShotPath.PathJoin("freeplay_map.png"), new(1600, 900));
            Check("rendered mode is active", screen.Session.Progress.Run != null);
            screen.GetNode<Button>("%MenuButton").ButtonPressed = true;
            screen.GetNode<Button>("%AbandonButton").EmitSignal(Button.SignalName.Pressed);
            await WaitSeconds(.3f);
            SaveViewportCapture(ShotPath.PathJoin("freeplay_menu.png"), new(1600, 900));
            screen.GetNode<Button>("%AbandonYes").EmitSignal(Button.SignalName.Pressed);
            await WaitSeconds(.5f);
            Check("Abandon run returns to party building", screen.Session.Progress.Run == null
                && screen.GetNode<Control>("%SquadAssembly").Visible);
            screen.QueueFree(); await ToSignal(GetTree(), SceneTree.SignalName.ProcessFrame);
        }
        await CheckBestiaryAsync(data);
        await CheckHeroCardMarksAsync();
        await DiseaseChecks(data);
    }

    // The files that hold these checks may be missing: .gitignore hides new files in this folder.
    partial void CheckDiseases(DataManager data, ref Task? checks);
    partial void CheckSalve(ref Task? checks);

    private Task DiseaseChecks(DataManager data) { Task? checks = null; CheckDiseases(data, ref checks); return checks ?? Task.CompletedTask; }
    private Task SalveChecks() { Task? checks = null; CheckSalve(ref checks); return checks ?? Task.CompletedTask; }

    private void CheckCastingResources()
    {
        foreach (string id in new[] { "fenwick", "tharr" })
        {
            var build = new FreeplayBuild { HeroId = id };
            var hero = PresetCharacters.BuildFreeplay(build, 3);
            for (int rank = 1; rank <= hero.Spellcasting.HighestSlotRank; rank++)
            {
                int n = rank;
                Check($"{id} has preparations for rank {rank}", hero.Spellcasting.LeveledSpells
                    .Count(s => s.Spell.SpellLevel == n && !s.Spell.IsFocusSpell) == hero.Spellcasting.GetMaxSlots(rank));
            }
            var spell = hero.Spellcasting.LeveledSpells.First(s => !s.Spell.IsFocusSpell);
            hero.Spellcasting.ConsumePreparedSpell(spell);
            hero.Spellcasting.ConsumeFocusPoint();
            var saved = FreeplayResources.Capture(hero);
            var rebuilt = PresetCharacters.BuildFreeplay(build, 3); saved.Restore(rebuilt);
            Check($"{id} rebuild preserves spent preparations", rebuilt.Spellcasting.LeveledSpells.Count == hero.Spellcasting.LeveledSpells.Count);
            Check($"{id} rebuild preserves focus", rebuilt.Spellcasting.CurrentFocusPoints == hero.Spellcasting.CurrentFocusPoints);
        }
    }
    private static void Enter(FreeplaySession session, FreeplayNodeKind kind, int id)
    {
        session.Run.Frontier = new() { new(id, kind, 3, "forest", "iron") };
        session.Travel(id);
    }
    private static bool AbandonKeepsProgress(FreeplaySession session)
    {
        var p = session.Progress; session.Start(77);
        int points = p.Points, xp = p.Experience, blueprints = p.Blueprints.Count;
        session.Abandon();
        return p.Run == null && p.Points == points && p.Experience == xp && p.Blueprints.Count == blueprints
            && session.Notice.StartsWith("Abandoned");
    }
    private static bool DefeatKeepsProgress(FreeplaySession session)
    {
        var p = session.Progress; int points = p.Points, xp = p.Experience, blueprints = p.Blueprints.Count;
        session.Run.Current = new(999, FreeplayNodeKind.Battle, 3, "forest", "iron");
        session.Run.CurrentResolved = false; session.ResolveCombat(false); session.Finish(false);
        return p.Run == null && p.Points == points && p.Experience == xp && p.Blueprints.Count == blueprints;
    }
}
