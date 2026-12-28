using Godot;

namespace Ungilded.UI;

/// <summary>The modifiers beside the d20: a box with the ordinary bonus, and up to two icons with their numbers by each
/// face. Once the die has landed the roller's numbers gather in the box and it flies into the die. The other side's
/// flash as it lands. Display only: <see cref="DiceRollPanel"/> drives it on <see cref="RollDie"/>'s clock.</summary>
public partial class RollModifiers : Control
{
    [Export] public RollIcons Icons { get; set; } = null!;
    /// <summary>From the middle of the panel to the near edge of the box.</summary>
    [Export] public float ChipGap { get; set; } = 60;
    [Export] public float ChipTop { get; set; } = 52;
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

    private RollAddends _sum = RollAddends.None;
    private RollDie _die = null!;
    private bool _rollerLeft;

    public RollAddends Of(CombatRoll roll) => RollAddends.Of(roll, Icons.Has);

    public void Begin(RollAddends sum, RollDie die, bool rollerLeft)
    {
        (_sum, _die, _rollerLeft) = (sum, die, rollerLeft);
        Visible = true;
    }

    /// <summary>Draw the moment the die is at. Top level, over the die.</summary>
    public void Follow()
    {
        GlobalPosition = _die.GlobalPosition;
        Size = _die.Size;
        QueueRedraw();
    }

    public void Clear() => Visible = false;

    public override void _Draw()
    {
        // The result fades in under the icons, so they go in the first half of its fade.
        float alpha = Mathf.Min(Mathf.Clamp(_die.Elapsed / AppearSeconds, 0, 1), Mathf.Clamp(1 - _die.Leaving * 2, 0, 1));
        if (alpha <= 0) return;
        float gather = Mathf.SmoothStep(0, 1, _die.Gather);
        bool gathered = _die.Gather >= 1;
        string text = RollChip.Signed(gathered ? _sum.Sum : _sum.Base);
        float side = _rollerLeft ? -1 : 1;
        var chip = new Vector2(Size.X / 2 + side * (ChipGap + RollChip.Width(this, text) / 2), ChipTop);

        for (int i = 0; i < _sum.Own.Count; i++)
        {
            var at = DrawIcon(_sum.Own[i], i, _rollerLeft, alpha);
            if (!gathered) RollChip.Number(this, RollChip.Signed(_sum.Own[i].Value), at.Lerp(chip, gather), Tone(_sum.Own[i]) with { A = alpha });
        }
        bool flash = _die.SinceJoined is >= 0 and var since && since < FlashSeconds;
        for (int i = 0; i < _sum.Other.Count; i++)
        {
            var at = DrawIcon(_sum.Other[i], i, !_rollerLeft, alpha) + (flash ? Vector2.Up * FlashRise : Vector2.Zero);
            RollChip.Number(this, RollChip.Signed(_sum.Other[i].Value), at, (flash ? UiColors.Text : Tone(_sum.Other[i])) with { A = alpha });
        }
        if (_die.SinceJoined >= 0 || !_sum.Joins || !gathered && _sum.Base == 0) return;
        float fly = _die.Fly * _die.Fly;
        RollChip.Boxed(this, text, chip.Lerp(_die.Rest, fly) + Vector2.Up * FlightRise * Mathf.Sin(Mathf.Pi * fly), alpha);
    }

    /// <summary>Returns the place of the number under the icon.</summary>
    private Vector2 DrawIcon(RollAddend addend, int index, bool left, float alpha)
    {
        float side = Icons.Side(this, addend.Icon, IconScale), x = IconInset + index * IconStep;
        if (!left) x = Size.X - x - side;
        Icons.Draw(this, addend.Icon, new Rect2(x, IconTop, side, side), alpha);
        return new Vector2(x + side / 2, NumberTop);
    }

    private static Color Tone(RollAddend addend) => addend.Value > 0 ? UiColors.HpHigh : UiColors.HpLow;
}
