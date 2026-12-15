using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Equipment;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using PF2e.Utilities;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

public partial class SkillOutcomeSpike
{
    private async Task CheckRemainingBarbarianLevelFour()
    {
        var source = Data.FeatLookup.ClassFeats("barbarian", 4).Where(feat => feat.Level == 4).ToArray();
        Check("Barbarian level four has fourteen source feats", source.Length == 14);
        string[] shared = ["swipe", "barreling-charge", "farabellus-flip", "inured-to-alchemy"];
        foreach (var feat in source)
        {
            var option = FreeplayOptions.Find(shared.Contains(feat.Slug) ? feat.Slug + "-fighter" : feat.Slug);
            Check($"{feat.Slug}: source feat has reusable native level-four mechanics", option.Heroes.Contains("arkus") && option.Level == 4
                && option.Factory().LevelRequirement == 4 && option.Factory().GetType().Assembly == typeof(FormStrikeAction).Assembly);
        }
        Check("Barbarian source coverage through level four totals twenty-nine feats", BarbarianFeatCatalog.Ids.Count(id => BarbarianFeatCatalog.Create(id).LevelRequirement <= 4) == 29);
        Check("Wounded Rage remains the only starting level-four unlock", source.Count(feat => FreeplayOptions.StarterUnlocks.Contains(feat.Slug)) == 1);
        PF2eCharacter Build(string id) => PresetCharacters.BuildFreeplay(new() { HeroId = "arkus", Picks = [new(4, FreeplayOptions.Class, id)] }, 4);
        using (var arena = new Arena())
        {
            var hero = Build("oversized-throw"); arena.Register(hero); arena.Grid.PlaceCreature(hero, new(2, 1)); hero.Equipment.StowMainHand(); RageRules.Begin(hero);
            var rock = new ThrowableObject("Loose stone", new(2, 2), CreatureSize.Medium, 4, new ItemStructure { Hardness = 0, MaxHP = 100, BrokenThreshold = 50 });
            arena.Grid.GetTile(rock.Position).ThrowableObjects.Add(rock); arena.Runtime.Random.EnqueueD20(1);
            Check("Oversized Throw executes through its player command", await arena.Executor.ExecuteSkillAction(hero, "oversized-throw", arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check("A missed Oversized Throw still damages and moves its selected object", rock.Durability.CurrentHP < 100 && rock.Position == arena.Target.GridPosition
                && hero.Actions.TotalActionsRemaining == 1 && hero.Combat.AttacksMadeThisTurn == 1);
        }
        foreach (bool bleeding in new[] { false, true })
        {
            using var arena = new Arena(); var hero = Build(bleeding ? "rip-and-tear" : "brutal-crush");
            var attack = new WeaponDefinition { ItemName = bleeding ? "Claw" : "Fist", Category = WeaponCategory.Unarmed, Group = WeaponGroup.Brawling,
                CountsAsFist = !bleeding, DamageDice = new DiceFormula(1, 6, 0), DamageType = bleeding ? DamageType.Slashing : DamageType.Bludgeoning,
                Traits = new(new[] { new TraitDefinition { TraitId = "unarmed" } }) };
            hero.Features.GrantFeature(new AnimalInstinctFeature { BestialAttacks = [attack] });
            if (!hero.Features.ActiveFeatures.Any(f => f.FeatureId == (bleeding ? "rip-and-tear" : "brutal-crush")))
                hero.Features.GrantFeature(FreeplayOptions.Find(bleeding ? "rip-and-tear" : "brutal-crush").Factory());
            arena.Register(hero); arena.Grid.PlaceCreature(hero, new(2, 1));
            arena.Target.Health.OverrideMaxHP(500); RageRules.Begin(hero); arena.Runtime.Random.EnqueueD20(20);
            Check("Form Strike selects the native form-granted attack", await arena.Executor.ExecuteSkillAction(hero, "form-strike", arena.Target.GridPosition) == ActionExecutionResult.Completed
                && hero.Combat.History.Strike.GrantedByTransformation);
            arena.Runtime.Random.EnqueueD20(20); string id = bleeding ? "rip-and-tear" : "brutal-crush";
            Check($"{id}: follow-up executes through its player command", await arena.Executor.ExecuteSkillAction(hero, id, arena.Target.GridPosition) == ActionExecutionResult.Completed);
            Check($"{id}: source condition is applied", bleeding ? arena.Target.Conditions.GetAllConditions().Any(c => c.PersistentDamage?.DamageType == DamageType.Bleed)
                : arena.Target.Conditions.GetConditionValue(Condition.Stupefied) == 3);
        }
        using (var arena = new Arena())
        {
            var hero = Build("creature-comforts"); hero.Features.GrantFeature(new AnimalInstinctFeature());
            hero.Features.GrantFeature(new CreatureComfortsFeature()); arena.Register(hero); RageRules.Begin(hero);
            hero.Conditions.AddCondition(ConditionDatabase.Instance.Frightened, value: 2); await arena.Runtime.Lifetime.DrainAsync();
            Check("Creature Comforts reacts to fear during a native form", hero.Conditions.GetConditionValue(Condition.Frightened) == 1
                && !hero.Actions.ReactionAvailable && hero.Actions.TotalActionsRemaining == 3);
        }
        using (var arena = new Arena())
        {
            var hero = Build("ghost-wrangler"); hero.Features.GrantFeature(new SpiritInstinctFeature());
            Check("Ghost Wrangler becomes eligible with Spirit instinct", FreeplayOptions.Eligible(new() { HeroId = "arkus" }, new(4, FreeplayOptions.Class), hero).Any(o => o.Id == "ghost-wrangler"));
            hero.Features.GrantFeature(new GhostWranglerFeature()); arena.Register(hero); RageRules.Begin(hero);
            Check("Ghost Wrangler executes through its player command", await arena.Executor.ExecuteSelfSkill(hero, "ghost-wrangler") == ActionExecutionResult.Completed
                && GhostWranglerRules.Active(hero) && GhostWranglerRules.HasGhostTouch(hero, WeaponAttackCalculator.DefaultUnarmedInstance));
        }
        using (var arena = new Arena())
        {
            var hero = Build("raging-athlete"); arena.Register(hero); arena.Grid.PlaceCreature(hero, new(1, 4)); RageRules.Begin(hero);
            Task<PF2e.Vector2Int?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2e.Vector2Int> choices)
                => Task.FromResult<PF2e.Vector2Int?>(choices.Contains(new(5, 4)) ? new(5, 4) : null);
            arena.Runtime.Choices.DestinationRequested += Choose;
            try
            {
                Check("Raging Athlete supplies native climb and swim Speeds", StatsCalculator.GetEffectiveSpeed(hero, MovementMode.Climb) == StatsCalculator.GetEffectiveSpeed(hero)
                    && StatsCalculator.GetEffectiveSpeed(hero, MovementMode.Swim) == StatsCalculator.GetEffectiveSpeed(hero));
                Check("Raging Athlete's extended Leap executes through the player command", await arena.Executor.ExecuteSelfSkill(hero, "leap") == ActionExecutionResult.Completed
                    && hero.GridPosition == new PF2e.Vector2Int(5, 4) && hero.Actions.TotalActionsRemaining == 2);
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Choose; }
        }
        using (var arena = new Arena())
        {
            var hero = Build("spiritual-guides"); hero.Features.GrantFeature(new SpiritInstinctFeature());
            hero.Features.GrantFeature(new SpiritualGuidesFeature()); arena.Register(hero); arena.Grid.PlaceCreature(hero, new(2, 1));
            arena.Target.Conditions.AddCondition(ConditionDatabase.Instance.Hidden);
            int extra = StatsCalculator.CalculatePerception(hero) + 15 - (10 + SkillCalculator.CalculateSkillBonus(arena.Target, Skill.Stealth));
            arena.Target.Modifiers.AddModifier(new ConditionModifier { TargetStat = StatType.Stealth, Type = ModifierType.Untyped, Value = extra, Source = "Spike Stealth" });
            arena.Runtime.Random.EnqueueD20(10); arena.Runtime.Random.EnqueueD20(20);
            Check("Spiritual Guides rerolls a hosted Seek before applying detection", await arena.Executor.ExecuteSkillAction(hero, "seek", arena.Target.GridPosition) == ActionExecutionResult.Completed
                && DetectionRules.StateOf(hero, arena.Target) == DetectionState.Observed && !hero.Actions.ReactionAvailable
                && hero.CooldownTracker.GetDailyUsesConsumed("spiritual-guides") == 1);
        }
        var fury = Build("oversized-throw");
        var eligible = FreeplayOptions.Eligible(new() { HeroId = "arkus" }, new(4, FreeplayOptions.Class), fury).Select(o => o.Id).ToArray();
        Check("Fury cannot select Animal or Spirit feats", !eligible.Intersect(new[] { "brutal-crush", "rip-and-tear", "creature-comforts", "ghost-wrangler", "spiritual-guides" }).Any());
        Check("Supernatural Senses requires Acute Scent or innate scent in freeplay", !eligible.Contains("supernatural-senses"));
        foreach (var mode in new[] { MovementMode.Climb, MovementMode.Swim })
        {
            using var arena = new Arena(); var hero = Build("raging-athlete"); arena.Register(hero); arena.Grid.PlaceCreature(hero, new(1, 4)); RageRules.Begin(hero);
            foreach (var tile in arena.Grid.AllTiles) { tile.StaticClimbDC = 15; tile.Water = mode == MovementMode.Swim; }
            Task<PF2e.Vector2Int?> Choose(ICharacter _, ICharacter __, IReadOnlyList<PF2e.Vector2Int> options) => Task.FromResult<PF2e.Vector2Int?>(new(3, 4));
            arena.Runtime.Choices.DestinationRequested += Choose;
            try
            {
                string id = mode == MovementMode.Climb ? "climb-speed" : "swim-speed";
                Check($"{id}: Raging Athlete movement executes through its player command", await arena.Executor.ExecuteSelfSkill(hero, id) == ActionExecutionResult.Completed
                    && hero.GridPosition == new PF2e.Vector2Int(3, 4) && hero.Actions.TotalActionsRemaining == 2);
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Choose; }
        }
    }
}
