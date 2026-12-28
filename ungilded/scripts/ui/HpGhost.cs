using Godot;

namespace Ungilded.UI;

/// <summary>
/// The forecast's HP change drawn over an HP bar it covers. A loss paints the HP every outcome removes (the
/// least damage) as empty bar and stripes the HP only some outcomes remove (up to the most damage), so the
/// fill that may stay still reads as HP. A gain paints the least healing as solid gain and stripes the rest.
/// It knows nothing about rules: it takes HP numbers.
/// </summary>
public partial class HpGhost : Control
{
    [Export] public int HatchStride { get; set; } = 4;
    [Export] public float HatchWidth { get; set; } = 2f;

    /// <summary>Alpha of the stripes over a possible gain.</summary>
    [Export] public float GainHatchAlpha { get; set; } = 0.75f;

    /// <summary>Draw a loss as plain bands: the HP some outcomes remove dimmed, the HP all of them remove bright.</summary>
    [Export] public bool LossBands { get; set; }

    /// <summary>How much of the empty bar shows through the HP only some outcomes remove, with <see cref="LossBands"/>.</summary>
    [Export] public float UncertainDim { get; set; } = 0.45f;

    /// <summary>The HP every outcome removes, with <see cref="LossBands"/>.</summary>
    [Export] public Color LostColor { get; set; } = new(0.956863f, 0.956863f, 0.933333f);

    private int _hp, _maxHp, _min, _max;
    private bool _healing;

    public bool Shown => Visible;

    /// <summary>Show a loss (or a gain) of <paramref name="min"/> to <paramref name="max"/> from <paramref name="hp"/>.</summary>
    public void ShowChange(int hp, int maxHp, int min, int max, bool healing)
    {
        (_hp, _maxHp, _min, _max, _healing) = (hp, maxHp, min, max, healing);
        Visible = maxHp > 0 && max > 0;
        QueueRedraw();
    }

    public void Clear() => Visible = false;

    public override void _Draw()
    {
        if (_maxHp <= 0) return;
        var bar = new Rect2(Vector2.Zero, Size);
        float X(int hp) => bar.Size.X * Mathf.Clamp(hp, 0, _maxHp) / _maxHp;
        if (_healing)
        {
            float now = X(_hp), certain = X(_hp + _min), possible = X(_hp + _max);
            if (certain > now) DrawRect(new Rect2(now, 0, certain - now, bar.Size.Y), UiColors.HpHigh);
            var line = UiColors.HpHigh;
            line.A = GainHatchAlpha;
            if (possible > certain) Hatch(new Rect2(certain, 0, possible - certain, bar.Size.Y), line);
            return;
        }
        float nowLoss = X(_hp), certainLoss = X(_hp - _min), possibleLoss = X(_hp - _max);
        if (LossBands)
        {
            if (certainLoss > possibleLoss) DrawRect(new Rect2(possibleLoss, 0, certainLoss - possibleLoss, bar.Size.Y), UiColors.Inset with { A = UncertainDim });
            if (nowLoss > certainLoss) DrawRect(new Rect2(certainLoss, 0, nowLoss - certainLoss, bar.Size.Y), LostColor);
            return;
        }
        if (nowLoss > certainLoss) DrawRect(new Rect2(certainLoss, 0, nowLoss - certainLoss, bar.Size.Y), UiColors.Inset);
        if (certainLoss > possibleLoss) Hatch(new Rect2(possibleLoss, 0, certainLoss - possibleLoss, bar.Size.Y), UiColors.Inset);
    }

    private void Hatch(Rect2 rect, Color line)
    {
        float h = rect.Size.Y;
        for (float x = rect.Position.X - h; x < rect.End.X; x += HatchStride)
        {
            float t0 = Mathf.Max(0, (rect.Position.X - x) / h), t1 = Mathf.Min(1, (rect.End.X - x) / h);
            if (t1 <= t0) continue;
            DrawLine(new Vector2(x + t0 * h, rect.End.Y - t0 * h), new Vector2(x + t1 * h, rect.End.Y - t1 * h), line, HatchWidth);
        }
    }
}
