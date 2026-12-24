using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading.Tasks;
using Godot;

namespace Ungilded.Terrain;

/// <summary>
/// A build cut into steps, so it can run at once (<see cref="Finish"/>) or a few steps a frame behind
/// something else on screen (<see cref="OverFrames"/>). A step yields null, or a test that is true
/// once the background work the next step takes up is done. The next step must itself wait for that
/// work, because <see cref="Finish"/> skips the test.
/// </summary>
public sealed class StagedWork
{
    /// <summary>Milliseconds of one frame after which no further step starts.</summary>
    public const double FrameBudgetMs = 3;

    private readonly IEnumerator<Func<bool>?> _steps;

    public StagedWork(IEnumerable<Func<bool>?> steps) => _steps = steps.GetEnumerator();

    public bool Done { get; private set; }

    /// <summary>Run every step that is left, now.</summary>
    public void Finish()
    {
        while (!Done) Step();
    }

    /// <summary>Steps run so far.</summary>
    public int Ran { get; private set; }

    /// <summary>Run the steps over the coming frames. Stops for good once <paramref name="host"/> leaves the tree.
    /// <paramref name="frameMs"/> is the time in one frame after which no further step starts.</summary>
    public async Task OverFrames(Node host, double frameMs = FrameBudgetMs, Action? stepped = null)
    {
        while (!Done)
        {
            await host.ToSignal(host.GetTree(), SceneTree.SignalName.ProcessFrame);
            if (!GodotObject.IsInstanceValid(host) || !host.IsInsideTree()) return;
            var watch = Stopwatch.StartNew();
            while (!Done && watch.Elapsed.TotalMilliseconds < frameMs && _steps.Current?.Invoke() != false) Step();
            stepped?.Invoke();
        }
    }

    /// <summary>Leave the steps that are left undone.</summary>
    public void Drop()
    {
        Done = true;
        _steps.Dispose();
    }

    private void Step()
    {
        Done = !_steps.MoveNext();
        Ran++;
    }

    /// <summary>A step's test for a background task.</summary>
    public static Func<bool> Until(Task task) => () => task.IsCompleted;
}
