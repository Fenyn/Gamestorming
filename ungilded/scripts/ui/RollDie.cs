using System;
using Godot;

namespace Ungilded.UI;

/// <summary>The d20 on the roll panel. It hops from the roller's face to the middle, lands on its number, takes in its
/// modifiers and shows the total, then makes way for the result. Ivory for the party and red for monsters; it turns gold on a critical success, grey on a
/// failure, dark and cracked on a critical failure. Display only: <see cref="DiceRollPanel"/> drives it.</summary>
public partial class RollDie : Control
{
    /// <summary>The palettes of the sheet, top to bottom (tools/art/draw_roll_die.py).</summary>
    private enum Look { Hero, Monster, Gold, Grey, Flash, Cracked }

    private const int Columns = 10, RowsPerLook = 3;

    /// <summary>The digits under the blank face, five to a line, and where the sheet's own faces print theirs.</summary>
    private const int DigitCell = 8, DigitsPerLine = 5, DigitStep = 7, DigitTop = 17, DigitMiddle = 20, Minus = 10;

    [Export] public Texture2D Sheet { get; set; } = null!;
    [Export] public int Cell { get; set; } = 40;
    [Export] public int PixelScale { get; set; } = 3;
    /// <summary>How far the resting die sits above the middle of the panel.</summary>
    [Export] public float Lift { get; set; } = 12;
    [Export] public float HopHeight { get; set; } = 96;
    [Export] public float BounceHeight { get; set; } = 30;
    /// <summary>The part of the roll the first hop takes.</summary>
    [Export] public float HopShare { get; set; } = 0.62f;
    [Export] public float RollSeconds { get; set; } = 0.34f;
    [Export] public float HoldSeconds { get; set; } = 0.26f;
    /// <summary>With modifiers, the die shows its own number, takes them in and shows the total instead of holding.</summary>
    [Export] public float ReadSeconds { get; set; } = 0.18f;
    [Export] public float GatherSeconds { get; set; } = 0.09f;
    [Export] public float FlySeconds { get; set; } = 0.11f;
    [Export] public float TotalSeconds { get; set; } = 0.20f;
    /// <summary>A natural 1 or 20 shows its own number this much longer.</summary>
    [Export] public float NaturalRead { get; set; } = 1.7f;
    [Export] public float PopSeconds { get; set; } = 0.10f;
    [Export] public float LeaveSeconds { get; set; } = 0.10f;
    [Export] public float LeaveRise { get; set; } = 24;
    /// <summary>A critical holds this much longer.</summary>
    [Export] public float CriticalHold { get; set; } = 1.4f;
    /// <summary>A save rolls and holds in this part of the time, since an area makes every fighter in it roll one.</summary>
    [Export] public float SaveTime { get; set; } = 0.62f;
    [Export] public float FlashSeconds { get; set; } = 0.03f;
    /// <summary>A failed roll keeps its own colour this long after it lands.</summary>
    [Export] public float GreyDelay { get; set; } = 0.10f;
    [Export] public float FrameSeconds { get; set; } = 0.24f;
    [Export] public Color GoldFrame { get; set; }
    [Export] public Color CrackedFrame { get; set; }
    [Export] public Color[] DustColors { get; set; } = Array.Empty<Color>();
    [Export] public Color[] MonsterDustColors { get; set; } = Array.Empty<Color>();
    [Export] public Color[] GoldColors { get; set; } = Array.Empty<Color>();
    [Export] public Color[] CrackedColors { get; set; } = Array.Empty<Color>();

    private CombatRoll? _roll;
    private Look _own, _landed;
    private float _rolling, _holding, _time, _startX;
    /// <summary>When the modifiers start to gather, start to fly and reach the die. Past the end with none.</summary>
    private float _gathers, _flies, _joins;

    /// <summary>The die's own number while it shows: 0 until the die lands and once the total has replaced it.</summary>
    public int Number => _roll != null && _time >= _rolling && _time < _joins ? _roll.Die : 0;

    /// <summary>The total on the die, or null until the modifiers have joined it.</summary>
    public int? Total => _roll != null && _time >= _joins ? _roll.Total : null;

    public float Elapsed => _time;
    /// <summary>0 to 1 while the modifiers pull together, then while they fly.</summary>
    public float Gather => Mathf.Clamp((_time - _gathers) / (_flies - _gathers), 0, 1);
    public float Fly => Mathf.Clamp((_time - _flies) / (_joins - _flies), 0, 1);
    /// <summary>Seconds since the modifiers reached the die, negative before.</summary>
    public float SinceJoined => _time - _joins;
    /// <summary>The middle of the resting die.</summary>
    public Vector2 Rest => new(Size.X / 2, Size.Y / 2 - Lift);

