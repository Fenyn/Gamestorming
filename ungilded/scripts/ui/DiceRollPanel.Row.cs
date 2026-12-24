using Godot;
using System.Linq;

namespace Ungilded.UI;

/// <summary>The settled row: the two faces, and between them the result, the weapon or save under it, and the damage.
/// The sum stays in the log. It never prints the AC or DC.</summary>
public partial class DiceRollPanel
{
    /// <summary>The widest the panel grows for a long result, damage type or weapon name. A longer name is cut with "...".</summary>
    [Export] public float MaxWidth { get; set; } = 720;
    /// <summary>The free width on screen; the band layout sets it.</summary>
    public float Room { get; set; } = float.MaxValue;

    /// <summary>The width the shown texts need.</summary>
    public float ContentWidth => _row.GetCombinedMinimumSize().X + GetThemeStylebox("panel").GetMinimumSize().X;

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
        FitLabel();
    }

    /// <summary>Give the label its full width, or what is left of the panel's widest size.</summary>
    private void FitLabel()
    {
        _label.CustomMinimumSize = Vector2.Zero;
        float full = Mathf.Ceil(_label.GetThemeFont("font").GetStringSize(_label.Text, HorizontalAlignment.Left, -1,
            _label.GetThemeFontSize("font_size")).X) + 1;
        float room = Mathf.Min(MaxWidth, Room) - ContentWidth + _label.GetParentControl().GetCombinedMinimumSize().X;
        _label.CustomMinimumSize = new Vector2(Mathf.Max(0, Mathf.Min(full, room)), 0);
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
