using System;
using System.Collections.Generic;
using System.Linq;

namespace Ungilded.Homestead;

/// <summary>One piece of a hero's day on one map: a stay at a spot, or a walk between two points.</summary>
/// <param name="Until">The minute it ends.</param>
/// <param name="Spot">Where they stay, or null on a walk.</param>
/// <param name="Goal">The spot at the end of a walk, or null when the walk ends at a road.</param>
public sealed record HeroStretch(double From, double Until, SchedulePoint Start, SchedulePoint End, ScheduleSpot? Spot, ScheduleSpot? Goal, string? Does)
{
    /// <summary>The share of a walk that lies behind them.</summary>
    public double ShareAt(double minute) => Until <= From ? 1 : Math.Clamp((minute - From) / (Until - From), 0, 1);
}

/// <summary>A hero's whole day as stretches of time. The same day with the same buildings gives the same answer at any minute, so nothing about it is saved.</summary>
public sealed class HeroDay
{
    private readonly List<HeroStretch> _stretches = new();

    /// <param name="facts">The step of each building, and 1 for each opening that is clear.</param>
    public HeroDay(HeroSchedules schedules, IReadOnlyList<ScheduleStop> stops, IReadOnlyDictionary<string, int> facts)
    {
        double now = 0;
        SchedulePoint? at = null;
        foreach (var stop in stops)
        {
            var spot = Open(schedules, stop.Spot, at, facts, out var legs);
            if (spot == null) continue;
            double walk = legs.Sum(leg => leg.Start.To(leg.End)) * schedules.Detour / schedules.WalkSpeed;
            double leave = at == null ? 0 : Math.Max(now, stop.Minute - walk);
            if (_stretches.Count > 0) _stretches[^1] = _stretches[^1] with { Until = leave };
            now = leave;
            foreach (var (start, end) in legs)
            {
                double there = now + start.To(end) * schedules.Detour / schedules.WalkSpeed;
                if (there > now) _stretches.Add(new(now, there, start, end, null, end == legs[^1].End ? spot : null, null));
                now = there;
            }
            var here = PointOf(spot);
            _stretches.Add(new(now, double.MaxValue, here, here, spot, null, stop.Does));
            at = here;
        }
    }

    public HeroStretch? At(double minute) => _stretches.FirstOrDefault(stretch => minute < stretch.Until);

    private static SchedulePoint PointOf(ScheduleSpot spot) => new(spot.Map, spot.At[0], spot.At[1]);

    private static bool Has(IReadOnlyDictionary<string, int>? needs, IReadOnlyDictionary<string, int> facts) => needs?.All(need => facts.GetValueOrDefault(need.Key) >= need.Value) != false;

    /// <summary>The spot, or the first of those named instead of it that is there and can be reached, with the way to it.</summary>
    private static ScheduleSpot? Open(HeroSchedules schedules, string? id, SchedulePoint? from, IReadOnlyDictionary<string, int> facts, out List<(SchedulePoint Start, SchedulePoint End)> legs)
    {
        legs = [];
        var tried = new HashSet<string>();
        while (id != null && tried.Add(id) && schedules.Spots.GetValueOrDefault(id) is { } spot)
        {
            if (Has(spot.Needs, facts))
            {
                if (from is not { } start) return spot;
                if (Way(schedules, start, PointOf(spot), facts, []) is { } way)
                {
                    legs = way;
                    return spot;
                }
            }
            id = spot.Else;
        }
        return null;
    }

    /// <summary>The shortest way over the open roads, a leg for each map, or null.</summary>
    private static List<(SchedulePoint Start, SchedulePoint End)>? Way(HeroSchedules schedules, SchedulePoint from, SchedulePoint to, IReadOnlyDictionary<string, int> facts, HashSet<string> been)
    {
        if (from.Map == to.Map) return [(from, to)];
        List<(SchedulePoint Start, SchedulePoint End)>? best = null;
        been.Add(from.Map);
        foreach (var road in schedules.Roads.Where(road => Has(road.Needs, facts)))
        {
            SchedulePoint one = new(road.From, road.At[0], road.At[1]), other = new(road.To, road.In[0], road.In[1]);
            var (leaves, comes) = one.Map == from.Map ? (one, other) : (other, one);
            if (leaves.Map != from.Map || been.Contains(comes.Map) || Way(schedules, comes, to, facts, been) is not { } rest) continue;
            rest.Insert(0, (from, leaves));
            if (best == null || Length(rest) < Length(best)) best = rest;
        }
        been.Remove(from.Map);
        return best;
    }

    private static double Length(List<(SchedulePoint Start, SchedulePoint End)> legs) => legs.Sum(leg => leg.Start.To(leg.End));
}
