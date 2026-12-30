using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>A large word at the center of the screen, about to fly.</summary>
public sealed record FlightPiece(string Text, Vector2 From, int Size, Color Color);

/// <summary>Results on their way from the center of the screen into the combat log. Each lifts a little, then drops faster
/// and faster to the exact place its word has in the finished line. As it touches down the log prints the line, and the
/// word starts near white and settles to its color.</summary>
public partial class RollFlights : Control
{
    [Export] public CombatLogPanel Log { get; set; } = null!;
    [Export] public float FlySeconds { get; set; } = 0.40f;
    /// <summary>The part of the flight that is the lift, and its height.</summary>
    [Export] public float LiftShare { get; set; } = 0.22f;
    [Export] public float LiftHeight { get; set; } = 26;
    /// <summary>How far the path bows up over the straight line.</summary>
    [Export] public float Bow { get; set; } = 110;
    [Export] public float HurrySpeed { get; set; } = 2;
    [Export] public int[] Sizes { get; set; } = { 63, 54, 45, 36, 27 };
    [Export] public float SettleSeconds { get; set; } = 0.4f;
    [Export] public int Chips { get; set; } = 10;
    [Export] public float ChipSeconds { get; set; } = 0.3f;
    [Export] public Color Edge { get; set; } = new(0.05f, 0.06f, 0.07f);

    private sealed class Flight
    {
        public required LogSpot Spot;
        public FlightPiece? Word, Number;
        public float Time, Pace = 1, Speed = 1, Age = -1;
        public bool Landed => Age >= 0;
    }

    private readonly List<Flight> _flights = new();

    /// <summary>True while a result is in the air.</summary>
    public bool Busy => _flights.Any(flight => !flight.Landed);

    /// <summary>Seconds until the last result in the air touches down.</summary>
    public float SecondsLeft => _flights.Where(flight => !flight.Landed).Select(flight => (FlySeconds - flight.Time) * flight.Pace / flight.Speed).DefaultIfEmpty(0).Max();

    public bool Carries(LogSpot spot) => _flights.Any(flight => !flight.Landed && flight.Spot.Equals(spot));

    public void Launch(LogSpot spot, FlightPiece? word, FlightPiece? number, float pace)
    {
        Log.Launch(spot);
        _flights.Add(new Flight { Spot = spot, Word = word, Number = number, Pace = pace });
        QueueRedraw();
    }

    /// <summary>The next roll is coming: whatever is in the air flies at double speed.</summary>
    public void Hurry()
    {
        foreach (var flight in _flights) flight.Speed = HurrySpeed;
    }

    /// <summary>Put every result in the air into its line now.</summary>
    public void Snap()
    {
        foreach (var flight in _flights) if (!flight.Landed) TouchDown(flight);
        QueueRedraw();
    }

    public override void _ExitTree() => _flights.Clear();

    private void TouchDown(Flight flight)
    {
        flight.Age = 0;
        if (IsInstanceValid(Log)) Log.Land(flight.Spot);
    }

    public override void _Process(double delta)
    {
        if (_flights.Count == 0) return;
        _flights.RemoveAll(flight => !IsInstanceValid(flight.Spot.Row));
        foreach (var flight in _flights)
        {
            float step = (float)delta / flight.Pace;
            if (flight.Landed) flight.Age += step;
            else if ((flight.Time += step * flight.Speed) >= FlySeconds) TouchDown(flight);
        }
        _flights.RemoveAll(flight => flight.Age >= SettleSeconds);
        QueueRedraw();
    }

    public override void _Draw()
    {
        foreach (var flight in _flights)
        {
            if (!IsInstanceValid(flight.Spot.Row) || !flight.Spot.Row.IsInsideTree()) continue;
            var places = Log.Places(flight.Spot);
            var word = flight.Word is { } said ? Find(places, flight.Spot, place => place.Span.Tip is { Rows: { Count: > 1 } rows } && rows[^1].Label == said.Text) : null;
            var number = flight.Number is { } dealt ? Find(places, flight.Spot, place => place.Span.Bold && place.Span.Text == dealt.Text, anywhere: true) : null;
            if (flight.Landed)
            {
                Settle(flight, word, flight.Word);
                Settle(flight, number, flight.Number);
                continue;
            }
            Fly(flight, flight.Word, word);
            Fly(flight, flight.Number, number);
        }
    }

