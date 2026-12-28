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

/// <summary>A field in map squares from the map's north-west corner.</summary>
/// <param name="Open">True when it can be farmed from the first day.</param>
/// <param name="Ground">One row of letters for each row of squares: '.' bare, 'w' weeds, 's' stone, 't' stump. Null for bare earth.</param>
public sealed record FieldData(string Id, int X, int Y, int Width, int Height, bool Open = false, string[]? Ground = null)
{
    public bool Holds(int x, int y) => x >= X && x < X + Width && y >= Y && y < Y + Height;
}

public enum ToolWork { Till, Water, Weeds, Stone, Stump }

/// <param name="Works">What the tool does on a field.</param>
/// <param name="Made">Not there from the first day. Someone has to make it.</param>
public sealed record ToolData(string Id, string Name, ToolWork[] Works, bool Made = false);

/// <summary>Every number of the farm, read from one JSON file.</summary>
/// <param name="PackRows">Rows of the backpack, the toolbar's row counted.</param>
/// <param name="Tools">The tools, with those that are made later.</param>
/// <param name="PackGoods">What else the backpack holds, after the tools, seeds and crops.</param>
public sealed record FarmData(ClockData Clock, int CanSquares, int StartGold, int PackRows, IReadOnlyList<ToolData> Tools, IReadOnlyDictionary<string, int> StartItems,
    IReadOnlyList<CropData> Crops, IReadOnlyList<FieldData> Fields, IReadOnlyList<string> PackGoods)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase, Converters = { new JsonStringEnumConverter() } };

    public static FarmData Parse(string json)
    {
        var data = JsonSerializer.Deserialize<FarmData>(json, Json) ?? throw new JsonException("The farm data is empty.");
        foreach (var field in data.Fields)
            if (field.Ground is { } rows && (rows.Length != field.Height || rows.Any(r => r.Length != field.Width)))
                throw new JsonException($"{field.Id}: the ground is not {field.Width} by {field.Height}.");
        if (data.Clock.DayEnd <= data.Clock.DayStart) throw new JsonException("The day ends before it starts.");
        return data;
    }

    public CropData? Crop(string? id) => Crops.FirstOrDefault(c => c.Id == id);

    public ToolData? Tool(string? id) => Tools.FirstOrDefault(t => t.Id == id);

    /// <summary>The items that belong in the backpack: tools, seeds, crops, then the rest.</summary>
    public IReadOnlyList<string> PackKinds => _packKinds ??= Tools.Select(t => t.Id).Concat(Crops.Select(c => c.Seed)).Concat(Crops.Select(c => c.Id)).Concat(PackGoods).ToArray();

    private string[]? _packKinds;
}
