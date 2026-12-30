using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>The d20 of a roll. It hops in from the roller's side in three falling hops, lands on its number, takes in its
/// modifiers one at a time and shows the total, then makes way for the result. Ivory for the party and dull red for monsters
/// until the total is up; then bright red on a critical success, grey on a failure, dark and cracked on a critical failure.
/// Display only: <see cref="DiceRollPanel"/> drives it.</summary>
public partial class RollDie : Control
{
    /// <summary>The palettes of the sheet, top to bottom (tools/art/draw_roll_die.py).</summary>
    private enum Look { Hero, Monster, Crit, Grey, Flash, Cracked }

    private const int Columns = 10, RowsPerLook = 3;

    /// <summary>The digits under the blank face, five to a line, and where the sheet's own faces print theirs.</summary>
    private const int DigitCell = 8, DigitsPerLine = 5, DigitStep = 7, DigitTop = 17, DigitMiddle = 20, Minus = 10;

    [Export] public Texture2D Sheet { get; set; } = null!;
    [Export] public int Cell { get; set; } = 40;
    [Export] public int PixelScale { get; set; } = 3;
    /// <summary>How far the resting die sits above the middle of the panel.</summary>
    [Export] public float Lift { get; set; } = 12;
    /// <summary>Each hop's height, and the part of the roll at which it lands.</summary>
    [Export] public float[] HopHeights { get; set; } = { 100, 34, 10 };
    [Export] public float[] HopEnds { get; set; } = { 0.5f, 0.8f, 1 };
    [Export] public float RollSeconds { get; set; } = 0.52f;
    /// <summary>The faces the die tumbles through, and how fast the tumble and the slide run down.</summary>
    [Export] public float TumbleFrames { get; set; } = 13;
    [Export] public float TumbleEase { get; set; } = 1.8f;
    [Export] public float SlideEase { get; set; } = 1.5f;
    /// <summary>The die shows its own number for this long.</summary>
    [Export] public float ReadSeconds { get; set; } = 0.26f;
    /// <summary>A natural 1 or 20 shows its own number this much longer.</summary>
    [Export] public float NaturalRead { get; set; } = 1.7f;
    /// <summary>One modifier's flight into the die, and the wait before the next.</summary>
    [Export] public float FlySeconds { get; set; } = 0.17f;
    [Export] public float FlyGap { get; set; } = 0.06f;
    [Export] public float TotalSeconds { get; set; } = 0.30f;
    [Export] public float CriticalTotalSeconds { get; set; } = 0.46f;
    [Export] public float PopSeconds { get; set; } = 0.10f;
    [Export] public float LeaveSeconds { get; set; } = 0.14f;
    [Export] public float LeaveRise { get; set; } = 24;
    /// <summary>A save plays in this part of the time, since an area makes every fighter in it roll one.</summary>
    [Export] public float SaveTime { get; set; } = 0.62f;
    [Export] public float FlashSeconds { get; set; } = 0.03f;
    [Export] public float ShakeSeconds { get; set; } = 0.10f;
    /// <summary>The shadow under the resting die, and how far under its middle.</summary>
    [Export] public float ShadowWidth { get; set; } = 84;
    [Export] public float ShadowDrop { get; set; } = 48;
    /// <summary>From the middle of the die to the floor its chips fly up from.</summary>
    [Export] public float ChipDrop { get; set; } = 50;
    [Export] public Color ShadowInk { get; set; } = new(0, 0, 0, 0.45f);
    [Export] public Color[] DustColors { get; set; } = Array.Empty<Color>();
    [Export] public Color[] MonsterDustColors { get; set; } = Array.Empty<Color>();
    [Export] public Color[] CritColors { get; set; } = Array.Empty<Color>();
    [Export] public Color[] CrackedColors { get; set; } = Array.Empty<Color>();

    private CombatRoll? _roll;
    private Look _own, _landed;
    private IReadOnlyList<int> _joins = Array.Empty<int>();
    private float _rolling, _reading, _flying, _gap, _holding, _time, _startX;

    /// <summary>The die's own number while it shows: 0 until the die lands and once a modifier has joined it.</summary>
    public int Number => _roll != null && _time >= _rolling && Joined == 0 && _time < _rolling + _reading + _holding ? _roll.Die : 0;

    /// <summary>The total on the die, or null until the last modifier has joined it.</summary>
    public int? Total => _roll != null && _joins.Count > 0 && SinceTotal >= 0 ? _roll.Total : null;

    public float Elapsed => _time;

