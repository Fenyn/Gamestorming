using System.Linq;
using System.Text.Json;
using PF2e.Data;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class FreeplaySpike
{
    private void CheckBarbarianCompletion()
    {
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
