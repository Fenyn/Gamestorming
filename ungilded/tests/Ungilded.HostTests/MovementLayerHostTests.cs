using PF2e.Core;
using PF2e.Data;
using PF2e.Grid;
using PF2e.Utilities;
using Ungilded.Combat;
using Ungilded.Content;
using Ungilded.Data;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.HostTests;

/// <summary>The move command's layers: walk, fly to an altitude, burrow; bands and legs per layer.</summary>
[TestFixture]
public class MovementLayerHostTests
{
    private static readonly object Source = new();

    [SetUp]
    public void Load() => HostData.EnsureLoaded();

    [Test]
    public async Task AFlyingHeroRaisesTheLayerAndFliesTheBandToIt()
    {
        var grid = BattleGrid.CreateFlat(12, 3);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        var player = PrologueCast.BuildPlayer();
        grid.PlaceCreature(player, new PF2eVec(1, 1));
        scope.Registry.Register(player);
        player.Actions!.RefillActions();
        MovementSpeedGrants.Grant(player, Source, MovementMode.Fly, 30);
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);
        var controller = new PlayerTurnController(executor);
        controller.BeginTurn(player);

        Assert.That(executor.GetMoveLayers(player), Is.EqualTo(new int?[] { null, 5, 10, 15, 20, 25, 30 }));
        controller.BeginMove();
        Assert.That(controller.MoveLayerFeet, Is.Null, "a grounded flyer starts on the walk");
        controller.ChangeMoveLayer(1);
        controller.ChangeMoveLayer(1);
        Assert.That(controller.MoveLayerFeet, Is.EqualTo(10));

        var plan = executor.GetMovePlan(player, 10);
        Assert.Multiple(() =>
        {
            Assert.That(plan.LayerFeet, Is.EqualTo(10));
            Assert.That(plan.Options[new PF2eVec(5, 1)], Is.EqualTo(new MoveOption(1, MoveKind.Fly)), "4 steps + 2 climbs = 30 ft");
            Assert.That(plan.Options[new PF2eVec(9, 1)].Actions, Is.EqualTo(2));
            Assert.That(plan.Options.ContainsKey(new PF2eVec(1, 1)), Is.True, "straight up in place");
        });

        Assert.That(await executor.ExecuteFly(player, new PF2eVec(5, 1), 10), Is.EqualTo(PF2e.Actions.ActionExecutionResult.Completed));
        Assert.That(player.AltitudeFeet, Is.EqualTo(10));
        Assert.That(executor.GetMoveLayers(player).Any(layer => layer == null), Is.False, "an airborne actor cannot walk");
        Assert.That(executor.GetMovePlan(player, null).Options, Is.Empty, "no Stride bands in the air");
        Assert.That(executor.GetStepTiles(player), Is.Empty, "no Step in the air");
        MovementSpeedGrants.Revoke(player, Source);
    }

    [Test]
    public void ABurrowerGetsABurrowLayerAndBandsUnderTheGround()
    {
        var grid = BattleGrid.CreateFlat(10, 1);
        using var scope = new EngineEncounterScope(grid, _ => false, _ => Task.FromResult(false), (_, _) => null);
        var rat = PrologueBestiary.Create(PrologueBestiary.SewerRatId, teamId: 1);
        grid.PlaceCreature(rat, new PF2eVec(0, 0));
        scope.Registry.Register(rat);
        rat.Actions!.RefillActions();
        MovementSpeedGrants.Grant(rat, Source, MovementMode.Burrow, 10);
        var executor = new PlayerActionExecutor(new BattleRunner(scope.Runtime), grid, PresetSpells.Get);

        Assert.That(executor.GetMoveLayers(rat)[0], Is.EqualTo(-BurrowRules.DepthFeet));
        var plan = executor.GetMovePlan(rat, -BurrowRules.DepthFeet);
        Assert.Multiple(() =>
        {
            Assert.That(plan.Options[new PF2eVec(2, 0)], Is.EqualTo(new MoveOption(1, MoveKind.Burrow)));
            Assert.That(plan.Options[new PF2eVec(4, 0)].Actions, Is.EqualTo(2));
        });
        MovementSpeedGrants.Revoke(rat, Source);
    }

    [Test]
    public void AFlyHoverShowsTheAltitudeOnTheHoverLine()
        => Assert.That(new MoveHoverView(1, MoveKind.Fly, 15).Label, Is.EqualTo("Fly 15 ft"));
}
