using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Presets;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Data;

namespace Ungilded.Freeplay;

public sealed record FreeplayRules(int RunLevelXp, int StartingLevelXp, int MaxLevel,
    int PotionCost, int WeaponCost, int RuneCost, int TravelRestHours, int CampRestHours,
    int[]? PartyWinsPerLevel = null)
{
    public static IReadOnlyList<int> DefaultPartyWinsPerLevel { get; } = Array.AsReadOnly(new[] { 1, 2, 3, 4, 6, 8, 10, 13, 16 });

    public int PartyXpRequired(int level)
    {
        var curve = PartyWinsPerLevel is { Length: > 0 } ? (IReadOnlyList<int>)PartyWinsPerLevel : DefaultPartyWinsPerLevel;
        return Math.Max(1, RunLevelXp / 2) * Math.Max(1, curve[Math.Clamp(level - 1, 0, curve.Count - 1)]);
    }

    public (int Level, int Experience) ProjectPartyLevel(int level, int experience, int gain)
        => FreeplayCombatReward.ProjectLevel(level, experience, gain, MaxLevel, PartyXpRequired);
}

/// <summary>Owns run mutations independently of the scene and combat presentation.</summary>
public sealed partial class FreeplaySession
{
    public FreeplayProgress Progress { get; }
    public FreeplayRules Rules { get; }
    public FreeplayHeroState HeroState { get; }
    public FreeplayRun Run => Progress.Run ?? throw new InvalidOperationException("No active run.");
    public List<PF2eCharacter> Heroes { get; } = new();
    /// <summary>The monster manual the freeplay fights read and teach. Every change is copied into
    /// <see cref="FreeplayProgress.Bestiary"/>, so the next save keeps it.</summary>
    public Knowledge.MonsterJournal Journal { get; }
    public FreeplaySession(FreeplayProgress progress, FreeplayRules rules, TripRules? trip = null, Action<string>? log = null)
    {
        Progress = progress; Rules = rules; Trip = trip; HeroState = new(progress, rules);
        FreeplayRoster.Seat(progress.Own);
        Journal = Knowledge.MonsterJournal.Restore(progress.Bestiary);
        Journal.Changed += () => Progress.Bestiary = Journal.Capture();
        FreeplayAchievements.Reconcile(progress);
        // The load of a save can come before the item packs are read. By now they are.
        FreeplayGearRepair.Repair(progress, log);
        if (progress.Run == null) return;
        try { SetRetraining(); Rebuild(); }
        catch (Exception e) when (trip != null) { Heroes.Clear(); RunFault = e; }
    }

    /// <summary>Why the heroes of the trip in the save could not be built, or null. All that is left to do with that trip is to end it.</summary>
    public Exception? RunFault { get; }

    /// <summary>A run offers retraining only while confirmed choices may change.</summary>
    private void SetRetraining()
    {
        Run.Retraining = Progress.RespecAllowed;
        if (Run.Dungeon is { } dungeon) dungeon.Retraining = Progress.RespecAllowed;
    }

    public void PrepareBuilds()
    {
        foreach (string id in Progress.Heroes.ToList()) PrepareBuild(id);
    }