    /// <summary>Seconds of the whole beat at pace 1.</summary>
    public float Seconds => _rolling + _holding + LeaveSeconds;

    /// <summary>0 while the die is up, rising to 1 as it makes way for the result.</summary>
    public float Leaving => Mathf.Clamp((_time - _rolling - _holding) / LeaveSeconds, 0, 1);

    /// <param name="joined">Whether modifiers join the die.</param>
    public void Begin(CombatRoll roll, bool joined)
    {
        _roll = roll;
        _own = roll.EnemyRoll ? Look.Monster : Look.Hero;
        _landed = roll.DegreeIndex switch
        {
            DegreeZones.CriticalSuccess => Look.Gold,
            DegreeZones.CriticalFailure => Look.Cracked,
            DegreeZones.Failure => Look.Grey,
            _ => _own,
        };
        float part = roll.IsSave ? SaveTime : 1;
        _rolling = RollSeconds * part;
        float critical = roll.Critical ? CriticalHold : 1;
        _holding = HoldSeconds * part * critical;
        _gathers = _rolling + ReadSeconds * part * (roll.Die is 1 or 20 ? NaturalRead : 1);
        _flies = _gathers + GatherSeconds * part;
        _joins = _flies + FlySeconds * part;
        if (joined) _holding = _joins - _rolling + TotalSeconds * critical;
        else (_gathers, _flies, _joins) = (float.MaxValue / 4, float.MaxValue / 3, float.MaxValue / 2);
        _time = 0;
        Visible = true;
    }

    /// <summary>The die at <paramref name="time"/> into its beat. It is top level, so both places are canvas space.</summary>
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
        float x = Mathf.Lerp(_startX, rest.X, 1 - Mathf.Pow(1 - t, 1.6f));
        float up = t < HopShare ? Mathf.Sin(Mathf.Pi * t / HopShare) * HopHeight
            : Mathf.Sin(Mathf.Pi * (t - HopShare) / (1 - HopShare)) * BounceHeight;
        DrawDie(_own, Mathf.Min(Columns - 1, (int)(t * Columns)), 0, new Vector2(x, rest.Y - up), 1);
    }

    private void DrawLanded(Vector2 rest, float since)
    {
        bool critical = _roll!.Critical;
        if (critical && since < FrameSeconds)
            DrawRect(new Rect2(Vector2.One, Size - Vector2.One * 2), _landed == Look.Gold ? GoldFrame : CrackedFrame, false, 2);
        var look = since < FlashSeconds ? Look.Flash : _landed == Look.Grey && since < GreyDelay ? _own : _landed;
        var at = rest + Vector2.Up * LeaveRise * Leaving;
        if (_landed == Look.Cracked && since < GreyDelay) at.X += (int)(since * 40) % 2 == 0 ? PixelScale : -PixelScale;
        if (SinceJoined < 0) DrawDie(look, (_roll.Die - 1) % Columns, 1 + (_roll.Die - 1) / Columns, at, 1 - Leaving);
        else DrawTotal(SinceJoined < FlashSeconds ? Look.Flash : _landed, at);
        DrawChips(rest + Vector2.Down * 50, since, _own == Look.Monster ? MonsterDustColors : DustColors, 7, 190, 0.18f, 1);
        if (_landed == Look.Gold) DrawChips(rest, since, GoldColors, 26, 540, 0.44f, 3);
        if (_landed == Look.Cracked) DrawChips(rest, since, CrackedColors, 9, 210, 0.32f, 2);
    }

    /// <summary>The blank face with the total on it. It hops as the modifiers land.</summary>
    private void DrawTotal(Look look, Vector2 at)
    {
        float pop = Mathf.Clamp(1 - SinceJoined / PopSeconds, 0, 1);
        at += Vector2.Up * Mathf.Round(pop * 3) * PixelScale;
        DrawDie(look, Columns, 0, at, 1 - Leaving);
        string digits = _roll!.Total.ToString();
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
        DrawChips(Rest + Vector2.Down * 50, SinceJoined, _landed == Look.Gold ? GoldColors : _own == Look.Monster ? MonsterDustColors : DustColors, 9, 260, 0.2f, 2);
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
