using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Presets;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Data;

namespace Ungilded.Freeplay;

public sealed record FreeplayRules(int RunLevelXp, int StartingLevelXp, int MaxLevel, int FeatCost, int HeroCost,
    int PotionCost, int WeaponCost, int RuneCost, int TravelRestHours, int CampRestHours, int PlayingCardCost = 1,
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
    public FreeplayRun Run => Progress.Run ?? throw new InvalidOperationException("No active run.");
    public List<PF2eCharacter> Heroes { get; } = new();
    /// <summary>The monster manual the freeplay fights read and teach. Every change is copied into
    /// <see cref="FreeplayProgress.Bestiary"/>, so the next save keeps it.</summary>
    public Knowledge.MonsterJournal Journal { get; }
    public FreeplaySession(FreeplayProgress progress, FreeplayRules rules)
    {
        Progress = progress; Rules = rules;
        Journal = Knowledge.MonsterJournal.Restore(progress.Bestiary);
        Journal.Changed += () => Progress.Bestiary = Journal.Capture();
        FreeplayAchievements.Reconcile(progress);
        if (progress.Run != null) Rebuild();
    }

    public void PrepareBuilds()
    {
        foreach (string id in Progress.Heroes.ToList()) PrepareBuild(id);
    }

    /// <summary>Fill the empty picks of one hero's build.</summary>
    public void PrepareBuild(string id)
    {
        var build = Progress.BuildFor(id);
        foreach (var slot in FreeplayOptions.Slots(id, Progress.StartingLevel, build.Instinct))
        {
            if (build.Picks.Any(p => p.Level == slot.Level && p.Slot == slot.Kind)) continue;
            if (!FreeplayOptions.HasCandidates(build, slot, Progress.Unlocked)) continue;
            var hero = PresetCharacters.BuildFreeplay(build, slot.Level);
            hero.BuildChoices.FaithRetrainingAllowed = true;
            var option = FreeplayOptions.Eligible(build, slot, hero, Progress.Unlocked).FirstOrDefault();
            if (option != null)
            {
                if (option.Id == "splinter-faith" && slot.Level > 1) build.SplinterRetrained = true;
                build.Picks.Add(new(slot.Level, slot.Kind, option.Id));
            }
        }
    }
    public void Start(int seed)
    {
        if (Progress.Run != null) throw new InvalidOperationException("An expedition is already active.");
        PrepareBuilds(); Progress.Run = FreeplayRun.Start(Progress, seed); Rebuild(); Capture();
        Notice = "";
    }
    private readonly HashSet<string> _unsavedLogged = new(StringComparer.Ordinal);
    public void Capture()
    {
        foreach (var h in Heroes) Run.Resources[h.Id] = FreeplayResources.Capture(h, _unsavedLogged);
        CaptureMounts();
    }
    public void Rebuild()
    {
        Heroes.Clear();
        EnsureWizardBooks();
        var decks = new Dictionary<Guid, PlayingCardDeck>();
        var batches = new Dictionary<Guid, PoisonBatch>();
        foreach (var build in Run.Party)
        {
            var hero = PresetCharacters.BuildFreeplay(build, Run.Level);
            if (Run.Resources.TryGetValue(hero.Id, out var state))
                state.Restore(hero, decks, batches, false,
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
        }
        if (Run.Defeated) { Capture(); return; }
        bool boss = Run.Current.Kind == FreeplayNodeKind.Boss;
        Run.Wins++;
        var earned = FreeplayAchievements.RecordVictory(Progress, boss ? Run.Current.Boss : null);
        int points = reward!.Points, xp = reward.RosterXp;
        Bank(xp, points);
        Run.Gold += reward.Gold;
        Run.Experience += reward.PartyXp;
        Notice = $"Victory · +{points} points · +{xp} roster XP";
        if (boss)
        {
            Run.Bosses++;
            UnlockBlueprint();
        }
        foreach (var achievement in earned)
            Notice += $" · Achievement: {achievement.Name} · Reward: {string.Join(", ", achievement.Rewards)}";
        Capture();
        while (Run.Level < Rules.MaxLevel && Run.Experience >= Rules.PartyXpRequired(Run.Level))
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
            int slotIndex = Array.IndexOf(new[] { FreeplayOptions.Class, FreeplayOptions.Archetype, FreeplayOptions.Skill, FreeplayOptions.General, FreeplayOptions.Fury }, draft.Slot);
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
    public bool Choose(string id, FreeplayMinorMagicChoice? magic)
        => Choose(id, magic, null);
    public bool Choose(string id, FreeplayMinorMagicChoice? magic, DamageType? evolution)
        => Choose(id, magic, evolution, null);
    public bool Choose(string id, FreeplayMinorMagicChoice? magic, DamageType? evolution, FreeplayBuild? faith)
    {
        var draft = PrepareDraft();
        if (draft == null || !draft.Options.Contains(id)) return false;
        if (id == "minor-magic" && !FreeplayMinorMagic.IsValid(magic!)) return false;
        var build = Run.Party.First(b => b.HeroId == draft.HeroId);
        if (FreeplayFaithSelections.RequiresChoice(id))
        {
            var candidate = build.Copy();
            if (faith != null) FreeplayFaithSelections.Apply(candidate, faith);
            if (FreeplayFaith.Alignment(candidate) != FreeplayFaith.Alignment(build)) return false;
            var actor = PresetCharacters.BuildFreeplay(candidate, draft.Level);
            actor.BuildChoices.FaithRetrainingAllowed = false;
            if (!FreeplayOptions.Eligible(candidate, new(draft.Level, draft.Slot), actor).Any(option => option.Id == id)) return false;
        }
        if (id == "elemental-evolution" && (!evolution.HasValue || !FreeplayInstincts.EvolutionChoices(build.InstinctChoice).Contains(evolution.Value))) return false;
        Capture(); if (id == "minor-magic") build.MinorMagic = magic!.Copy();
        if (faith != null && FreeplayFaithSelections.RequiresChoice(id)) FreeplayFaithSelections.Apply(build, faith);
        if (id == "elemental-evolution") build.ElementalEvolutionDamage = evolution;
        build.Picks.Add(new(draft.Level, draft.Slot, id));
        Run.Drafts.RemoveAt(0); Rebuild(); Capture(); PrepareDraft(); return true;
    }
    private void Bank(int xp, int points)
    {
        Progress.Bank(xp, points, Rules.StartingLevelXp, Rules.MaxLevel);
        Run.BankedExperience += xp; Run.BankedPoints += points;
    }
    private void UnlockBlueprint()
    {
        var bp = FindBlueprintReward();
        if (bp == null) return;
        if (bp.Armor) Progress.ArmorBlueprints.Add(bp.Id); else Progress.Blueprints.Add(bp.Id);
        Notice += $" · Blueprint: {bp.Name}";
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
            PresetCharacters.RefreshFreeplayCasting(hero, Run.Party.First(b => b.HeroId == hero.Id));
        }
        RestMounts();
        MarkDailyPreparations();
    }
    public bool BuyPotion()
    {
        if (!AtShop || Run.Gold < Rules.PotionCost) return false;
        Run.Gold -= Rules.PotionCost; Run.Potions++; return true;
    }
    public bool Drink(string heroId)
    {
        var hero = Heroes.FirstOrDefault(h => h.Id == heroId);
        if (Run.Defeated || Run.Potions <= 0 || hero == null || hero.Health.IsFullHealth || !CanDrink(hero)
            || Run.Current != null && !Run.CurrentResolved) return false;
        Run.Potions--; hero.Health.Heal(new Random(FreeplayRun.Mix(Run.Seed, Run.Step, Run.Potions + hero.UniqueId)).Next(1, 9));
        Capture(); return true;
    }
    public bool BuyWeapon(string heroId, string blueprintId)
    {
        var bp = FreeplayEquipment.Blueprints.First(b => b.Id == blueprintId);
        var hero = Heroes.First(h => h.Id == heroId);
        if (!AtShop || Run.Gold < Rules.WeaponCost || !FreeplayEquipment.Proficient(hero, bp.Weapon)) return false;
        if (FreeplayEquipment.IsShieldAttachment(bp.Weapon) && hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands) return false;
        Run.Gold -= Rules.WeaponCost; FreeplayEquipment.Equip(hero, bp.Weapon);
        var build = Run.Party.First(b => b.HeroId == heroId);
        if (FreeplayEquipment.IsShieldAttachment(bp.Weapon)) build.OffHand = bp.Weapon; else build.Weapon = bp.Weapon;
        Capture(); return true;
    }
    public bool BuyRune(string heroId, bool unarmed = false)
    {
        var hero = Heroes.First(h => h.Id == heroId);
        var weapon = unarmed ? hero.Equipment.EnsureUnarmedAttack()
            : hero.Equipment.MainHandWeapon is PlayingCardWeapon card ? card.Deck.Enchantment : hero.Equipment.MainHandWeapon;
        if (!AtShop || Run.Level < 2 || Run.Gold < Rules.RuneCost || weapon == null || weapon.PotencyBonus >= 1 && weapon.Striking != StrikingRuneLevel.None) return false;
        if (weapon.PotencyBonus == 0) weapon.PotencyBonus = 1;
        else if (Run.Level >= 4) weapon.Striking = StrikingRuneLevel.Striking;
        else return false;
        Run.Gold -= Rules.RuneCost; Capture(); return true;
    }
    public bool BuyOffHand(string heroId)
    {
        var hero = Heroes.First(h => h.Id == heroId);
        if (!AtShop || Run.Gold < Rules.WeaponCost || hero.Equipment.MainHandWeapon?.Hands == HandRequirement.TwoHands) return false;
        var dagger = PF2e.Import.GameDataLoader.FindEquipment("dagger")?.ToWeaponDefinition();
        if (dagger == null) return false;
        hero.Equipment.StowShield(hero); hero.Equipment.StowOffHand();
        if (!hero.Equipment.DrawOffHand(dagger)) return false;
        Run.Gold -= Rules.WeaponCost;
        Run.Party.First(b => b.HeroId == heroId).OffHand = "dagger";
        Capture(); return true;
    }
    public bool Retrain(string heroId, string optionId)
        => Retrain(heroId, optionId, null);
    public bool Retrain(string heroId, string optionId, FreeplayMinorMagicChoice? magic)
        => Retrain(heroId, optionId, magic, null);
    public bool Retrain(string heroId, string optionId, FreeplayMinorMagicChoice? magic, DamageType? evolution)
        => Retrain(heroId, optionId, magic, evolution, null);
    public bool Retrain(string heroId, string optionId, FreeplayMinorMagicChoice? magic, DamageType? evolution, FreeplayBuild? faith)
    {
        if (Run.Current?.Kind != FreeplayNodeKind.Retraining || !Run.CurrentResolved || Run.Drafts.Count > 0) return false;
        var build = Run.Party.First(b => b.HeroId == heroId);
        if (build.Picks.Count == 0) return false;
        var old = build.Picks[^1]; var candidate = build.Copy(); candidate.Picks.RemoveAt(candidate.Picks.Count - 1);
        if (faith != null && FreeplayFaithSelections.RequiresChoice(optionId)) FreeplayFaithSelections.Apply(candidate, faith);
        if (optionId == "splinter-faith") candidate.SplinterRetrained = true;
        var hero = PresetCharacters.BuildFreeplay(candidate, old.Level);
        hero.BuildChoices.FaithRetrainingAllowed = true;
        if (!FreeplayOptions.Eligible(candidate, new(old.Level, old.Slot), hero).Any(o => o.Id == optionId)) return false;
        if (optionId == "minor-magic" && !FreeplayMinorMagic.IsValid(magic!)) return false;
        if (optionId == "elemental-evolution" && (!evolution.HasValue || !FreeplayInstincts.EvolutionChoices(build.InstinctChoice).Contains(evolution.Value))) return false;
        Capture(); if (optionId == "minor-magic") build.MinorMagic = magic!.Copy();
        if (FreeplayFaithSelections.RequiresChoice(optionId)) FreeplayFaithSelections.Apply(build, candidate);
        if (optionId == "elemental-evolution") build.ElementalEvolutionDamage = evolution;
        build.Picks[^1] = old with { Option = optionId }; Rebuild(); Capture();
        Continue(); Notice = "Retraining complete"; return true;
    }
    public string Finish(bool returned)
    {
        if (returned && (Run.Current?.Kind != FreeplayNodeKind.Exit || !Run.CurrentResolved))
            throw new InvalidOperationException("Return requires an exit node.");
        if (!returned && !Run.Defeated) throw new InvalidOperationException("The expedition is still active.");
        if (returned) Bank(80, 2 + Run.Gold / 25);
        return Close(returned ? "Returned" : "Defeated");
    }
    /// <summary>End the expedition at once, as a defeat does: roster XP and points banked so far are
    /// kept; run gold and equipment are lost.</summary>
    public string Abandon()
    {
        if (Progress.Run == null) throw new InvalidOperationException("There is no expedition to abandon.");
        return Close("Abandoned");
    }
    private string Close(string outcome)
    {
        string summary = $"{outcome} · Day {Run.Day} · {Run.Wins} victories · {Run.Bosses} bosses\n"
            + $"Roster XP +{Run.BankedExperience} · Points +{Run.BankedPoints}";
        Progress.Run = null; Heroes.Clear(); SeatParty(); PrepareBuilds(); return Notice = summary;
    }
    private bool AtShop => !Run.Defeated && Run.CurrentResolved && Run.Current?.Kind == FreeplayNodeKind.Merchant;
}
