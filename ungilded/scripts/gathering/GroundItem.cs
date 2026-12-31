using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Gathering;

/// <summary>Items of one kind that lie at one point of a map. The place is in metres from the corner of the map, so it holds wherever the
/// map is put.</summary>
public sealed class GroundItem
{
    public string Item { get; set; } = "";
    public int Count { get; set; }
    public float X { get; set; }
    public float Y { get; set; }
    public float Z { get; set; }
}

/// <summary>What lies on the ground of each map, by map id. A save keeps it as it is.</summary>
public static class GroundItems
{
    /// <summary>The list of one map, to change.</summary>
    public static List<GroundItem> Of(this Dictionary<string, List<GroundItem>> ground, string map)
        => ground.TryGetValue(map, out var items) ? items : ground[map] = new();

    public static IEnumerable<GroundItem> Everywhere(this Dictionary<string, List<GroundItem>> ground) => ground.Values.SelectMany(items => items);

    /// <summary>All of it is lost. The lists stay, because the open map shows one of them.</summary>
    public static void Lose(this Dictionary<string, List<GroundItem>> ground)
    {
        foreach (var items in ground.Values) items.Clear();
    }

    /// <summary>What a file has, without what can't be. A file from before it has none.</summary>
    /// <param name="log">Takes a line for each repair.</param>
    public static Dictionary<string, List<GroundItem>> Mended(Dictionary<string, List<GroundItem>>? ground, Action<string>? log = null)
    {
        var good = new Dictionary<string, List<GroundItem>>();
        foreach (var (map, items) in ground ?? new())
        {
            var kept = (items ?? new()).Where(item => item is { Count: > 0, Item.Length: > 0 }).ToList();
            if (kept.Count != (items?.Count ?? 0)) log?.Invoke($"{items!.Count - kept.Count} items on the ground of {map} had no name or no count and were dropped");
            if (kept.Count > 0) good[map] = kept;
        }
        return good;
    }
}
