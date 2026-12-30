using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

/// <summary>Paying for what is put on the farm, moving it for nothing, and taking it back.</summary>
public sealed partial class HomesteadState
{
    private static readonly IReadOnlyDictionary<string, int> Nothing = new Dictionary<string, int>();

    /// <summary>What one more costs. A building that is paid for and stands nowhere costs nothing.</summary>
    public (IReadOnlyDictionary<string, int> Cost, int Gold) PriceOf(PlaceableData kind)
    {
        if (!kind.Project) return (kind.Cost ?? Nothing, 0);
        return IsPaid(kind) || Buildings.Next(Buildings.Data.Project(kind.Id)) is not { } step ? (Nothing, 0) : (step.Cost, step.Gold);
    }

    private bool IsPaid(PlaceableData kind) => Buildings[kind.Id] is { Stage: > 0 } or { Underway: true };

    public bool Stands(PlaceableData kind) => Farm.Layout.Things.Any(t => t.Id == kind.Id);

    /// <summary>Whether there may be one more and it can be paid.</summary>
    public bool CanPlace(PlaceableData kind) => !(kind.Project && Stands(kind)) && PriceOf(kind) is var price && Has(price.Cost, price.Gold);

    /// <summary>Pay for one and put it down. A building stands in the morning.</summary>
    public bool Place(PlaceableData kind, int x, int y, int turn)
    {
        if (!CanPlace(kind) || !Farm.Layout.Fits(kind, x, y, turn)) return false;
        if (!kind.Project) Pay(kind.Cost ?? Nothing, 0);
        else if (!IsPaid(kind) && !Build(Buildings.Data.Project(kind.Id))) return false;
        return Farm.Layout.Put(kind, x, y, turn) != null;
    }

    /// <summary>A building can only be moved. A chest has to be empty, and the storage has to hold everything without it.</summary>
    public bool CanTake(PlacedThing thing) => Farm.Layout.KindOf(thing) is { Project: false } kind && thing.Holds?.Any(item => item != null) != true
        && (kind.Storage == 0 || FitsWithout(kind));

    /// <summary>Take a thing off the farm and get back what it cost.</summary>
    public bool Take(PlacedThing thing)
    {
        if (!CanTake(thing)) return false;
        Farm.Layout.Take(thing);
        GiveBack(thing);
        return true;
    }

    private void GiveBack(PlacedThing thing)
    {
        foreach (var (item, count) in Farm.Layout.KindOf(thing).Cost ?? Nothing) Add(item, count);
    }
}
