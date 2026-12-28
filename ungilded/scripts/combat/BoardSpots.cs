using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>What the board cards keep off, in HUD pixels: the screen's edge, the HUD panels, and every creature with its plates.</summary>
public sealed class BoardSpace
{
    public Rect2 Screen;
    public readonly List<Rect2> Panels = new();
    public readonly Dictionary<int, Rect2> Units = new();

    /// <summary>The drawn bodies alone, without plates and padding.</summary>
    public readonly Dictionary<int, Rect2> Bodies = new();

    /// <summary>The number and HP bar over each creature that shows them.</summary>
    public readonly Dictionary<int, Rect2> Plates = new();

    /// <summary>The creatures that make way for the target: a card or a line may lie over them. See-through while <see cref="Faded"/>.</summary>
    public readonly HashSet<int> Aside = new();
    public bool Faded;

    /// <summary>How much a creature in <see cref="Aside"/> counts beside another one.</summary>
    private const float AsideShare = 0.1f;
    public float Weight(int id) => Aside.Contains(id) ? AsideShare : 1f;

    /// <summary>The creatures that hide a part of <paramref name="id"/> now.</summary>
    public IEnumerable<int> Hiding(int id) => InFront(id).Where(other => !(Faded && Aside.Contains(other)));

    /// <summary>How much of a body's box its sprite fills, across, and the size of the spot a line ends on.</summary>
    private const float BodyShare = 0.45f, SeatSize = 24f;
    private static readonly float[] SeatShares = { 0.5f, 0.35f, 0.65f, 0.2f, 0.8f };
    private static readonly float[] SeatHeights = { 0.6f, 0.75f, 0.4f, 1f };

    /// <summary>The part of <paramref name="id"/>'s box its sprite fills.</summary>
    public Rect2 Figure(int id)
    {
        var box = Bodies[id];
        return box.GrowIndividual(-box.Size.X * (1 - BodyShare) / 2, 0, -box.Size.X * (1 - BodyShare) / 2, 0);
    }

    /// <summary>The least share of a body's figure another one must cover to hide it. A foot or the edge of a box does not count.</summary>
    private const float HidingShare = 0.12f;

    /// <summary>The creatures that stand in front of <paramref name="id"/> and hide a part of it on screen.</summary>
    public IEnumerable<int> InFront(int id)
    {
        var body = Core(id);
        return Bodies.Keys.Where(other => other != id && Bodies[other].End.Y > Bodies[id].End.Y
            && Figure(other).Intersection(body).Area >= body.Area * HidingShare);
    }

    /// <summary>A body's box without the empty strips at its sides.</summary>
    private Rect2 Core(int id)
    {
        var box = Bodies[id];
        return box.GrowIndividual(-box.Size.X * CoreInset, 0, -box.Size.X * CoreInset, 0);
    }

    private const float CoreInset = 0.14f;

    /// <summary>The creatures whose number or HP bar lies on <paramref name="id"/>'s body.</summary>
    public IEnumerable<int> PlatesOver(int id)
        => Plates.Where(plate => plate.Key != id && plate.Value.Intersects(Core(id))).Select(plate => plate.Key);

    /// <summary>Where a line to <paramref name="id"/> ends: on its body, where nothing in front covers it, or else on its square. A body in full view is one big spot, so a line stops at its near side.</summary>
    public Rect2 Seat(int id)
    {
        var box = Bodies[id];
        var front = Hiding(id).Select(Figure).ToList();
        if (front.Count == 0) return box.GrowIndividual(-box.Size.X * SeatInset, -box.Size.Y * SeatInset, -box.Size.X * SeatInset, -box.Size.Y * SeatInset);
        var at = box.GetCenter();
        foreach (float down in SeatHeights)
            foreach (float across in SeatShares)
            {
                var point = box.Position + box.Size * new Vector2(across, down);
                if (front.Any(f => f.Grow(SeatSize / 4).HasPoint(point))) continue;
                return Around(point);
            }
        return Around(at);
    }

    /// <summary>How far a line runs on to a body that nothing covers, as a share of its box.</summary>
    private const float SeatInset = 0.22f;

    private static Rect2 Around(Vector2 point) => new(point - Vector2.One * SeatSize / 2, Vector2.One * SeatSize);

    public bool Blocked(Rect2 rect)
    {
        if (!Screen.Encloses(rect)) return true;
        foreach (var panel in Panels)
            if (panel.Intersects(rect)) return true;
        return false;
    }

