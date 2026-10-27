using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueLevelOneCommands()
    {
        foreach (var feat in Ungilded.Data.FeatLookup.ClassFeats("rogue", 1))
            Check($"{feat.Slug}: Rogue source has a level-one implementation", FreeplayOptions.All.Any(option => option.Level == 1
                && option.Heroes.Contains("elara") && (option.Id == feat.Slug || feat.Slug == "tumble-behind-rogue" && option.Id == "tumble-behind-swashbuckler")));
        string[] ids = ["nimble-dodge", "overextending-feint", "plant-evidence", "trap-finder", "tumble-behind-swashbuckler", "twin-feint", "youre-next"];
        foreach (string id in ids)
        {
            var option = FreeplayOptions.Find(id);
            Check($"Rogue level one: {id} is a native Core feat", option.Level == 1
                && option.Factory().LevelRequirement == 1 && option.Factory().GetType().Assembly == typeof(TwinFeintAction).Assembly);
        }
        Check("Rogue keeps two starting level-one options", ids.Count(FreeplayOptions.StarterUnlocks.Contains) == 2);
        var build = new FreeplayBuild { HeroId = "elara", Picks = [new(1, FreeplayOptions.Class, "twin-feint")] };
        var rogue = PresetCharacters.BuildFreeplay(build, 1);
        Check("Thief receives Stealth and Thievery plus eight trained skill choices", System.Enum.GetValues<Skill>().Count(skill => rogue.Skills.GetProficiency(skill) >= ProficiencyLevel.Trained) == 10);
        Check("Rogue can select trained Deception feats at level one", FreeplayOptions.Eligible(new() { HeroId = "elara" }, new(1, FreeplayOptions.Class), rogue)
            .Any(option => option.Id == "overextending-feint"));
        using (var arena = new Arena())
        {
            arena.Register(rogue); arena.Grid.PlaceCreature(rogue, new PF2e.Vector2Int(2, 1));
            var choices = arena.Executor.GetSkillEntries(rogue);
            Check("Twin Feint and basic Feint appear as combat commands", choices.Any(entry => entry.ActionId == "twin-feint" && entry.Castable)
                && choices.Any(entry => entry.ActionId == "feint" && entry.Castable));
            arena.Runtime.Random.EnqueueD20(20, 20);
            var result = await arena.Executor.ExecuteSkillAction(rogue, "twin-feint", arena.Target.GridPosition);
            Check("Twin Feint executes through the player command dispatcher", result == ActionExecutionResult.Completed
                && rogue.Actions.TotalActionsRemaining == 1 && rogue.Combat.AttacksMadeThisTurn == 2 && !rogue.Combat.UsedFlourishThisTurn);
        }
        var planter = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara", OffHand = "",
            Picks = [new(1, FreeplayOptions.Skill, "pickpocket"), new(1, FreeplayOptions.Class, "plant-evidence")] }, 1);
        var token = new ItemInstance(new MiscItemDefinition { ItemId = "test-token", ItemName = "Token", Bulk = 0.1f });
        planter.Equipment.CarryItem(token);
        var inventory = FreeplayWeaponInventory.Capture(planter); inventory.Restore(planter);
        token = planter.Equipment.CarriedItems.Single(item => item.ItemId == "test-token");
        Check("Nonweapon items survive freeplay inventory restore", token.ItemName == "Token" && token.Bulk == 0.1f);
        using (var arena = new Arena())
        {
            arena.Register(planter); arena.Grid.PlaceCreature(planter, new PF2e.Vector2Int(2, 1));
            Check("Plant Evidence requires the selected Pickpocket skill feat", planter.Features.ActiveFeatures.Any(feature => feature.FeatureId == "plant-evidence"));
            var draw = await arena.Executor.ExecuteSelfSkill(planter, "draw-carried-item");
            Check("Draw Item takes an owned item into the free hand", draw == ActionExecutionResult.Completed
                && planter.Appendages.FindSlotWithItem(token) != null && !planter.Equipment.CarriedItems.Contains(token));
            arena.Runtime.Random.EnqueueD20(20);
            Check("Plant Evidence has one held light item", ThieveryRules.Plantable(planter).Count == 1);
            Check("Plant Evidence sees an adjacent legal target", new PlantEvidenceAction().CanPerform(planter, arena.Target));
            var plant = await arena.Executor.ExecuteSkillAction(planter, "plant-evidence", arena.Target.GridPosition);
            Check("Plant Evidence completes through the player dispatcher", plant == ActionExecutionResult.Completed);
            Check("Plant Evidence transfers the held item through the player dispatcher", CarriedItemRules.Get(arena.Target).Contains(token)
                && planter.Appendages.FindSlotWithItem(token) == null);
        }
    }
}
