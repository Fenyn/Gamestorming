using System;
using System.Collections.Generic;
using System.Linq;
using System.Text.Json;

namespace Ungilded.Homestead;

/// <summary>A place on one of the maps, in the map's own metres.</summary>
public readonly record struct SchedulePoint(string Map, double X, double Y)
{
    /// <summary>Metres to another point of the same map.</summary>
    public double To(SchedulePoint other) => Math.Sqrt((X - other.X) * (X - other.X) + (Y - other.Y) * (Y - other.Y));
}

/// <summary>A named place where a hero can be.</summary>
/// <param name="Face">The ways they look there: n, e, s, w or two of them such as ne. With several they turn now and then.</param>
/// <param name="Needs">Buildings and openings by id, with the step each has to be at.</param>
/// <param name="Else">The spot they use while this one lacks something or no open road leads to it.</param>
/// <param name="Inside">They are out of sight there.</param>
public sealed record ScheduleSpot(string Map, double[] At, string Face = "s", IReadOnlyDictionary<string, int>? Needs = null, string? Else = null, bool Inside = false);

/// <summary>A road between two maps: where it leaves one and comes into the other.</summary>
public sealed record ScheduleRoad(string From, double[] At, string To, double[] In, IReadOnlyDictionary<string, int>? Needs = null);

/// <summary>Something wild that shuts a road.</summary>
/// <param name="Spots">Rows of gathering spots by id, one row behind the other. The road is open once one of every row is gone.</param>
/// <param name="Squares">Squares of the farm in one row. The road is open once one of them is clear.</param>
public sealed record ScheduleOpening(string Map, string[][]? Spots = null, int[][]? Squares = null);

/// <summary>What a hero does at a stop, for those whose art has the clips.</summary>
/// <param name="Clips">Played in order. A clip that loops goes on until they leave.</param>
/// <param name="Rest">Seconds they stand before the clips start again.</param>
public sealed record ScheduleWork(string[] Clips, double Rest = 1);

/// <param name="At">When they get there, such as "09:30".</param>
/// <param name="Does">What they do there, by its id in <see cref="HeroSchedules.Works"/>, or null.</param>
public sealed record ScheduleStop(string At, string Spot, string? Does = null)
{
    public int Minute => TimeOnly.TryParseExact(At, "HH:mm", out var time) ? time.Hour * 60 + time.Minute : -1;
}

