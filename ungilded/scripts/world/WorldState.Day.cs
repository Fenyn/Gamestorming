using System;

namespace Ungilded.World;

/// <summary>The time of day outside: 0 is noon, 1 is dusk. It follows the party along the road and never goes back.</summary>
public sealed partial class WorldState
{
    public float DayShare { get; private set; }

    /// <summary>Move the day on to <paramref name="share"/>. An earlier time changes nothing.</summary>
    public void PassDayTo(float share) => DayShare = Math.Max(DayShare, Math.Clamp(share, 0f, 1f));
}
