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

    public RollFaceView From => _from;
    public RollFaceView To => _to;

    /// <summary>The row's texts as drawn: result, label and damage.</summary>
    public string RowText => string.Join(" | ", new[]
    {
        _outcome.Text, _label.Text,
        _damage.Visible ? $"{_damageAmount.Text} {_damageTypes.Text}" : "",
    }.Where(text => text.Length > 0));

    /// <summary>Every row text is in place from the start of a beat; the beat only reveals it.</summary>
    private void FillRow(CombatRoll roll, RollDamage? damage)
    {
        FillDamage(damage);
        _from.Render(roll.Card.From);
        _to.Render(roll.Card.To);
        _outcome.Text = roll.OutcomeWord;
        RollTone.Paint(_outcome, RollTone.ForRow(roll));
        _label.Text = roll.Card.Label;
        _label.Visible = _label.Text.Length > 0;
        FitText(_label);
    }

    /// <summary>Print the text at its normal size, else smaller, else smaller on two lines. One line keeps the
    /// same baseline at both sizes.</summary>
    private void FitText(Label label)
    {
        var font = label.GetThemeFont("font");
        bool Fits(int size) => font.GetStringSize(label.Text, HorizontalAlignment.Left, -1, size).X <= label.CustomMinimumSize.X;
        int size = Fits(TextFontSize) ? TextFontSize : SmallTextFontSize;
        bool oneLine = Fits(size);
        label.AddThemeFontSizeOverride("font_size", size);
        label.AutowrapMode = oneLine ? TextServer.AutowrapMode.Off : TextServer.AutowrapMode.WordSmart;
        label.OffsetTop = oneLine ? TextTop + TextFontSize - size : TextTop;
    }

    private void ShowSettledRow()
    {
        SetResultAlpha(1);
        _outcome.Scale = Vector2.One;
    }

    private void SetResultAlpha(float alpha)
    {
        foreach (var node in new CanvasItem[] { _label, _outcome, _damage })
            node.Modulate = node.Modulate with { A = alpha };
    }
}
