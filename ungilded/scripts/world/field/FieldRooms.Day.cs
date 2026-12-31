using System.Collections.Generic;
using System.Linq;
using Godot;
using static Ungilded.World.FloorPlane;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>The day passes as the party goes along the main road (<see cref="WorldState.DayShare"/>). A side trip or a walk back
/// leaves it where it is.</summary>
public partial class FieldRooms
{
    /// <summary>The main road over a map, by screen id, as points in the map's own tiles. A map left out never moves the day.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector2[]> DayRoads { get; set; } = new();

    /// <summary>The time of day at the two ends of each map's road. A map with a time but no road has the first one.</summary>
    [Export] public Godot.Collections.Dictionary<string, Vector2> DayTimes { get; set; } = new();

    /// <summary>The most the day moves on in a second of walking, so that a cut across a bend in the road shows no jump.</summary>
    [Export] public float DayPerSecond { get; set; } = 0.06f;

    /// <summary>The least the day has to move before the light follows.</summary>
    [Export] public float DayStep { get; set; } = 1f / 256f;

    private const float StoodStillMetres = 0.005f;

    private bool _dayFresh;
    private Vector3 _dayAt;

    /// <summary>The time of day the light shows: the run's own, or the one a test asks for.</summary>
    internal float DayShown => DayOverride.Share ?? State.DayShare;

    /// <summary>Before a floor is built: it is never earlier than the start of a map the party has been to.</summary>
    internal void OpenDay()
    {
        foreach (var (screen, times) in DayTimes)
            if (_floor.Plan.Screens.ContainsKey(screen) || State.UsedExits.Any(e => e.Screen == screen)) State.PassDayTo(times.X);
        _dayFresh = true;
        Stage.DayShare = DayShown;
    }

    /// <summary>Move the day on to where the party stands. The first time on a new floor it goes there at once, behind the black.</summary>
    internal void PassDay(double delta)
    {
        if (_party.Leader == null || DayTimes.Count == 0) return;
        var at = _party.Leader.GlobalPosition;
        bool walked = Flat(at - _dayAt).Length() > StoodStillMetres;
        _dayAt = at;
        if (!_dayFresh && !walked) return;
        if (RoadTime(at) is { } time)
            State.PassDayTo(_dayFresh ? time : Mathf.Min(time, State.DayShare + DayPerSecond * (float)delta));
        if (_dayFresh || Mathf.Abs(DayShown - Stage.DayShare) >= DayStep) Stage.DayShare = DayShown;
        _dayFresh = false;
    }

    /// <summary>The time of day on the road beside <paramref name="at"/>, or null on a map with no road.</summary>
    private float? RoadTime(Vector3 at)
    {
        foreach (string screen in _floor.Plan.Screens.Keys)
        {
            if (!DayRoads.TryGetValue(screen, out var road) || !DayTimes.TryGetValue(screen, out var times)) continue;
            var corner = _floor.Plan.Global(screen, new PF2eVec(0, 0));
            return Mathf.Lerp(times.X, times.Y, ShareAlong(road, new Vector2(at.X - corner.x, at.Z - corner.y)));
        }
        return null;
    }

    /// <summary>How far along <paramref name="road"/> its nearest point to <paramref name="at"/> lies, 0 to 1.</summary>
    private static float ShareAlong(IReadOnlyList<Vector2> road, Vector2 at)
    {
        float length = 0f, best = float.MaxValue, along = 0f;
        for (int i = 1; i < road.Count; i++)
        {
            var near = Geometry2D.GetClosestPointToSegment(at, road[i - 1], road[i]);
            float off = near.DistanceSquaredTo(at);
            if (off < best) (best, along) = (off, length + road[i - 1].DistanceTo(near));
            length += road[i - 1].DistanceTo(road[i]);
        }
        return length > 0f ? along / length : 0f;
    }
}
