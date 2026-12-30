using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>The damage dice of the roll panel. They drop into the damage's place, land on their numbers, take in the
/// flat bonus from the box over them and make way for the total. Ivory for the party and red for monsters. Display only: <see cref="DiceRollPanel"/> drives it.</summary>
public partial class DamageDice : Control
{
    /// <summary>The dice of the sheet, top to bottom, under each palette (tools/art/draw_damage_dice.py).</summary>
    private static readonly int[] SheetOrder = { 4, 6, 8, 10, 12 };

    private const int TumbleFrames = 6;

    [Export] public Texture2D Sheet { get; set; } = null!;
    [Export] public int Cell { get; set; } = 24;
    /// <summary>The most dice drawn; the total stands for the rest.</summary>
    [Export] public int Most { get; set; } = 6;
    /// <summary>Up to this many dice are drawn at the d20's pixel size, more of them smaller.</summary>
    [Export] public int LargeCount { get; set; } = 2;
    [Export] public int LargeScale { get; set; } = 3;
    [Export] public int SmallScale { get; set; } = 2;
    [Export] public float DropHeight { get; set; } = 84;
    [Export] public float DropSide { get; set; } = 40;
    [Export] public float BounceHeight { get; set; } = 14;
    /// <summary>The part of a die's roll the drop takes; the bounce takes the rest.</summary>
    [Export] public float DropShare { get; set; } = 0.6f;
    [Export] public float RollSeconds { get; set; } = 0.26f;
    /// <summary>Between two dice's starts, and the most between the first and the last.</summary>
    [Export] public float StepSeconds { get; set; } = 0.14f;
    [Export] public float MostSpreadSeconds { get; set; } = 0.42f;
    [Export] public float HoldSeconds { get; set; } = 0.20f;
    /// <summary>The bonus drops into the dice in this time.</summary>
    [Export] public float AddSeconds { get; set; } = 0.17f;
    /// <summary>The middle of the bonus box over the dice's place, on the panel's top edge.</summary>
    [Export] public float BonusLift { get; set; } = 22;
    /// <summary>One row of dice moves down this much to leave the box its place. Over two rows the box moves up instead.</summary>
    [Export] public float BonusDrop { get; set; }
    [Export] public float TwoRowLift { get; set; }
    [Export] public float LeaveSeconds { get; set; } = 0.06f;
    /// <summary>The dark edge of the bonus box on the open board; clear in a panel.</summary>
    [Export] public Color Edge { get; set; } = Colors.Transparent;

    private readonly List<DamageDie> _dice = new();
    private bool _enemy;
    private string _bonus = "";
    private float _time;

    /// <summary>Seconds of the whole beat at pace 1.</summary>
    public float Seconds => RollSeconds + Spread + HoldSeconds + Adding + LeaveSeconds;

    private float Spread => Mathf.Min(StepSeconds * (_dice.Count - 1), MostSpreadSeconds);

    private float Adding => _bonus.Length > 0 ? AddSeconds : 0;

    /// <summary>0 while the dice are up, rising to 1 as they make way for the total.</summary>
    public float Leaving => Mathf.Clamp((_time - Seconds + LeaveSeconds) / LeaveSeconds, 0, 1);

    /// <summary>The dice on show, once they have all landed.</summary>
    public IReadOnlyList<DamageDie> Landed => _time >= RollSeconds + Spread ? _dice : Array.Empty<DamageDie>();

    /// <summary>The width the dice and the box over them take.</summary>
    public float WidthOf(RollDamage damage)
    {
        int count = Mathf.Min(damage.Dice.Count, Most), across = count > 3 ? (count + 1) / 2 : count;
        float box = damage.Bonus.Length > 0 && count > 0 ? RollChip.Width(this, damage.Bonus) : 0;
        return Mathf.Max(across * Cell * (count <= LargeCount ? LargeScale : SmallScale), box);
    }

    public void Begin(RollDamage damage, bool enemy)
    {
        _dice.Clear();
        for (int i = 0; i < damage.Dice.Count && i < Most; i++) _dice.Add(damage.Dice[i]);
        (_bonus, _enemy) = (damage.Bonus, enemy);
        ShowAt(0);
        Visible = true;
    }

    public void ShowAt(float time)
    {
        _time = time;
        QueueRedraw();
    }

    public void Clear()
    {
        _dice.Clear();
        _time = 0;
        Visible = false;
    }

    public override void _Draw()
    {
        int rows = _dice.Count > 3 ? 2 : 1, first = (_dice.Count + rows - 1) / rows;
        int scale = _dice.Count <= LargeCount ? LargeScale : SmallScale;
        for (int i = 0; i < _dice.Count; i++)
        {
            int row = i < first ? 0 : 1, inRow = row == 0 ? first : _dice.Count - first, column = i - row * first;
            var rest = Size / 2 + new Vector2(0, _bonus.Length > 0 && rows == 1 ? BonusDrop : 0) + new Vector2(column - (inRow - 1) / 2f, row - (rows - 1) / 2f) * Cell * scale;
            float since = _time - (_dice.Count > 1 ? Spread * i / (_dice.Count - 1) : 0);
            if (since >= 0) DrawDie(_dice[i], rest, since / RollSeconds, scale);
        }
        float add = _bonus.Length > 0 ? Mathf.Clamp((_time - RollSeconds - Spread - HoldSeconds) / AddSeconds, 0, 1) : 1;
        if (add < 1) RollChip.Boxed(this, _bonus, new Vector2(Size.X / 2, Mathf.Lerp(-BonusLift - (rows > 1 ? TwoRowLift : 0), Size.Y / 2, add * add)), 1, Edge);
    }

    private void DrawDie(DamageDie die, Vector2 rest, float t, int scale)
    {
        bool landed = t >= 1;
        float up = landed ? 0 : t < DropShare ? DropHeight * (1 - Mathf.Pow(t / DropShare, 2))
            : BounceHeight * Mathf.Sin(Mathf.Pi * (t - DropShare) / (1 - DropShare));
        var center = rest + new Vector2(landed ? 0 : -DropSide * (1 - t), -up);
        int column = landed ? die.Value - 1 : (int)(t * TumbleFrames);
        int row = ((_enemy ? SheetOrder.Length : 0) + Array.IndexOf(SheetOrder, die.Sides)) * 2 + (landed ? 1 : 0);
        float size = Cell * scale;
        DrawTextureRectRegion(Sheet, new Rect2((center - Vector2.One * size / 2).Round(), size, size),
            new Rect2(column * Cell, row * Cell, Cell, Cell), new Color(1, 1, 1, 1 - Leaving));
    }
}
