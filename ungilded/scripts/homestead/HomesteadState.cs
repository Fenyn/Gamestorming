using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;

namespace Ungilded.Homestead;

/// <summary>Everything the homestead keeps: the clock, the fields, the buildings, the items, the gold, the can, the backpack and
/// the heroes.</summary>
public sealed partial class HomesteadState
{
    private readonly Dictionary<string, int> _items = new();
    private readonly TripRules _trips;

    public HomesteadState(FarmData data, TripRules trips, BuildingData buildings)
    {
        Data = data;
        _trips = trips;
        Buildings = new Buildings(buildings);
        Roster = HomeRoster.NewProgress(trips);
        Clock = new DayClock(data.Clock);
        Farm = new Farm(data);
        Gold = data.StartGold;
        Water = data.CanSquares;
        Pack = new Backpack(data.PackRows);
        foreach (var (item, count) in data.StartItems) _items[item] = count;
        foreach (var tool in data.Tools.Where(tool => !tool.Made)) _items[tool.Id] = 1;
        Tidy();
    }

    public FarmData Data { get; }
    public DayClock Clock { get; }
    public Farm Farm { get; }
    public int Gold { get; private set; }

    /// <summary>The heroes with their builds, what they opened, and the trip under way.</summary>
    public FreeplayProgress Roster { get; private set; }
    public HomeRoster Heroes => Roster.Home!;
    public YardArrival Arrival { get; set; }

    /// <summary>Minutes on the clock of the trip under way that have passed here too. Null at home.</summary>
    private int? _tripMinutes;

    /// <summary>Squares the can still waters.</summary>
    public int Water { get; private set; }

    /// <summary>The slots of the tools, seeds and crops. Their counts are in <see cref="Items"/>.</summary>
    public Backpack Pack { get; }

    public IReadOnlyDictionary<string, int> Items => _items;

    /// <summary>A day ended and the next one has begun.</summary>
    public event Action? DayEnded;

    public int Count(string item) => _items.GetValueOrDefault(item);

    public void Earn(int gold) => Gold += gold;

    /// <summary>Let the time that passed on the trip since the last call pass here. The first call of a trip marks its start.</summary>
    public void FollowTrip(int? minutes)
    {
        if (minutes is { } now && _tripMinutes is { } before) Advance(now - before);
        _tripMinutes = minutes;
    }

    public void Add(string item, int count)
    {
        _items[item] = Math.Max(0, Count(item) + count);
        Tidy();
    }

    /// <summary>Let game minutes pass at once and end each day on the way. The hours of the night are not counted.</summary>
    public void Advance(int minutes)
    {
        while (minutes > 0)
        {
            minutes = Clock.Add(minutes);
            if (Clock.DayOver) EndDay();
        }
    }

    public void EndDay()
    {
        Farm.EndDay();
        FinishBuildings();
        Clock.StartNextDay();
        DayEnded?.Invoke();
    }

    public void FillCan() => Water = Data.CanSquares;

    /// <summary>What the held item does at the square. A ripe crop comes off with anything in hand.</summary>
    public FarmAction ActionAt(FarmSquare square)
    {
        if (Farm.IsRipe(square)) return FarmAction.Harvest;
        if (Data.Tool(Pack.Held) is { } tool) return Farm.ActionOf(tool, square);
        return HeldSeed != null && square is { Ground: SquareGround.Tilled, Crop: null } ? FarmAction.Sow : FarmAction.None;
    }

    private CropData? HeldSeed => Data.Crops.FirstOrDefault(crop => crop.Seed == Pack.Held);

    /// <summary>Use the held item on the square. False when it does nothing there or the can is empty.</summary>
    public bool Work(FarmSquare square)
    {
        switch (ActionAt(square))
        {
            case FarmAction.Clear:
                Farm.Clear(square);
                return true;
            case FarmAction.Till:
                Farm.Till(square);
                return true;
            case FarmAction.Sow when HeldSeed is { } crop:
                Farm.Sow(square, crop);
                Add(crop.Seed, -1);
                return true;
            case FarmAction.Water when Water > 0:
                Water--;
                Farm.Water(square);
                return true;
            case FarmAction.Harvest when Farm.Harvest(square) is { } ripe:
                Add(ripe.Id, ripe.Harvest);
                return true;
            default:
                return false;
        }
    }

    private void Tidy() => Pack.Tidy(Data.PackKinds, Count);

    public HomesteadSave ToSave() => new()
    {
        Day = Clock.Day,
        Minute = Clock.Minute,
        Gold = Gold,
        Water = Water,
        Slots = Pack.Slots.ToList(),
        PackRow = Pack.Row,
        HeldSlot = Pack.Place,
        Items = new(_items),
        OpenFields = Farm.OpenFields.ToList(),
        SelfWateringFields = Farm.SelfWateringFields.ToList(),
        Squares = Farm.Squares.ToList(),
        Buildings = new(Buildings.States),
        Meal = Meal,
        MealDay = MealDay,
        Felled = _felled.ToList(),
        Roster = Roster,
        TripMinutes = _tripMinutes,
        Arrival = Arrival,
    };

    public void Restore(HomesteadSave save)
    {
        Clock.Restore(save.Day, save.Minute);
        Gold = save.Gold;
        Water = Math.Clamp(save.Water, 0, Data.CanSquares);
        _items.Clear();
        foreach (var (item, count) in save.Items) _items[item] = count;
        // A file from before the backpack has no tools.
        if (save.Slots == null)
            foreach (var tool in Data.Tools.Where(tool => !tool.Made)) _items[tool.Id] = 1;
        Pack.Restore(save.Slots ?? new(), Data.PackKinds, save.PackRow, save.HeldSlot);
        Tidy();
        Buildings.Restore(save.Buildings);
        (Meal, MealDay) = (save.Meal, save.MealDay);
        _felled.Clear();
        _felled.UnionWith(save.Felled);
        Farm.Restore(save.OpenFields, save.SelfWateringFields, save.Squares);
        if (save.Roster is { } roster)
        {
            roster.Home ??= new();
            FreeplaySave.Mend(roster);
            Roster = roster;
        }
        (_tripMinutes, Arrival) = (save.TripMinutes, save.Arrival);
        // The game closed while the day was ending.
        if (Clock.DayOver) EndDay();
    }
}
