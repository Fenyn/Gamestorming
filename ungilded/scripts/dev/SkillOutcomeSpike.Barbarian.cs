using System.Linq;
using System.Threading.Tasks;
using System.Text.Json;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckBarbarianLevelOneCommands()
    {
        var source = Data.FeatLookup.ClassFeats("barbarian", 6).ToArray();
        Check("Barbarian audit has 42 source feats through level six", source.Length == 42);
        var first = source.Where(feat => feat.Level == 1).ToArray();
        Check("Barbarian source has seven level-one feats", first.Length == 7);
        foreach (var feat in first)
            Check($"{feat.Slug}: Barbarian level-one source has a Core implementation", FreeplayOptions.All.Any(option => option.Level == 1
                && option.Heroes.Contains("arkus") && option.Id == feat.Slug && option.Factory().GetType().Assembly == typeof(RageAction).Assembly));
        Check("Barbarian retains two unlocked level-one feats", first.Count(feat => FreeplayOptions.StarterUnlocks.Contains(feat.Slug)) == 2);
        Check("Fury has a separate bonus level-one feat slot", FreeplayOptions.Slots("arkus", 1).Any(slot => slot.Kind == FreeplayOptions.Fury));
        var furyBuild = new FreeplayBuild { HeroId = "arkus", Picks = [new(1, FreeplayOptions.Class, "moment-of-clarity"), new(1, FreeplayOptions.Fury, "adrenaline-rush")] };
        var fury = PresetCharacters.BuildFreeplay(furyBuild, 3);
        Check("Fury builds retain both level-one feat selections", fury.Features.ActiveFeatures.OfType<AdrenalineRushFeature>().Any()
            && fury.Features.GetAllGrantedActions().OfType<MomentOfClarityAction>().Any());
        Check("Fury bonus feat cannot select higher-level feats", FreeplayOptions.ForSlot(new(6, FreeplayOptions.Fury)).All(option => option.Level == 1));
        var fighter = PresetCharacters.BuildFreeplay(new() { HeroId = "player" }, 1);
        Check("Fury bonus slot requires Fury instinct", FreeplayOptions.Eligible(new() { HeroId = "player" }, new(1, FreeplayOptions.Fury), fighter).Count == 0);
        var build = new FreeplayBuild { HeroId = "arkus", Picks = [new(1, FreeplayOptions.Class, "moment-of-clarity")] };
        var hero = PresetCharacters.BuildFreeplay(build, 3);
        Check("Barbarian gains Rage, Quick-Tempered and Footfalls as class features", hero.Features.ActiveFeatures.OfType<RageFeature>().Count() == 1
            && hero.Features.ActiveFeatures.OfType<QuickTemperedFeature>().Count() == 1 && hero.Features.ActiveFeatures.OfType<FuriousFootfallsFeature>().Count() == 1);
        var eligible = FreeplayOptions.Eligible(new() { HeroId = "arkus" }, new(4, FreeplayOptions.Class), hero);
        Check("Class features do not consume Barbarian feat offers", eligible.All(option => option.Id is not "quick-tempered-barbarian" and not "furious-footfalls-barbarian"));
        Check("Fury cannot select Dragon-only Draconic Arrogance", eligible.All(option => option.Id != "draconic-arrogance"));
        using (var arena = new Arena())
        {
            arena.Register(hero); arena.Grid.PlaceCreature(hero, new PF2e.Vector2Int(2, 1)); hero.Actions.RefillActions();
            var rage = hero.Features.GetAllGrantedActions().Single(action => ActionIdentity.Is(action, "rage"));
            Check("Barbarian Rage is a Core action", rage is RageAction);
            Check("Moment of Clarity is disabled outside Rage", arena.Executor.GetSkillEntries(hero).Any(entry => entry.ActionId == "moment-of-clarity" && !entry.Castable));
            Check("Rage executes through the player dispatcher", await arena.Executor.ExecuteSelfSkill(hero, "rage") == ActionExecutionResult.Completed);
            Check("Rage's concentrate restriction reaches Core checks", new PF2e.Actions.SkillActions.DemoralizeAction().CanPerform(hero, arena.Target) == false);
            Check("Moment of Clarity executes through the player dispatcher", await arena.Executor.ExecuteSelfSkill(hero, "moment-of-clarity") == ActionExecutionResult.Completed);
            Check("Clarity permits Demoralize without ending Rage", hero.Combat.Rage.IsActive && hero.Conditions.GetActionRestriction(new PF2e.Actions.SkillActions.DemoralizeAction(), arena.Target) == null);
            hero.Combat.ResetTurnState();
            Check("Clarity expires at turn end", hero.Conditions.GetActionRestriction(new PF2e.Actions.SkillActions.DemoralizeAction(), arena.Target) != null);
        }
        var intimidating = PresetCharacters.BuildFreeplay(new() { HeroId = "arkus", Picks = [new(1, FreeplayOptions.Class, "raging-intimidation")] }, 1);
        using (var arena = new Arena())
        {
            arena.Register(intimidating); arena.Grid.PlaceCreature(intimidating, new PF2e.Vector2Int(2, 1)); RageRules.Begin(intimidating);
            Check("Raging Intimidation grants qualified Glare", intimidating.Features.ActiveFeatures.OfType<IntimidatingGlareFeature>().Any());
            arena.Runtime.Random.EnqueueD20(20);
            Check("Raging Demoralize executes through the player dispatcher", await arena.Executor.ExecuteSkillAction(intimidating, "demoralize", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("Raging Demoralize frightens its target", arena.Target.Conditions.HasCondition(Condition.Frightened));
        }
        intimidating.Combat.Rage.End();
        var saved = JsonSerializer.Deserialize<FreeplayResources>(JsonSerializer.Serialize(FreeplayResources.Capture(intimidating)))!;
        var run = new FreeplayRun { Level = 1, StartingLevel = 1, Party = [new() { HeroId = "arkus" }] };
        run.Resources["arkus"] = saved; run.GenerateFrontier();
        var restored = new FreeplaySession(new() { Run = run }, new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4));
        var rebuilt = restored.Heroes.Single(); RageRules.Begin(rebuilt);
        Check("Rage recovery survives JSON and character reconstruction", rebuilt.Health.TempHP == 0);
        rebuilt.Combat.Rage.End(); restored.Capture(); restored.Rebuild();
        Check("Rebuilding again does not reset Rage recovery", restored.Heroes.Single().Combat.Rage.SecondsSinceEnded == 0);
        Check("Travel advances Rage recovery", restored.Travel(restored.Run.Frontier[0].Id)
            && restored.Heroes.Single().Combat.Rage.SecondsSinceEnded >= 60);
    }
}
