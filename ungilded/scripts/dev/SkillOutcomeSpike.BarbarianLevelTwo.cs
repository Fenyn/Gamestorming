using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckBarbarianLevelTwoCommands()
    {
        var source = Data.FeatLookup.ClassFeats("barbarian", 2).Where(feat => feat.Level == 2).ToArray();
        Check("Barbarian level two has eight source feats", source.Length == 8);
        foreach (var feat in source)
        {
            string id = feat.Slug == "second-wind" ? "second-wind-barbarian" : feat.Slug;
            var option = FreeplayOptions.Find(id);
            Check($"{id}: Barbarian level-two source has a native implementation", option.Heroes.Contains("arkus") && option.Level == 2
                && option.Factory().LevelRequirement == 2 && option.Factory().GetType().Assembly == typeof(FuriousFinishAction).Assembly);
        }
        Check("Barbarian level two starts with one unlocked choice", source.Count(feat => FreeplayOptions.StarterUnlocks.Contains(feat.Slug)) == 1);
        PF2eCharacter Build(string id) => PresetCharacters.BuildFreeplay(new() { HeroId = "arkus", Picks = [new(2, FreeplayOptions.Class, id)] }, 2);
        var finisher = Build("furious-finish");
        using (var arena = new Arena())
        {
            arena.Register(finisher); arena.Grid.PlaceCreature(finisher, new PF2e.Vector2Int(2, 1)); RageRules.Begin(finisher);
            Check("Furious Finish appears as a legal player command", arena.Executor.GetSkillEntries(finisher).Any(entry => entry.ActionId == "furious-finish" && entry.Castable));
            arena.Runtime.Random.EnqueueD20(20);
            Check("Furious Finish executes through the player dispatcher", await arena.Executor.ExecuteSkillAction(finisher, "furious-finish", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Furious Finish presents a single Strike and ends Rage with fatigue", !finisher.Combat.Rage.IsActive && finisher.Conditions.HasCondition(Condition.Fatigued)
                && finisher.Actions.TotalActionsRemaining == 2 && arena.Events.Count(evt => evt.Type == BattleEventType.DamageDealt && evt.Target == arena.Target) == 1);
        }
        var second = Build("second-wind-barbarian");
        using (var arena = new Arena())
        {
            arena.Register(second); arena.Grid.PlaceCreature(second, new PF2e.Vector2Int(2, 1)); RageRules.Begin(second); second.Combat.Rage.End();
            Check("Second Wind executes as optional Rage entry", await arena.Executor.ExecuteSelfSkill(second, "second-wind-rage") == ActionExecutionResult.Completed);
            Check("Second Wind restores temporary HP during recovery", second.Health.TempHP == second.StatProvider.Level + second.StatProvider.GetAbilityModifier(PF2e.Data.AbilityScore.Constitution));
            second.Combat.Rage.End();
        }
        var json = new JsonSerializerOptions { IncludeFields = true };
        var snapshot = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(second), json), json)!;
        var rebuilt = Build("second-wind-barbarian"); snapshot.Restore(rebuilt);
        Check("Rage exhaustion survives resource JSON and character reconstruction", rebuilt.Conditions.HasCondition(Condition.Fatigued)
            && RageExhaustionRules.Capture(rebuilt)?.RemainingRestSeconds == 600);
        TemporaryImmunityRules.AdvanceTime(rebuilt, System.TimeSpan.FromHours(1));
        Check("Travel time does not remove Rage fatigue", rebuilt.Conditions.HasCondition(Condition.Fatigued));
        RageExhaustionRules.Rest(rebuilt, System.TimeSpan.FromMinutes(10));
        Check("Ten minutes of rest clears restored Rage exhaustion", !rebuilt.Conditions.HasCondition(Condition.Fatigued));
        var shaken = Build("shake-it-off");
        using (var arena = new Arena())
        {
            arena.Register(shaken); arena.Grid.PlaceCreature(shaken, new PF2e.Vector2Int(2, 1)); RageRules.Begin(shaken);
            shaken.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, value: 2);
            shaken.Conditions.AddCondition(ConditionDatabase.Instance.Sickened, value: 2, dc: 15); arena.Runtime.Random.EnqueueD20(20);
            Check("Shake It Off executes through the player dispatcher", await arena.Executor.ExecuteSelfSkill(shaken, "shake-it-off") == ActionExecutionResult.Completed);
            Check("Shake It Off reduces fear and clears sickness on its critical success", shaken.Conditions.GetConditionValue(Condition.Frightened) == 1
                && !shaken.Conditions.HasCondition(Condition.Sickened));
        }
        var charger = Build("bashing-charge");
        using (var arena = new Arena())
        {
            arena.Register(charger); arena.Grid.PlaceCreature(charger, new PF2e.Vector2Int(1, 4));
            var door = arena.Grid.GetTile(new(2, 4)).Obstacle = new ForceableObstacle("Door", 15);
            var destinations = new Queue<PF2e.Vector2Int>(new[] { new PF2e.Vector2Int(3, 4), new PF2e.Vector2Int(5, 4) });
            Task<PF2e.Vector2Int?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2e.Vector2Int> choices)
            { var tile = destinations.Dequeue(); return Task.FromResult<PF2e.Vector2Int?>(choices.Contains(tile) ? tile : null); }
            arena.Runtime.Choices.DestinationRequested += Choose; arena.Runtime.Random.EnqueueD20(20);
            try
            {
                Check("Bashing Charge executes through the player dispatcher", await arena.Executor.ExecuteSelfSkill(charger, "bashing-charge") == ActionExecutionResult.Completed);
                Check("Bashing Charge opens the obstacle and presents both Strides", door.IsOpen && charger.GridPosition == new PF2e.Vector2Int(5, 4)
                    && charger.Actions.TotalActionsRemaining == 1 && charger.Combat.UsedFlourishThisTurn
                    && arena.Events.Count(evt => evt.Type == BattleEventType.MovementStep && evt.Source == charger) == 4);
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Choose; }
        }
        Check("Shared Intimidating Strike remains available to Fighter and Barbarian", FreeplayOptions.Find("intimidating-strike").Heroes.Contains("player")
            && FreeplayOptions.Find("intimidating-strike").Heroes.Contains("arkus"));
        Check("Elemental Evolution retains its instinct prerequisite", !new ElementalEvolutionFeature().MeetsPrerequisites(Build("acute-scent")));
    }
}
