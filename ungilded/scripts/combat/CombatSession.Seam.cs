using System;
using System.Threading.Tasks;
using PF2e.Data;

namespace Ungilded.Combat;

/// <summary>
/// The seam every Godot entry point (input, buttons, signals, timers, per-frame refresh) uses before
/// it calls engine code. Godot runs those callbacks outside every encounter runtime, and the engine
/// resolves its services through the entered runtime only, so each entry point enters this session's
/// runtime here. Work already inside the session's loop or an executor command is inside the runtime.
/// Before <see cref="Setup"/> no runtime exists and the work runs as given.
/// </summary>
public sealed partial class CombatSession
{
    /// <summary>The encounter's spell zones, or null before setup and after teardown.</summary>
    public SpellZoneBridge? SpellZones => _scope?.SpellZones;

    /// <summary>The journal that masks unrevealed creature fields, or null when every field shows.</summary>
    public ICreatureKnowledgeProvider? Knowledge => _knowledge;

    /// <summary>Run synchronous UI work inside the runtime. Selecting a cancelled runtime does not
    /// throw, so a late callback reads its own encounter and never a newer one.</summary>
    public void Run(Action work)
    {
        var runtime = _runtime;
        if (runtime == null) { work(); return; }
        using var binding = runtime.EnterForCleanup();
        work();
    }

    /// <summary>A read for the view, inside the runtime (see <see cref="Run(Action)"/>).</summary>
    public T Query<T>(Func<T> query)
    {
        var runtime = _runtime;
        if (runtime == null) return query();
        using var binding = runtime.EnterForCleanup();
        return query();
    }

    /// <summary>Start asynchronous work inside the runtime and track it on the encounter's lifetime, as
    /// an executor command is. A cancelled encounter starts nothing and returns a cancelled task.</summary>
    public Task Run(Func<Task> work)
    {
        var runtime = _runtime;
        if (runtime == null) return work();
        if (runtime.Cancellation.IsCancellationRequested) return Task.FromCanceled(runtime.Cancellation);
        using var binding = runtime.Enter();
        return runtime.Lifetime.RunAsync(work);
    }
}
