using Godot;
using System.Linq;

namespace Ungilded.UI;

/// <summary>The settled row: the two faces, and between them the result, the weapon or save under it, and the damage.
/// The scene fixes the width and each part's place; a weapon name or damage type too long for its place prints smaller, then on two lines.
/// The sum stays in the log. It never prints the AC or DC.</summary>
public partial class DiceRollPanel
{
    [Export] public int TextFontSize { get; set; } = 27;
    /// <summary>For a text wider than its place. The pixel font is sharp only at multiples of 9.</summary>
    [Export] public int SmallTextFontSize { get; set; } = 18;
    /// <summary>The top of the weapon and damage type lines in the row.</summary>
    [Export] public float TextTop { get; set; } = 53;

    /// <summary>The result's sizes, largest first. The smaller ones serve a long result beside a damage number.</summary>
    [Export] public int[] OutcomeFontSizes { get; set; } = { 45, 36, 27 };
    [Export] public float OutcomeTop { get; set; } = 2;
    /// <summary>The widest result beside a three-digit damage number that leaves the gap between the two sides open.</summary>
    [Export] public float OutcomeWidth { get; set; } = 250;

    /// <summary>The row's texts as drawn: result, label and damage.</summary>
    public virtual string RowText => string.Join(" | ", new[]
    {
        _outcome.Text, _label.Text,
        _damage.Visible ? $"{_damageAmount.Text} {_damageTypes.Text}" : "",
    }.Where(text => text.Length > 0));

    /// <summary>Every row text is in place from the start of a beat; the beat only reveals it.</summary>
    protected virtual void FillRow(CombatRoll roll, RollDamage? damage)
    {
        FillDamage(damage);
        _from.Render(roll.Card.From);
        _to.Render(roll.Card.To);
        _outcome.Text = roll.OutcomeWord;
        RollTone.Paint(_outcome, RollTone.ForRow(roll));
        FitOutcome();
        _label.Text = roll.Card.Label;
        _label.Visible = _label.Text.Length > 0;
        FitText(_label);
    }

    /// <summary>Print the text at its normal size, else smaller, else smaller on two lines. One line keeps the
    /// same baseline at both sizes.</summary>
    private void FitText(Label label)
    {
        float width = label.CustomMinimumSize.X;
        int size = Fits(label, TextFontSize, width) ? TextFontSize : SmallTextFontSize;
        bool oneLine = Fits(label, size, width);
        label.AddThemeFontSizeOverride("font_size", size);
        label.AutowrapMode = oneLine ? TextServer.AutowrapMode.Off : TextServer.AutowrapMode.WordSmart;
        label.OffsetTop = oneLine ? TextTop + TextFontSize - size : TextTop;
    }

    /// <summary>The result keeps clear of the damage number, on one baseline at every size.</summary>
    private void FitOutcome()
    {
        int size = _damage.Visible ? OutcomeFontSizes.FirstOrDefault(s => Fits(_outcome, s, OutcomeWidth), OutcomeFontSizes[^1]) : OutcomeFontSizes[0];
        _outcome.AddThemeFontSizeOverride("font_size", size);
        _outcome.OffsetTop = OutcomeTop + OutcomeFontSizes[0] - size;
    }

    private static bool Fits(Label label, int size, float width)
        => label.GetThemeFont("font").GetStringSize(label.Text, HorizontalAlignment.Left, -1, size).X <= width;

    /// <summary>The finished row, less a damage number whose dice are still to roll.</summary>
    protected virtual void ShowSettledRow()
    {
        SetResultAlpha(1);
        _outcome.Scale = Vector2.One;
    }

    protected virtual void SetResultAlpha(float alpha)
    {
        foreach (var node in new CanvasItem[] { _label, _outcome }) node.Modulate = node.Modulate with { A = alpha };
        SetDamageAlpha(_current is { DiceDone: false } ? 0 : alpha);
    }

    protected virtual void SetDamageAlpha(float alpha) => _damage.Modulate = _damage.Modulate with { A = alpha };
}
