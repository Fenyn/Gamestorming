using System;
using System.Collections.Generic;

namespace Ungilded.Homestead;

/// <param name="Low">At this much or less the meter warns.</param>
/// <param name="UpLate">What a night gives when the leader fell asleep at the end of the day, away from a bed.</param>
/// <param name="Cast">The cost of a cast with the rod.</param>
/// <param name="Fell">The cost of a tree over the north path, which falls at one press.</param>
/// <param name="Swings">The cost of a swing that did something. Work that is not here is free.</param>
/// <param name="Food">What one of an item gives when it is eaten raw.</param>
public sealed record EnergyData(int Max, int Low, int UpLate, int Cast, int Fell, IReadOnlyDictionary<FarmWork, int> Swings, IReadOnlyDictionary<string, int> Food);

/// <summary>The energy of the player's own hero: tools and the rod use it up, sleep and food give it back. Trips neither ask for it nor use it.</summary>
public sealed partial class HomesteadState
{
    public int Energy { get; private set; }

    public bool EnergyIsLow => Energy <= Data.Energy.Low;

    public string EnergyText => $"Energy {Energy} / {Data.Energy.Max}";

    public static string GainText(int energy) => energy > 0 ? $"+{energy} energy" : "";

    public int CostOf(FarmWork work) => Data.Energy.Swings.GetValueOrDefault(work);

    public bool HasEnergy(int cost) => Energy >= cost;

    public void Spend(int cost) => Energy = Math.Max(0, Energy - cost);

    /// <summary>What one of the item gives, or 0 for one that nobody eats raw.</summary>
    public int FoodIn(string? item) => item == null ? 0 : Data.Energy.Food.GetValueOrDefault(item);

    public bool CanEat(string? item) => FoodIn(item) > 0 && Count(item!) > 0 && Energy < Data.Energy.Max;

    /// <summary>Eat one. False when it is no food or the energy is full.</summary>
    public bool Eat(string item)
    {
        if (!CanEat(item)) return false;
        Gain(FoodIn(item));
        Add(item, -1);
        return true;
    }

    /// <summary>Whether the packed meal can be eaten at home, in place of taking it on a trip.</summary>
    public bool CanEatMeal => Meal != null && Energy < Data.Energy.Max;

    public void EatMeal()
    {
        if (CanEatMeal && TakeMeal() is { } meal) Gain(meal.Energy);
    }

    private void Gain(int energy) => Energy = Math.Min(Data.Energy.Max, Energy + energy);
}
