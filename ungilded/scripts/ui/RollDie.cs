using System;
using Godot;

namespace Ungilded.UI;

/// <summary>The d20 on the roll panel. It hops from the roller's face to the middle, lands on its number, holds, then
/// makes way for the result. Ivory for the party and red for monsters; it turns gold on a critical success, grey on a
/// failure, dark and cracked on a critical failure. Display only: <see cref="DiceRollPanel"/> drives it.</summary>
public partial class RollDie : Control
{
    /// <summary>The palettes of the sheet, top to bottom (tools/art/draw_roll_die.py).</summary>
    private enum Look { Hero, Monster, Gold, Grey, Flash, Cracked }

    private const int Columns = 10, RowsPerLook = 3;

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

    /// <summary>The number on show: 0 until the die lands.</summary>
    public int Number => _roll != null && _time >= _rolling ? _roll.Die : 0;

    /// <summary>Seconds of the whole beat at pace 1.</summary>
    public float Seconds => _rolling + _holding + LeaveSeconds;

    /// <summary>0 while the die is up, rising to 1 as it makes way for the result.</summary>
    public float Leaving => Mathf.Clamp((_time - _rolling - _holding) / LeaveSeconds, 0, 1);

    public void Begin(CombatRoll roll)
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
        _holding = HoldSeconds * part * (roll.Critical ? CriticalHold : 1);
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
        var rest = new Vector2(Size.X / 2, Size.Y / 2 - Lift);
        if (_time < _rolling) DrawRolling(rest, _time / _rolling);
        else DrawLanded(rest, _time - _rolling);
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
        DrawDie(look, (_roll.Die - 1) % Columns, 1 + (_roll.Die - 1) / Columns, at, 1 - Leaving);
        DrawChips(rest + Vector2.Down * 50, since, _own == Look.Monster ? MonsterDustColors : DustColors, 7, 190, 0.18f, 1);
        if (_landed == Look.Gold) DrawChips(rest, since, GoldColors, 26, 540, 0.44f, 3);
        if (_landed == Look.Cracked) DrawChips(rest, since, CrackedColors, 9, 210, 0.32f, 2);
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
