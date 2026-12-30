using Godot;

namespace Ungilded.Freeplay;

/// <summary>The place trips start from and come back to, with a save of its own. A <see cref="FreeplayDirector"/> without one is
/// Freeplay.</summary>
public abstract partial class FreeplayHome : Node
{
    public abstract TripRules Rules { get; }

    /// <summary>Read the save.</summary>
    public abstract FreeplayProgress Open();

    /// <summary>The setup screens are ready to open. A home that has something to play first calls <paramref name="show"/> after it.</summary>
    public virtual void OpenSetup(System.Action show) => show();

    /// <summary>Write the save, and let the time the run took pass at home.</summary>
    public abstract void Save(FreeplayProgress progress);

    /// <summary>What the player should know about the save, once, or null.</summary>
    public abstract string? TakeNotice();

    /// <summary>The trip can't go on and is about to end. Keep a copy of the save that still has it.</summary>
    public abstract void KeepTrip();

    /// <summary>Why a hero can't go out, or null.</summary>
    public abstract string? Absence(string heroId);

    /// <summary>Why nobody can go out, or null.</summary>
    public abstract string? Barred { get; }

    /// <summary>Show what is stored, and call back once that is shut.</summary>
    public abstract void ShowStorage(System.Action closed);

    /// <summary>Take the potions out of the stash.</summary>
    public abstract int TakePotions();

    /// <summary>Put potions back that the party does not take along.</summary>
    public abstract void KeepPotions(int count);

    /// <summary>Take the meal that was cooked for this trip, if there is one.</summary>
    public abstract TripMeal? TakeMeal();

    public abstract int CountOf(string item);

    /// <summary>The most that home pays for a plain piece of gear, by its equipment id.</summary>
    public abstract int GearPrice(string id);

    /// <summary>The day and the time at home.</summary>
    public abstract (string Day, string Time) Now { get; }

    /// <summary>Go home without a trip.</summary>
    public abstract void Leave();

    /// <summary>Bring a trip home.</summary>
    public abstract void End(TripEnd end);
}
