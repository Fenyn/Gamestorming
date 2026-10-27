using System;
using System.Threading.Tasks;
using Ungilded.Autoload;
using Ungilded.Combat;
using PF2e.Actions;
using PF2e.AI;
using PF2e.CharacterComponents;
using PF2e.Classes;
using PF2e.Conditions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Events;
using PF2e.Grid;
using PF2e.RuleEvents;
using PF2e.TurnManagement;
using PF2e.Utilities;

namespace Ungilded.Dev;

/// <summary>Scopes that coexist, rollback, repeated teardown, and cancellation of owned encounter waits.
/// Every scope wires its services on its own runtime only.</summary>
public partial class EncounterLifecycleSpike : SpikeBase
{
    protected override async Task RunSpikeAsync(DataManager data)
    {
        CheckInvalidSetup();
        CheckPartialSetupFailure();
        await CheckOverlapAndStaleDispose();
        await CheckPendingCancellation();
        CheckDisposalBoundary();
        CheckForeignReactionOwner();
        await CheckSuspendedSessionTeardown();
        await CheckParkedPlayerTeardown();
        CheckSideChangeDecidesEncounter();
        await CheckPendingPlayerActionTeardown();
        CheckRejectedSetupRandomIsolation();
        await CheckExternalRuntimeOwner();
        await CheckTutorialTurnStartedTeardown();
        await CheckDeferredTutorialTeardown();
        await CheckLinkedSpellIsolation(healing: true);
        await CheckLinkedSpellIsolation(healing: false);
        CheckEidolonCompanion();
        await CheckServiceTeardownUnderAnotherRuntime();
        CheckExplicitSpatialHandleOwnership();
        CheckCapturedFlankingRegistry();
        CheckWorldTeardownUnderAnotherRuntime();
        await CheckSessionWorldTeardownUnderAnotherRuntime();
        await CheckFaultedSessionTeardown();
        await CheckHostedPlayerTurnMenu();
        CheckOwnedStateTeardown();
        CheckHostPolicyAndFeatureState();
        CheckHostScopeServices();
        for (int i = 0; i < 3; i++)
        {
            var scope = CreateScope();
            Check($"setup {i + 1} wires its manager on its runtime", ReferenceEquals(scope.Runtime.Reactions.Manager, scope.Reactions));
            scope.Dispose();
            scope.Dispose();
            Check($"teardown {i + 1} releases its runtime's services", Released(scope));
        }
    }

    private static EngineEncounterScope CreateScope() => new(BattleGrid.CreateFlat(4, 4),
        _ => false, _ => Task.FromResult(false), (_, _) => null);

    private void CheckInvalidSetup()
    {
        bool rejected = false;
        try { using var scope = new EngineEncounterScope(null!, _ => false, _ => Task.FromResult(false), (_, _) => null); }
        catch (ArgumentNullException) { rejected = true; }
        Check("invalid setup is rejected", rejected);
    }

    private void CheckPartialSetupFailure()
    {
        bool reachedSubscriptions = false;
        bool failed = false;
        EncounterSpatial? wired = null;
        try
        {
            using var scope = new EngineEncounterScope(BattleGrid.CreateFlat(4, 4), _ => false,
                _ => Task.FromResult(false), (_, _) => null, null, _ => Task.CompletedTask, null,
                (_, spatial, registry) =>
                {
                    wired = spatial;
                    reachedSubscriptions = registry != null && spatial.GetTileElevation != null;
                    throw new InvalidOperationException("Injected spatial adapter failure");
                });
        }
        catch (InvalidOperationException e) when (e.Message == "Injected spatial adapter failure") { failed = true; }
        Check("setup failure occurs after grid wiring", failed && reachedSubscriptions);
        Check("failed setup releases the grid delegates it wired", wired is { GetTileElevation: null });
        using var next = CreateScope();
        Check("a retry after a failed setup wires its own runtime", ReferenceEquals(next.Runtime.World.Turns, next.Turns));
    }

    private async Task CheckOverlapAndStaleDispose()
    {
        var first = CreateScope();
        var second = CreateScope();
        try
        {
            Check("two scopes coexist, each with its own services", ReferenceEquals(first.Runtime.World.Turns, first.Turns)
                && ReferenceEquals(second.Runtime.World.Turns, second.Turns)
                && ReferenceEquals(first.Runtime.Reactions.Manager, first.Reactions)
                && ReferenceEquals(second.Runtime.Reactions.Manager, second.Reactions)
                && !ReferenceEquals(first.Runtime.Spatial.GetTileElevation, second.Runtime.Spatial.GetTileElevation));
            var target = MakeTarget();
            int before = target.Health.CurrentHP;
            using (first.Runtime.Enter())
                await first.Runtime.Reactions.DeliverDamage(target, target, new DamageResult { TotalDamage = 2 });
            Check("a second scope does not duplicate damage delivery", target.Health.CurrentHP == before - 2);

            var pending = new TaskCompletionSource();
            second.Runtime.Lifetime.Track(pending.Task);
            second.Runtime.Random.EnqueueD20(17);
            first.Dispose();
            first.ReleaseDiceOverrides();
            Check("disposing one scope leaves the other wired", ReferenceEquals(second.Runtime.Reactions.Manager, second.Reactions)
                && ReferenceEquals(second.Runtime.World.Turns, second.Turns) && second.Runtime.Reactions.ReactionStrike != null);
            Check("disposing one scope leaves the other's pending work", second.Runtime.Lifetime.HasPending);
            Check("disposing one scope leaves the other's forced dice", second.Runtime.Random.RollD20() == 17);
            pending.SetResult();
            await second.Runtime.Lifetime.DrainAllAsync();
        }
        finally
        {
            first.Dispose();
            second.Dispose();
        }
    }

