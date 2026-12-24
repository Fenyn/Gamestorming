using Godot;
using System.Linq;

namespace Ungilded.UI;

/// <summary>The settled row: the two faces, and between them the result, the weapon or save under it, and the damage.
/// The sum stays in the log. It never prints the AC or DC.</summary>
public partial class DiceRollPanel
{
    [Export] public ConditionIconSet? Icons { get; set; }
    /// <summary>The condition icon beside a named modifier of the large die: the pack's 22 px art at 1x.</summary>
    [Export] public int AppliedIconSize { get; set; } = 22;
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
        foreach (var node in new CanvasItem[] { _label, _outcome, _damage })
            node.Modulate = node.Modulate with { A = 1 };
        _outcome.Scale = Vector2.One;
        SetRowAlpha(1, 1);
    }

    private void HideRow() => SetRowAlpha(0, 0);

    /// <summary>The panel chrome and the row content fade separately from the whole node, whose alpha
    /// belongs to the final fade.</summary>
    private void SetRowAlpha(float panel, float content)
    {
        SelfModulate = SelfModulate with { A = panel };
        _row.Modulate = _row.Modulate with { A = content };
    }

    /// <summary>The named modifiers in the forecast's order: the roller's ("Prone -2"), then the
    /// defence's ("AC -1"). A condition's icon names a defence entry; any other source keeps its label.
    /// The compact form, for a row with no room, lets the icon name the roller's entries too. A roll
    /// that stands for a repeated check lists every total there instead ("Medicine 12, 19, success").</summary>
    internal static string FormatApplied(CombatRoll roll, ConditionIconSet? icons, int iconSize, bool compact = false)
    {
        if (roll.Totals.Count > 1)
            return $"[color=#{UiColors.TextDim.ToHtml()}]{CombatLogFormat.Escape(roll.TriesText)}[/color]";
        string defense = roll.IsAttack ? "AC" : "DC";
        var parts = roll.Breakdown.Roll.Select(m => Entry(m, compact && m.IconKey.Length > 0 ? "" : m.Label, icons, iconSize))
            .Concat(roll.Breakdown.Defense.Select(m => Entry(m, m.IconKey.Length > 0 ? defense : $"{m.Label} {defense}", icons, iconSize)));
        return string.Join("  ", parts);
    }

    private static string Entry(Ungilded.Combat.ModifierChip modifier, string label, ConditionIconSet? icons, int iconSize)
    {
        string icon = modifier.IconKey.Length > 0 && icons?.Tile(modifier.IconKey) is { ResourcePath.Length: > 0 } texture
            ? $"[img={iconSize}x{iconSize}]{texture.ResourcePath}[/img]" : "";
        var color = modifier.Value < 0 ? UiColors.HpLow : UiColors.HpHigh;
        string name = label.Length == 0 ? ""
            : $"[color=#{UiColors.TextDim.ToHtml()}]{CombatLogFormat.Escape(label).Replace(' ', NoBreak)}[/color]{NoBreak}";
        return $"{icon}{name}[color=#{color.ToHtml()}]{modifier.Value:+0;-0}[/color]";
    }

    /// <summary>Keeps one named modifier on one line when the detail wraps.</summary>
    private const char NoBreak = ' ';

    internal static string Plain(string parsed) => parsed.Replace(NoBreak, ' ');
}
