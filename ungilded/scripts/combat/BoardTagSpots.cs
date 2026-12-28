using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>Picks a place for each area tag: against its creature, above it, then left, right and below, and further out with an
/// arrow only when no place there is free. Tags cover no creature and no other tag. Plain geometry, no state.</summary>
public static class BoardTagSpots
{
    /// <summary>The space between a tag and its creature, which the arrow's head fills.</summary>
    public const float Touch = 14f;

    /// <summary>How much of a body's box, on each side, a tag may lie over: the sprite does not reach there.</summary>
    private const float SideInset = 0.14f;
    private const float Between = 6f, FarCost = 400f, UnplacedCost = 20000f, NearerCost = 90f;
    private const float OverUnit = 700f, OverPlate = 300f, OverTag = 900f, OverLine = 1200f;
    private static readonly float[] Shifts = { 0, -0.3f, 0.3f, -0.6f, 0.6f };
    private static readonly float[] Rings = { 40, 70, 100, 140, 190, 250 };
    private const int Directions = 16;

    private readonly record struct Option(Rect2 Rect, float Cost, (Vector2 From, Vector2 To)? Line);

    /// <summary>A tag stands against its creature, so its arrow is the head alone.</summary>
    public static bool Touches(BoardSpace space, int id, Rect2 tag) => BoardSpots.Gap(tag, Body(space, id)) <= Touch + 1;

    /// <summary>A place for each of <paramref name="ids"/>, or null where nothing is free.</summary>
    public static Rect2?[] Place(BoardSpace space, IReadOnlyList<int> ids, IReadOnlyList<Vector2> sizes)
    {
        var bodies = space.Bodies.Keys.Where(id => !space.Aside.Contains(id)).ToDictionary(id => id, id => Body(space, id));
        // The plates of the tagged creatures are off while their tags show.
        var taken = bodies.Values.Concat(space.Units.Where(u => !ids.Contains(u.Key) && !space.Aside.Contains(u.Key)).Select(u => u.Value)).ToList();
        var options = ids.Select((id, i) => Options(space, bodies, taken, id, sizes[i])).ToArray();
        var all = Enumerable.Range(0, ids.Count).ToArray();
        var orders = new[]
        {
            all.OrderBy(i => options[i].Count(o => o.Line == null)), all.OrderBy(i => bodies[ids[i]].GetCenter().Y),
            all.OrderByDescending(i => bodies[ids[i]].GetCenter().Y), all.OrderBy(i => bodies[ids[i]].GetCenter().X),
            all.OrderByDescending(i => bodies[ids[i]].GetCenter().X),
        };
        var best = new Rect2?[ids.Count];
        float least = float.MaxValue;
        foreach (var order in orders)
        {
            var picks = new Option?[ids.Count];
            float cost = 0;
            foreach (int i in order)
            {
                Option? pick = null;
                float low = float.MaxValue;
                foreach (var option in options[i])
                {
                    if (option.Cost >= low || Clash(option, picks) is not { } clash || option.Cost + clash >= low) continue;
                    low = option.Cost + clash;
                    pick = option;
                }
                picks[i] = pick;
                cost += pick == null ? UnplacedCost : low;
            }
            if (cost >= least) continue;
            least = cost;
            best = picks.Select(p => p?.Rect).ToArray();
        }
        return best;
    }

    private static Rect2 Body(BoardSpace space, int id)
    {
        var box = space.Bodies[id];
        return box.GrowIndividual(-box.Size.X * SideInset, 0, -box.Size.X * SideInset, 0);
    }

    private static List<Option> Options(BoardSpace space, Dictionary<int, Rect2> bodies, List<Rect2> taken, int id, Vector2 size)
    {
        var body = bodies[id];
        var seat = space.Seat(id);
        var centre = body.GetCenter();
        var found = new List<Option>();
        void Try(Vector2 at, float cost, bool touching)
        {
            var rect = new Rect2(at.Round(), size);
            if (space.Blocked(rect) || taken.Any(t => rect.Intersects(t))) return;
            float own = BoardSpots.Gap(rect, body);
            cost += bodies.Count(b => b.Key != id && BoardSpots.Gap(rect, b.Value) < own) * NearerCost;
            var line = touching ? null : ((Vector2 From, Vector2 To)?)BoardSpots.Tie(rect, seat);
            if (line is { } l) cost += bodies.Count(b => b.Key != id && BoardSpots.Crosses(b.Value, l.From, l.To)) * OverUnit
                + space.Plates.Count(plate => !space.Aside.Contains(plate.Key) && BoardSpots.Crosses(plate.Value, l.From, l.To)) * OverPlate;
            found.Add(new Option(rect, cost, line));
        }
        foreach (float shift in Shifts)
        {
            float x = centre.X - size.X / 2 + shift * size.X / 2, y = centre.Y - size.Y / 2 + shift * body.Size.Y / 2, off = Mathf.Abs(shift) * 30;
            Try(new Vector2(x, body.Position.Y - Touch - size.Y), off, true);
            Try(new Vector2(body.Position.X - Touch - size.X, y), 40 + off, true);
            Try(new Vector2(body.End.X + Touch, y), 41 + off, true);
            Try(new Vector2(x, body.End.Y + Touch), 80 + off, true);
        }
        foreach (float ring in Rings)
            for (int i = 0; i < Directions; i++)
            {
                var way = Vector2.Up.Rotated(Mathf.Tau * i / Directions);
                var reach = (body.Size + size) / 2 + Vector2.One * ring;
                Try(centre + way * reach - size / 2, FarCost + ring * 2, false);
            }
        return found;
    }

    /// <summary>What <paramref name="option"/> costs beside the tags already placed, or null when it covers one.</summary>
    private static float? Clash(Option option, Option?[] placed)
    {
        float cost = 0;
        foreach (var each in placed)
        {
            if (each is not { } other) continue;
            if (other.Rect.Grow(Between).Intersects(option.Rect)) return null;
            if (option.Line is { } a && BoardSpots.Crosses(other.Rect, a.From, a.To)) cost += OverTag;
            if (other.Line is not { } b) continue;
            if (BoardSpots.Crosses(option.Rect, b.From, b.To)) cost += OverTag;
            if (option.Line is { } c && Geometry2D.SegmentIntersectsSegment(c.From, c.To, b.From, b.To).VariantType != Variant.Type.Nil) cost += OverLine;
        }
        return cost;
    }
}
