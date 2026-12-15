using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Utilities;

namespace Ungilded.Rules;

/// <summary>
/// wounded.json: the wounded condition ends "if you are restored to full Hit Points by any means and rest for 10
/// minutes". While one hero spends time on an activity (Treat Wounds, a camp activity), the others rest through it.
/// <see cref="Begin"/> takes the heroes at full HP as the time starts, since a rest heals nothing and a hero healed
/// partway was not at full HP for the whole span. <see cref="End"/> passes the span to
/// <see cref="RestResolver.RestMinutes"/> once the activity's healing has landed, as one unbroken rest.
/// </summary>
public static class IdleRest
{
    /// <summary>The heroes other than <paramref name="busy"/> that are alive and at full HP now.</summary>
    public static IReadOnlyList<ICharacter> Begin(IEnumerable<ICharacter> heroes, ICharacter? busy)
        => heroes.Where(hero => !ReferenceEquals(hero, busy) && hero.Health is { IsDead: false, IsFullHealth: true }).ToList();

    /// <summary>End the rest after <paramref name="minutes"/>. True when it ended anyone's wounded.</summary>
    public static bool End(IReadOnlyList<ICharacter> resting, int minutes)
    {
        bool ended = false;
        foreach (var hero in resting) ended |= RestResolver.RestMinutes(hero, minutes);
        return ended;
    }
}
