using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Equipment;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;
namespace Ungilded.Dev;
public partial class FreeplaySpike
{
    private void CheckRogueEquipmentPersistence()
    {
        // A map-phase runtime like the session's: the hero who applies a dose is registered in it, and
        // poison time takes it as an argument.
        using var map = new EncounterRuntime();
        map.World.Registry = new CombatantRegistry();
        var build = new FreeplayBuild { HeroId = "elara", OffHand = "", Picks = [new(4, FreeplayOptions.Class, "poison-weapon")] };
        var hero = PresetCharacters.BuildFreeplay(build, 4);
        map.World.Registry.Register(hero);
        Check("Poison Weapon grants four starting doses at level four", ItemRules.Owned(hero).OfType<PoisonDose>().Count() == 4);
        Check("Starting doses can be applied before saving", new PoisonWeaponAction().ExecuteWithResultAsync(hero).GetAwaiter().GetResult() == ActionExecutionResult.Completed);
        hero.Equipment.MainHandWeapon.Durability.Damage(7); int hp = hero.Equipment.MainHandWeapon.Durability.CurrentHP;
        var saved = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(hero)))!;
        var restored = PresetCharacters.BuildFreeplay(build, 4); saved.Restore(restored);
        Check("Character and physical weapon identities survive reconstruction", CharacterIdentity.Get(hero) == CharacterIdentity.Get(restored)
            && hero.Equipment.MainHandWeapon.InstanceId == restored.Equipment.MainHandWeapon.InstanceId);
        Check("Damaged gear, remaining doses, and coatings survive JSON", restored.Equipment.MainHandWeapon.Durability.CurrentHP == hp
            && ItemRules.Owned(restored).OfType<PoisonDose>().Count() == 3 && restored.Equipment.MainHandWeapon.PoisonCoating != null);
        var coating = restored.Equipment.MainHandWeapon.PoisonCoating; DailyPreparationRules.Prepare(restored);
        Check("Restored coatings share the creator's preparation lifetime", coating?.Expired == true && ItemRules.Owned(restored).OfType<PoisonDose>().Count() == 4);

        var disguiseBuild = new FreeplayBuild { HeroId = "elara", Picks = [new(4, FreeplayOptions.Class, "scoundrels-surprise")] };
        var disguised = PresetCharacters.BuildFreeplay(disguiseBuild, 4);
        Check("Starting supplies include a basic disguise kit for Scoundrel's Surprise", DisguiseRules.HasKit(disguised));
        Check("A standard disguise takes ten minutes", DisguiseRules.Prepare(disguised, "Traveler", TimeSpan.FromMinutes(10)));
        var disguiseSave = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(disguised)))!;
        var disguiseRestore = PresetCharacters.BuildFreeplay(disguiseBuild, 4); disguiseSave.Restore(disguiseRestore);
        Check("Prepared disguises survive save and rebuild", DisguiseRules.Current(disguiseRestore)?.Identity == "Traveler");

        var holder = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 4);
        var dose = ItemRules.Owned(hero).OfType<PoisonDose>().First(); CarriedItemRules.Remove(hero, dose); CarriedItemRules.Add(holder, dose);
        var sourceState = FreeplayResources.Capture(hero); var holderState = FreeplayResources.Capture(holder);
        var newSource = PresetCharacters.BuildFreeplay(build, 4); var newHolder = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 4);
        var batches = new Dictionary<Guid, PoisonBatch>(); var decks = new Dictionary<Guid, PlayingCardDeck>();
        sourceState.Restore(newSource, decks, batches); holderState.Restore(newHolder, decks, batches);
        var sharedDose = ItemRules.Owned(newHolder).OfType<PoisonDose>().Single();
        Check("Another character cannot apply a creator-only prepared dose", !PoisonRules.CanApply(newHolder, sharedDose));
        DailyPreparationRules.Prepare(newSource); Check("New preparations expire transferred doses after party reconstruction", sharedDose.Expired);

        var poisoned = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara" }, 4);
        map.Random.EnqueueD20(1); map.Random.EnqueueDie(1);
        PoisonAfflictionRules.ExposeAsync(map, null, poisoned, PoisonCatalog.Create("giant-centipede-venom")).GetAwaiter().GetResult();
        int poisonedHP = poisoned.Health.CurrentHP;
        var poisonSave = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(poisoned)))!;
        var poisonRestore = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara" }, 4); poisonSave.Restore(poisonRestore);
        Check("Active poison stages and HP survive reconstruction without another damage tick", PoisonAfflictionRules.Capture(poisonRestore).Single().Stage == 2
            && poisonRestore.Health.CurrentHP == poisonedHP && poisonRestore.Conditions.HasCondition(PF2e.Conditions.Condition.Fatigued));
        map.Random.EnqueueD20(20); PoisonAfflictionRules.AdvanceAsync(map, poisonRestore, TimeSpan.FromSeconds(6)).GetAwaiter().GetResult();
        Check("Curing a restored poison removes its own fatigue", !poisonRestore.Conditions.HasCondition(PF2e.Conditions.Condition.Fatigued)
            && PoisonAfflictionRules.Capture(poisonRestore).Length == 0);

        using var session = new FreeplaySession(new FreeplayProgress { Run = new FreeplayRun { Level = 4, Party = [disguiseBuild] } }, Rules);
        for (int i = 0; i < 6; i++) Check($"Disguise preparation {i + 1} is available between fights", session.PrepareDisguise("elara"));
        Check("Six disguise preparations advance one hour without rounding each preparation up", session.Run.Hours == 1 && session.Run.PreparationMinutes == 0);
        WatchYourBackRules.Apply(newSource, newHolder);
        var watchedSave = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(newHolder)))!;
        var watchedRestore = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 4); watchedSave.Restore(watchedRestore);
        Check("Watch Your Back survives JSON with its source and remaining duration", WatchYourBackRules.Capture(watchedRestore).SingleOrDefault() is { RemainingSeconds: 60 } watched
            && watched.Source == CharacterIdentity.Get(newSource));
        Check("A restored Watch Your Back effect modifies native Perception DC", PerceptionCheckRules.CalculateDC(watchedRestore, newSource)
            == 12 + StatsCalculator.CalculatePerception(watchedRestore));
        WatchYourBackRules.Apply(newSource, session.Heroes[0]); session.PrepareDisguise("elara");
        Check("Preparation time expires Watch Your Back between encounters", WatchYourBackRules.Capture(session.Heroes[0]).Length == 0);
        PoisonAfflictionRules.Restore(session.Heroes[0], poisonSave.Afflictions);
        Check("A poisoned hero's saves roll on the map while time passes", session.PrepareDisguise("elara"));
    }
}
