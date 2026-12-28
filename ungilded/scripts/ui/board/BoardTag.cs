using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>One creature of several a cast affects: letter or name, chance, and its HP with the loss on it.</summary>
public partial class BoardTag : Panel
{
    [Export] public Label NameLabel { get; set; } = null!;
    [Export] public Label Chance { get; set; } = null!;
    [Export] public Label Result { get; set; } = null!;
    [Export] public ProgressBar Hp { get; set; } = null!;
    [Export] public HpGhost Ghost { get; set; } = null!;
    [Export] public StyleBoxFlat Box { get; set; } = null!;

    private StyleBoxFlat _edge = null!;

    /// <summary>The colour of the tag's edge and of its line.</summary>
    public Color Side { get; private set; }

    public override void _Ready()
    {
        _edge = (StyleBoxFlat)Box.Duplicate();
        AddThemeStyleboxOverride("panel", _edge);
    }

    /// <param name="name">An enemy's letter, or a hero's name.</param>
    public void Render(Forecast forecast, string name, bool ally)
    {
        bool immune = ForecastSummary.Immune(forecast);
        var team = ally ? UiColors.Ally : UiColors.Enemy;
        Side = immune ? UiColors.TextDim : team;
        _edge.BorderColor = Side;
        NameLabel.Text = name;
        NameLabel.AddThemeColorOverride("font_color", Side);
        string? chance = immune ? null : ForecastSummary.Chance(forecast);
        Chance.Visible = chance != null;
        Chance.Text = chance ?? "";
        Result.Visible = chance == null;
        Result.Text = immune ? ForecastBuilder.ImmuneLabel : ForecastSummary.Outcome(forecast);
        Result.AddThemeColorOverride("font_color", ForecastSummary.Heals(forecast) ? UiColors.HpHigh : UiColors.TextDim);
        Size = new Vector2(Mathf.Clamp(Mathf.Ceil(Width(NameLabel) + Width(Chance.Visible ? Chance : Result) + Padding), LeastWidth, MostWidth), Size.Y);
    }

    [Export] public float LeastWidth { get; set; } = 110f;
    [Export] public float MostWidth { get; set; } = 160f;

    /// <summary>The tag's width beside its two labels.</summary>
    [Export] public float Padding { get; set; } = 28f;

    private static float Width(Label label)
        => label.GetThemeFont("font").GetStringSize(label.Text, HorizontalAlignment.Left, -1, label.GetThemeFontSize("font_size")).X;

    /// <summary>The cast is confirmed: the odds go, the name and the HP stay.</summary>
    public void EndAim()
    {
        Chance.Visible = false;
        Result.Visible = Result.Text == ForecastBuilder.ImmuneLabel;
    }

    /// <param name="change">The HP change to preview, or null for a plain bar.</param>
    public void ShowHp(int hp, int maxHp, HpChange? change)
    {
        Hp.MaxValue = Mathf.Max(1, maxHp);
        Hp.Value = hp;
        if (change == null) Ghost.Clear();
        else Ghost.ShowChange(change.Hp, change.MaxHp, change.Min, change.Max, change.Healing);
    }
}
