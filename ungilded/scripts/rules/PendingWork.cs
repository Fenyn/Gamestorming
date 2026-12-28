using System;
using System.Threading.Tasks;
using PF2e.Core;

namespace Ungilded.Rules;

/// <summary>Work a rule event starts, which the action under way waits for before it ends.</summary>
internal static class PendingWork
{
    internal static void Start(this EncounterRuntime runtime, Func<Task> work) => runtime.Lifetime.Track(runtime.Lifetime.RunAsync(work));
}
