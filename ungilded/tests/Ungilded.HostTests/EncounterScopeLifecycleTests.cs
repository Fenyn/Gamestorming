using PF2e.Actions;
using PF2e.AI;
using PF2e.Core;
using PF2e.Events;
using PF2e.Grid;
using PF2e.TurnManagement;
using PF2e.Utilities;
using Ungilded.Combat;

namespace Ungilded.HostTests;

/// <summary>Plain C# ports of the encounter_lifecycle_spike ownership checks. A scope wires its
/// services on its own runtime only; callers reach them by entering that runtime.</summary>
[TestFixture]
public class EncounterScopeLifecycleTests
{
    [Test]
    public void RepeatedSetupAndTeardown_WiresAndReleasesItsRuntime()
    {
        for (int i = 0; i < 3; i++)
        {
            var scope = CreateScope();
            using (scope.Runtime.Enter())
            {
                Assert.That(ReactionManager.Instance, Is.SameAs(scope.Reactions));
                Assert.That(TurnManager.Instance, Is.SameAs(scope.Turns));
                Assert.That(CombatantRegistry.Instance, Is.SameAs(scope.Registry));
            }
            scope.Dispose();
            scope.Dispose();
            Assert.That(Released(scope), Is.True, $"teardown {i + 1} releases the runtime's services");
        }
    }

    [Test]
    public void InvalidSetup_IsRejected()
    {
        Assert.Throws<ArgumentNullException>(() =>
            new EngineEncounterScope(null!, _ => false, _ => Task.FromResult(false), (_, _) => null));
    }

    [Test]
    public void OverlappingScopes_EachKeepTheirOwnServices()
    {
        using var first = CreateScope();
        Func<PF2e.Vector2Int, int>? firstElevation;
        using (first.Runtime.Enter()) firstElevation = AreaCalculator.GetTileElevation;

        using (var second = CreateScope())
        {
            using (second.Runtime.Enter())
            {
                Assert.That(TurnManager.Instance, Is.SameAs(second.Turns));
                Assert.That(AreaCalculator.GetTileElevation, Is.Not.SameAs(firstElevation));
            }
            using (first.Runtime.Enter())
            {
                Assert.That(TurnManager.Instance, Is.SameAs(first.Turns));
                Assert.That(CombatantRegistry.Instance, Is.SameAs(first.Registry));
                Assert.That(ReactionManager.Instance, Is.SameAs(first.Reactions));
            }
        }

        using (first.Runtime.Enter())
        {
            Assert.That(TurnManager.Instance, Is.SameAs(first.Turns), "disposing the second scope leaves the first wired");
            Assert.That(AreaCalculator.GetTileElevation, Is.SameAs(firstElevation));
        }
    }

    [Test]
    public void Dispose_CancelsTheScopeToken()
    {
        var scope = CreateScope();
        var token = scope.Cancellation;
        scope.Dispose();
        Assert.That(token.IsCancellationRequested, Is.True);
    }

    private static EngineEncounterScope CreateScope() => new(BattleGrid.CreateFlat(4, 4),
        _ => false, _ => Task.FromResult(false), (_, _) => null);

    private static bool Released(EngineEncounterScope scope)
    {
        var runtime = scope.Runtime;
        return runtime.World.Turns == null && runtime.World.Registry == null
            && runtime.Reactions.Manager == null && runtime.Reactions.PlayerReactionPolicy == null
            && runtime.MovementPolicy.Grid == null && runtime.MovementPolicy.ValidateStep == null
            && runtime.Spatial.GetTileElevation == null && runtime.Planning.CombatQueries == null;
    }
}
