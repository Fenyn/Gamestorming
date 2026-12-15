using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueFollowUps()
    {
        foreach (string id in new[] { "shove-down", "twist-the-knife", "watch-your-back", "slice-and-swipe", "skirmish-strike" })
            Check($"{id}: native rogue level-six option is available", FreeplayOptions.Find(id).Level == 6 && FreeplayOptions.Find(id).Heroes.Contains("elara"));
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("shove-down"));
            arena.Actor.Equipment.StowOffHand(); arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Grid.PlaceCreature(arena.Target, new(2, 1)); arena.Runtime.Random.EnqueueD20(20, 20);
            Check("Shove Down follows a native Shove through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "shove", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Shove Down adds a free Trip after pushing the target", arena.Target.Conditions.HasCondition(Condition.Prone)
                && arena.Actor.Actions.TotalActionsRemaining == 2 && arena.Actor.Combat.AttacksMadeThisTurn == 2);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(new SneakAttackFeature { FeatureId = "sneak-attack" });
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("twist-the-knife"));
            arena.Actor.Equipment.MainHandWeapon.WeaponDef.Traits.AddTrait(new TraitDefinition { TraitId = "finesse" });
            arena.Grid.PlaceCreature(arena.Target, new(2, 1)); arena.Target.Health.GrantTempHP(1000);
            arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.OffGuard);
            // A plain hit: a critical hit with Sneak Attack can deal twice the target's maximum HP, and massive damage
            // kills through temporary HP, so the Strike's target would be dead before Twist the Knife.
            var hit = Ungilded.Tutorial.TutorialHooks.D20For(arena.Actor, arena.Target, DegreeOfSuccess.Success);
            Check("Twist the Knife: a d20 gives a plain hit", hit != null);
            arena.Runtime.Random.EnqueueD20(hit ?? 20);
            await arena.Executor.ExecuteStrike(arena.Actor, arena.Target);
            Check("Twist the Knife follows the host's committed Strike", await arena.Executor.ExecuteSkillAction(arena.Actor, "twist-the-knife", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Twist the Knife applies flat persistent bleed", arena.Target.Conditions.FindPersistentDamage(DamageType.Bleed)?.PersistentDamage.DamageDice.GetAverage()
                == SneakAttackFeature.GetDamageDice(arena.Actor).NumberOfDice);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("watch-your-back"));
            arena.Actor.Skills.SetProficiency(Skill.Intimidation, ProficiencyLevel.Trained); arena.Runtime.Random.EnqueueD20(20);
            Check("Watch Your Back executes through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "watch-your-back", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Watch Your Back retains its source and minute duration", WatchYourBackRules.Capture(arena.Target).SingleOrDefault() is { RemainingSeconds: 60 } effect
                && effect.Source == CharacterIdentity.Get(arena.Actor));
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("slice-and-swipe"));
            arena.Actor.Equipment.StowOffHand(); arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Actor.Equipment.MainHandWeapon.WeaponDef.DamageType = DamageType.Slashing;
            arena.Grid.PlaceCreature(arena.Target, new(2, 1)); arena.Target.Health.GrantTempHP(1000);
            var token = new ItemInstance(new MiscItemDefinition { ItemId = "test-token", ItemName = "Token", Bulk = 0 }); CarriedItemRules.Add(arena.Target, token);
            arena.Runtime.Random.EnqueueD20(20);
            Check("Slice and Swipe resolves its attack through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "slice-and-swipe", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Slice and Swipe transfers the selected item for one action", arena.Actor.Appendages.FindSlotWithItem(token) != null
                && arena.Actor.Actions.TotalActionsRemaining == 2 && arena.Actor.Combat.UsedFlourishThisTurn);
        }
        foreach (bool first in new[] { true, false })
        {
            using var arena = new Arena(); arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("skirmish-strike")); arena.Target.Health.GrantTempHP(1000);
            arena.Grid.PlaceCreature(arena.Target, new(first ? 3 : 2, 1));
            var destination = new PF2e.Vector2Int(first ? 2 : 1, first ? 1 : 2);
            Task<string> Order(ICharacter _, string __, IReadOnlyList<string> ___) => Task.FromResult(first ? "Step then Strike" : "Strike then Step");
            Task<PF2e.Vector2Int?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2e.Vector2Int> ___) => Task.FromResult<PF2e.Vector2Int?>(destination);
            arena.Runtime.Choices.OptionRequested += Order; arena.Runtime.Choices.DestinationRequested += Choose;
            try
            {
                arena.Runtime.Random.EnqueueD20(20);
                Check($"Skirmish Strike step-first {first}: hosted execution completes", await arena.Executor.ExecuteSkillAction(arena.Actor, "skirmish-strike", arena.Target.GridPosition) == ActionExecutionResult.Completed);
                int movement = arena.Events.FindIndex(evt => evt.Type == BattleEventType.MovementStarted);
                int damage = arena.Events.FindIndex(evt => evt.Type == BattleEventType.DamageDealt);
                Check($"Skirmish Strike step-first {first}: movement and damage follow the chosen order", movement >= 0 && damage >= 0 && (movement < damage) == first);
                Check($"Skirmish Strike step-first {first}: movement is presented once", arena.Events.Count(evt => evt.Type == BattleEventType.MovementStarted && evt.Source == arena.Actor) == 1
                    && arena.Actor.GridPosition == destination && arena.Actor.Actions.TotalActionsRemaining == 2);
            }
            finally { arena.Runtime.Choices.OptionRequested -= Order; arena.Runtime.Choices.DestinationRequested -= Choose; }
        }
    }
}