    /// <param name="anywhere">Look past the roll's own line too: healing joins the action's sentence.</param>
    private static LogPlace? Find(IReadOnlyList<LogPlace> places, LogSpot spot, Func<LogPlace, bool> fits, bool anywhere = false)
    {
        foreach (var place in places) if (fits(place) && place.Line.Sources.Contains(spot.Line, ReferenceEqualityComparer.Instance)) return place;
        if (anywhere) for (int i = places.Count - 1; i >= 0; i--) if (fits(places[i])) return places[i];
        return null;
    }

    private void Fly(Flight flight, FlightPiece? piece, LogPlace? to)
    {
        if (piece == null) return;
        var row = flight.Spot.Row;
        float time = Mathf.Clamp(flight.Time / FlySeconds, 0, 1), lift = Mathf.Clamp(time / LiftShare, 0, 1);
        float way = Mathf.Clamp((time - LiftShare) / (1 - LiftShare), 0, 1);
        way *= way;
        var from = piece.From + Vector2.Up * LiftHeight * (1 - (1 - lift) * (1 - lift));
        int size = Mathf.Min(piece.Size, Sizes[Mathf.Min((int)(way * Sizes.Length), Sizes.Length - 1)]);
        var font = GetThemeFont("font", "CombatLogCaption");
        string text = piece.Text;
        var place = to ?? new LogPlace(Vector2.Zero, Width(font, text, Sizes[^1]), new LogSpan(text), null!);
        if (to != null && size == Sizes[^1]) (text, font) = (place.Span.Text, row.FontOf(place.Span.Bold));
        var ground = row.GlobalPosition - GlobalPosition + place.At;
        var end = new Vector2(ground.X + place.Width / 2, ground.Y + row.Ascent - CenterRoll.Capital * Sizes[^1] / 2);
        var bend = from.Lerp(end, 0.5f) + Vector2.Up * Bow;
        var at = from.Lerp(bend, way).Lerp(bend.Lerp(end, way), way);
        var color = piece.Color.Lerp(to == null ? piece.Color : row.ColorOf(place.Span.Ink), way) with { A = to == null ? 1 - way : 1 };
        RollChip.Text(this, font, text, new Vector2(at.X - Width(font, text, size) / 2, at.Y + CenterRoll.Capital * size / 2), size, color,
            Edge with { A = 1 - way * way });
    }

    /// <summary>The word in the log, near white over its own color, with a few chips.</summary>
    private void Settle(Flight flight, LogPlace? to, FlightPiece? piece)
    {
        if (to is not { } place || piece == null) return;
        var row = flight.Spot.Row;
        var ground = row.GlobalPosition - GlobalPosition + place.At;
        float left = 1 - flight.Age / SettleSeconds;
        RollChip.Text(this, row.FontOf(place.Span.Bold), place.Span.Text, ground + Vector2.Down * row.Ascent, row.TextSize, Colors.White with { A = left * left });
        if (flight.Age >= ChipSeconds) return;
        var random = new Random(piece.Text.Length + Chips);
        var middle = ground + new Vector2(place.Width / 2, row.Ascent / 2);
        for (int i = 0; i < Chips; i++)
        {
            float angle = Mathf.Tau * (i + random.NextSingle() * 0.6f) / Chips, speed = 90 + 130 * random.NextSingle();
            var at = middle + new Vector2(Mathf.Cos(angle) * place.Width, Mathf.Sin(angle) * row.Ascent * 1.4f) / 2 + Vector2.FromAngle(angle) * speed * flight.Age + Vector2.Down * 420 * flight.Age * flight.Age;
            DrawRect(new Rect2(at.Snapped(Vector2.One * 3), Vector2.One * (flight.Age < ChipSeconds / 2 ? 6 : 3)), i % 3 == 0 ? Colors.White : piece.Color);
        }
    }

    private static float Width(Font font, string text, int size) => font.GetStringSize(text, HorizontalAlignment.Left, -1, size).X;
}
