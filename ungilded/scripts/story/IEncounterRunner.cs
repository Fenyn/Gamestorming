using System.Threading.Tasks;
using Ungilded.Content;

namespace Ungilded.Story;

/// <summary>How an encounter ended.</summary>
public enum EncounterOutcome
{
    Victory,
    /// <summary>The party fell. The director prepares and runs the same encounter again.</summary>
    Defeat,
}

/// <summary>
/// The combat side of the Prologue. <see cref="PrologueDirector"/> calls it in this order for each
/// encounter: <see cref="Prepare"/> while the screen is black (or before a lead-in over the board),
/// then <see cref="Run"/> once the board shows, then <see cref="Release"/> after the screen is black
/// again. A roamer the party touches on the field runs the same way through
/// <see cref="PrepareField"/>, <see cref="RunField"/> and <see cref="ReleaseField"/>, with the
/// field parked in between; a runner that does not fight them wins them at once. The director knows
/// nothing else about combat.
/// </summary>
public interface IEncounterRunner
{
    /// <summary>True for the Tutorial's taught fights, false for Story mode.</summary>
    bool Scripted => false;

    /// <summary>Build the board for encounter <paramref name="index"/> (1 to 4) and stop before the
    /// first turn. The screen is black while this runs.</summary>
    Task Prepare(int index);

    /// <summary>The score encounter <paramref name="index"/> is fought to.</summary>
    string MusicOf(int index) => "battle";

    /// <summary>Play encounter <paramref name="index"/> on the prepared board until it ends. Mid-fight
    /// lines, tutorial popups and the Encounter 4 victory and closing lines belong here.</summary>
    Task<EncounterOutcome> Run(int index);

    /// <summary>Free everything <see cref="Prepare"/> and <see cref="Run"/> made. The screen is black.</summary>
    void Release(int index);

    /// <summary>Where the encounter last released left everyone, when the story goes on from there.</summary>
    Ungilded.Content.WaveFightEnd? FightEnd => null;

    /// <summary>True when the story goes on from the picture encounter <paramref name="index"/> stops in, with no black between.</summary>
    bool GoesOnInPlace(int index) => false;

    /// <summary>Where the enemies of the next encounter stand as its lead-in ends, by their place in the fight: metres on the map.</summary>
    void StartFrom(System.Collections.Generic.IReadOnlyDictionary<int, (float X, float Z)> places) { }

    /// <summary>Leave the state a won encounter <paramref name="index"/> leaves, without playing it.
    /// The director calls this for each encounter before its start beat, in order.</summary>
    void Skip(int index) { }

    /// <summary>Build the board for a roamer fight and stop before the first turn. The screen is black.</summary>
    Task PrepareField(FieldEncounter encounter) => Task.CompletedTask;

    /// <summary>Play the prepared roamer fight until it ends.</summary>
    Task<EncounterOutcome> RunField(FieldEncounter encounter) => Task.FromResult(EncounterOutcome.Victory);

    /// <summary>Free everything the roamer fight made. The screen is black.</summary>
    void ReleaseField(FieldEncounter encounter) { }

    /// <summary>Put what a field chest held into its holder's hands, to carry into the fights.</summary>
    void Grant(ChestLoot loot) { }

    /// <summary>The party comes out beyond the walls. True when that leaves a new level waiting.</summary>
    bool EnterOuterWorld() => false;
}
