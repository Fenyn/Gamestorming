using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

/// <summary>One thing the player put on the farm. This is what a save keeps of it.</summary>
public sealed class PlacedThing
{
    public required string Id { get; init; }

    /// <summary>Its north-west square as it is turned now.</summary>
    public required int X { get; set; }
    public required int Y { get; set; }

    /// <summary>Quarter turns to the right.</summary>
    public int Turn { get; set; }

    /// <summary>A gate that stands open.</summary>
    public bool Open { get; set; }

    /// <summary>The kind of item in each slot of a chest. The counts are in the stash with all others.</summary>
    public string?[]? Holds { get; set; }
}

/// <summary>What the player put on the farm: where it may go, and what stands on a square.</summary>
public sealed class FarmLayout
{
    private readonly FarmData _data;
    private readonly Func<int, int, bool> _clear;
    private readonly List<PlacedThing> _things = new();
    private readonly Dictionary<(int X, int Y), PlacedThing> _at = new();

    /// <param name="clear">Whether the ground of a square is free of wild things and tilled earth.</param>
    public FarmLayout(FarmData data, Func<int, int, bool> clear) => (_data, _clear) = (data, clear);

    /// <summary>Something was put down, moved, turned, opened or taken.</summary>
    public event Action? Changed;

    public IReadOnlyList<PlacedThing> Things => _things;

    /// <summary>Every square something stands on.</summary>
    public IEnumerable<(int X, int Y)> Squares => _at.Keys;

    public PlacedThing? At(int x, int y) => _at.GetValueOrDefault((x, y));

    public PlaceableData KindOf(PlacedThing thing) => _data.Placeable(thing.Id)!;

    /// <summary>The squares it takes from west to east and from north to south.</summary>
    public static (int Wide, int Deep) SizeOf(PlaceableData kind, int turn) => turn % 2 == 0 ? (kind.Wide, kind.Deep) : (kind.Deep, kind.Wide);

    public static IEnumerable<(int X, int Y)> SquaresOf(PlaceableData kind, int x, int y, int turn)
    {
        var (wide, deep) = SizeOf(kind, turn);
        return from row in Enumerable.Range(y, deep) from column in Enumerable.Range(x, wide) select (column, row);
    }

    private IEnumerable<(int X, int Y)> SquaresOf(PlacedThing thing) => SquaresOf(KindOf(thing), thing.X, thing.Y, thing.Turn);

    /// <summary>Whether a square can take something.</summary>
    /// <param name="moving">The thing that is being moved, which is not in its own way.</param>
    public bool IsFree(int x, int y, PlacedThing? moving = null) => _clear(x, y) && (At(x, y) is not { } there || there == moving);

    public bool Fits(PlaceableData kind, int x, int y, int turn, PlacedThing? moving = null) => SquaresOf(kind, x, y, turn).All(s => IsFree(s.X, s.Y, moving));

    public PlacedThing? Put(PlaceableData kind, int x, int y, int turn)
    {
        if (!Fits(kind, x, y, turn)) return null;
        var thing = new PlacedThing { Id = kind.Id, X = x, Y = y, Turn = turn, Holds = kind.Slots > 0 ? new string?[kind.Slots] : null };
        Add(thing);
        Changed?.Invoke();
        return thing;
    }

    public bool Move(PlacedThing thing, int x, int y, int turn)
    {
        if (!Fits(KindOf(thing), x, y, turn, thing)) return false;
        Lift(thing);
        (thing.X, thing.Y, thing.Turn) = (x, y, turn);
        Add(thing);
        Changed?.Invoke();
        return true;
    }

    public void Take(PlacedThing thing)
    {
        Lift(thing);
        Changed?.Invoke();
    }

    public void SetOpen(PlacedThing gate, bool open)
    {
        gate.Open = open;
        Changed?.Invoke();
    }

    /// <summary>Whether a fence on a square meets what stands on the next one, dx and dy squares away.</summary>
    public bool Joins(int x, int y, int dx, int dy)
    {
        if (At(x + dx, y + dy) is not { } beside) return false;
        return KindOf(beside).Joins switch
        {
            JoinKind.Every => true,
            JoinKind.Ends => (beside.Turn % 2 == 0) == (dy == 0),
            _ => false,
        };
    }

    /// <summary>Empty the slots of items that are gone.</summary>
    /// <returns>The kinds of item the chests hold.</returns>
    public IReadOnlyCollection<string> TidyChests(Func<string, int> count)
    {
        var held = new HashSet<string>();
        foreach (var slots in _things.Select(t => t.Holds).OfType<string?[]>())
            for (int i = 0; i < slots.Length; i++)
                if (slots[i] is { } item && (count(item) == 0 || !held.Add(item))) slots[i] = null;
        return held;
    }

    /// <summary>Put back what a save kept.</summary>
    /// <returns>What has no place on the farm any more.</returns>
    public IReadOnlyList<PlacedThing> Restore(IEnumerable<PlacedThing> saved)
    {
        _things.Clear();
        _at.Clear();
        var homeless = new List<PlacedThing>();
        foreach (var thing in saved)
        {
            if (_data.Placeable(thing.Id) is not { } kind) continue;
            thing.Turn = (thing.Turn % 4 + 4) % 4;
            if (!Fits(kind, thing.X, thing.Y, thing.Turn))
            {
                homeless.Add(thing);
                continue;
            }
            var held = thing.Holds ?? [];
            thing.Holds = kind.Slots > 0 ? Enumerable.Range(0, kind.Slots).Select(held.ElementAtOrDefault).ToArray() : null;
            Add(thing);
        }
        Changed?.Invoke();
        return homeless;
    }

    private void Add(PlacedThing thing)
    {
        _things.Add(thing);
        foreach (var square in SquaresOf(thing)) _at[square] = thing;
    }

    private void Lift(PlacedThing thing)
    {
        _things.Remove(thing);
        foreach (var square in SquaresOf(thing)) _at.Remove(square);
    }
}
