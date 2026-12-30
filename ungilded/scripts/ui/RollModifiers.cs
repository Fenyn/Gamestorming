using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The modifiers beside the d20: a box with the ordinary bonus, and up to two icons with their numbers for each
/// side. Once the die has landed the roller's numbers fly into it one at a time, the box first. The other side's flash
/// as the last one lands. Display only: <see cref="DiceRollPanel"/> drives it on <see cref="RollDie"/>'s clock.</summary>
public partial class RollModifiers : Control
{
    [Export] public RollIcons Icons { get; set; } = null!;
    /// <summary>True stacks both sides close to the die. False puts the icons beside the faces.</summary>
    [Export] public bool Stacked { get; set; }
    /// <summary>From the middle of the panel to the near edge of the box, and of the icons when stacked.</summary>
    [Export] public float ChipGap { get; set; } = 60;
    [Export] public float ChipTop { get; set; } = 52;
    /// <summary>Stacked: between the middles of two rows, and between an icon and its number.</summary>
    [Export] public float StackStep { get; set; } = 44;
    [Export] public float ThreeStep { get; set; } = 36;
    [Export] public float NumberGap { get; set; } = 6;
    /// <summary>From the panel's edge to the first icon, past the face.</summary>
    [Export] public float IconInset { get; set; } = 94;
    [Export] public float IconStep { get; set; } = 50;
    [Export] public float IconTop { get; set; } = 12;
    [Export] public int IconScale { get; set; } = 2;
    [Export] public float NumberTop { get; set; } = 72;
    [Export] public float AppearSeconds { get; set; } = 0.06f;
    [Export] public float FlightRise { get; set; } = 16;
    [Export] public float FlashSeconds { get; set; } = 0.12f;
    [Export] public float FlashRise { get; set; } = 4;
    /// <summary>The dark edge of the numbers on the open board; clear in a panel.</summary>
    [Export] public Color Edge { get; set; } = Colors.Transparent;

    private RollAddends _sum = RollAddends.None;
    private RollDie _die = null!;
    private bool _rollerLeft;

    public RollAddends Of(CombatRoll roll) => RollAddends.Of(roll, Icons.Has);

    /// <summary>The numbers that join the die, in the order they fly.</summary>
    public static IReadOnlyList<int> Joins(RollAddends sum)
        => (sum.Base != 0 ? new[] { sum.Base } : System.Array.Empty<int>()).Concat(sum.Own.Select(own => own.Value)).ToArray();

    public void Begin(RollAddends sum, RollDie die, bool rollerLeft)
    {
        (_sum, _die, _rollerLeft) = (sum, die, rollerLeft);
        Visible = true;
    }

    /// <summary>Draw the moment the die is at, over the die.</summary>
    public void Follow()
    {
        GlobalPosition = _die.GlobalPosition;
        Size = _die.Size;
        QueueRedraw();
    }

    public void Clear() => Visible = false;

    /// <summary>How far the stacked modifiers of one side reach from the middle of the panel; 0 with none.</summary>
    public float Reach(RollAddends sum, bool own)
    {
        float widest = own && sum.Base != 0 ? RollChip.Width(this, RollChip.Signed(sum.Base)) : 0;
        foreach (var addend in own ? sum.Own : sum.Other) widest = Mathf.Max(widest, RowWidth(addend));
        return widest > 0 ? ChipGap + widest : 0;
    }

    private float RowWidth(RollAddend addend)
        => Icons.Side(this, addend.Icon, IconScale) + NumberGap + RollChip.TextWidth(this, RollChip.Signed(addend.Value));

    public override void _Draw()
    {
        // The result fades in under the icons, so they go in the first half of its fade.
        float alpha = Mathf.Min(Mathf.Clamp(_die.Elapsed / AppearSeconds, 0, 1), Mathf.Clamp(1 - _die.Leaving * 2, 0, 1));
        if (alpha <= 0) return;
        int box = _sum.Base != 0 ? 1 : 0;
        if (box == 1 && _die.Flight(0) < 1)
        {
            string text = RollChip.Signed(_sum.Base);
            var chip = new Vector2(Size.X / 2 + (_rollerLeft ? -1 : 1) * (ChipGap + RollChip.Width(this, text) / 2), Stacked ? RowY(0, box + _sum.Own.Count) : ChipTop);
            RollChip.Boxed(this, text, Fly(chip, 0), alpha, Edge);
        }
        for (int i = 0; i < _sum.Own.Count; i++)
        {
            float flight = _die.Flight(box + i);
            var at = DrawIcon(_sum.Own[i], i, _rollerLeft, box, box + _sum.Own.Count, alpha * (1 - flight));
            if (flight < 1) RollChip.Number(this, RollChip.Signed(_sum.Own[i].Value), Fly(at, box + i), Tone(_sum.Own[i]) with { A = alpha }, Edge);
        }
        bool flash = _die.SinceTotal is >= 0 and var since && since < FlashSeconds;
        for (int i = 0; i < _sum.Other.Count; i++)
        {
            var at = DrawIcon(_sum.Other[i], i, !_rollerLeft, 0, _sum.Other.Count, alpha) + (flash ? Vector2.Up * FlashRise : Vector2.Zero);
            RollChip.Number(this, RollChip.Signed(_sum.Other[i].Value), at, (flash ? UiColors.Text : Tone(_sum.Other[i])) with { A = alpha }, Edge);
        }
    }

    private Vector2 Fly(Vector2 from, int index)
    {
        float fly = _die.Flight(index) * _die.Flight(index);
        return from.Lerp(_die.Rest, fly) + Vector2.Up * FlightRise * Mathf.Sin(Mathf.Pi * fly);
    }

    /// <summary>The middle of a stacked row. Three rows sit closer, so they stay in the panel.</summary>
    private float RowY(int row, int rows) => _die.Rest.Y + (row - (rows - 1) / 2f) * (rows > 2 ? ThreeStep : StackStep);

    /// <summary>Returns the place of the icon's number: beside it when stacked, else under it.</summary>
    /// <param name="above">The rows over the first icon.</param>
    private Vector2 DrawIcon(RollAddend addend, int index, bool left, int above, int rows, float alpha)
    {
        float side = Icons.Side(this, addend.Icon, IconScale);
        if (Stacked)
        {
            float y = RowY(above + index, rows), start = Size.X / 2 + (left ? -ChipGap - RowWidth(addend) : ChipGap);
            Icons.Draw(this, addend.Icon, new Rect2(new Vector2(start, y - side / 2).Round(), side, side), alpha);
            return new Vector2(start + side + NumberGap + RollChip.TextWidth(this, RollChip.Signed(addend.Value)) / 2, y);
        }
        float x = IconInset + index * IconStep;
        if (!left) x = Size.X - x - side;
        Icons.Draw(this, addend.Icon, new Rect2(x, IconTop, side, side), alpha);
        return new Vector2(x + side / 2, NumberTop);
    }

    private static Color Tone(RollAddend addend) => addend.Value > 0 ? UiColors.HpHigh : UiColors.HpLow;
}