    /// <summary>0 to 1 while modifier <paramref name="index"/> flies into the die.</summary>
    public float Flight(int index) => Mathf.Clamp((_time - Lands(index) + _flying) / _flying, 0, 1);

    /// <summary>Seconds since the final total came up, negative before. With no modifiers it is the end of the read.</summary>
    public float SinceTotal => _time - Settles;

    private float Lands(int index) => _rolling + _reading + index * (_flying + _gap) + _flying;
    private float Settles => _joins.Count == 0 ? _rolling + _reading : Lands(_joins.Count - 1);

    /// <summary>How many modifiers are in the die.</summary>
    private int Joined
    {
        get
        {
            int count = 0;
            while (count < _joins.Count && _time >= Lands(count)) count++;
            return count;
        }
    }

    /// <summary>The middle of the resting die.</summary>
    public Vector2 Rest => new(Size.X / 2, Size.Y / 2 - Lift);

    /// <summary>Seconds of the whole beat at pace 1.</summary>
    public float Seconds => Settles + _holding + LeaveSeconds;

    /// <summary>0 while the die is up, rising to 1 as it makes way for the result.</summary>
    public float Leaving => Mathf.Clamp((_time - Settles - _holding) / LeaveSeconds, 0, 1);

    /// <param name="joins">The modifiers that join the die, in order.</param>
    public void Begin(CombatRoll roll, IReadOnlyList<int> joins)
    {
        _roll = roll;
        _joins = joins;
        _own = roll.EnemyRoll ? Look.Monster : Look.Hero;
        _landed = roll.DegreeIndex switch
        {
            DegreeZones.CriticalSuccess => Look.Crit,
            DegreeZones.CriticalFailure => Look.Cracked,
            DegreeZones.Failure => Look.Grey,
            _ => _own,
        };
        float part = roll.IsSave ? SaveTime : 1;
        _rolling = RollSeconds * part;
        _reading = ReadSeconds * part * (roll.Die is 1 or 20 ? NaturalRead : 1);
        (_flying, _gap) = (FlySeconds * part, FlyGap * part);
        _holding = (roll.Critical ? CriticalTotalSeconds : TotalSeconds) * part;
        _time = 0;
        Visible = true;
    }

    /// <summary>The die at <paramref name="time"/> into its beat. Both places are canvas space.</summary>
    public void ShowAt(float time, Rect2 panel, float startX)
    {
        _time = time;
        GlobalPosition = panel.Position;
        Size = panel.Size;
        _startX = startX - panel.Position.X;
        QueueRedraw();
    }

    public void Clear()
    {
        _roll = null;
        Visible = false;
    }

    public override void _Draw()
    {
        if (_roll == null) return;
        if (_time < _rolling) DrawRolling(Rest, _time / _rolling);
        else DrawLanded(Rest, _time - _rolling);
    }

    private void DrawRolling(Vector2 rest, float t)
    {
        float x = Mathf.Lerp(_startX, rest.X, 1 - Mathf.Pow(1 - t, SlideEase));
        int hop = 0;
        while (hop < HopEnds.Length - 1 && t >= HopEnds[hop]) hop++;
        float began = hop == 0 ? 0 : HopEnds[hop - 1];
        float up = Mathf.Sin(Mathf.Pi * (t - began) / (HopEnds[hop] - began)) * HopHeights[hop];
        DrawShadow(new Vector2(x, rest.Y), up, 1);
        float bounce = HopEnds[0], since = (t - bounce) * _rolling;
        if (since >= 0) DrawDust(new Vector2(Mathf.Lerp(_startX, rest.X, 1 - Mathf.Pow(1 - bounce, SlideEase)), rest.Y), since);
        DrawDie(_own, (int)((1 - Mathf.Pow(1 - t, TumbleEase)) * TumbleFrames) % Columns, 0, new Vector2(x, rest.Y - up), 1);
    }

    private void DrawLanded(Vector2 rest, float since)
    {
        bool settled = SinceTotal >= 0;
        DrawShadow(rest, 0, 1 - Leaving);
        DrawDust(rest, since);
        // Behind the die, so the number stays readable.
        if (settled && _landed == Look.Crit) DrawChips(rest, SinceTotal, CritColors, 26, 540, 0.44f, 3);
        if (settled && _landed == Look.Cracked) DrawChips(rest, SinceTotal, CrackedColors, 9, 210, 0.32f, 2);
        int joined = Joined;
        float hit = joined > 0 ? _time - Lands(joined - 1) : SinceTotal;
        var at = rest + Vector2.Up * LeaveRise * Leaving;
        if (_landed == Look.Cracked && settled && SinceTotal < ShakeSeconds) at.X += (int)(SinceTotal * 40) % 2 == 0 ? PixelScale : -PixelScale;
        var look = hit >= 0 && hit < FlashSeconds ? Look.Flash : settled ? _landed : _own;
        if (joined == 0) DrawDie(look, (_roll!.Die - 1) % Columns, 1 + (_roll.Die - 1) / Columns, at, 1 - Leaving);
        else DrawSum(look, at, joined, hit);
    }

