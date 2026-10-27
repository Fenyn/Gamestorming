using System;

namespace Ungilded.Combat;

public partial class CombatScene
{
    /// <summary>Godot calls the scene's frame, input and signal handlers outside every encounter
    /// runtime. Each handler that reads engine state runs through the running session's seam.</summary>
    private void InEncounter(Action work)
    {
        if (_encounter.Session is { } session) session.Run(work);
        else work();
    }

    private T InEncounter<T>(Func<T> query)
        => _encounter.Session is { } session ? session.Query(query) : query();
}
