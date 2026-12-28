using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Combat;

/// <summary>The loose pixels of a study: the band's line, shards, motes, question marks, sparks and the threads to the page.
/// Everything is drawn in squares of one sprite pixel.</summary>
public partial class StudyMarks : Node2D
{
    [Export] public Font MarkFont { get; set; } = null!;
    [Export] public int MarkFontSize { get; set; } = 63;
    [Export] public Color BandColour { get; set; } = new(0.925f, 0.98f, 1f);
    [Export] public Color MarkColour { get; set; } = new(0.745f, 0.776f, 0.808f);
    [Export] public Color[] MoteColours { get; set; } = { new(0.95f, 0.99f, 1f), new(0.62f, 0.83f, 0.93f) };
    [Export] public Color ShardColour { get; set; } = new(0.925f, 0.329f, 0.275f);

    /// <summary>Screen pixels to one drawn square, and to one pixel of a 270-line picture, in which speeds are set.</summary>
    public float Cell { get; set; } = 3f;
    public float Unit { get; set; } = 4f;

    private readonly record struct Piece(Vector2 From, Vector2 Speed, float Fall, float Born, float Life, int Squares, bool Shard, Color Colour);
    private readonly record struct Lead(Vector2 From, Vector2 To, float Shown, Color Colour);
    private readonly record struct Flicker(Vector2 At, float Born, float Life, Color Colour);

    private readonly List<Piece> _pieces = new();
    private readonly List<Lead> _leads = new();
    private readonly List<Flicker> _flickers = new();
    private readonly List<(Vector2 At, float Born, float Life)> _asks = new();
    private readonly Random _random = new();
    private (Vector2 From, Vector2 To, float Alpha)? _band;
    private float _clock;

    public void Clear()
    {
        _pieces.Clear();
        _leads.Clear();
        _flickers.Clear();
        _asks.Clear();
        _band = null;
        _clock = 0;
        QueueRedraw();
    }

    /// <summary>Move on, and forget the lines set for the last frame.</summary>
    public void Advance(float delta)
    {
        _clock += delta;
        _band = null;
        _leads.Clear();
        _pieces.RemoveAll(piece => _clock > piece.Born + piece.Life);
        _flickers.RemoveAll(flicker => _clock > flicker.Born + flicker.Life);
        _asks.RemoveAll(ask => _clock > ask.Born + ask.Life);
        QueueRedraw();
    }

    public void Band(Vector2 from, Vector2 to, float alpha) => _band = (from, to, alpha);

    /// <summary>A thread of light from a spot on the body to a slot of the page, drawn as far as <paramref name="shown"/>.</summary>
    public void Thread(Vector2 from, Vector2 to, float shown, Color colour) => _leads.Add(new(from, to, shown, colour));

    public void Ask(Vector2 at, float after, float life) => _asks.Add((at, _clock + after, life));

    public void Flick(Vector2 at, Color colour, float life) => _flickers.Add(new(at, _clock, life, colour));

    /// <summary>The outline flies apart from <paramref name="middle"/>.</summary>
    public void Shatter(IEnumerable<Vector2> outline, Vector2 middle, int most)
    {
        foreach (var at in outline.OrderBy(_ => _random.Next()).Take(most))
        {
            var way = (at - middle).Normalized().Rotated(Between(-0.5f, 0.5f));
            _pieces.Add(new(at, way * Between(60f, 150f) * Unit, 90f * Unit, _clock, Between(0.4f, 0.9f), 3, true, ShardColour));
        }
    }

    public void Burst(Rect2 body, int count)
    {
        for (int i = 0; i < count; i++)
        {
            var way = Vector2.Right.Rotated(Between(0f, Mathf.Tau));
            var from = body.GetCenter() + way * body.Size * 0.4f;
            _pieces.Add(new(from, way * Between(35f, 130f) * Unit, 60f * Unit, _clock, Between(0.45f, 0.9f), _random.Next(1, 3), false,
                MoteColours[_random.Next(MoteColours.Length)]));
        }
    }

    /// <summary>Specks that jump from one place and fall.</summary>
    public void Specks(Vector2 at, int count, Color colour)
    {
        for (int i = 0; i < count; i++)
        {
            var way = Vector2.Right.Rotated(Between(-Mathf.Pi, 0f));
            _pieces.Add(new(at + way * 6f * Unit, way * Between(25f, 60f) * Unit, 160f * Unit, _clock, Between(0.25f, 0.45f), _random.Next(1, 3), false, colour));
        }
    }

