using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Ungilded.Homestead;

/// <summary>The clock's numbers, in game minutes from midnight.</summary>
public sealed record ClockData(int DayStart, int DayEnd, float MinutesPerSecond, string Season);

/// <param name="Seed">The item sown.</param>
/// <param name="WateredDays">Day ends the crop has to be wet for before it is ripe.</param>
/// <param name="Harvest">How many one square gives.</param>
public sealed record CropData(string Id, string Name, string Seed, int WateredDays, int Harvest);

/// <summary>The letters of the farm's ground that are no wild thing.</summary>
public static class FarmGround
{
    public const char Shut = '#', Water = '~', Open = '.';

    /// <summary>Open ground where nothing wild comes up.</summary>
    public const char Kept = ',';

    /// <summary>A tree that nobody could cut before version 7 of the save.</summary>
    public const char Shade = 's';
}

/// <param name="Kind">The kind of spot, from the gathering data.</param>
/// <param name="EachMorning">How many come up in a night.</param>
/// <param name="Most">None come up while this many stand.</param>
public sealed record RegrowthData(string Kind, int EachMorning, int Most);

/// <summary>How a fence beside a thing meets it: not at all, from every side, or at the two ends of a gate.</summary>
public enum JoinKind { None, Every, Ends }

/// <summary>Something the player puts on a square of the farm.</summary>
/// <param name="Draws">Its sides show where it meets what stands beside it.</param>
/// <param name="Flat">It lies on the ground, so it may go under someone's feet.</param>
/// <param name="Slots">Kinds of item it holds.</param>
/// <param name="Storage">Bulk it adds to what the storage may hold.</param>
/// <param name="Project">The building of the same id. The first step's cost is its price, and there is one of it.</param>
public sealed record PlaceableData(string Id, string Name, int Wide = 1, int Deep = 1, bool Turns = false, JoinKind Joins = JoinKind.None, bool Draws = false,
    bool Flat = false, int Slots = 0, bool Project = false, IReadOnlyDictionary<string, int>? Cost = null, int Storage = 0);

public enum ToolWork { Till, Water }

/// <param name="Works">What the tool does to the ground. The gathering data says which things it clears.</param>
/// <param name="Made">Not there from the first day. Someone has to make it.</param>
public sealed record ToolData(string Id, string Name, ToolWork[] Works, bool Made = false);

/// <summary>Every number of the farm, read from one JSON file.</summary>
/// <param name="PackRows">Rows of the backpack, the toolbar's row counted.</param>
/// <param name="Tools">The tools, with those that are made later.</param>
/// <param name="PackGoods">What else the backpack holds, after the tools, seeds and crops.</param>
/// <param name="GroundFile">The picture of the farm's ground, one letter a square.</param>
/// <param name="Wild">The kind of spot each letter of a wild thing stands for.</param>
public sealed record FarmData(ClockData Clock, int CanSquares, int StartGold, int PackRows, IReadOnlyList<ToolData> Tools, IReadOnlyDictionary<string, int> StartItems,
    IReadOnlyList<CropData> Crops, IReadOnlyList<string> PackGoods, string GroundFile, IReadOnlyDictionary<string, string> Wild, IReadOnlyList<RegrowthData> GrowsBack,
    IReadOnlyList<PlaceableData> Placeables, EnergyData Energy)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase, Converters = { new JsonStringEnumConverter() } };

    /// <summary>The rows of the ground on day one, from the map's north-west corner.</summary>
    [JsonIgnore] public IReadOnlyList<string> Ground { get; private init; } = Array.Empty<string>();

    /// <param name="read">Reads the ground's file.</param>
    public static FarmData Parse(string json, Func<string, string> read)
    {
        var data = JsonSerializer.Deserialize<FarmData>(json, Json) ?? throw new JsonException("The farm data is empty.");
        if (data.Clock.DayEnd <= data.Clock.DayStart) throw new JsonException("The day ends before it starts.");
        if (data.GrowsBack.FirstOrDefault(back => !data.Wild.Values.Contains(back.Kind)) is { } odd) throw new JsonException($"{odd.Kind} grows back but has no letter.");
        return data with { Ground = read(data.GroundFile).Split('\n', StringSplitOptions.RemoveEmptyEntries).Select(row => row.TrimEnd('\r')).ToArray() };
    }

    public CropData? Crop(string? id) => Crops.FirstOrDefault(c => c.Id == id);

    public PlaceableData? Placeable(string id) => Placeables.FirstOrDefault(p => p.Id == id);

    public ToolData? Tool(string? id) => Tools.FirstOrDefault(t => t.Id == id);

    /// <summary>The items that belong in the backpack: tools, seeds, crops, then the rest.</summary>
    public IReadOnlyList<string> PackKinds => _packKinds ??= Tools.Select(t => t.Id).Concat(Crops.Select(c => c.Seed)).Concat(Crops.Select(c => c.Id)).Concat(PackGoods).ToArray();

    private string[]? _packKinds;
}
