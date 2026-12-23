using System.Reflection;
using System.Runtime.CompilerServices;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.RuleEvents.Features;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Data;
using Ungilded.Freeplay;

namespace Ungilded.HostTests;

/// <summary>
/// Freeplay builds its enemies before the fight's encounter runtime exists. Every creature it can field
/// must build there under strict mode, and must work once the fight registers it.
/// </summary>
[TestFixture, NonParallelizable]
public class FreeplayEnemyCreationHostTests
{
    private static DataManager _data = null!;

    [OneTimeSetUp]
    public void LoadPacks()
    {
        HostData.EnsureLoaded();
        var loader = new PackLoader(HostData.PacksRoot);
        loader.LoadAll();
        // DataManager is a Godot node and cannot be constructed outside the engine. The builder reads only
        // the loader behind it.
        _data = (DataManager)RuntimeHelpers.GetUninitializedObject(typeof(DataManager));
        GC.SuppressFinalize(_data);
        typeof(DataManager).GetField("_loader", BindingFlags.Instance | BindingFlags.NonPublic)!.SetValue(_data, loader);
    }

    private static FreeplayRun Run(int seed, int threat) => new()
    {
        Seed = seed, StartingLevel = threat, Level = threat,
        Current = new FreeplayNode(0, FreeplayNodeKind.Battle, 3, "forest", "wild"),
    };

    private static EnemyDefinition Troll()
        => FreeplayEncounters.EligibleCreatures(_data).First(e => e.CreatureName.Contains("Troll") && e.UsesDyingRules);

    [Test]
    public void EveryCreatureFreeplayCanPickBuildsOutsideAnEncounter()
    {
        Assert.That(EncounterRuntime.Current, Is.Null);
        var failures = new List<string>();
        foreach (var definition in FreeplayEncounters.EligibleCreatures(_data))
            try { CreatureFactory.Create(definition, 2); }
            catch (InvalidOperationException e)
            {
                failures.Add($"{definition.CreatureName} ({definition.StatBlock.CreatureLevel}): {e.Message}");
            }
        Assert.That(failures, Is.Empty, string.Join("\n", failures));
    }

    [Test]
    public void AFreeplayFightAtTrollLevelBuildsForEverySeed()
    {
        const int threat = 7;
        const int seeds = 60;
        int trolls = 0;
        var failures = new List<string>();
        for (int seed = 0; seed < seeds; seed++)
            try
            {
                var setup = FreeplayEncounters.Build(_data, Run(seed, threat), Array.Empty<PF2eCharacter>());
                if (setup.Enemies.Any(e => e.Item1.Health.UsesDyingRules)) trolls++;
            }
            catch (InvalidOperationException e) { failures.Add($"seed {seed}: {e}"); }
        Assert.That(failures, Is.Empty, $"{failures.Count} of {seeds} fights did not build. First: {failures.FirstOrDefault()}");
        Assert.That(trolls, Is.GreaterThan(0), "no fight fielded a creature with regeneration");
    }

    [Test]
    public void ATrollBuiltBeforeTheFightRegeneratesInIt()
    {
        var troll = CreatureFactory.Create(Troll(), 2);
        var rat = CreatureFactory.Create(FreeplayEncounters.EligibleCreatures(_data).First(e => e.CreatureName == "Giant Rat"), 1);
        var grid = BattleGrid.CreateFlat(8, 8);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        grid.PlaceCreature(rat, new(0, 0));
        grid.PlaceCreature(troll, new(5, 5));
        // CombatSession subscribes the dying system before the encounter registers its creatures.
        troll.Health.DyingSystem.SubscribeToTurnEvents(scope.Turns);
        scope.Turns.StartEncounterWithFixedOrder(new List<ICharacter> { rat, troll });

        int amount = troll.Features.ActiveFeatures.OfType<RegenerationFeature>().Single().Amount;
        int full = troll.Health.CurrentHP;
        troll.Health.TakeDamage(new DamageResult { TotalDamage = amount + 5, DamageType = DamageType.Slashing });
        scope.Turns.EndTurn();
        Assert.That(troll.Health.CurrentHP, Is.EqualTo(full - 5), "regeneration heals once at the start of its turn");

        scope.Turns.EndTurn();
        troll.Health.TakeDamage(new DamageResult { TotalDamage = full, DamageType = DamageType.Slashing });
        Assert.That(troll.Conditions.HasCondition(Condition.Dying), Is.True);
        scope.Turns.EndTurn();
        Assert.That(troll.Conditions.HasCondition(Condition.Dying), Is.False, "the heal comes before the recovery check");
        Assert.That(troll.Health.CurrentHP, Is.EqualTo(amount));
    }
}
