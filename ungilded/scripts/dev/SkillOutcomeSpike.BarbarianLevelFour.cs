using System;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using PF2e.CharacterComponents;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckBarbarianLevelFourBatch()
    {
        string[] shared = ["swipe", "barreling-charge", "farabellus-flip", "inured-to-alchemy"];
        foreach (string id in shared.Concat(["scars-of-steel", "wounded-rage", "supernatural-senses"]))
        {
            var option = FreeplayOptions.Find(shared.Contains(id) ? id + "-fighter" : id);
            Check($"{id}: Barbarian level-four access uses Core", option.Heroes.Contains("arkus") && option.Level == 4
                && option.Factory().LevelRequirement == 4 && option.Factory().GetType().Assembly == typeof(ScarsOfSteelFeature).Assembly);
            Check($"{id}: only Wounded Rage starts unlocked", FreeplayOptions.StarterUnlocks.Contains(option.Id) == (id == "wounded-rage"));
            if (shared.Contains(id)) Check($"{id}: both class access paths share one option", option.Heroes.Contains("player")
                && FreeplayOptions.All.Count(candidate => candidate.Name == option.Name) == 1);
        }
        PF2eCharacter Build(string id) => PresetCharacters.BuildFreeplay(new() { HeroId = "arkus", Picks = [new(4, FreeplayOptions.Class, id)] }, 4);
        var wounded = Build("wounded-rage");
        using (var arena = new Arena())
        {
            arena.Register(wounded);
            int hp = wounded.Health.CurrentHP;
            await arena.Runtime.Reactions.DeliverDamage(arena.Target, wounded, new DamageResult { TotalDamage = 3, DamageType = DamageType.Fire });
            Check("Wounded Rage enters through native damage delivery", wounded.Combat.Rage.IsActive && !wounded.Actions.ReactionAvailable
                && wounded.Actions.TotalActionsRemaining == 3 && wounded.Health.CurrentHP == hp - 3);
        }
        var steel = Build("scars-of-steel");
        using (var arena = new Arena())
        {
            arena.Register(steel); RageRules.Begin(steel);
            var feat = steel.Features.ActiveFeatures.OfType<ScarsOfSteelFeature>().Single();
            var damage = new DamageResult { TotalDamage = 20, DamageType = DamageType.Slashing, WasCritical = true, UsedAttackRoll = true };
            Check("Scars of Steel is available to the Fury roster character", feat.CanReact(steel, arena.Target, damage));
            feat.Execute(steel, arena.Target, damage); steel.Health.TakeDamage(damage);
            Check("Scars of Steel applies Constitution plus half level as resistance", damage.ResistanceApplied == steel.StatProvider.GetAbilityModifier(AbilityScore.Constitution) + 2);
        }
        var json = new JsonSerializerOptions { IncludeFields = true };
        var saved = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(steel), json), json)!;
        var rebuilt = Build("scars-of-steel"); saved.Restore(rebuilt);
        Check("Scars of Steel daily use survives save and rebuild", rebuilt.CooldownTracker.GetDailyUsesConsumed("scars-of-steel") == 1);
        rebuilt.CooldownTracker.ClearAll();
        Check("Encounter reset preserves the daily limit", rebuilt.CooldownTracker.GetDailyUsesConsumed("scars-of-steel") == 1);
        rebuilt.CooldownTracker.ResetDailyUses();
        Check("Daily preparation restores the use", rebuilt.CooldownTracker.GetDailyUsesConsumed("scars-of-steel") == 0);
        var senses = PresetCharacters.BuildFreeplay(new() { HeroId = "arkus", Picks =
            [new(2, FreeplayOptions.Class, "acute-scent"), new(4, FreeplayOptions.Class, "supernatural-senses")] }, 4);
        using (var arena = new Arena())
        {
            arena.Register(senses); RageRules.Begin(senses); arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Concealed);
            Check("Supernatural Senses uses the native targeting calculation", StrikeResolver.GetTargetingFlatCheckDC(senses, arena.Target) == 3);
        }
        var swipe = Build("swipe-fighter");
        using (var arena = new Arena())
        {
            arena.Register(swipe); arena.Grid.PlaceCreature(swipe, new(2, 1)); arena.Runtime.Random.EnqueueD20(20);
            Check("Barbarian Swipe executes through its shared player command", await arena.Executor.ExecuteSkillAction(swipe, "swipe", arena.Target.GridPosition)
                == PF2e.Actions.ActionExecutionResult.Completed && swipe.Combat.AttacksMadeThisTurn == 2 && swipe.Actions.TotalActionsRemaining == 1);
        }
    }
}
