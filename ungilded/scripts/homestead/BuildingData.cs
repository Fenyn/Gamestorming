using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;

namespace Ungilded.Homestead;

/// <summary>Items that gather at a building until someone takes them.</summary>
/// <param name="Days">Days between two lots.</param>
/// <param name="Most">No more than this many wait.</param>
public sealed record YieldData(string Item, int Count, int Days, int Most);

/// <summary>One step of a building.</summary>
/// <param name="Cost">Items by id.</param>
/// <param name="Beds">Heroes who have a bed once it stands. 0 changes nothing.</param>
/// <param name="Storage">Bulk it adds to what the storage may hold.</param>
/// <param name="Held">Not for sale yet. One that a save already has stays.</param>
public sealed record StageData(string Does, IReadOnlyDictionary<string, int> Cost, int Gold = 0, int Beds = 0, YieldData? Yield = null, bool Held = false, int Storage = 0);

/// <param name="Story">The story id that puts it on the planning board, or null for one that is there from the start.</param>
public sealed record ProjectData(string Id, string Name, IReadOnlyList<StageData> Stages, string? Story = null);

/// <summary>A dish for the next trip.</summary>
/// <param name="Stage">The step of the kitchen it needs.</param>
/// <param name="TempHp">Temporary Hit Points of each hero at the start of every fight.</param>
/// <param name="Heal">Hit Points each hero gets back after every fight won.</param>
/// <param name="Energy">What the leader gets who eats it at home.</param>
public sealed record MealData(string Id, string Name, int Stage, IReadOnlyDictionary<string, int> Needs, int TempHp = 0, int Heal = 0, int Energy = 0);

/// <summary>What a trader pays for an item, and what one of theirs costs.</summary>
public interface IPrices
{
    IReadOnlyDictionary<string, int> Buys { get; }
    IReadOnlyDictionary<string, int> Sells { get; }
}

/// <summary>A trader with a building of their own. The cart stays away once it stands.</summary>
public sealed record ShopData(string Project, IReadOnlyDictionary<string, int> Buys, IReadOnlyDictionary<string, int> Sells) : IPrices;

/// <summary>A tool made once at the smithy.</summary>
/// <param name="Id">The tool.</param>
/// <param name="Replaces">The tool whose slot it takes, or null.</param>
public sealed record CraftData(string Id, string Does, int Stage, IReadOnlyDictionary<string, int> Cost, int Gold = 0, string? Replaces = null);

/// <summary>What lies over the north path.</summary>
/// <param name="Trees">Their ids, which are the names of their groups on the map.</param>
/// <param name="Gives">What one tree leaves.</param>
/// <param name="Story">The story id that opens once all are down.</param>
public sealed record HardwoodData(IReadOnlyList<string> Trees, string Item, int Gives, string Story);

/// <summary>The cart that stops on the road, its hours and prices.</summary>
/// <param name="Days">The days of the week it comes, as <see cref="DayClock.Weekdays"/> has them.</param>
public sealed record CartData(IReadOnlyList<string> Days, int From, int To, IReadOnlyDictionary<string, int> Buys, IReadOnlyDictionary<string, int> Sells) : IPrices
{
    public bool IsHere(int weekday, int minute) => Days.Contains(DayClock.Weekdays[weekday]) && minute >= From && minute < To;
}

public sealed record PriceData(IReadOnlyDictionary<string, int> Cost, int Gold = 0);

/// <summary>What gear is worth at home. A piece counts its whole Bulk, at least 1.</summary>
/// <param name="CartRate">Gold the cart pays for each gold piece of the printed price.</param>
/// <param name="ShopRate">The same at the trading post.</param>
/// <param name="RunePrice">What a trip's merchant asks for one rune.</param>
/// <param name="ShopRunes">The share of it that the trading post pays for each rune on a piece.</param>
/// <param name="CartRunes">The same at the cart.</param>
/// <param name="CraftPerBulk">Material that a copy takes for each Bulk.</param>
/// <param name="ResearchPerBulk">Material that research takes for each Bulk.</param>
/// <param name="ResearchLeast">The least material that research takes.</param>
/// <param name="Workshop">The project that research needs.</param>
/// <param name="Material">What gear is made of when no other line says so.</param>
/// <param name="ByGroup">The material by weapon group or armor group, with "shield" for all shields.</param>
/// <param name="ByItem">The material of single pieces, by id or shown name, which goes first.</param>
public sealed record GearTrade(int CartRate, int ShopRate, int RunePrice, double ShopRunes, double CartRunes, int CraftPerBulk, int ResearchPerBulk, int ResearchLeast, string Workshop, string Material,
    IReadOnlyDictionary<string, string> ByGroup, IReadOnlyDictionary<string, string> ByItem);

/// <summary>What can be built, what it costs and what it does. Read from one JSON file.</summary>
/// <param name="Kitchen">The project whose steps the meals need.</param>
/// <param name="Forge">The project whose steps the crafts need.</param>
/// <param name="Storage">Bulk the homestead holds without chests and buildings.</param>
/// <param name="Gone">What projects of an older farm cost, to pay back when its save is opened.</param>
public sealed record BuildingData(IReadOnlyList<ProjectData> Projects, string Kitchen, IReadOnlyList<MealData> Meals, CartData Cart, ShopData Shop,
    string Forge, IReadOnlyList<CraftData> Crafts, HardwoodData Hardwoods, IReadOnlyDictionary<string, PriceData> Gone, int Storage, GearTrade Gear)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase };

    public static BuildingData Parse(string json) => JsonSerializer.Deserialize<BuildingData>(json, Json) ?? throw new JsonException("The building data is empty.");

    public ProjectData Project(string id) => Projects.First(p => p.Id == id);
}
