using System;
using System.Threading.Tasks;
using Ungilded.Combat;
using PF2e;
using PF2e.Core;

namespace Ungilded.Dev;

public partial class EncounterLifecycleSpike
{
    /// <summary>A scope that starts and ends while the caller has entered another runtime leaves that
    /// runtime's pending work, dice and lifetime alone.</summary>
    private async Task CheckExternalRuntimeOwner()
    {
        using var external = new EncounterRuntime(149);
        var pending = new TaskCompletionSource();
        external.Lifetime.Track(pending.Task);
        external.Random.EnqueueD20(19);
        using (external.Enter())
        {
            var scope = CreateScope();
            Check("a scope started inside an entered runtime wires its own", ReferenceEquals(scope.Runtime.World.Turns, scope.Turns)
                && external.World.Turns == null);
            scope.Dispose();
        }
        try
        {
            Check("a disposed scope leaves the entered runtime running", !external.Cancellation.IsCancellationRequested && !pending.Task.IsCompleted);
            Check("a disposed scope leaves the entered runtime's pending work", external.Lifetime.HasPending);
            Check("a disposed scope leaves the entered runtime's forced dice", external.Random.RollD20() == 19);
        }
        finally
        {
            pending.TrySetResult();
            await external.Lifetime.DrainAllAsync();
        }
    }

    /// <summary>A second seeded session sets up beside the first and leaves its random stream alone.</summary>
    private void CheckRejectedSetupRandomIsolation()
    {
        var candidate = LifecycleSetup(seed: 999);
        using var owner = CreateScope();
        owner.Runtime.Random.Seed(137);
        var expected = new Random(137);
        Check("host runtime supplies the seeded random stream", owner.Runtime.Random.Next(1, 10000) == expected.Next(1, 10000));
        owner.Runtime.Random.EnqueueD20(17);
        var second = new CombatSession();
        bool setUp = false;
        try
        {
            second.Setup(candidate);
            setUp = second.Runtime != null && !ReferenceEquals(second.Runtime, owner.Runtime);
        }
        finally { second.Teardown(); }
        Check("a second seeded session sets up with its own runtime", setUp);
        Check("the second session leaves the owner's random stream", owner.Runtime.Random.Next(1, 10000) == expected.Next(1, 10000));
        Check("the second session leaves the owner's forced rolls", owner.Runtime.Random.RollD20() == 17);
    }
}
