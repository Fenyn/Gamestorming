using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Gathering;

/// <summary>Remembers which spots of which map are gone and the day each is back.</summary>
public sealed class GatherLedger
{
    /// <summary>The day of a spot that never comes back.</summary>
    public const int Never = int.MaxValue;

    private readonly Dictionary<string, Dictionary<string, int>> _back = new();

    /// <summary>The spots that are gone by map and spot id, with the day each is back. This is what a save keeps.</summary>
    public IReadOnlyDictionary<string, Dictionary<string, int>> Gone => _back;

    public void Take(string map, string spot, GatherKind kind, int day)
    {
        if (!_back.TryGetValue(map, out var spots)) _back[map] = spots = new();
        spots[spot] = kind.EachMorning != null ? day + 1 : kind.Days is { } days ? day + days : Never;
    }

    public bool IsGone(string map, string spot, int day) => _back.TryGetValue(map, out var spots) && spots.TryGetValue(spot, out int back) && day < back;

    /// <summary>The spots of a map that are there on a day.</summary>
    public HashSet<string> Up(string map, IEnumerable<(string Spot, GatherKind Kind)> all, int day)
    {
        var up = new HashSet<string>();
        foreach (var group in all.GroupBy(spot => spot.Kind))
        {
            var ids = group.Select(spot => spot.Spot);
            // The same day picks the same places, so nothing has to be saved for it.
            if (group.Key.EachMorning is { } places)
            {
                if (group.Key.EachMorningMost is { } most && most > places) places += (int)(Mix($"{map}/{group.Key.Id}/{day}") % (uint)(most - places + 1));
                ids = ids.OrderBy(id => Mix($"{map}/{group.Key.Id}/{id}/{day}")).ThenBy(id => id, StringComparer.Ordinal).Take(places);
            }
            up.UnionWith(ids.Where(id => !IsGone(map, id, day)));
        }
        return up;
    }

    /// <summary>Forget the spots that are back.</summary>
    public void Sweep(int day)
    {
        foreach (var spots in _back.Values)
            foreach (string spot in spots.Where(pair => pair.Value <= day).Select(pair => pair.Key).ToList()) spots.Remove(spot);
    }

    public void Restore(IReadOnlyDictionary<string, Dictionary<string, int>>? gone)
    {
        _back.Clear();
        foreach (var (map, spots) in gone ?? new Dictionary<string, Dictionary<string, int>>()) _back[map] = new(spots);
    }

    /// <summary>FNV-1a with a last stir. A string's own hash code differs from run to run.</summary>
    private static uint Mix(string text)
    {
        uint hash = 2166136261;
        foreach (char letter in text) hash = (hash ^ letter) * 16777619;
        hash = (hash ^ (hash >> 16)) * 0x85EBCA6B;
        return hash ^ (hash >> 13);
    }
}