/// <summary>Where every hero is at every hour of the week. Read from one JSON file.</summary>
/// <param name="Maps">The screens by the short names the rest of the file uses.</param>
/// <param name="WalkSpeed">Metres in a game minute.</param>
/// <param name="Detour">How much longer a way is than the straight line.</param>
/// <param name="TurnMinutes">Game minutes between two turns at a spot with several ways to look.</param>
/// <param name="SickSpot">Where a hero stays who rests after a trip.</param>
/// <param name="Heroes">The days of each hero: "daily", and "mon" to "sun" for the days that differ. <see cref="Anyone"/> is for heroes without a list.</param>
public sealed record HeroSchedules(IReadOnlyDictionary<string, string> Maps, double WalkSpeed, double Detour, int TurnMinutes, string SickSpot,
    IReadOnlyDictionary<string, ScheduleOpening> Openings, List<ScheduleRoad> Roads, IReadOnlyDictionary<string, ScheduleWork> Works,
    Dictionary<string, ScheduleSpot> Spots, Dictionary<string, Dictionary<string, List<ScheduleStop>>> Heroes)
{
    public const string Anyone = "anyone", Daily = "daily";

    private static readonly JsonSerializerOptions Json = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase, ReadCommentHandling = JsonCommentHandling.Skip, AllowTrailingCommas = true,
    };

    /// <param name="problems">What is wrong, a line for each. A stop with a mistake is left out and the rest of the day stays.</param>
    public static HeroSchedules Parse(string json, IReadOnlySet<string> buildings, out List<string> problems)
    {
        var read = JsonSerializer.Deserialize<HeroSchedules>(json, Json) ?? throw new JsonException("The schedules are empty.");
        problems = new List<string>();
        read.CheckPlaces(buildings, problems);
        var days = DayClock.Weekdays.Select(day => day.ToLowerInvariant()).Append(Daily).ToHashSet();
        foreach (var (hero, lists) in read.Heroes)
        {
            if (!lists.ContainsKey(Daily)) problems.Add($"{hero}: there is no \"{Daily}\" list");
            foreach (var (day, stops) in lists)
            {
                if (!days.Contains(day)) problems.Add($"{hero}: \"{day}\" is no day, use {string.Join(", ", days)}");
                int before = -1;
                foreach (var stop in stops.ToList())
                {
                    string? wrong = stop.Minute < 0 ? "is no time, write it as 09:30"
                        : stop.Minute <= before ? "is not later than the stop before it"
                        : !read.Spots.ContainsKey(stop.Spot) ? $"goes to the unknown spot \"{stop.Spot}\""
                        : stop.Does is { } work && !read.Works.ContainsKey(work) ? $"does the unknown work \"{work}\"" : null;
                    if (wrong == null) before = stop.Minute;
                    else
                    {
                        problems.Add($"{hero}, {day}, stop {stop.At}: {wrong}");
                        stops.Remove(stop);
                    }
                }
            }
        }
        return read;
    }

    private void CheckPlaces(IReadOnlySet<string> buildings, List<string> problems)
    {
        void Needed(string who, IReadOnlyDictionary<string, int>? needs)
        {
            foreach (string id in (needs?.Keys ?? []).Where(id => !buildings.Contains(id) && !Openings.ContainsKey(id)))
                problems.Add($"{who}: needs \"{id}\", which is no building and no opening");
        }
        foreach (var (id, spot) in Spots.ToList())
        {
            if (spot.Map != null && Maps.ContainsKey(spot.Map) && spot.At is { Length: 2 }) continue;
            problems.Add($"spot {id}: \"map\" has to be one of {string.Join(", ", Maps.Keys)}, and \"at\" two numbers");
            Spots.Remove(id);
        }
        foreach (var (id, spot) in Spots)
        {
            if (spot.Face.Split(' ').Any(way => way.Length == 0 || way.Any(letter => !"nesw".Contains(letter)))) problems.Add($"spot {id}: \"{spot.Face}\" is no way to look");
            if (spot.Else is { } other && !Spots.ContainsKey(other)) problems.Add($"spot {id}: there is no spot \"{other}\" to use instead");
            Needed($"spot {id}", spot.Needs);
        }
        foreach (var road in Roads.Where(road => road.At is not { Length: 2 } || road.In is not { Length: 2 }).ToList())
        {
            problems.Add($"road from {road.From} to {road.To}: \"at\" and \"in\" need two numbers each");
            Roads.Remove(road);
        }
        foreach (var (id, opening) in Openings.Where(opening => opening.Value.Map == null || !Maps.ContainsKey(opening.Value.Map)))
            problems.Add($"opening {id}: there is no map \"{opening.Map}\"");
        foreach (var road in Roads) Needed($"road from {road.From} to {road.To}", road.Needs);
        if (!Spots.ContainsKey(SickSpot)) problems.Add($"sickSpot: there is no spot \"{SickSpot}\"");
    }

    /// <summary>What a hero does on a day of the week, 0 for Monday.</summary>
    public IReadOnlyList<ScheduleStop> StopsOf(string hero, int weekday)
    {
        var lists = Heroes.GetValueOrDefault(hero) ?? Heroes.GetValueOrDefault(Anyone);
        return lists?.GetValueOrDefault(DayClock.Weekdays[weekday].ToLowerInvariant()) ?? lists?.GetValueOrDefault(Daily) ?? [];
    }
}
