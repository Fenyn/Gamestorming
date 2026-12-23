using System;
using System.Collections.Generic;
using PF2e.Core;
using Ungilded.Rules;

namespace Ungilded.Freeplay;

/// <summary>The time one hero spends on a camp activity is a rest for the others (<see cref="IdleRest"/>). Travel is
/// exploration, not rest.</summary>
public sealed partial class FreeplaySession
{
    /// <summary>Call before the activity spends its time or heals anyone.</summary>
    private IReadOnlyList<ICharacter> BeginIdleRest(ICharacter busy)
    {
        _busy = busy;
        return IdleRest.Begin(Heroes, busy);
    }

    /// <summary>Call after the activity's time and healing.</summary>
    private void EndIdleRest(IReadOnlyList<ICharacter> resting, TimeSpan time)
    {
        _busy = null;
        using var entered = Exploration.Enter();
        IdleRest.End(resting, (int)time.TotalMinutes);
    }
}