    /// <summary>The blank face with the sum so far on it. It hops as each modifier lands.</summary>
    private void DrawSum(Look look, Vector2 at, int joined, float since)
    {
        float pop = Mathf.Clamp(1 - since / PopSeconds, 0, 1);
        at += Vector2.Up * Mathf.Round(pop * 3) * PixelScale;
        DrawDie(look, Columns, 0, at, 1 - Leaving);
        int sum = _roll!.Die;
        for (int i = 0; i < joined; i++) sum += _joins[i];
        string digits = sum.ToString();
        var corner = (at - Vector2.One * Cell * PixelScale / 2).Round();
        int x = Mathf.RoundToInt(DigitMiddle - (digits.Length * DigitStep - 1) / 2f + 0.01f);
        foreach (char digit in digits)
        {
            int index = digit == '-' ? Minus : digit - '0';
            DrawTextureRectRegion(Sheet, new Rect2(corner + new Vector2(x, DigitTop) * PixelScale, Vector2.One * DigitCell * PixelScale),
                new Rect2(Columns * Cell + index % DigitsPerLine * DigitCell, ((int)look * RowsPerLook + 1) * Cell + index / DigitsPerLine * DigitCell, DigitCell, DigitCell),
                new Color(1, 1, 1, 1 - Leaving));
            x += DigitStep;
        }
        DrawChips(Rest + Vector2.Down * ChipDrop, since, OwnDust, 7, 260, 0.2f, 2);
    }

    private Color[] OwnDust => _own == Look.Monster ? MonsterDustColors : DustColors;

    private void DrawDust(Vector2 under, float since) => DrawChips(under + Vector2.Down * ChipDrop, since, OwnDust, 7, 190, 0.18f, 1);

    /// <summary>A flat shadow in three rows of the die's pixels. It shrinks as the die rises.</summary>
    private void DrawShadow(Vector2 under, float up, float alpha)
    {
        float width = ShadowWidth * (1 - 0.55f * up / HopHeights[0]);
        for (int row = 0; row < 3; row++)
        {
            float wide = (row == 1 ? width : width - 6 * PixelScale) / PixelScale;
            wide = Mathf.Max(2, Mathf.Round(wide / 2) * 2) * PixelScale;
            DrawRect(new Rect2((under + new Vector2(-wide / 2, ShadowDrop + row * PixelScale)).Round(), wide, PixelScale), ShadowInk with { A = ShadowInk.A * alpha });
        }
    }

    private void DrawDie(Look look, int column, int row, Vector2 center, float alpha)
    {
        float size = Cell * PixelScale;
        DrawTextureRectRegion(Sheet, new Rect2((center - Vector2.One * size / 2).Round(), size, size),
            new Rect2(column * Cell, ((int)look * RowsPerLook + row) * Cell, Cell, Cell), new Color(1, 1, 1, alpha));
    }

    /// <summary>Square chips thrown out of a point, placed on the die's pixel grid. The same throw every time.</summary>
    private void DrawChips(Vector2 from, float since, Color[] colors, int count, float speed, float life, int largest)
    {
        if (colors.Length == 0) return;
        var random = new Random(count);
        speed *= PixelScale / 3f;
        for (int i = 0; i < count; i++)
        {
            float angle = Mathf.Tau * i / count + random.NextSingle() * 0.5f, pace = speed * (0.45f + 0.55f * random.NextSingle());
            int side = random.Next(1, largest + 1);
            var color = colors[random.Next(colors.Length)];
            float span = life * (0.6f + 0.4f * random.NextSingle());
            if (since > span) continue;
            if (since > span * 0.65f) side = Math.Max(1, side - 1);
            var at = from + new Vector2(Mathf.Cos(angle) * pace, Mathf.Sin(angle) * pace * 0.8f) * since + Vector2.Down * 550 * since * since;
            DrawRect(new Rect2(at.Snapped(Vector2.One * PixelScale), Vector2.One * side * PixelScale), color);
        }
    }
}
