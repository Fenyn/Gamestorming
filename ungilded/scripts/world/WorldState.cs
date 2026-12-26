using System;
using System.Collections.Generic;

namespace Ungilded.World;

/// <summary>
/// Field state that must outlive a floor and a segment: the story spots that have played, the
/// exits the party has used and the roamers and story packs it has beaten, by screen and id, and the run's seed for
/// roamer rolls. One instance lives for a whole run; its host (the Prologue director) hands it to
/// each <see cref="FieldSegment"/> it opens, and the segment reads and writes it in place, so a
/// freed floor or segment loses nothing. Plain data.
/// </summary>
public sealed partial class WorldState
{
    public HashSet<(string Screen, string Spot)> PlayedSpots { get; } = new();

    public HashSet<(string Screen, string Exit)> UsedExits { get; } = new();

    /// <summary>Climbs whose flood has fallen, by screen and exit.</summary>
    public HashSet<(string Screen, string Exit)> DrainedExits { get; } = new();

    /// <summary>Gates the party has opened or passed from the far side, by the screen and exit that name them.</summary>
    public HashSet<(string Screen, string Exit)> UnlockedExits { get; } = new();

    /// <summary>Triggers of the one-time gate lines that have played.</summary>
    public HashSet<string> SaidGates { get; } = new();

    /// <summary>The beats of the spots that played in a field the party has left for good.</summary>
    public HashSet<string> LeftBeats { get; } = new();

    /// <summary>Roamers whose fight the party won. They do not come back this run.</summary>
    public HashSet<(string Screen, string Roamer)> BeatenRoamers { get; } = new();

    /// <summary>Story packs whose fight the party won or skipped past, by the screen and story spot
    /// that own them. They do not stand again this run.</summary>
    public HashSet<(string Screen, string Spot)> BeatenPacks { get; } = new();

    /// <summary>The run plays the Tutorial's taught fights, so story packs show those (<see cref="PackMode"/>).</summary>
    public bool Tutorial { get; init; }

    /// <summary>The run's seed. Every roamer roll derives from it, so a retry after a defeat meets
    /// the same pack and a spike can fix the rolls.</summary>
    public int Seed { get; set; } = Random.Shared.Next();

    /// <summary>The seed of the roamer <paramref name="roamer"/> on <paramref name="screen"/>: a
    /// stable hash of the run's seed and the ids (string.GetHashCode changes per process).</summary>
    public int SeedFor(string screen, string roamer)
    {
        unchecked
        {
            uint hash = 2166136261;
            foreach (char c in $"{Seed}:{screen}:{roamer}")
            {
                hash ^= c;
                hash *= 16777619;
            }
            return (int)(hash & 0x7FFFFFFF);
        }
    }
}
