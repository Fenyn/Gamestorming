using System;
using System.Collections.Generic;

namespace Ungilded.Content;

/// <summary>
/// A fight a field roamer starts: which roamer (<see cref="Id"/> is "screen:roamer"), the table it
/// rolled on, the seed the roll and the board come from, and the creatures rolled. The same record
/// is prepared again after a defeat, so a retry meets the same pack on the same board. Plain data.
/// </summary>
public sealed record FieldEncounter(string Id, string Table, int Seed, IReadOnlyList<string> Creatures)
{
    /// <summary>The time of day the fight starts at (<see cref="Ungilded.World.WorldState.DayShare"/>).</summary>
    public float DayShare { get; init; }

    /// <summary>Roll the pack for the roamer <paramref name="roamer"/> on <paramref name="screen"/>.</summary>
    public static FieldEncounter Roll(string screen, string roamer, string table, int seed) =>
        new($"{screen}:{roamer}", table, seed, RoamerTables.Roll(table, new Random(seed)));
}
