using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Import;
using PF2e.TurnManagement;
using Ungilded.Combat;

namespace Ungilded.HostTests;

/// <summary>
/// Two complete host encounters at once. Each scope keeps its own dice, damage reactions,
/// registry and outcome channel, and ending one leaves the other running. Strict ambient mode is on
/// for the host tests, so a path that ran with no runtime entered throws instead of reaching the
/// unbound services.
/// </summary>
[TestFixture, NonParallelizable]
public class TwoEncounterHostTests
{
    private EnemyDefinition _soldier = null!;

    [OneTimeSetUp]
    public void LoadCreature()
    {
        HostData.EnsureLoaded();
        _soldier = GameDataLoader.LoadCreature(Path.Combine(HostData.PacksRoot, "pathfinder-monster-core", "hobgoblin-soldier.json"));
    }

    [Test]
    public void InterleavedOwnedScopes_ReplayTheirSequentialRuns()
    {
        var sequentialOrder = new List<string>();
        using var firstAlone = new HostEncounterArena(_soldier, 101, "first", sequentialOrder);
        var firstAloneResult = Pump.Run(firstAlone.Run);
        var firstAloneTail = firstAlone.DiceTail();
        using var secondAlone = new HostEncounterArena(_soldier, 202, "second", sequentialOrder);
        var secondAloneResult = Pump.Run(secondAlone.Run);
        var secondAloneTail = secondAlone.DiceTail();

        var order = new List<string>();
        using var first = new HostEncounterArena(_soldier, 101, "first", order);
        using var second = new HostEncounterArena(_soldier, 202, "second", order);
        var results = Pump.Run(() => Task.WhenAll(first.Run(), second.Run()));

        Assert.That(results, Is.EqualTo(new[] { firstAloneResult, secondAloneResult }));
        Assert.That(first.Log, Is.EqualTo(firstAlone.Log), "the first encounter's dice and events do not depend on the second");
        Assert.That(second.Log, Is.EqualTo(secondAlone.Log), "the second encounter's dice and events do not depend on the first");
        Assert.That(first.DiceTail(), Is.EqualTo(firstAloneTail), "the first runtime drew the same number of dice");
        Assert.That(second.DiceTail(), Is.EqualTo(secondAloneTail), "the second runtime drew the same number of dice");
        Assert.That(Switches(order), Is.GreaterThan(10), "the encounters alternated many times");
        Assert.That(order.IndexOf("second"), Is.LessThan(order.LastIndexOf("first")));

        foreach (var arena in new[] { first, second, firstAlone, secondAlone })
        {
            Assert.That(arena.Log.Any(line => line.StartsWith(nameof(BattleEventType.AttackRolled))), Is.True);
            Assert.That(arena.TurnStarts, Is.GreaterThan(1));
            Assert.That(arena.OwnDamageChecks, Is.GreaterThan(0), "damage reactions hear their own encounter");
            Assert.That(arena.ForeignDamageChecks, Is.Zero, "damage reactions never hear the other encounter");
            Assert.That(arena.OwnOutcomes, Is.GreaterThan(0));
            Assert.That(arena.ForeignOutcomes, Is.Zero, "outcomes carry only this runtime's combatants");
            Assert.That(arena.ForeignRegistryReads, Is.Zero, "the registry holds only this encounter's combatants");
        }
    }

    [Test]
    public void DisposingOneOwnedScope_LeavesTheOtherRunning()
    {
        using var alone = new HostEncounterArena(_soldier, 303, "second", new List<string>());
        var aloneResult = Pump.Run(alone.Run);
        var aloneTail = alone.DiceTail();

        var order = new List<string>();
        using var first = new HostEncounterArena(_soldier, 101, "first", order);
        using var second = new HostEncounterArena(_soldier, 303, "second", order);
        second.AfterPresent = arena => { if (arena.Log.Count == 12) first.Dispose(); };
        Exception? firstFault = null;
        var result = Pump.Run(async () =>
        {
            var firstRun = first.Run();
            var secondResult = await second.Run();
            try { await firstRun; }
            catch (Exception fault) { firstFault = fault; }
            return secondResult;
        });

        Assert.That(first.Scope.Cancellation.IsCancellationRequested, Is.True);
        Assert.That(firstFault, Is.Not.Null, "the disposed encounter stopped");
        Assert.That(result, Is.EqualTo(aloneResult));
        Assert.That(second.Log, Is.EqualTo(alone.Log), "the other encounter played on unchanged");
        Assert.That(second.DiceTail(), Is.EqualTo(aloneTail));
        Assert.That(second.ForeignDamageChecks + second.ForeignOutcomes + second.ForeignRegistryReads, Is.Zero);
    }

    [Test]
    public void ThreeScopes_EachResolveTheirOwnServices()
    {
        using var first = new HostEncounterArena(_soldier, 101, "first", new List<string>());
        using var second = new HostEncounterArena(_soldier, 202, "second", new List<string>());
        using var third = new EngineEncounterScope(PF2e.Grid.BattleGrid.CreateFlat(4, 4),
            _ => false, _ => Task.FromResult(false), (_, _) => null);

        foreach (var scope in new[] { first.Scope, second.Scope, third })
            using (scope.Runtime.Enter())
            {
                Assert.That(CombatantRegistry.Instance, Is.SameAs(scope.Registry));
                Assert.That(TurnManager.Instance, Is.SameAs(scope.Turns));
            }
        Assert.That(first.Scope.SpellZones.Registry, Is.SameAs(PF2e.Spellcasting.Zones.SpellZoneRegistry.For(first.Scope.Runtime)));
        Assert.That(second.Scope.SpellZones.Registry, Is.Not.SameAs(first.Scope.SpellZones.Registry));

        first.Dispose();
        Assert.That(first.Scope.SpellZones.Released, Is.True);
        Assert.That(second.Scope.SpellZones.Released || third.SpellZones.Released, Is.False);
        using (second.Scope.Runtime.Enter())
            Assert.That(CombatantRegistry.Instance, Is.SameAs(second.Scope.Registry), "disposing one scope leaves the others wired");
    }

    private static int Switches(List<string> order) => order.Zip(order.Skip(1)).Count(pair => pair.First != pair.Second);
}