    public float Covered(Rect2 rect, int? except = null)
    {
        float area = 0;
        foreach (var (id, unit) in Units)
            if (id != except && !Aside.Contains(id) && unit.Intersects(rect)) area += unit.Intersection(rect).Area;
        return area;
    }

    /// <summary>How much of the creatures that make way <paramref name="rect"/> covers.</summary>
    public float CoveredAside(Rect2 rect) => Aside.Where(id => Units.ContainsKey(id)).Sum(id => Units[id].Intersection(rect).Area) * AsideShare;
}

/// <summary>Where a card hangs: its place from the target's centre to the card's corner that stays put when it grows.</summary>
public readonly record struct CardSpot(Vector2 Offset, Vector2 Pivot, float Cost)
{
    public Rect2 Rect(Vector2 anchor, Vector2 size) => new((anchor + Offset - Pivot * size).Round(), size);
}

/// <summary>Picks the target card's place and the ends of the arrows. The area tags are <see cref="BoardTagSpots"/>'. Plain geometry, no state.</summary>
public static class BoardSpots
{
    private const float Never = 1e6f;

    /// <summary>What a place costs for each creature that stands nearer the card than the target, and each its line crosses.</summary>
    private const float NearerUnit = 1800f, CardLineOverUnit = 2200f, LineOverPlate = 600f;

    /// <summary>The last pixels of a card's line, which lie on the target and may touch the creature in front of it.</summary>
    private const float LineEnd = 32f;
    private static readonly float[] SideGaps = { 28, 56, 96, 150, 220, 300 };
    private static readonly float[] Rises = { 0, -30, 30, -60, 60, -90, 90, -120, 120, -150, 150, -180, 180, -240, 240 };

    public static CardSpot Card(BoardSpace space, Vector2 size, Rect2 target, int targetId, Rect2? actor)
    {
        var centre = target.GetCenter();
        CardSpot best = new(new Vector2(target.Size.X / 2 + SideGaps[0], -size.Y / 2), Vector2.Zero, float.MaxValue);
        void Try(Vector2 offset, Vector2 pivot, float distance)
        {
            var spot = new CardSpot(offset.Round(), pivot, 0);
            float cost = Cost(space, spot.Rect(centre, size), target, targetId, actor) + distance;
            if (cost < best.Cost) best = spot with { Cost = cost };
        }
        foreach (float gap in SideGaps)
        {
            foreach (float rise in Rises)
            {
                float y = rise - size.Y / 2, far = gap * 6 + Mathf.Abs(rise) * 3;
                Try(new Vector2(target.Size.X / 2 + gap, y), Vector2.Zero, far);
                Try(new Vector2(-target.Size.X / 2 - gap, y), new Vector2(1, 0), far);
            }
            foreach (float shift in Rises)
            {
                float far = gap * 6 + Mathf.Abs(shift) * 3 + 120;
                Try(new Vector2(shift, -target.Size.Y / 2 - gap), new Vector2(0.5f, 1), far);
                Try(new Vector2(shift, target.Size.Y / 2 + gap), new Vector2(0.5f, 0), far);
            }
        }
        return best;
    }

    public static float Cost(BoardSpace space, Rect2 card, Rect2 target, int targetId, Rect2? actor)
    {
        float cost = 0;
        if (!space.Screen.Encloses(card)) cost += Never + (card.Area - card.Intersection(space.Screen).Area) * 10;
        foreach (var panel in space.Panels)
            if (panel.Intersects(card)) cost += Never / 2 + panel.Intersection(card).Area * 10;
        if (card.Intersects(target)) cost += 60000 + card.Intersection(target).Area * 10;
        float covered = space.Covered(card, targetId);
        if (covered > 0) cost += 3000 + covered;
        cost += space.CoveredAside(card);
        if (actor is { } from)
        {
            if (card.Intersects(from)) cost += 40000;
            if (Crosses(card, from.GetCenter(), target.GetCenter())) cost += 2500;
        }
        return cost + Doubt(space, card, targetId);
    }

    /// <summary>How easily the card reads as another creature's.</summary>
    private static float Doubt(BoardSpace space, Rect2 card, int targetId)
    {
        if (!space.Bodies.ContainsKey(targetId)) return 0;
        var seat = space.Seat(targetId).GetCenter();
        float own = Gap(card, space.Figure(targetId)), cost = 0;
        var from = seat.Clamp(card.Position, card.End);
        var before = seat.MoveToward(from, LineEnd);
        foreach (int id in space.Bodies.Keys)
        {
            if (id == targetId) continue;
            var other = space.Figure(id);
            if (Gap(card, other) < own) cost += NearerUnit * space.Weight(id);
            if (Crosses(other, from, before)) cost += CardLineOverUnit * space.Weight(id);
        }
        cost += space.Plates.Where(plate => Crosses(plate.Value, from, before)).Sum(plate => space.Weight(plate.Key)) * LineOverPlate;
        return cost;
    }

