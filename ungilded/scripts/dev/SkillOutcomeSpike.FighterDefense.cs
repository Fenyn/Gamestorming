using System;
using System.Threading;
using System.Threading.Tasks;
using PF2e;
using PF2e.Actions;
using PF2e.Actions.SkillActions;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Freeplay;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckFighterDefenseCommands()
    {
        using var arena = new Arena();
        foreach (string id in new[] { "powerful-shove-fighter", "aggressive-block-fighter", "disarming-stance-fighter", "guardians-deflection-fighter" })
        {
            var option = FreeplayOptions.Find(id);
            Check($"{id}: Core feature unlock", option.Factory() is CharacterFeature && !FreeplayOptions.StarterUnlocks.Contains(id));
        }
        arena.Actor.Equipment.StowShield(arena.Actor);
        arena.Grid.MoveCreature(arena.Target, new PF2eVec(2, 1));
        arena.Actor.Skills.SetProficiency(Skill.Athletics, ProficiencyLevel.Trained);
        Check("unowned Disarming Stance is rejected", await arena.Executor.ExecuteSelfSkill(arena.Actor, "disarming-stance") == ActionExecutionResult.Rejected);
        arena.Actor.Features.GrantFeature(FreeplayOptions.Find("disarming-stance-fighter").Factory());
        Check("Disarming Stance completes through catalog", await arena.Executor.ExecuteSelfSkill(arena.Actor, "disarming-stance") == ActionExecutionResult.Completed);
        Check("Disarming Stance spends one action", arena.Actor.Actions.TotalActionsRemaining == 2
            && StanceState.IsIn(arena.Actor, "disarming-stance"));
        arena.Runtime.Random.EnqueueD20(20);
        Check("Disarm completes through catalog", await arena.Executor.ExecuteSkillAction(arena.Actor, "disarm", arena.Target.GridPosition) == ActionExecutionResult.Completed);
        Check("critical Disarm leaves a recoverable weapon", arena.Runtime.DroppedItems.HasDroppedItems(arena.Target));
        Check("Disarm increments MAP once", arena.Actor.Combat.AttacksMadeThisTurn == 1 && arena.Actor.Actions.TotalActionsRemaining == 1);
        arena.Runtime.RecoverDroppedItems(arena.Target);
        arena.Actor.Equipment.DrawOffHand(new PF2e.Equipment.WeaponDefinition { ItemName = "Spike dagger" });
        Check("Disarming Stance ends when another item is held", !StanceState.IsIn(arena.Actor, "disarming-stance"));
        arena.Actor.Equipment.StowOffHand();
        arena.Actor.Equipment.DrawOffHand(new PF2e.Equipment.WeaponDefinition
        {
            ItemName = "Spike Disarm weapon",
            Traits = new TraitCollection(new[] { new TraitDefinition { TraitId = TraitIds.Disarm }, new TraitDefinition { TraitId = TraitIds.Reach } }),
        });
        arena.Grid.MoveCreature(arena.Target, new PF2eVec(3, 1));
        Check("off-hand Disarm weapon supplies catalog range", SkillActionCatalog.Get("disarm")!.RangeTiles!(arena.Actor) == 2
            && new DisarmAction().CanPerform(arena.Actor, arena.Target));
    }

    private async Task CheckOffTurnFeatPicker()
    {
        using var arena = new Arena();
        var controller = new PlayerTurnController(arena.Executor);
        var tile = new PF2eVec(3, 2);
        var choice = controller.RequestFeatDestination(arena.Actor, arena.Target, new[] { tile });
        Check("off-turn destination picker accepts input", controller.Busy && controller.Mode == PlayerTurnMode.SelectingFeatDestination && !choice.IsCompleted);
        controller.TileClicked(new PF2eVec(4, 2));
        Check("off-turn picker refuses unlisted tiles", !choice.IsCompleted);
        controller.TileClicked(tile);
        Check("off-turn picker returns selected tile", await choice == tile);
        Check("off-turn picker restores prior state", !controller.Busy && controller.Mode == PlayerTurnMode.Idle);

        var oldChoice = controller.RequestFeatDestination(arena.Actor, arena.Target, new[] { tile });
        controller.BeginTurn(arena.Actor);
        var newChoice = controller.RequestFeatDestination(arena.Actor, arena.Target, new[] { tile });
        Check("turn change cancels old picker", await oldChoice == null);
        Check("old picker cannot clear its replacement", controller.Busy && controller.Mode == PlayerTurnMode.SelectingFeatDestination && !newChoice.IsCompleted);
        controller.TileClicked(tile);
        Check("replacement picker remains usable", await newChoice == tile);

        using var cancellation = new CancellationTokenSource();
        controller.CancellationToken = cancellation.Token;
        choice = controller.RequestFeatDestination(arena.Actor, arena.Target, new[] { tile });
        cancellation.Cancel();
        Check("encounter cancellation releases destination await", await choice == null);
        controller.EndControl();
        Check("ended controller clears picker state", !controller.Busy && controller.Mode == PlayerTurnMode.Idle);
    }
}