    private async Task CheckPendingCancellation()
    {
        var policyInput = new TaskCompletionSource<bool>();
        var movementInput = new TaskCompletionSource();
        int policyCalls = 0;
        var scope = new EngineEncounterScope(BattleGrid.CreateFlat(4, 4), _ => true,
            _ => { policyCalls++; return policyInput.Task; }, (_, _) => null,
            movementGate: _ => movementInput.Task);
        var capturedPolicy = scope.Runtime.Reactions.PlayerReactionPolicy;
        var policy = capturedPolicy(new ReactionPromptContext());
        Task movement;
        using (scope.Runtime.Enter())
        {
            movement = scope.Runtime.Reactions.CheckMovementReactions(new BeforeMoveEventArgs(
                new PF2eCharacter(), new PF2e.Vector2Int(1, 1), new PF2e.Vector2Int(2, 1), 2, 5));
            scope.Runtime.Lifetime.Track(movement);
        }
        Check("policy and movement gate both suspend", !policy.IsCompleted && !movement.IsCompleted);
        scope.Dispose();
        Check("dispose leaves no tracked work", !scope.Runtime.Lifetime.HasPending);
        Check("dispose cancels the scope token", scope.Cancellation.IsCancellationRequested);
        Check("pending policy cancels", await IsCancelled(policy));
        Check("pending movement cancels before the manager continues", await IsCancelled(movement));
        Check("dispose releases every service and subscription", Released(scope));
        Check("captured stale policy cannot start a new prompt", await IsCancelled(capturedPolicy(new ReactionPromptContext()))
            && policyCalls == 1);

        using var next = CreateScope();
        // The callbacks do not accept cancellation. Their late faults must be observed without
        // changing the canceled wrappers or invoking the next encounter's reaction manager.
        policyInput.SetException(new InvalidOperationException("Late policy failure"));
        movementInput.SetException(new InvalidOperationException("Late movement failure"));
        Check("late callback completion leaves wrappers canceled", policy.IsCanceled && movement.IsCanceled);
        Check("late callback completion leaves the next scope wired", ReferenceEquals(next.Runtime.Reactions.Manager, next.Reactions));
    }

    /// <summary>A reaction manager of another runtime neither blocks a scope nor joins it.</summary>
    private void CheckForeignReactionOwner()
    {
        using var other = new EncounterRuntime(7);
        var foreign = new ReactionManager(other, new CombatantRegistry());
        foreign.Subscribe();
        try
        {
            using var scope = CreateScope();
            Check("a foreign reaction manager leaves the scope its own", ReferenceEquals(scope.Runtime.Reactions.Manager, scope.Reactions)
                && ReferenceEquals(other.Reactions.Manager, foreign));
        }
        finally { foreign.Unsubscribe(); }
    }

    private void CheckDisposalBoundary()
    {
        var scope = CreateScope();
        bool startedDuringDisposal = false;
        using var registration = scope.Cancellation.Register(() =>
        {
            using var other = CreateScope();
            startedDuringDisposal = ReferenceEquals(other.Runtime.World.Turns, other.Turns);
            throw new InvalidOperationException("Cancellation callback failed");
        });
        bool reported = false;
        try { scope.Dispose(); }
        catch (AggregateException) { reported = true; }
        Check("another scope can start while one is disposed", startedDuringDisposal);
        Check("callback failure still releases the runtime's services", reported && Released(scope));
    }

    private static async Task<bool> IsCancelled(Task task)
    {
        try { await task.WaitAsync(TimeSpan.FromSeconds(2)); return false; }
        catch (OperationCanceledException) { return true; }
    }

    /// <summary>True when the scope released every service it wired on its runtime.</summary>
    private static bool Released(EngineEncounterScope scope)
    {
        var runtime = scope.Runtime;
        return runtime.World.Turns == null && runtime.World.Registry == null
            && runtime.Reactions.Manager == null && runtime.Reactions.PlayerReactionPolicy == null
            && !runtime.Reactions.HasDamageReactionSubscriber && !runtime.Reactions.HasMovementReactionSubscriber
            && runtime.MovementPolicy.Grid == null && runtime.MovementPolicy.ValidateStep == null
            && runtime.Spatial.GetTileElevation == null && runtime.Planning.CombatQueries == null;
    }

    private static PF2eCharacter MakeTarget()
    {
        var modifiers = new ModifierStack();
        var stats = new PF2eCharacterStats(modifiers)
        {
            Level = 1, Constitution = 10,
            CharacterClass = new ClassDefinition { ClassName = "Fighter", HitPointsPerLevel = 10 },
        };
        var target = new PF2eCharacter
        {
            Stats = stats, StatProvider = stats, Modifiers = modifiers, Combat = new CombatState(),
            Actions = new ActionResource(), RuleEvents = new RuleEventBus(),
        };
        target.Conditions = new ConditionTracker(target, target.Actions, modifiers);
        target.Health = new Health(target, usesDying: false);
        target.Health.Initialize();
        return target;
    }
}
