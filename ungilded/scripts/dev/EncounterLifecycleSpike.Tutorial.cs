using System.Threading.Tasks;
using Ungilded.Combat;
using Ungilded.Tutorial;
using PF2e.Core;
using PF2e.TurnManagement;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    private async Task CheckTutorialTurnStartedTeardown()
    {
        var hooks = new TutorialHooks();
        var release = new TaskCompletionSource();
        var entered = new TaskCompletionSource();
        int laterCallbacks = 0;
        using var first = hooks.OnTurnStarted(_ => { entered.TrySetResult(); return release.Task; });
        using var second = hooks.OnTurnStarted(_ =>
        {
            laterCallbacks++;
            hooks.RestrictCommands("stale callback");
            return Task.CompletedTask;
        });
        var session = new CombatSession();
        session.Setup(LifecycleSetup(), tutorial: hooks);
        session.SetPresenter(_ => Task.CompletedTask);
        Task? run = null;
        try
        {
            run = session.RunAsync();
            Check("tutorial turn-start chain suspends on its first callback", await CompletesNormally(entered.Task)
                && !run.IsCompleted && laterCallbacks == 0);
            session.Teardown();
            Check("teardown cancels the waiting tutorial session", await CompletesNormally(run));
            var next = new CombatSession();
            try
            {
                next.Setup(LifecycleSetup(), tutorial: hooks);
                var nextTurns = next.Runtime!.World.Turns;
                release.TrySetResult();
                // The released callback's continuation was queued before this yield on the same
                // Godot synchronization context. It must stop before invoking another callback.
                await Task.Yield();
                Check("late turn-start completion invokes no later callback", laterCallbacks == 0);
                Check("late turn-start completion preserves shared tutorial state", !hooks.CommandsRestricted);
                Check("late tutorial session leaves the next session's services", ReferenceEquals(next.Runtime.World.Turns, nextTurns)
                    && !nextTurns.IsEncounterActive && await CompletesNormally(run));
            }
            finally { next.Teardown(); }
        }
        finally
        {
            release.TrySetResult();
            session.Teardown();
            if (run != null) await CompletesNormally(run);
        }
    }

    private async Task CheckDeferredTutorialTeardown()
    {
        var hooks = new TutorialHooks();
        var release = new TaskCompletionSource();
        int laterCallbacks = 0;
        var scope = CreateScope();
        var watch = new TutorialWatch(hooks, scope.Runtime, () => System.Array.Empty<ICharacter>());
        watch.Defer(() => release.Task);
        watch.Defer(() =>
        {
            laterCallbacks++;
            hooks.RestrictCommands("stale deferred callback");
            return Task.CompletedTask;
        });
        Task pending;
        using (scope.Runtime.Enter()) pending = watch.Settle();
        try
        {
            Check("deferred tutorial chain suspends before its second callback", !pending.IsCompleted && laterCallbacks == 0);
            scope.Dispose();
            Check("teardown cancels the inner deferred pipeline", await CancelsPromptly(() => pending));
            using var next = CreateScope();
            release.TrySetResult();
            Check("late deferred completion leaves its pipeline cancelled", await CancelsPromptly(() => pending));
            Check("late deferred completion invokes no later callback", laterCallbacks == 0 && !hooks.CommandsRestricted);
            Check("late deferred completion leaves the next scope running", !next.Cancellation.IsCancellationRequested);
        }
        finally
        {
            release.TrySetResult();
            scope.Dispose();
            await CancelsPromptly(() => pending);
        }
    }
}
