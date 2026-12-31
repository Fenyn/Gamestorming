using System;
using System.Collections.Generic;
using System.Linq;
using Ungilded.Freeplay;
using Ungilded.Gathering;
using Ungilded.World;

namespace Ungilded.Homestead;

/// <summary>Everything the homestead keeps: the clock, the fields, the buildings, the items, the gold, the can, the backpack and
/// the heroes.</summary>
public sealed partial class HomesteadState : IGearStore
{
    private readonly Dictionary<string, int> _items = new();
    private readonly TripRules _trips;

    public HomesteadState(FarmData data, TripRules trips, BuildingData buildings)
    {
        _trips = trips;
        Data = data;
        Buildings = new Buildings(buildings);
        Roster = HomeRoster.NewProgress(trips);
        OwnHeroes.Join(Roster);
        (Heroes.Buildings, Heroes.Store) = (Buildings.States.Keys.ToHashSet(), this);
        Clock = new DayClock(data.Clock);
        Farm = new Farm(data);
        Gold = data.StartGold;
        Water = data.CanSquares;
        Energy = data.Energy.Max;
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

    /// <summary>What was struck loose and nobody took, by screen. It lies there until a day ends or a trip starts or ends.</summary>
    public Dictionary<string, List<GroundItem>> Ground { get; private set; } = new();

    /// <summary>What the field remembers. The save keeps the explored ground of it.</summary>
    public WorldState World { get; } = new();
    public int Gold { get; private set; }

    /// <summary>The heroes with their builds, what they opened, and the trip under way.</summary>
    public FreeplayProgress Roster { get; private set; }
    public HomeRoster Heroes => Roster.Home!;
    public YardArrival Arrival { get; set; }

    /// <summary>The first talk of a new game still waits. It belongs to day one.</summary>
    public bool IntroPending { get; private set; } = true;

    public void EndIntro() => IntroPending = false;

    /// <summary>What the player called the homestead, or null when they gave it no name.</summary>
    public string? HomeName { get; set; }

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
        if (minutes == null != (_tripMinutes == null)) Ground.Lose();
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

    /// <param name="upLate">The leader stayed up at home until the day was over.</param>
    public void EndDay(bool upLate = false)
    {
        Energy = upLate ? Data.Energy.UpLate : Data.Energy.Max;
        Farm.EndDay(Clock.Day);
        FinishBuildings();
        FinishResearch();
        Clock.StartNextDay();
        EndIntro();
        Gathered.Sweep(Clock.Day);
        Ground.Lose();
        Roster.Run?.Haul?.Ground.Lose();
        DayEnded?.Invoke();
    }

    public void FillCan() => Water = Data.CanSquares;

    /// <summary>What the held item does at a square of the farm. A ripe crop comes off with anything in hand.</summary>
    public FarmAction ActionAt(int x, int y) => ActionAt(x, y, Pack.Held);

    private FarmAction ActionAt(int x, int y, string? held)
    {
        var square = Farm.At(x, y);
        if (square != null && Farm.IsRipe(square)) return FarmAction.Harvest;
        if (Data.Tool(held) is { } tool) return Farm.ActionOf(tool, x, y) is var action && action == FarmAction.Fill && Water == Data.CanSquares ? FarmAction.None : action;
        return SeedOf(held) != null && square is { Crop: null } ? FarmAction.Sow : FarmAction.None;
    }

    /// <summary>What is in hand works the ground: a hoe, a can or seeds.</summary>
    public bool HoldsFarmTool => HeldSeed != null || Data.Tool(Pack.Held) is { Works.Length: > 0 };

    private CropData? HeldSeed => SeedOf(Pack.Held);

    private CropData? SeedOf(string? item) => Data.Crops.FirstOrDefault(crop => crop.Seed == item);

    /// <summary>True when <see cref="Work"/> would do something at the square.</summary>
    public bool CanWork(int x, int y) => ActionAt(x, y) is not FarmAction.None and var action && (action != FarmAction.Water || Water > 0);

    /// <summary>Use an item on the square. False when it does nothing there or the can is empty.</summary>
    /// <param name="held">What the swing began with, which can differ from the slot in hand by now.</param>
    public bool Work(int x, int y, string? held)
    {
        var square = Farm.At(x, y);
        switch (ActionAt(x, y, held))
        {
            case FarmAction.Till:
                Farm.Till(x, y);
                return true;
            case FarmAction.Fill:
                FillCan();
                return true;
            case FarmAction.Sow when SeedOf(held) is { } crop:
                Farm.Sow(square!, crop);
                Add(crop.Seed, -1);
                return true;
            case FarmAction.Water when Water > 0:
                Water--;
                Farm.Water(square!);
                return true;
            case FarmAction.Harvest when !StorageIsFull && Farm.Harvest(square!) is { } ripe:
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
        Energy = Energy,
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
        Research = Research,
        Longest = new(_longest),
        Explored = World.Explored.ToDictionary(map => map.Key, map => map.Value.Write()),
        Gathered = Gathered.Gone.ToDictionary(map => map.Key, map => new Dictionary<string, int>(map.Value)),
        Ground = Ground.Where(map => map.Value.Count > 0).ToDictionary(map => map.Key, map => map.Value.ToList()),
        Roster = Roster,
        TripMinutes = _tripMinutes,
        Arrival = Arrival,
        IntroPending = IntroPending,
        HomeName = HomeName,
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

    /// <summary>The save had a trip that could not go on. Its finds are home.</summary>
    public bool EndedTrip { get; private set; }

    private void LogUnknown(IReadOnlyDictionary<string, int> items, string where, Action<string>? log)
    {
        var known = Data.PackKinds.Concat(_trips.Stash.SelectMany(group => group.Items).Select(item => item.Id)).Append(_trips.Potion).ToHashSet();
        foreach (var (item, count) in items.Where(item => GearLoot.Parse(item.Key) is { } gear ? gear.Item == null && PF2e.Import.GameDataLoader.Equipment.Count > 0 : !known.Contains(item.Key))) log?.Invoke($"{where} has {count} of the unknown item '{item}', which stays in the save");
    }

    /// <param name="log">Takes a line for each small repair and each unknown item.</param>
    /// <returns>What had to be reset, a line for each.</returns>
    public IReadOnlyList<string> Restore(HomesteadSave save, Action<string>? log = null)
    {
        IReadOnlyList<string> resets = [];
        Clock.Restore(save.Day, save.Minute);
        Gold = Math.Max(0, save.Gold);
        Water = Math.Clamp(save.Water, 0, Data.CanSquares);
        Energy = Math.Clamp(save.Energy ?? Data.Energy.Max, 0, Data.Energy.Max);
        _items.Clear();
        foreach (var (item, count) in save.Items) _items[item] = Math.Max(0, count);
        LogUnknown(_items, "the homestead", log);
        // A file from before the backpack has no tools.
        if (save.Slots == null)
            foreach (var tool in Data.Tools.Where(tool => !tool.Made)) _items[tool.Id] = 1;
        // The chests come first, because what is in them gets no slot in the pack.
        bool farmed = save.Version >= HomesteadSave.FarmVersion;
        if (farmed) Farm.Restore(save.Wild, save.Tilled, save.Version >= HomesteadSave.ShadeVersion);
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
        Ground = GroundItems.Mended(save.Ground, log);
        _longest = new(save.Longest);
        World.Explored.Clear();
        foreach (var (map, text) in save.Explored)
            if (ExploredTiles.Read(text) is { } tiles) World.Explored[map] = tiles;
        if (save.Roster is { } roster)
        {
            roster.Home ??= new();
            if (roster.Run is { Haul: { } haulNow } trip)
            {
                haulNow.Mend((trip.Party ?? new()).Select(build => build.HeroId).ToHashSet(), log);
                LogUnknown(haulNow.All(_trips.Potion), "the trip", log);
            }
            string? dropped = null;
            try { FreeplaySave.Mend(roster, log); }
            catch (Exception e) when (roster.Run is { } run)
            {
                // Only the trip may be damaged. What it found comes home, and the rest is read again without it.
                Earn(Math.Max(0, run.Gold));
                Add(_trips.Potion, Math.Max(0, run.Potions));
                foreach (var (item, count) in run.Haul?.All(_trips.Potion) ?? new()) Add(item, count);
                roster.KeepWornGear(run);
                if (run.Haul is { } haul) roster.KeepFinds(haul, _trips.Join);
                EndedTrip = true;
                (roster.Run, save.TripMinutes, save.Arrival) = (null, null, YardArrival.Party);
                dropped = $"the trip under way is damaged and has ended: {e}";
                FreeplaySave.Mend(roster, log);
            }
            OwnHeroes.Join(roster);
            var worn = roster.Heroes.ToDictionary(id => id, id => GearOwnership.Worn(roster.PreviewBuild(id)).ToArray());
            resets = FreeplaySaveRepair.ResetBroken(roster);
            // What a hero wore who was reset is still theirs.
            foreach (var (id, gear) in worn)
                foreach (string piece in gear.Except(GearOwnership.Worn(roster.PreviewBuild(id)))) Add(new GearLoot(piece).Key, 1);
            if (dropped != null) resets = [dropped, .. resets];
            Roster = roster;
            (Heroes.Buildings, Heroes.Store) = (Buildings.States.Keys.ToHashSet(), this);
            if (save.Version < HomesteadSave.GearVersion) roster.StoreSpareRunes();
        }
        if (Roster.Stories.Contains(Buildings.Data.Hardwoods.Story)) _felled.UnionWith(Buildings.Data.Hardwoods.Trees);
        _news.Clear();
        _news.AddRange(save.News);
        RestoreResearch(save.Research, log);
        (_tripMinutes, Arrival, IntroPending, HomeName) = (save.TripMinutes, save.Arrival, save.IntroPending, OwnHeroes.CleanName(save.HomeName ?? ""));
        // The game closed while the day was ending.
        if (Clock.DayOver) EndDay(upLate: _tripMinutes == null);
        return resets;
    }
}
