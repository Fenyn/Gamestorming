using System.Collections.Generic;
using System.Linq;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace Ungilded.Gathering;

public enum GatherSize { Small, Large }

/// <param name="Hits">Blows until the spot gives.</param>
/// <param name="Count">How many it gives.</param>
public sealed record GatherYield(int Hits, int Count);

/// <summary>A kind of spot that gives a material.</summary>
/// <param name="Name">What the thing is called on screen.</param>
/// <param name="Item">The id of the item it gives.</param>
/// <param name="Tools">The tools that work on it, the plainest first. Empty for bare hands.</param>
/// <param name="Needs">What the screen shows when the tool in hand does not work.</param>
/// <param name="Verb">The word by the key, for a spot worked with bare hands.</param>
/// <param name="Days">Days until it is back. Null for never.</param>
/// <param name="EachMorning">Set for a kind that turns up each morning: how many of its places on a map have it that day.</param>
/// <param name="EachMorningMost">Set for a number that differs from day to day: the highest, with <paramref name="EachMorning"/> the lowest.</param>
public sealed record GatherKind(string Id, string Name, string Item, GatherYield Small, GatherYield? Large = null, string[]? Tools = null, string Needs = "", string Verb = "",
    int? Days = null, int? EachMorning = null, int? EachMorningMost = null, string HitSound = "", string LastSound = "")
{
    public IReadOnlyList<string> WorkedWith => Tools ?? System.Array.Empty<string>();

    /// <summary>The tool a hero without a toolbar uses, or null for bare hands.</summary>
    public string? OwnTool => WorkedWith.FirstOrDefault();

    public bool Works(string? tool) => WorkedWith.Count == 0 || tool != null && WorkedWith.Contains(tool);

    public GatherYield Yield(GatherSize size) => size == GatherSize.Large && Large != null ? Large : Small;
}

/// <summary>Every kind of spot, read from one JSON file.</summary>
public sealed record GatherKinds(IReadOnlyList<GatherKind> Kinds)
{
    private static readonly JsonSerializerOptions Json = new() { PropertyNamingPolicy = JsonNamingPolicy.CamelCase, UnmappedMemberHandling = JsonUnmappedMemberHandling.Disallow };
    private static readonly Dictionary<string, GatherKinds> Read = new();

    public static GatherKinds Parse(string json)
    {
        var kinds = JsonSerializer.Deserialize<GatherKinds>(json, Json) ?? throw new JsonException("The gathering data is empty.");
        foreach (var kind in kinds.Kinds)
            if (string.IsNullOrEmpty(kind.Id) || string.IsNullOrEmpty(kind.Item) || kind.Small is not { Hits: > 0, Count: > 0 } || kind.Large is { Hits: <= 0 } or { Count: <= 0 })
                throw new JsonException($"The spot kind {kind.Id} needs an id, an item, hits and a count.");
        return kinds;
    }

    /// <summary>The kinds of a file. It is read once.</summary>
    public static GatherKinds From(string path)
    {
        if (!Read.TryGetValue(path, out var kinds)) Read[path] = kinds = Parse(Godot.FileAccess.GetFileAsString(path));
        return kinds;
    }

    public GatherKind? Find(string id) => Kinds.FirstOrDefault(kind => kind.Id == id);
}
