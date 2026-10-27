using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Content;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRogueLevelSix()
    {
        foreach (string id in new[] { "analyze-weakness", "far-throw", "gang-up", "light-step", "sly-disarm" })
            Check($"{id}: level-six rogue option uses shared Core", FreeplayOptions.Find(id).Level == 6
                && FreeplayOptions.Find(id).Heroes.Contains("elara"));
        var nonRogue = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "player" }, 6);
        var rogue = PresetCharacters.BuildFreeplay(new FreeplayBuild { HeroId = "elara" }, 6);
        var analysis = FreeplayOptions.Find("analyze-weakness");
        Check("Analyze Weakness reports its Sneak Attack requirement", FreeplayOptionRequirements.Describe(analysis).Contains("Sneak Attack 2d6"));
        Check("A build without Sneak Attack fails the native requirement", FreeplayOptionRequirements.Check(analysis, nonRogue, new HashSet<string>())
            .Any(requirement => requirement.Label == "Sneak Attack 2d6" && !requirement.Met));
        Check("The level-six rogue meets the native Sneak Attack requirement", FreeplayOptionRequirements.Check(analysis, rogue, new HashSet<string>()).All(requirement => requirement.Met));
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("sly-disarm"));
            arena.Actor.Skills.SetProficiency(Skill.Thievery, ProficiencyLevel.Trained);
            arena.Actor.Equipment.StowOffHand(); arena.Actor.Equipment.StowShield(arena.Actor);
            arena.Grid.PlaceCreature(arena.Target, new(2, 1)); arena.Runtime.Random.EnqueueD20(20);
            Check("Sly Disarm resolves through the hosted command", await arena.Executor.ExecuteSkillAction(arena.Actor, "sly-disarm", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Sly Disarm retains its next-attack benefit after completion", RogueEffectRules.HasOffGuard(arena.Actor, arena.Target, "sly-disarm")
                && arena.Actor.Combat.AttacksMadeThisTurn == 1 && arena.Actor.Actions.TotalActionsRemaining == 2);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(new SneakAttackFeature { FeatureId = "sneak-attack" });
            arena.Actor.Features.GrantFeature(new AnalyzeWeaknessFeature());
            arena.Grid.PlaceCreature(arena.Target, new(2, 1));
            Check("Analyze Weakness refuses unidentified targets through the host", await arena.Executor.ExecuteSkillAction(arena.Actor, "analyze-weakness", arena.Target.GridPosition) == ActionExecutionResult.Rejected);
            RogueKnowledgeRules.Resolve(arena.Actor, arena.Target, DegreeOfSuccess.Success);
            Check("Analyze Weakness executes after identification", await arena.Executor.ExecuteSkillAction(arena.Actor, "analyze-weakness", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.OffGuard); arena.Runtime.Random.EnqueueD20(20);
            Check("Studied Strike executes through the host", await arena.Executor.ExecuteStrike(arena.Actor, arena.Target) == ActionExecutionResult.Completed);
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(RogueFeatCatalog.Create("light-step"));
            var tile = new PF2e.Vector2Int(1, 2); arena.Grid.GetTile(tile).BaseMovementCost = 2;
            Check("Light Step includes difficult terrain in hosted Step choices", arena.Executor.GetStepTiles(arena.Actor).Contains(tile));
            Check("Light Step executes a Step into difficult terrain", await arena.Executor.ExecuteStep(arena.Actor, tile) == ActionExecutionResult.Completed);
            arena.Grid.GetTile(new(1, 3)).BaseMovementCost = 3;
            Check("Light Step still excludes greater difficult terrain from Step choices", !arena.Executor.GetStepTiles(arena.Actor).Contains(new(1, 3)));
        }
        using (var arena = new Arena())
        {
            arena.Actor.Features.GrantFeature(new GangUpFeature());
            var ally = PrologueCast.BuildFriend(); arena.Register(ally);
            arena.Grid.PlaceCreature(arena.Target, new(2, 1)); arena.Grid.PlaceCreature(ally, new(1, 2));
            Check("Gang Up reaches the host's spatial flanking queries", OffGuardHelper.IsOffGuardTo(arena.Target, arena.Actor)
                && OffGuardHelper.IsOffGuardTo(arena.Target, ally));
        }
    }
}
