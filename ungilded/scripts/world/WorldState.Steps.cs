using System.Collections.Generic;
using System.Linq;

namespace Ungilded.World;

/// <summary>The story steps of a run: beats that have played and what talks and moments mark. Only a run that starts in the
/// lower ward counts them. In any other run (a save from before the ward, a start past it) every step is done.</summary>
public sealed partial class WorldState
{
    private HashSet<string>? _steps;

    /// <summary>The steps done, or null for a run that does not count them.</summary>
    public IReadOnlyCollection<string>? Steps => _steps;

    /// <summary>Count steps from here on, with <paramref name="done"/> behind the party.</summary>
    public void CountSteps(IEnumerable<string> done) => _steps = done.Where(step => step.Length > 0).ToHashSet();

    /// <summary>True for a step that is done, for no step at all, and for every step of a run that does not count them.</summary>
    public bool StepDone(string step) => step.Length == 0 || _steps == null || _steps.Contains(step);

    /// <summary>True only for a step this run has counted.</summary>
    public bool StepCounted(string step) => _steps?.Contains(step) == true;

    /// <summary>True when the step was not done before.</summary>
    public bool MarkStep(string step) => step.Length > 0 && _steps?.Add(step) == true;
}
