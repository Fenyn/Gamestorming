using System.Linq;
using System.Threading.Tasks;
using PF2e.Actions;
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
    private async Task CheckBarbarianLevelSix()
    {
        string OptionId(string id) => id is "pain-tolerance" ? id + "-fighter" : id is "reactive-strike" ? id + "-barbarian" : id;
        var source = Data.FeatLookup.ClassFeats("barbarian", 6).Where(feat => feat.Level == 6).ToArray();
        Check("Barbarian level six contains thirteen source feats", source.Length == 13);
        foreach (var feat in source)
        {
            var option = FreeplayOptions.Find(OptionId(feat.Slug));
            Check($"{feat.Slug}: native level-six factory and access", option.Level == 6 && option.Heroes.Contains("arkus")
                && option.Factory().GetType() == BarbarianFeatCatalog.Create(feat.Slug).GetType());
        }
        PF2eCharacter Build(string instinct, string feat, string choice = "") => PresetCharacters.BuildFreeplay(new()
        { HeroId = "arkus", Instinct = instinct, InstinctChoice = choice, Picks = [new(6, FreeplayOptions.Class, OptionId(feat))] }, 6);
        foreach (var entry in new[] { ("spirit", "inner-strength"), ("spirit", "spirits-interference"), ("giant", "giants-stature"),
            ("dragon", "dragons-rage-breath"), ("elemental", "elemental-explosion") })
        {
            using var arena = new Arena(); var hero = Build(entry.Item1, entry.Item2); arena.Register(hero); arena.Grid.PlaceCreature(hero, new(1, 4));
            Check($"{entry.Item2}: selected instinct grants the roster feat", hero.Features.ActiveFeatures.Any(f => f.FeatureId == entry.Item2));
            RageRules.Begin(hero);
            if (entry.Item2 == "inner-strength") hero.Conditions.AddCondition(ConditionDatabase.Instance.Enfeebled, value: 2);
            Task<PF2e.Vector2Int?> Direction(ICharacter _, ICharacter __, System.Collections.Generic.IReadOnlyList<PF2e.Vector2Int> choices)
                => Task.FromResult<PF2e.Vector2Int?>(choices.FirstOrDefault());
            arena.Runtime.Choices.DestinationRequested += Direction;
            try
            {
                arena.Runtime.Random.EnqueueD20(1, 1, 1);
                var result = await arena.Executor.ExecuteSelfSkill(hero, entry.Item2);
                Check($"{entry.Item2}: player command completes", result == ActionExecutionResult.Completed);
                if (entry.Item2 == "inner-strength") Check("Inner Strength reduces the hosted enfeebled value", hero.Conditions.GetConditionValue(Condition.Enfeebled) == 1);
                if (entry.Item2 == "giants-stature") Check("Giant's Stature updates hosted footprint and reach", hero.TileWidth == 2 && MeleeThreatHelper.TryGetMeleeThreatReach(hero, out int reach) && reach >= 2);
                if (entry.Item2 == "spirits-interference") Check("Spirits' Interference arms its native ranged protection", hero.Combat.Rage.SpiritsInterference);
            }
            finally { arena.Runtime.Choices.DestinationRequested -= Direction; }
        }
        using (var arena = new Arena())
        {
            var hero = Build("superstition", "mage-hunter"); arena.Register(hero); arena.Grid.PlaceCreature(hero, new(2, 1));
            RageRules.Begin(hero); SpellWitnessRules.Record(arena.Target); arena.Runtime.Random.EnqueueD20(20);
            Check("Mage Hunter executes through the player command against a witnessed caster",
                await arena.Executor.ExecuteSkillAction(hero, "mage-hunter", arena.Target.GridPosition) == ActionExecutionResult.Completed
                && arena.Target.Conditions.GetConditionValue(Condition.Stupefied) == 2);
        }
        var giant = Build("giant", "giants-stature"); var resources = FreeplayResources.Capture(giant);
        TemporaryImmunityRules.Apply(giant, "dragons-rage-breath", System.TimeSpan.FromMinutes(10)); resources = FreeplayResources.Capture(giant);
        var restored = Build("giant", "giants-stature"); resources.Restore(restored);
        Check("Oversized starting weapon survives freeplay resource restoration", restored.Equipment.MainHandWeapon.BuiltForSize == CreatureSize.Large
            && restored.Conditions.GetConditionValue(Condition.Clumsy) == 1);
        Check("Ten-minute abilities survive freeplay resource restoration", TemporaryImmunityRules.IsImmune(restored, "dragons-rage-breath"));
        Check("Level six begins with one Barbarian feat unlocked", source.Count(feat => FreeplayOptions.StarterUnlocks.Contains(OptionId(feat.Slug))) == 1);
    }
}