    public static float Gap(Rect2 a, Rect2 b)
        => new Vector2(Mathf.Max(0, Mathf.Max(a.Position.X - b.End.X, b.Position.X - a.End.X)),
            Mathf.Max(0, Mathf.Max(a.Position.Y - b.End.Y, b.Position.Y - a.End.Y))).Length();

    /// <summary>The line from one body to another, from edge to edge. Null when the two stand too close for one.</summary>
    public static (Vector2 From, Vector2 To)? Line(Rect2 from, Rect2 to, float least)
    {
        Vector2 a = Edge(from, to.GetCenter()), b = Edge(to, from.GetCenter());
        bool apart = (b - a).Dot(to.GetCenter() - from.GetCenter()) > 0;
        return apart && a.DistanceTo(b) >= least ? (a, b) : null;
    }

    /// <summary>Where the way from the middle of <paramref name="body"/> to <paramref name="toward"/> leaves it.</summary>
    public static Vector2 Edge(Rect2 body, Vector2 toward)
    {
        var centre = body.GetCenter();
        var way = toward - centre;
        float x = Mathf.IsZeroApprox(way.X) ? float.MaxValue : body.Size.X / 2 / Mathf.Abs(way.X);
        float y = Mathf.IsZeroApprox(way.Y) ? float.MaxValue : body.Size.Y / 2 / Mathf.Abs(way.Y);
        return centre + way * Mathf.Min(1, Mathf.Min(x, y));
    }

    /// <summary>The arrow from <paramref name="box"/>, a card or a tag, to <paramref name="seat"/>: straight, from inside the edge
    /// that faces it.</summary>
    /// <param name="keepOff">Where another arrow ends; this one then ends on another side.</param>
    public static (Vector2 From, Vector2 To) Tie(Rect2 box, Rect2 seat, Vector2? keepOff = null)
    {
        var centre = seat.GetCenter();
        float cornerX = Mathf.Min(Corner, box.Size.X / 2), cornerY = Mathf.Min(Corner, box.Size.Y / 2);
        bool beside = Mathf.Max(box.Position.X - centre.X, centre.X - box.End.X) > Mathf.Max(box.Position.Y - centre.Y, centre.Y - box.End.Y);
        var from = beside
            ? new Vector2(centre.X < box.Position.X ? box.Position.X + Inside : box.End.X - Inside,
                Mathf.Clamp(centre.Y, box.Position.Y + cornerY, box.End.Y - cornerY))
            : new Vector2(Mathf.Clamp(centre.X, box.Position.X + cornerX, box.End.X - cornerX),
                centre.Y < box.Position.Y ? box.Position.Y + Inside : box.End.Y - Inside);
        var to = Edge(seat, from);
        if (keepOff is { } other && (to.DistanceTo(other) < Apart || (to - centre).Normalized().Dot((other - centre).Normalized()) > SameSide))
        {
            var side = (other - centre).Orthogonal();
            to = Edge(seat, centre + side * (side.Dot(from - centre) >= 0 ? 1 : -1));
        }
        return (from, to);
    }

    /// <summary>How far an arrow starts inside its card's edge, how far off the card's corners, and the least space between
    /// two arrows' tips. Tips closer in angle than <see cref="SameSide"/>, a cosine, count as on one side.</summary>
    private const float Inside = 1f, Corner = 18f, Apart = 26f, SameSide = 0.2f;

    public static bool Crosses(Rect2 rect, Vector2 from, Vector2 to)
    {
        float near = 0, far = 1;
        for (int axis = 0; axis < 2; axis++)
        {
            float start = from[axis], way = to[axis] - start, low = rect.Position[axis], high = rect.End[axis];
            if (Mathf.IsZeroApprox(way))
            {
                if (start < low || start > high) return false;
                continue;
            }
            float a = (low - start) / way, b = (high - start) / way;
            near = Mathf.Max(near, Mathf.Min(a, b));
            far = Mathf.Min(far, Mathf.Max(a, b));
        }
        return near <= far;
    }
}
