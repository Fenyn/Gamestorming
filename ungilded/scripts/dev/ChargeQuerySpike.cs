using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using Ungilded.Content;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Grid;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class ChargeQuerySpike : SpikeBase
{
    protected override Task RunSpikeAsync(DataManager data)
    {
        CheckManyTargets();
        CheckFreshQueries();
        return Task.CompletedTask;
    }

    private void CheckManyTargets()
    {
        var grid = BattleGrid.CreateFlat(32, 32);
        using var scope = new EngineEncounterScope(grid, _ => false,
            _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var actor = PrologueCast.BuildPlayer();
        grid.PlaceCreature(actor, new PF2eVec(4, 4));
        scope.Registry.Register(actor);
        var targets = new List<ICharacter>();
        for (int i = 0; i < 12; i++)
        {
            var target = PrologueCast.BuildFriend(teamId: 2);
            grid.PlaceCreature(target, new PF2eVec(8 + i % 4 * 2, 5 + i / 4 * 2));
            scope.Registry.Register(target);
            targets.Add(target);
        }

        var shared = new ChargeReachabilityQuery(grid, actor);
        int separateBuilds = 0;
        foreach (var target in targets)
        {
            var separate = new ChargeReachabilityQuery(grid, actor);
            var expected = separate.FindDestination(target);
            Check($"target {target.GridPosition}: same destination as a separate search",
                shared.FindDestination(target) == expected);
            separateBuilds += separate.MapBuildCount;
        }
        Check("12 candidates build one map instead of 12", shared.MapBuildCount == 1 && separateBuilds == 12);

        var emitter = new BattleEventEmitter(new BattleRunner(scope.Runtime));
        var skills = new SkillActions(grid, emitter, new MovementActions(grid, emitter));
        var plan = skills.GetSkillTargets(actor, "sudden-charge");
        var expectedTiles = CombatantQuery.TargetsInRange(scope.Registry, actor,
                SkillActionCatalog.Get("sudden-charge")!.RangeTiles!(actor), enemies: true)
            .Where(t => shared.FindDestination(t) != null)
            .SelectMany(CreatureTargetTiles.For).ToHashSet();
        Check("catalog target scan preserves legal target tiles", plan.Tiles.SetEquals(expectedTiles));

        // Warm both paths before reporting elapsed time. Timing is evidence, never a pass threshold.
        Measure(grid, actor, targets, reuse: false, iterations: 1);
        Measure(grid, actor, targets, reuse: true, iterations: 1);
        var baseline = Measure(grid, actor, targets, reuse: false, iterations: 20);
        var optimized = Measure(grid, actor, targets, reuse: true, iterations: 20);
        Godot.GD.Print($"[ChargeQuery] 20 scans / 12 targets / 32x32 board: separate {baseline:F2} ms, shared {optimized:F2} ms");
    }

    private void CheckFreshQueries()
    {
        var grid = BattleGrid.CreateFlat(18, 3);
        for (int x = 0; x < 18; x++)
        {
            grid.GetTile(new PF2eVec(x, 0)).Inaccessible = true;
            grid.GetTile(new PF2eVec(x, 2)).Inaccessible = true;
        }
        using var scope = new EngineEncounterScope(grid, _ => false,
            _ => Task.FromResult(false), (_, _) => null);
        using var entered = scope.Runtime.Enter();
        var actor = PrologueCast.BuildPlayer();
        var target = PrologueCast.BuildFriend(teamId: 2);
        grid.PlaceCreature(actor, new PF2eVec(1, 1));
        grid.PlaceCreature(target, new PF2eVec(8, 1));
        PF2eVec? Destination() => new ChargeReachabilityQuery(grid, actor).FindDestination(target);
        Check("corridor chooses the cheapest tile in reach", Destination() == new PF2eVec(7, 1));

        int speed = actor.Stats.BaseSpeedInFeet;
        actor.Stats.BaseSpeedInFeet = 5;
        Check("next query observes reduced speed", Destination() == null);
        actor.Stats.BaseSpeedInFeet = speed;
        Check("next query observes restored speed", Destination() == new PF2eVec(7, 1));
        var squeezed = new ConditionDefinition { Condition = Condition.Squeezed, DisplayName = "Squeezed" };
        actor.Conditions.AddCondition(squeezed);
        Check("next query observes a movement condition", Destination() == null);
        actor.Conditions.RemoveCondition(squeezed);
        Check("next query observes condition removal", Destination() == new PF2eVec(7, 1));

        var tile = grid.GetTile(new PF2eVec(4, 1));
        tile.DynamicBlocked = true;
        Check("next query observes blocked terrain", Destination() == null);
        tile.DynamicBlocked = false;
        tile.DynamicMovementCostExtra = 20;
        Check("next query observes terrain cost", Destination() == null);
        tile.DynamicMovementCostExtra = 0;

        var blocker = PrologueCast.BuildFriend(teamId: 2);
        grid.PlaceCreature(blocker, new PF2eVec(4, 1));
        Check("next query observes occupied corridor", Destination() == null);
        grid.RemoveCreature(blocker);
        Check("next query observes cleared occupancy", Destination() == new PF2eVec(7, 1));

        grid.MoveCreature(actor, new PF2eVec(7, 1));
        var adjacent = new ChargeReachabilityQuery(grid, actor);
        Check("an adjacent target needs no map", adjacent.FindDestination(target) == actor.GridPosition
            && adjacent.MapBuildCount == 0);
        grid.MoveCreature(target, new PF2eVec(14, 1));
        Check("next query observes target movement", Destination() == new PF2eVec(13, 1));
    }

    private static double Measure(BattleGrid grid, ICharacter actor, IReadOnlyList<ICharacter> targets,
        bool reuse, int iterations)
    {
        var watch = Stopwatch.StartNew();
        for (int i = 0; i < iterations; i++)
        {
            var shared = reuse ? new ChargeReachabilityQuery(grid, actor) : null;
            foreach (var target in targets)
                (shared ?? new ChargeReachabilityQuery(grid, actor)).FindDestination(target);
        }
        return watch.Elapsed.TotalMilliseconds;
    }
}