    /// <summary>Fill the empty picks of one hero's build.</summary>
    /// <param name="open">The options to pick from, or null for those the hero has open.</param>
    public void PrepareBuild(string id, IReadOnlySet<string>? open = null)
    {
        var build = Progress.BuildFor(id);
        open ??= Progress.OpenFor(id);
        foreach (var slot in FreeplayOptions.Slots(id, HeroState.Level(id), build.Instinct))
        {
            if (build.Picks.Any(p => p.Level == slot.Level && p.Slot == slot.Kind)) continue;
            if (!FreeplayOptions.HasCandidates(build, slot, open)) continue;
            var hero = PresetCharacters.BuildFreeplay(build, slot.Level);
            hero.BuildChoices.FaithRetrainingAllowed = true;
            var option = FreeplayDefaults.Suggest(id, FreeplayOptions.Eligible(build, slot, hero, open));
            if (option != null)
            {
                if (option.Id == "splinter-faith" && slot.Level > 1) build.SplinterRetrained = true;
                build.Picks.Add(new(slot.Level, slot.Kind, option.Id));
            }
        }
    }
    /// <summary>Fill every open choice of a hero with the suggested one.</summary>
    public void Suggest(string id)
    {
        PrepareBuild(id);
        var build = Progress.BuildFor(id);
        for (int level = 2; level <= HeroState.Level(id); level++)
        {
            var (boosts, skill) = FreeplayAdvances.Suggested(build, level);
            if (boosts.Length > 0 && FreeplayAdvances.Boosts(build, level) == null) build.Boosts.Add(new(level, boosts));
            if (skill is { } increase && FreeplayAdvances.SkillIncrease(build, level) == null) build.SkillIncreases.Add(new(level, increase));
        }
    }
    /// <summary>A departure confirms every choice the party has made.</summary>
    private void CommitParty()
    {
        Progress.EnforceCommitments();
        foreach (string id in Progress.Party.Where(Progress.Heroes.Contains).ToList()) Progress.Commit(id, HeroState.Level(id), HeroState.Level(id));
    }
    public void Start(int seed)
    {
        if (Progress.Run != null) throw new InvalidOperationException("An expedition is already active.");
        CommitParty(); Progress.Run = FreeplayRun.Start(Progress, seed); Rebuild(); Capture();
        Notice = "";
    }
    private readonly HashSet<string> _unsavedLogged = new(StringComparer.Ordinal);
    public void Capture()
    {
        // A fight keeps the load up to date in its own runtime.
        if (Run.Current == null || Run.CurrentResolved) using (Exploration.Enter()) WeighParty();
        foreach (var h in Heroes) Run.Resources[h.Id] = WithoutLoad(h, FreeplayResources.Capture(h, _unsavedLogged));
        CaptureMounts();
    }
    public void Rebuild()
    {
        Heroes.Clear();
        EnsureWizardBooks();
        var batches = new Dictionary<Guid, PoisonBatch>();
        foreach (var build in Run.Party)
        {
            var hero = PresetCharacters.BuildFreeplay(build, Run.LevelOf(build.HeroId));
            if (Run.Resources.TryGetValue(hero.Id, out var state))
                state.Restore(hero, batches, false,
                    identity => Heroes.FirstOrDefault(member => PF2e.Utilities.CharacterIdentity.Get(member) == identity));
            Heroes.Add(hero);
            if (Run.Exploration.TryGetValue(hero.Id, out var activity)) PF2e.Utilities.ExplorationActivityRules.Set(hero, activity);
        }
        foreach (var hero in Heroes) if (Run.Resources.TryGetValue(hero.Id, out var saved))
        {
            PF2e.Utilities.PoisonAfflictionRules.Restore(hero, saved.Afflictions,
                identity => Heroes.FirstOrDefault(source => PF2e.Utilities.CharacterIdentity.Get(source) == identity)!);
            saved.RestoreLasting(hero, id => Heroes.FirstOrDefault(member => member.Id == id)!);
        }
        SeatParty();
        ShareFinds();
    }
    public bool Travel(int id)
    {
        int previousHours = Run.Hours;
        if (!Run.Travel(id, PF2e.Utilities.AnticipateAmbushRules.TravelTimeMultiplier(Heroes))) return false;
        AdvanceEquipmentTime(TimeSpan.FromHours(Run.Hours - previousHours));
        Notice = string.Join(" · ", ArriveWithSpells()); Capture();
        if (Run.Current!.Kind is FreeplayNodeKind.Battle or FreeplayNodeKind.Boss) return true;
        Run.CurrentResolved = true;
        if (Run.Current.Kind == FreeplayNodeKind.Treasure)
        {
            Run.Gold += 15 + Run.Threat * 5;
            UnlockBlueprint();
        }
        return true;
    }
    public void ResolveCombat(bool won)
    {
        SeatParty();
        if (Run.Current == null || Run.CurrentResolved) return;
        var reward = PreviewCombatReward(won);
        Run.CurrentResolved = true;
        if (!won) { LoseFight(); Capture(); return; }
        ClearRoom();
        using (Exploration.Enter())
        {
            // Core's RAW end of a fight: encounter-scoped applications and holds whose holder is gone end; the rest
            // (frightened, persistent damage, prone, wounded, drained and the like) runs on as time passes.
            foreach (var hero in Heroes.Where(hero => !hero.Health.IsDead)) hero.Conditions.EndEncounterConditions();
            RecoverDownedHeroes();
            MealAfterFight();
        }
        if (Run.Defeated) { Capture(); return; }
        bool boss = Run.Current.Kind == FreeplayNodeKind.Boss;
        Run.Wins++;
        var earned = FreeplayAchievements.RecordVictory(Progress, boss ? Run.Current.Boss : null);
        if (Trip != null) PayFight(reward!, boss); else Bank(reward!.RosterXp);
        Run.Gold += reward.Gold;
        Run.Experience += reward.PartyXp;
        Notice = Trip != null ? $"Victory · +{reward.PartyXp} XP" : $"Victory · +{reward.RosterXp} roster XP";
        Died = DiedInFight;
        if (Trip != null)
            foreach (string got in reward.Items.Keys.Where(GearLoot.Is).Select(Trip.ItemName).Concat(reward.Blueprint is { } plan ? [$"Blueprint: {plan.Name}"] : [])) Notice += $" · {got}";
        if (boss)
        {
            Run.Bosses++;
            if (Trip == null) UnlockBlueprint();
        }
        foreach (var achievement in earned)
            Notice += $" · Achievement: {achievement.Name} · Reward: {string.Join(", ", achievement.Rewards)}";
        ShareFinds();
        Capture();
        while (Trip == null && Run.Level < Rules.MaxLevel && Run.Experience >= Rules.PartyXpRequired(Run.Level))
        {
            Run.Experience -= Rules.PartyXpRequired(Run.Level); Run.Level++; Rebuild();
            QueueDrafts(Run.Level);
        }
        Capture();
    }
    private void QueueDrafts(int level)
    {
        for (int index = 0; index < Run.Party.Count; index++)
        {
            var build = Run.Party[index];
            foreach (var slot in FreeplayOptions.Slots(build.HeroId, level, build.Instinct).Where(s => s.Level == level))
                Run.Drafts.Add(new() { HeroId = build.HeroId, Level = level, Slot = slot.Kind });
        }
        PrepareDraft();
    }
    public FreeplayDraft? PrepareDraft()
    {
        while (Run.Drafts.Count > 0)
        {
            var draft = Run.Drafts[0];
            if (draft.Options.Length > 0) return draft;
            int index = Run.Party.FindIndex(b => b.HeroId == draft.HeroId);
            var build = Run.Party[index];
            int slotIndex = Array.IndexOf(new[] { FreeplayOptions.Class, FreeplayOptions.Archetype, FreeplayOptions.Skill, FreeplayOptions.General, FreeplayOptions.Fury, FreeplayOptions.Feature }, draft.Slot);
            var actor = PresetCharacters.BuildFreeplay(build, draft.Level);
            actor.BuildChoices.FaithRetrainingAllowed = false;
            draft.Options = FreeplayOptions.Offer(build, new(draft.Level, draft.Slot),
                actor, FreeplayRun.Mix(Run.Seed, draft.Level * 10 + index, slotIndex));
            if (draft.Options.Length > 0) return draft;
            Run.Drafts.RemoveAt(0); // Empty supported pools never fabricate choices or block travel.
        }
        return null;
    }
    public bool Choose(string id)
        => Choose(id, null);
    public bool Choose(string id, FreeplayBuild? faith)
    {
        var draft = PrepareDraft();
        if (draft == null || !draft.Options.Contains(id)) return false;
        var build = Run.Party.First(b => b.HeroId == draft.HeroId);
        if (FreeplayFaithSelections.RequiresChoice(id))
        {
            var candidate = build.Copy();
            if (faith != null) FreeplayFaithSelections.Apply(candidate, faith);
            var actor = PresetCharacters.BuildFreeplay(candidate, draft.Level);
            actor.BuildChoices.FaithRetrainingAllowed = false;
            if (!FreeplayOptions.Eligible(candidate, new(draft.Level, draft.Slot), actor).Any(option => option.Id == id)) return false;
        }
        Capture();
        if (faith != null && FreeplayFaithSelections.RequiresChoice(id)) FreeplayFaithSelections.Apply(build, faith);
        build.Picks.Add(new(draft.Level, draft.Slot, id));
        Run.Drafts.RemoveAt(0); Rebuild(); Capture(); PrepareDraft(); return true;
    }
    private void Bank(int xp)
    {
        Progress.Bank(xp, Rules.StartingLevelXp, Rules.MaxLevel);
        Run.BankedExperience += xp;
    }
    private void UnlockBlueprint()
    {
        var bp = FindBlueprintReward();
        if (bp == null) return;
        if (Run.Haul is { } haul) (bp.Armor ? haul.Armors : haul.Weapons).Add(bp.Id);
        else if (bp.Armor) Progress.ArmorBlueprints.Add(bp.Id); else Progress.Blueprints.Add(bp.Id);
        Notice += Run.Haul != null ? $" · {bp.Name}" : $" · Blueprint: {bp.Name}";
    }
    public bool Rest(bool campsite)
    {
        if (Run.Drafts.Count > 0 || Run.Defeated || (Run.Current != null && !Run.CurrentResolved)) return false;
        if (campsite && Run.Current?.Kind != FreeplayNodeKind.Camp) return false;
        Run.Hours += campsite ? Rules.CampRestHours : Rules.TravelRestHours;
        CountRest(campsite);
        AdvanceEquipmentTime(TimeSpan.FromHours(campsite ? Rules.CampRestHours : Rules.TravelRestHours));
        if (Run.Defeated) { Capture(); Notice = "Party defeated"; return true; }
        DeliverDreams();
        RestorePartyResources(TimeSpan.FromHours(campsite ? Rules.CampRestHours : Rules.TravelRestHours));
        using (Exploration.Enter()) WakeSleepers(byNightsRest: true);
        Capture(); Notice = "Rest complete"; return true;
    }
    private void RestorePartyResources(TimeSpan restDuration)
    {
        foreach (var hero in Heroes)
        {
            PF2e.Spellcasting.Exploration.ExplorationSpells.OnDailyPreparations(hero);
            PF2e.Spellcasting.Zones.Light.SpellLights.OnDailyPreparations(hero);
            PF2e.Utilities.RageExhaustionRules.Rest(hero, restDuration);
            PF2e.Utilities.SuperstitionRules.Recenter(hero, restDuration);
            // A full night's rest ends what RAW's daily rest ends (fatigued, drained and doomed down by 1, wounded at
            // full HP); freeplay's rest also restores full HP (house rule).
            using (Exploration.Enter())
                PF2e.Utilities.RestResolver.ApplyDailyRest(hero, new PF2e.Utilities.RestOptions { FullHeal = true });
            hero.Equipment.Shield?.SetCurrentShieldHP(hero.Equipment.MaxShieldHP);
            foreach (var item in PF2e.Utilities.ItemRules.Owned(hero)) if (item.Durability is { } durability) durability.Repair(durability.Structure.MaxHP);
            PF2e.Utilities.DailyPreparationRules.Prepare(hero);
            hero.CooldownTracker?.ResetDailyUses();
            var build = Run.Party.First(b => b.HeroId == hero.Id);
            PresetCharacters.RefreshFreeplayCasting(hero, build);
            Ungilded.Rules.HeroFamiliars.Prepare(hero, build.Familiar, heal: true);
        }
        RestMounts();
        MarkDailyPreparations();
    }
    public bool BuyPotion()
    {
        if (!AtShop || Run.Gold < Rules.PotionCost || !HasRoomFor(Trip?.Potion)) return false;
        Run.Gold -= Rules.PotionCost; Run.Potions++; ShareFinds(); return true;
    }
    public bool Drink(string heroId)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (Run.Defeated || Run.Potions <= 0 || hero == null || hero.Health.IsFullHealth || !CanDrink(hero)
            || Run.Current != null && !Run.CurrentResolved) return false;
        Run.Potions--; hero.Health.Heal(new Random(FreeplayRun.Mix(Run.Seed, Run.Step, Run.Potions + hero.UniqueId)).Next(1, 9));
        ShareFinds(heroId);
        Capture(); return true;
    }
    public bool BuyWeapon(string heroId, string blueprintId)
    {
        var bp = FreeplayEquipment.Blueprints.First(b => b.Id == blueprintId);
        var hero = Heroes.First(h => h.Id == heroId);
        if (!AtShop || Run.Gold < WeaponPrice(bp.Weapon) || !FreeplayEquipment.Proficient(hero, bp.Weapon)) return false;
        if (FreeplayEquipment.IsShieldAttachment(bp.Weapon) && hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands) return false;
        if (Haul != null) return BuyCopy(heroId, bp.Weapon);
        Run.Gold -= WeaponPrice(bp.Weapon); FreeplayEquipment.Equip(hero, bp.Weapon);
        var build = Run.Party.First(b => b.HeroId == heroId);
        if (FreeplayEquipment.IsShieldAttachment(bp.Weapon)) build.OffHand = bp.Weapon; else build.Weapon = bp.Weapon;
        Capture(); return true;
    }
    public bool BuyRune(string heroId, bool unarmed = false)
    {
        var hero = Heroes.First(h => h.Id == heroId);
        var weapon = unarmed ? hero.Equipment.EnsureUnarmedAttack()
            : hero.Equipment.MainHandWeapon;
        if (!AtShop || Run.Level < 2 || Run.Gold < Rules.RuneCost || weapon == null || weapon.PotencyBonus >= 1 && weapon.Striking != StrikingRuneLevel.None) return false;
        if (weapon.PotencyBonus == 0) weapon.PotencyBonus = 1;
        else if (Run.Level >= 4) weapon.Striking = StrikingRuneLevel.Striking;
        else return false;
        Run.Gold -= Rules.RuneCost; Capture(); return true;
    }
    public bool BuyOffHand(string heroId)
    {
        var hero = Heroes.First(h => h.Id == heroId);
        if (!AtShop || Run.Gold < WeaponPrice("dagger") || hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands) return false;
        var dagger = PF2e.Import.GameDataLoader.FindEquipment("dagger")?.ToWeaponDefinition();
        if (dagger == null) return false;
        FreeOffHand(heroId);
        hero = Heroes.First(h => h.Id == heroId);
        hero.Equipment.StowShield(hero); hero.Equipment.StowOffHand();
        if (!hero.Equipment.DrawOffHand(dagger)) return false;
        Run.Gold -= WeaponPrice("dagger");
        Run.Party.First(b => b.HeroId == heroId).OffHand = "dagger";
        Capture(); return true;
    }
    public bool Retrain(string heroId, string optionId)
        => Retrain(heroId, optionId, null);
    public bool Retrain(string heroId, string optionId, FreeplayBuild? faith)
    {
        if (!Progress.RespecAllowed || Run.Current?.Kind != FreeplayNodeKind.Retraining || !Run.CurrentResolved || Run.Drafts.Count > 0) return false;
        var build = Run.Party.First(b => b.HeroId == heroId);
        if (build.Picks.Count == 0) return false;
        var old = build.Picks[^1]; var candidate = build.Copy(); candidate.Picks.RemoveAt(candidate.Picks.Count - 1);
        if (faith != null && FreeplayFaithSelections.RequiresChoice(optionId)) FreeplayFaithSelections.Apply(candidate, faith);
        if (optionId == "splinter-faith") candidate.SplinterRetrained = true;
        var hero = PresetCharacters.BuildFreeplay(candidate, old.Level);
        hero.BuildChoices.FaithRetrainingAllowed = true;
        if (!FreeplayOptions.Eligible(candidate, new(old.Level, old.Slot), hero).Any(o => o.Id == optionId)) return false;
        Capture();
        if (FreeplayFaithSelections.RequiresChoice(optionId)) FreeplayFaithSelections.Apply(build, candidate);
        build.Picks[^1] = old with { Option = optionId }; Rebuild(); Capture();
        Continue(); Notice = "Retraining complete"; return true;
    }
    public string Finish(bool returned)
    {
        if (returned && (Run.Current?.Kind != FreeplayNodeKind.Exit || !Run.CurrentResolved))
            throw new InvalidOperationException("Return requires an exit node.");
        if (!returned && !Run.Defeated) throw new InvalidOperationException("The expedition is still active.");
        if (returned) Bank(80);
        return Close(returned ? "Returned" : "Defeated");
    }
    /// <summary>End the expedition at once, as a defeat does: roster XP banked so far is
    /// kept; run gold and equipment are lost.</summary>
    public string Abandon()
    {
        if (Progress.Run == null) throw new InvalidOperationException("There is no expedition to abandon.");
        return Close("Abandoned");
    }
    private string Close(string outcome)
    {
        string summary = $"{outcome} · Day {Run.Day} · {Run.Wins} victories · {Run.Bosses} bosses\n"
            + $"Roster XP +{Run.BankedExperience}";
        Progress.Run = null; Heroes.Clear(); SeatParty(); return Notice = summary;
    }
    private bool AtShop => !Run.Defeated && Run.CurrentResolved && Run.Current?.Kind == FreeplayNodeKind.Merchant;
}
