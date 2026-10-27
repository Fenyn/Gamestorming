using System;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Import;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
namespace Ungilded.Dev;
public partial class SkillOutcomeSpike
{
    private async Task CheckFinalRogueLevelFour()
    {
        Check("Rogue level four has all sixteen source feats in Core", RogueFeatCatalog.Definitions.Count(row => row.Level == 4) == 16);
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(new PoisonWeaponFeature());
            arena.Actor.Equipment.StowOffHand(); arena.Actor.Equipment.StowShield(arena.Actor);
            DailyPreparationRules.Prepare(arena.Actor);
            int doses = arena.Actor.StatProvider.Level;
            Check("Poison Weapon prepares a finite level-based supply", ItemRules.Owned(arena.Actor).OfType<PoisonDose>().Count() == doses);
            Check("Poison Weapon executes as a self command", await arena.Executor.ExecuteSelfSkill(arena.Actor, "poison-weapon") == ActionExecutionResult.Completed);
            Check("Poison Weapon consumes one dose and one action", ItemRules.Owned(arena.Actor).OfType<PoisonDose>().Count() == doses - 1
                && arena.Actor.Actions.TotalActionsRemaining == 2 && arena.Actor.Equipment.MainHandWeapon.PoisonCoating != null);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("sabotage")); arena.Actor.Skills.SetProficiency(Skill.Thievery, ProficiencyLevel.Trained);
            arena.Actor.Equipment.StowOffHand(); arena.Actor.Equipment.StowShield(arena.Actor); arena.Grid.PlaceCreature(arena.Target, new(2, 1));
            var bow = new WeaponInstance(GameDataLoader.FindEquipment("shortbow").ToWeaponDefinition()); CarriedItemRules.Add(arena.Target, bow);
            arena.Runtime.Random.EnqueueD20(20);
            Check("Sabotage executes against an owned mechanical item", await arena.Executor.ExecuteSkillAction(arena.Actor, "sabotage", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Sabotage stops at the item's Broken Threshold", bow.Durability.CurrentHP == bow.Durability.Structure.BrokenThreshold && bow.Durability.IsBroken);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("scoundrels-surprise"));
            CarriedItemRules.Add(arena.Actor, new ItemInstance(new MiscItemDefinition { ItemId = "disguise-kit", ItemName = "Disguise kit" }));
            Check("A disguise can be prepared with a physical kit", DisguiseRules.Prepare(arena.Actor, "Traveler", TimeSpan.FromMinutes(10)));
            arena.Runtime.Random.EnqueueD20(20); DisguiseRules.Interact(arena.Actor, arena.Target);
            Check("Scoundrel's Surprise executes through the host", await arena.Executor.ExecuteSelfSkill(arena.Actor, "scoundrels-surprise") == ActionExecutionResult.Completed);
            Check("Removing the disguise makes its fooled observer off-guard", DisguiseRules.Current(arena.Actor) == null
                && RogueEffectRules.HasOffGuard(arena.Actor, arena.Target, "scoundrels-surprise"));
        }
    }
}
