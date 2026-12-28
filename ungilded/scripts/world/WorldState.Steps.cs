using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>The story steps of a run: beats that have played and what talks and moments mark. Only a run that starts in the
/// lower ward counts them. In any other run (a save from before the ward, a start past it) every step is done.</summary>
public sealed partial class WorldState
{
    /// <summary>"own:screen:id" is a step that every run counts, wherever it began: a spot that has played, a roamer that is
    /// beaten, or an id that a talk marks. It is kept and saved with <see cref="PlayedSpots"/> and <see cref="BeatenRoamers"/>.</summary>
    private const string OwnPrefix = "own:";

    private HashSet<string>? _steps;

    /// <summary>The steps done, or null for a run that does not count them.</summary>
    public IReadOnlyCollection<string>? Steps => _steps;

    /// <summary>Count steps from here on, with <paramref name="done"/> behind the party.</summary>
    public void CountSteps(IEnumerable<string> done) => _steps = done.Where(step => step.Length > 0).ToHashSet();

    /// <summary>True for a step that is done, for no step at all, and for every step of a run that does not count them.</summary>
    public bool StepDone(string step) => step.Length == 0 || (IsOwn(step, out var own) ? OwnDone(own) : _steps == null || _steps.Contains(step));

    /// <summary>True only for a step this run has counted.</summary>
    public bool StepCounted(string step) => IsOwn(step, out var own) ? OwnDone(own) : _steps?.Contains(step) == true;

    /// <summary>True when the step was not done before.</summary>
    public bool MarkStep(string step) => IsOwn(step, out var own) ? PlayedSpots.Add(own) : step.Length > 0 && _steps?.Add(step) == true;

    private bool OwnDone((string, string) own) => PlayedSpots.Contains(own) || BeatenRoamers.Contains(own);

    private static bool IsOwn(string step, out (string Screen, string Id) own)
    {
        own = default;
        if (!step.StartsWith(OwnPrefix, StringComparison.Ordinal)) return false;
        var parts = step[OwnPrefix.Length..].Split(':', 2);
        own = (parts[0], parts[^1]);
        return true;
    }
}
