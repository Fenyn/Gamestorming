using Godot;

namespace Ungilded.Freeplay;

/// <summary>The place trips start from and come back to, with a save of its own. A <see cref="FreeplayDirector"/> without one is
/// Freeplay.</summary>
public abstract partial class FreeplayHome : Node
{
    public abstract TripRules Rules { get; }

    /// <summary>Read the save.</summary>
    public abstract FreeplayProgress Open();

    /// <summary>Write the save, and let the time the run took pass at home.</summary>
    public abstract void Save(FreeplayProgress progress);

    /// <summary>Why a hero can't go out, or null.</summary>
    public abstract string? Absence(string heroId);

    /// <summary>Take the potions out of the stash.</summary>
    public abstract int TakePotions();

    /// <summary>Take the meal that was cooked for this trip, if there is one.</summary>
    public abstract TripMeal? TakeMeal();

    public abstract int CountOf(string item);

    /// <summary>The day and the time at home.</summary>
    public abstract (string Day, string Time) Now { get; }

    /// <summary>Go home without a trip.</summary>
    public abstract void Leave();

    /// <summary>Bring a trip home.</summary>
    public abstract void End(TripEnd end);
}