    /// <summary>A few sparks that all arrive at one place.</summary>
    public void Fly(Rect2 from, Vector2 to, int count, float seconds, Color colour)
    {
        for (int i = 0; i < count; i++)
        {
            var start = from.Position + from.Size * new Vector2(Between(0f, 1f), Between(0f, 1f));
            float after = seconds * 0.35f * i / count, life = seconds * 0.65f;
            _pieces.Add(new(start, (to - start) / life, 0f, _clock + after, life, i % 3 == 0 ? 2 : 1, false, colour));
        }
    }

    public override void _Draw()
    {
        if (_band is { } band) Line(band.From, band.To, BandColour with { A = band.Alpha }, 1f);
        foreach (var lead in _leads) DrawLead(lead);
        foreach (var piece in _pieces) DrawPiece(piece);
        foreach (var flicker in _flickers) DrawFlicker(flicker);
        foreach (var (at, born, life) in _asks)
        {
            float age = _clock - born;
            if (age < 0) continue;
            // The fade steps, as the light does.
            float alpha = Mathf.Ceil(Mathf.Clamp((1f - age / life) * 1.6f, 0f, 1f) * 5f) / 5f;
            var place = Snap(at + Vector2.Up * 12f * Unit * age);
            DrawStringOutline(MarkFont, place, "?", HorizontalAlignment.Left, -1, MarkFontSize, Mathf.RoundToInt(Unit * 2f), new Color(0.05f, 0.07f, 0.1f, alpha));
            DrawString(MarkFont, place, "?", HorizontalAlignment.Left, -1, MarkFontSize, MarkColour with { A = alpha });
        }
    }

    private void DrawPiece(Piece piece)
    {
        float age = _clock - piece.Born;
        if (age < 0) return;
        var at = piece.From + piece.Speed * age + Vector2.Down * (piece.Fall * age * age * 0.5f);
        var colour = piece.Colour with { A = age > piece.Life * 0.7f ? 0.55f : 1f };
        if (!piece.Shard) { Square(at, piece.Squares, colour); return; }
        var along = (piece.Speed + Vector2.Down * piece.Fall * age).Normalized() * Cell;
        for (int i = 0; i < piece.Squares; i++) Square(at + along * i, 1, colour);
    }

    private void DrawLead(Lead lead)
    {
        var tip = lead.From.Lerp(lead.To, lead.Shown);
        Line(lead.From, tip, lead.Colour, 1f);
        Square(tip, 3, lead.Colour);
    }

    private void DrawFlicker(Flicker flicker)
    {
        int step = Mathf.FloorToInt((_clock - flicker.Born) * 14f);
        for (int i = 0; i < 16; i++)
        {
            var seed = new Random(i * 31 + step);
            if (seed.NextDouble() > 0.6) continue;
            var off = new Vector2((float)seed.NextDouble() * 10f - 5f, (float)seed.NextDouble() * -11f + 3f);
            Square(flicker.At + off * Cell, i % 4 == 0 ? 2 : 1, i % 3 == 0 ? flicker.Colour.Lightened(0.5f) : flicker.Colour);
        }
    }

    private void Line(Vector2 from, Vector2 to, Color colour, float squares)
    {
        var way = to - from;
        if (Mathf.Abs(way.Y) < 0.5f)
        {
            var start = Snap(from);
            DrawRect(new Rect2(start, new Vector2(Snap(to).X - start.X, Cell * squares)).Abs(), colour);
            return;
        }
        int count = Mathf.CeilToInt(Mathf.Max(Mathf.Abs(way.X), Mathf.Abs(way.Y)) / Cell);
        for (int i = 0; i <= count; i++) Square(from + way * i / Mathf.Max(1, count), 1, colour);
    }

    private void Square(Vector2 at, int squares, Color colour)
        => DrawRect(new Rect2(Snap(at) - Vector2.One * Cell * (squares / 2), Vector2.One * Cell * squares), colour);

    private Vector2 Snap(Vector2 at) => (at / Cell).Floor() * Cell;
    private float Between(float low, float high) => low + (high - low) * (float)_random.NextDouble();
}
