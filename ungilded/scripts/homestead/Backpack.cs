using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

/// <summary>Where the items stand in the pack. A slot holds one kind of item, whatever its count. One row of slots is the toolbar.</summary>
public sealed class Backpack
{
    public const int RowSlots = 12;

    private readonly string?[] _slots;

    public Backpack(int rows) => _slots = new string?[Math.Max(1, rows) * RowSlots];

    public IReadOnlyList<string?> Slots => _slots;
    public int Rows => _slots.Length / RowSlots;

    /// <summary>The row the toolbar shows.</summary>
    public int Row { get; private set; }

    /// <summary>The slot of the toolbar that is in hand.</summary>
    public int Place { get; private set; }

    public string? Held => At(Place);

    /// <summary>The item in a slot of the toolbar.</summary>
    public string? At(int place) => _slots[Row * RowSlots + place];

    public void Pick(int place) => Place = Math.Clamp(place, 0, RowSlots - 1);

    public void Step(int by) => Place = ((Place + by) % RowSlots + RowSlots) % RowSlots;

    public void NextRow() => Row = (Row + 1) % Rows;

    public void Swap(int from, int to) => (_slots[from], _slots[to]) = (_slots[to], _slots[from]);

    /// <summary>Put an item in a slot, or empty it.</summary>
    public void Set(int slot, string? item) => _slots[slot] = item;

    /// <summary>Put an item in the slot of another. Does nothing when that one has no slot.</summary>
    public void Replace(string old, string item)
    {
        int slot = Array.IndexOf(_slots, old);
        if (slot >= 0) _slots[slot] = item;
    }

    /// <summary>Empty the slots of items that are gone and give those without one the first free slot. A tool that finds none
    /// takes the last slot that holds a good. A good without a slot is in the stash until one is free.</summary>
    /// <param name="kinds">The items that belong in the pack, in the order they get slots, tools first.</param>
    public void Tidy(IEnumerable<string> kinds, Func<string, int> count, Func<string, bool> isTool)
    {
        for (int i = 0; i < _slots.Length; i++)
            if (_slots[i] is { } item && count(item) == 0) _slots[i] = null;
        foreach (string item in kinds.Where(item => count(item) > 0 && !_slots.Contains(item)))
        {
            int free = Array.IndexOf(_slots, null);
            if (free < 0 && isTool(item)) free = Array.FindLastIndex(_slots, held => !isTool(held!));
            if (free < 0) return;
            _slots[free] = item;
        }
    }

    /// <summary>Take the order of a save. An item it names twice, or one that is not for the pack, gets no slot from it.</summary>
    public void Restore(IReadOnlyList<string?> slots, IReadOnlyCollection<string> kinds, int row, int place)
    {
        Array.Clear(_slots);
        for (int i = 0; i < Math.Min(slots.Count, _slots.Length); i++)
            if (slots[i] is { } item && kinds.Contains(item) && !_slots.Contains(item)) _slots[i] = item;
        Row = Math.Clamp(row, 0, Rows - 1);
        Pick(place);
    }
}
