using System.Linq;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>What the board card shows: with an action aimed, its chance, outcome and warnings; with none, the creature's
/// level and known facts. Also the card's edge in its side's colour. The unit's own rows are <see cref="UnitInspectPanel"/>'s.</summary>
public partial class BoardCardRows : Node
{
    [Export] public PanelContainer Card { get; set; } = null!;
    [Export] public Label NameLabel { get; set; } = null!;
    [Export] public Control LevelSlot { get; set; } = null!;
    [Export] public Label Chance { get; set; } = null!;
    [Export] public Control Figures { get; set; } = null!;
    [Export] public Label Outcome { get; set; } = null!;
    [Export] public Label Crit { get; set; } = null!;
    [Export] public Control HpBar { get; set; } = null!;
    [Export] public Label Warnings { get; set; } = null!;
    [Export] public Control Known { get; set; } = null!;
    [Export] public JournalFactsGrid WideFacts { get; set; } = null!;
    [Export] public StyleBoxFlat Panel { get; set; } = null!;

    [Export] public float AimWidth { get; set; } = 348f;
    [Export] public float HoverWidth { get; set; } = 320f;

    /// <summary>How much wider the card may grow to keep a long fact on one line. A longer one wraps at the usual width.</summary>
    [Export] public float MostGrowth { get; set; } = 40f;
    [Export] public float AimBarHeight { get; set; } = 16f;
    [Export] public float HoverBarHeight { get; set; } = 12f;

    /// <summary>A longer name than this ends in dots.</summary>
    [Export] public float MostName { get; set; } = 300f;

    private StyleBoxFlat _edge = null!;

    public override void _Ready()
    {
        _edge = (StyleBoxFlat)Panel.Duplicate();
        Card.AddThemeStyleboxOverride("panel", _edge);
        Render(null, false);
    }

    public void SetSide(Color color) => _edge.BorderColor = color;

    /// <param name="allFacts">Every fact shows, unknown ones and those of an aimed creature too, for a tip that points at one.</param>
    public void Render(Forecast? forecast, bool allFacts)
    {
        bool aimed = forecast != null;
        _width = aimed ? AimWidth : HoverWidth;
        HpBar.CustomMinimumSize = new Vector2(0, aimed ? AimBarHeight : HoverBarHeight);
        NameLabel.CustomMinimumSize = new Vector2(Mathf.Min(MostName, NameLabel.GetThemeFont("font")
            .GetStringSize(NameLabel.Text, HorizontalAlignment.Left, -1, NameLabel.GetThemeFontSize("font_size")).X + 1), 0);
        LevelSlot.Visible = !aimed;
        Known.Visible = !aimed || allFacts;
        WideFacts.KnownOnly = !allFacts;
        WideFacts.Refresh();
        WideFacts.Visible = WideFacts.AnyShown;
        FitWidth();

        Chance.Text = aimed ? ForecastSummary.Chance(forecast!) ?? "" : "";
        Chance.Visible = Chance.Text.Length > 0;
        Outcome.Text = aimed ? ForecastSummary.OutcomeLine(forecast!) : "";
        Crit.Text = aimed && ForecastSummary.Crit(forecast!) is { } crit ? string.Format(CritFormat, crit) : "";
        Figures.Visible = Outcome.Text.Length > 0 || Crit.Text.Length > 0;
        Warnings.Text = aimed ? string.Join("   ", forecast!.Warnings.Select(w => w.Text)) : "";
        Warnings.Visible = Warnings.Text.Length > 0;
    }

    private float _width;

    /// <summary>Widen the card for a fact that is a little too long, also one learned while the card stands.</summary>
    public void FitWidth()
    {
        float wish = Known.Visible && WideFacts.Visible ? WideFacts.LineWidth + _edge.GetMinimumSize().X : 0;
        Card.CustomMinimumSize = new Vector2(wish > _width && wish <= _width + MostGrowth ? wish : _width, 0);
    }

    [Export] public string CritFormat { get; set; } = "Crit {0}";
}
