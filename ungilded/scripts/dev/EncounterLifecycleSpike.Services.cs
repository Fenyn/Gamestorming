using System;
using System.Threading.Tasks;
using Ungilded.Combat;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    private async Task CheckServiceTeardownUnderAnotherRuntime()
    {
        var scope = CreateScope();
        using var other = new EncounterRuntime();
        var otherRegistry = new CombatantRegistry();
        var otherManager = new ReactionManager(other, otherRegistry);
        var otherGrid = BattleGrid.CreateFlat(4, 4);
        otherGrid.WireDelegates(other.Spatial);
        using var spatialHandle = SpatialDelegates.Wire(otherGrid, other.Spatial, otherRegistry);
        Func<ICharacter, bool> ownership = _ => true;
        Func<ReactionPromptContext, Task<bool>> policy = _ => Task.FromResult(true);
        other.Reactions.IsPlayerControlled = ownership;
        other.Reactions.PlayerReactionPolicy = policy;
        int observedDamage = 0;
        ReactionEvents.DamageReactionHandler observer = (_, _, _, _) =>
        {
            observedDamage++;
            return Task.CompletedTask;
        };
        other.Reactions.OnDamageReactionCheck += observer;
        using (other.Enter()) otherManager.Subscribe();
        try
        {
            using var binding = other.Enter();
            var otherCover = other.Spatial.GetPositionalCover;
            var otherElevation = other.Spatial.GetTileElevation;
            scope.Dispose();
            Check("foreign runtime teardown clears the old reaction manager", scope.Runtime.Reactions.Manager == null
                && scope.Runtime.Reactions.ReactionStrike == null);
            Check("foreign runtime teardown removes old reaction observers", !scope.Runtime.Reactions.HasDamageReactionSubscriber
                && !scope.Runtime.Reactions.HasMovementReactionSubscriber);
            Check("foreign runtime teardown clears the old policies", scope.Runtime.Reactions.IsPlayerControlled == null
                && scope.Runtime.Reactions.PlayerReactionPolicy == null);
            Check("foreign runtime teardown clears old spatial providers", scope.Runtime.Spatial.GetPositionalCover == null
                && scope.Runtime.Spatial.IsFlankingAttacker == null && scope.Runtime.Spatial.GetTileElevation == null);
            Check("foreign runtime remains live", !other.Cancellation.IsCancellationRequested);
            Check("foreign runtime retains its manager and strike bridge", ReferenceEquals(other.Reactions.Manager, otherManager)
                && other.Reactions.ReactionStrike != null);
            Check("foreign runtime retains callable reaction policies", ReferenceEquals(other.Reactions.IsPlayerControlled, ownership)
                && other.Reactions.IsPlayerControlled(new PF2eCharacter())
                && ReferenceEquals(other.Reactions.PlayerReactionPolicy, policy)
                && await other.Reactions.PlayerReactionPolicy(new ReactionPromptContext()));
            Check("foreign runtime retains callable spatial providers", ReferenceEquals(other.Spatial.GetPositionalCover, otherCover)
                && ReferenceEquals(other.Spatial.GetTileElevation, otherElevation)
                && other.Spatial.HasLineOfEffect(new PF2eVec(0, 0), new PF2eVec(1, 1))
                && other.Spatial.GetTileElevation(new PF2eVec(0, 0)) == 0);
            var target = MakeTarget();
            int before = target.Health.CurrentHP;
            await other.Reactions.DeliverDamage(target, target, new DamageResult { TotalDamage = 2 });
            Check("foreign runtime damage manager and observer each run once", observedDamage == 1
                && target.Health.CurrentHP == before - 2);
        }
        finally
        {
            scope.Dispose();
            other.Reactions.OnDamageReactionCheck -= observer;
            using (other.Enter()) otherManager.Unsubscribe();
        }
    }

    private void CheckExplicitSpatialHandleOwnership()
    {
        using var first = new EncounterRuntime();
        using var second = new EncounterRuntime();
        var grid = BattleGrid.CreateFlat(4, 4);
        using var firstHandle = SpatialDelegates.Wire(grid, first.Spatial, new CombatantRegistry());
        using var secondHandle = SpatialDelegates.Wire(grid, second.Spatial, new CombatantRegistry());
        var secondLine = second.Spatial.HasLineOfEffect;
        using var binding = second.Enter();
        firstHandle.Dispose();
        Check("explicit spatial handle clears all six original providers", first.Spatial.IsFlankingAttacker == null
            && first.Spatial.GetPositionalCover == null && first.Spatial.IsAdjacentToTerrainCover == null
            && first.Spatial.HasLineOfSight == null && first.Spatial.HasLineOfEffect == null
            && first.Spatial.GetTileCover == null);
        Check("explicit spatial handle preserves another runtime's provider", ReferenceEquals(second.Spatial.HasLineOfEffect, secondLine)
            && second.Spatial.HasLineOfEffect(new PF2eVec(0, 0), new PF2eVec(1, 1)));
    }

    private void CheckCapturedFlankingRegistry()
    {
        using var scope = CreateScope();
        var attacker = MakeTarget();
        var target = MakeTarget();
        var ally = MakeTarget();
        attacker.TeamId = ally.TeamId = 1;
        target.TeamId = 2;
        attacker.GridPosition = new PF2eVec(0, 1);
        target.GridPosition = new PF2eVec(1, 1);
        ally.GridPosition = new PF2eVec(2, 1);
        scope.Registry.Register(attacker);
        scope.Registry.Register(target);
        scope.Registry.Register(ally);
        var flanking = scope.Runtime.Spatial.IsFlankingAttacker;
        var previous = scope.Runtime.World.Registry;
        using var entered = scope.Runtime.Enter();
        try
        {
            scope.Runtime.World.Registry = new CombatantRegistry();
            Check("flanking fixture differs from the replacement world registry",
                !FlankingRules.IsFlankingAttacker(target, attacker));
            Check("captured host flanking provider retains its registry", flanking(target, attacker));
            Check("captured AI flanking query retains its registry",
                scope.CombatQueries.WouldFlankFrom(attacker.GridPosition, attacker.TileWidth, target, attacker));
        }
        finally { scope.Runtime.World.Registry = previous; }
    }
}
