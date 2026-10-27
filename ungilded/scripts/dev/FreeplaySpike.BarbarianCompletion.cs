using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckBarbarianCompletion()
    {
        var progress = new FreeplayProgress { StartingLevel = 4, Party = ["arkus", "player", "elara", "tharr"] };
        progress.Builds["arkus"] = new() { HeroId = "arkus", Instinct = "elemental", InstinctChoice = "earth-bludgeoning" };
        var session = new FreeplaySession(progress, Rules); session.Start(8822);
        var build = session.Run.Party.Single(b => b.HeroId == "arkus"); build.Picks.RemoveAll(p => p.Level >= 2);
        session.Run.Drafts.Clear(); session.Run.Drafts.Add(new() { HeroId = "arkus", Level = 2, Slot = FreeplayOptions.Class, Options = ["elemental-evolution"] });
        Check("Elemental Evolution draft requires an explicit secondary type", !session.Choose("elemental-evolution") && session.Run.Drafts.Count == 1);
        Check("Elemental Evolution rejects an illegal type without consuming the draft", !session.Choose("elemental-evolution", null, DamageType.Fire) && session.Run.Drafts.Count == 1);
        Check("Elemental Evolution draft accepts a legal locked option", session.Choose("elemental-evolution", null, DamageType.Piercing)
            && session.Heroes.Single(h => h.Id == "arkus").Features.ActiveFeatures.OfType<ElementalEvolutionFeature>().Single().SecondaryDamage == DamageType.Piercing);
        Check("Secondary Rage type cannot change outside retraining", !session.Retrain("arkus", "elemental-evolution", null, DamageType.Poison));
        session.Run.Current = new(992, FreeplayNodeKind.Retraining, 3, "forest", "iron"); session.Run.CurrentResolved = true;
        Check("Retraining replaces Elemental Evolution's secondary type", session.Retrain("arkus", "elemental-evolution", null, DamageType.Poison)
            && session.Run.Current == null && build.ElementalEvolutionDamage == DamageType.Poison);
        var resumed = new FreeplaySession(JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(progress, new JsonSerializerOptions { IncludeFields = true }),
            new JsonSerializerOptions { IncludeFields = true })!, Rules);
        Check("Secondary Rage type survives a run reload", resumed.Heroes.Single(h => h.Id == "arkus").Features.ActiveFeatures.OfType<ElementalEvolutionFeature>().Single().SecondaryDamage == DamageType.Poison);

        var animalProgress = new FreeplayProgress { StartingLevel = 4, Party = ["arkus", "player", "elara", "tharr"] };
        animalProgress.Builds["arkus"] = new() { HeroId = "arkus", Instinct = "animal", InstinctChoice = "bear" };
        var animalSession = new FreeplaySession(animalProgress, Rules); animalSession.Start(8823);
        animalSession.Run.Current = new(993, FreeplayNodeKind.Merchant, 4, "forest", "iron"); animalSession.Run.CurrentResolved = true; animalSession.Run.Gold = 1000;
        int gold = animalSession.Run.Gold;
        Check("Animal builds can buy unarmed potency and striking runes", animalSession.BuyRune("arkus", unarmed: true) && animalSession.BuyRune("arkus", unarmed: true)
            && animalSession.Run.Gold == gold - 2 * Rules.RuneCost);
        Check("Buying unarmed runes leaves the carried weapon's runes intact", animalSession.Heroes.Single(h => h.Id == "arkus").Equipment.MainHandWeapon.PotencyBonus == 0);
        var animalSaved = JsonSerializer.Deserialize<FreeplayProgress>(JsonSerializer.Serialize(animalProgress, new JsonSerializerOptions { IncludeFields = true }),
            new JsonSerializerOptions { IncludeFields = true })!;
        var animalReloaded = new FreeplaySession(animalSaved, Rules); var animal = animalReloaded.Heroes.Single(h => h.Id == "arkus"); RageRules.Begin(animal);
        Check("Unarmed rune purchases survive reload and apply to both animal attacks", TransformationRules.Attacks(animal).Count == 2
            && TransformationRules.Attacks(animal).All(w => w.PotencyBonus == 1 && w.GetEffectiveDamageDice().NumberOfDice == 2));
        animal.Combat.Rage.End();
    }
}
