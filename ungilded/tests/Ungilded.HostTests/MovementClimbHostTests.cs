using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The move command offers an Athletics Climb up a climbable face, and a climber part way up climbs on.</summary>
[TestFixture]
public class MovementClimbHostTests
{
    [SetUp]
    public void Load() => HostData.EnsureLoaded();

    [Test]
    public async Task AClimbableFaceIsAClimbOptionAndAHangingClimberClimbsOn()
    {
        var grid = BattleGrid.CreateFlat(6, 3);
        var cliff = grid.GetTile(new PF2eVec(3, 1));
        cliff.CornerHeights = TileCornerHeights.Flat(4 * TileCornerHeights.UnitsPerElevation);
        cliff.StaticClimbDC = 10;
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 1);
        grid.PlaceCreature(rat, new PF2eVec(2, 1));
        scope.Registry.Register(rat);
        rat.Actions!.RefillActions();
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);

        var plan = executor.GetMovePlan(rat, null);
        Assert.That(plan.Options[new PF2eVec(3, 1)], Is.EqualTo(new MoveOption(1, MoveKind.Climb)));
        Assert.That(plan.PathTo(new PF2eVec(3, 1), out var legs), Is.EqualTo(new[] { new PF2eVec(2, 1), new PF2eVec(3, 1) }));
        Assert.That(legs, Is.EqualTo(new[] { new PF2eVec(3, 1) }));

        scope.Runtime.Random.EnqueueD20(15);
        Assert.That(await executor.ExecuteClimb(rat, new PF2eVec(3, 1)), Is.EqualTo(PF2e.Actions.ActionExecutionResult.Completed));
        Assert.That(ClimbRules.IsClimbing(rat), Is.True, "20 ft is more than one Climb");
        Assert.That(rat.AltitudeFeet, Is.GreaterThan(0));
        var hanging = executor.GetMovePlan(rat, rat.AltitudeFeet);
        Assert.That(hanging.Options.Keys, Is.EqualTo(new[] { new PF2eVec(3, 1) }), "a hanging climber can only climb on");
        Assert.That(hanging.Options[new PF2eVec(3, 1)].Kind, Is.EqualTo(MoveKind.Climb));
    }
}
