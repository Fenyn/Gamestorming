using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;
using Ungilded.Gathering;

namespace Ungilded.Homestead;

/// <summary>Everything the homestead keeps: the clock, the fields, the buildings, the items, the gold, the can, the backpack and
/// the heroes.</summary>
public sealed partial class HomesteadState
{
    private readonly Dictionary<string, int> _items = new();

    public HomesteadState(FarmData data, TripRules trips, BuildingData buildings)
    {
        Data = data;
        Buildings = new Buildings(buildings);
        Roster = HomeRoster.NewProgress(trips);
        Heroes.Buildings = Buildings.States.Keys.ToHashSet();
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

    /// <summary>The spots of the maps that are used up.</summary>
    public GatherLedger Gathered { get; } = new();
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
        Farm.EndDay(Clock.Day);
        FinishBuildings();
        Clock.StartNextDay();
        Gathered.Sweep(Clock.Day);
        DayEnded?.Invoke();
    }

    public void FillCan() => Water = Data.CanSquares;

    /// <summary>What the held item does at a square of the farm. A ripe crop comes off with anything in hand.</summary>
    public FarmAction ActionAt(int x, int y)
    {
        var square = Farm.At(x, y);
        if (square != null && Farm.IsRipe(square)) return FarmAction.Harvest;
        if (Data.Tool(Pack.Held) is { } tool) return Farm.ActionOf(tool, x, y) is var action && action == FarmAction.Fill && Water == Data.CanSquares ? FarmAction.None : action;
        return HeldSeed != null && square is { Crop: null } ? FarmAction.Sow : FarmAction.None;
    }

    private CropData? HeldSeed => Data.Crops.FirstOrDefault(crop => crop.Seed == Pack.Held);

    /// <summary>True when <see cref="Work"/> would do something at the square.</summary>
    public bool CanWork(int x, int y) => ActionAt(x, y) is not FarmAction.None and var action && (action != FarmAction.Water || Water > 0);

    /// <summary>Use the held item on the square. False when it does nothing there or the can is empty.</summary>
    public bool Work(int x, int y)
    {
        var square = Farm.At(x, y);
        switch (ActionAt(x, y))
        {
            case FarmAction.Till:
                Farm.Till(x, y);
                return true;
            case FarmAction.Fill:
                FillCan();
                return true;
            case FarmAction.Sow when HeldSeed is { } crop:
                Farm.Sow(square!, crop);
                Add(crop.Seed, -1);
                return true;
            case FarmAction.Water when Water > 0:
                Water--;
                Farm.Water(square!);
                return true;
            case FarmAction.Harvest when Farm.Harvest(square!) is { } ripe:
                Add(ripe.Id, ripe.Harvest);
                return true;
            default:
                return false;
        }
    }

    /// <summary>An item in a chest needs no slot in the pack.</summary>
    private void Tidy() => Pack.Tidy(Data.PackKinds.Except(Farm.Layout.TidyChests(Count)), Count, id => Data.Tool(id) != null);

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
        Wild = Farm.WildRows(),
        Tilled = Farm.Tilled.ToList(),
        Placed = Farm.Layout.Things.ToList(),
        Buildings = new(Buildings.States),
        Meal = Meal,
        MealDay = MealDay,
        Felled = _felled.ToList(),
        News = _news.ToList(),
        Longest = new(_longest),
        Gathered = Gathered.Gone.ToDictionary(map => map.Key, map => new Dictionary<string, int>(map.Value)),
        Roster = Roster,
        TripMinutes = _tripMinutes,
        Arrival = Arrival,
    };

    /// <summary>What the player paid for the parts of the first farm that are gone, and what grew on its fields.</summary>
    private void GiveBack(HomesteadSave save)
    {
        foreach (var (project, price) in Buildings.Data.Gone)
        {
            if (!save.Buildings.Remove(project, out var gone) || gone is { Stage: 0, Underway: false }) continue;
            Earn(price.Gold);
            foreach (var (item, count) in price.Cost) Add(item, count);
        }
        foreach (var square in save.Squares ?? new())
            if (Data.Crop(square.Crop) is { } crop)
            {
                bool ripe = square.Grown >= crop.WateredDays;
                Add(ripe ? crop.Id : crop.Seed, ripe ? crop.Harvest : 1);
            }
    }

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
        // The chests come first, because what is in them gets no slot in the pack.
        bool farmed = save.Version >= HomesteadSave.FarmVersion;
        if (farmed) Farm.Restore(save.Wild, save.Tilled);
        var homeless = Farm.Layout.Restore(farmed ? save.Placed : []);
        Pack.Restore(save.Slots ?? new(), Data.PackKinds.Except(Farm.Layout.TidyChests(Count)).ToList(), save.PackRow, save.HeldSlot);
        Tidy();
        foreach (var thing in homeless) GiveBack(thing);
        // Before version 5 the house stood where the bunkhouse stands now, and the farm was another place.
        if (!farmed && save.Buildings.Remove("farmhouse", out var house))
        {
            // The bunkhouse has one step, so the house's second is paid back.
            if (house.Stage > 1 || house is { Stage: 1, Underway: true }) save.Buildings["farmhouse_2"] = house;
            save.Buildings["bunkhouse"] = house.Stage > 0 ? new BuildingState { Stage = 1 } : house;
        }
        if (!farmed) GiveBack(save);
        Buildings.Restore(save.Buildings);
        (Meal, MealDay) = (save.Meal, save.MealDay);
        _felled.Clear();
        _felled.UnionWith(save.Felled);
        Gathered.Restore(save.Gathered);
        _longest = new(save.Longest);
        if (save.Roster is { } roster)
        {
            roster.Home ??= new();
            FreeplaySave.Mend(roster);
            Roster = roster;
            Heroes.Buildings = Buildings.States.Keys.ToHashSet();
        }
        if (Roster.Stories.Contains(Buildings.Data.Hardwoods.Story)) _felled.UnionWith(Buildings.Data.Hardwoods.Trees);
        _news.Clear();
        _news.AddRange(save.News);
        (_tripMinutes, Arrival) = (save.TripMinutes, save.Arrival);
        // The game closed while the day was ending.
        if (Clock.DayOver) EndDay();
    }
}
