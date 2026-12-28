using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Knowledge;

namespace Ungilded.UI;

/// <summary>
/// The forecast card: a header and one row per roll, at fixed y with the top edge anchored, so the panel is as
/// tall as its rows and hovering foe to foe moves nothing. The root keeps the height of a two-roll card.
/// Hovering a row opens its ledger above the card; hovering the result opens the damage parts or the per-degree
/// effects. Holding <see cref="DetailsAction"/> opens every ledger in one column inside <see cref="DetailsArea"/>.
/// Neither popup moves the card.
/// </summary>
public partial class ForecastCard : Control
{
    [Export] public PackedScene? LedgerScene { get; set; }
    [Export] public ForecastPalette? Palette { get; set; }
    [Export] public StringName DetailsAction { get; set; } = "forecast_details";
    [Export] public int MaxWarnings { get; set; } = 3;

    /// <summary>Off where the target's card on the board carries the forecast: only the held details show here.</summary>
    [Export] public bool CardShown { get; set; } = true;

    /// <summary>Gap between the card's top edge and the row hover above it.</summary>
    [Export] public float PopupGap { get; set; } = 8f;

    /// <summary>Joins the action and the target in the header.</summary>
    [Export] public string HeaderJoin { get; set; } = " → ";

    /// <summary>Follows the target's name when the cast affects more creatures: "+2".</summary>
    [Export] public string OthersFormat { get; set; } = " +{0}";

    /// <summary>Joins the action and the first roll in the title of the details panel.</summary>
    [Export] public string DetailsTitleFormat { get; set; } = "{0}: {1}";

    /// <summary>What the player knows of the target, listed last in the details panel. Empty for a hero or a group.</summary>
    public IReadOnlyList<JournalFact> TargetFacts { get; set; } = System.Array.Empty<JournalFact>();

    private Label _header = null!;
    private RollRow[] _rows = null!;
    private Control _cardPanel = null!;
    private Control _hoverPanel = null!;
    private LedgerView _hoverLedger = null!;
    /// <summary>Width of each ledger in the details panel: one column, or two side by side.</summary>
    [Export] public float WideLedgerWidth { get; set; } = 544f;
    [Export] public float NarrowLedgerWidth { get; set; } = 400f;

    private Control _detailsPanel = null!;
    private GridContainer _detailsColumn = null!;
    private Forecast? _forecast;
    private bool _forcedDetails;

    public Control CardPanel => _cardPanel;
    public Control HoverPanel => _hoverPanel;
    public Control DetailsPanel => _detailsPanel;
    public Forecast? Shown => _forecast;
    public string HeaderText => _header.Text;
    public IReadOnlyList<RollRow> Rows => _rows;

    /// <summary>The ledgers the details panel shows, by title.</summary>
    public IEnumerable<string> DetailTitles => _detailLedgers.Select(l => l.TitleText);

    private readonly List<LedgerView> _detailLedgers = new();
    private LedgerView? _factsLedger;

    /// <summary>The details panel's ledger columns: 1, or 2 when one column is too tall for the free space.
    /// It goes back to 1 each time the panel opens.</summary>
    public int DetailsColumns
    {
        get => _detailsColumn.Columns;
        set
        {
            _detailsColumn.Columns = value;
            foreach (var ledger in _factsLedger != null ? _detailLedgers.Append(_factsLedger) : _detailLedgers) ledger.SetLineWidth(value > 1 ? NarrowLedgerWidth : WideLedgerWidth, wrap: value > 1);
            _detailsPanel.Size = Vector2.Zero;
        }
    }

    /// <summary>Global x range the row hover stays inside, set by the host to keep it off the combat log.</summary>
    public (float Left, float Right)? PopupBounds { get; set; }

    /// <summary>Global rectangle the details column is placed in: its left and bottom edges anchor the column.
    /// The host picks a side clear of the acting hero, the target and the timeline.</summary>
    public Rect2? DetailsArea { get; set; }

    public override void _Ready()
    {
        _header = GetNode<Label>("%Header");
        _rows = new[] { GetNode<RollRow>("%Row0"), GetNode<RollRow>("%Row1") };
        _cardPanel = GetNode<Control>("%CardPanel");
        _hoverPanel = GetNode<Control>("%HoverPanel");
        _hoverLedger = GetNode<LedgerView>("%HoverLedger");
        _detailsPanel = GetNode<Control>("%DetailsPanel");
        _detailsColumn = GetNode<GridContainer>("%DetailsColumn");
        _cardPanel.Visible = CardShown;
        if (!CardShown) CustomMinimumSize = Vector2.Zero;
        foreach (var row in _rows)
        {
            row.Hovered += OnRowHovered;
            row.ResultHovered += inside => { if (inside) ShowResultLedger(); else HideHover(); };
        }
    }

    public void Render(Forecast forecast)
    {
        _forecast = forecast;
        _header.Text = forecast.Action + HeaderJoin + forecast.Target
            + (forecast.OtherTargets > 0 ? string.Format(OthersFormat, forecast.OtherTargets) : "");
        _cardPanel.TooltipText = forecast.Hover ?? "";
        var warnings = forecast.Warnings.Take(MaxWarnings).ToList();
        int last = forecast.Rolls.Count - 1;
        for (int i = 0; i < _rows.Length; i++)
        {
            var step = i < forecast.Rolls.Count ? forecast.Rolls[i] : null;
            // A forecast with no roll puts its result on the first row.
            var result = i == last || last < 0 && i == 0 ? forecast.Result : null;
            _rows[i].Render(step, result, warnings.Where(w => w.Row == i), Palette!.Text);
        }
        HideHover();
        SetDetails(_forcedDetails || DetailsHeld());
    }

    /// <summary>Hold the details panel open regardless of the key, for captures.</summary>
    public void ForceDetails(bool open)
    {
        _forcedDetails = open;
        SetDetails(open);
    }

    public void ShowRowLedger(int index)
    {
        if (_forecast == null || index < 0 || index >= _forecast.Rolls.Count) return;
        _hoverLedger.RenderRoll(_forecast.Rolls[index]);
        _hoverPanel.Visible = true;
    }

    public void ShowResultLedger()
    {
        if (_forecast?.Result is not { } result) return;
        _hoverLedger.RenderResult(result, _forecast.Deciding?.Ledger.Side ?? RollSide.Check);
        _hoverPanel.Visible = true;
    }

    public void HideHover() => _hoverPanel.Visible = false;

    /// <summary>Every visible text item at rest, for the clutter count.</summary>
    public IEnumerable<string> RestText() => new[] { _header.Text }.Concat(_rows.SelectMany(r => r.Texts));

    public override void _Process(double delta)
    {
        if (!IsVisibleInTree()) return;
        if (!_forcedDetails)
        {
            bool held = DetailsHeld();
            if (held != _detailsPanel.Visible) SetDetails(held);
        }
        if (CardShown)
        {
            _cardPanel.Size = _cardPanel.GetCombinedMinimumSize();
            CustomMinimumSize = CustomMinimumSize with { Y = _cardPanel.Size.Y };
        }
        PlaceHover();
        PlaceDetails();
    }

    private bool DetailsHeld() => InputMap.HasAction(DetailsAction) && Input.IsActionPressed(DetailsAction);

    private void SetDetails(bool open)
    {
        _detailsPanel.Visible = open && _forecast != null;
        if (!_detailsPanel.Visible) return;
        ForecastNodes.Clear(_detailsColumn);
        _detailLedgers.Clear();
        _factsLedger = null;
        _detailsColumn.Columns = 1;
        _detailsPanel.Size = Vector2.Zero;
        foreach (var roll in _forecast!.Rolls) Ledger().RenderRoll(roll, withNote: false);
        if (_forecast.Result is { } result) Ledger().RenderResult(result, _forecast.Deciding?.Ledger.Side ?? RollSide.Check);
        if (_detailLedgers.Count > 0) _detailLedgers[0].Retitle(string.Format(DetailsTitleFormat, _forecast.Action, _detailLedgers[0].TitleText));
        if (TargetFacts.Count > 0)
        {
            _factsLedger = Ledger();
            _detailLedgers.Remove(_factsLedger);
            _factsLedger.RenderFacts(_forecast.Target, TargetFacts);
        }
        PlaceDetails();
    }

    private LedgerView Ledger()
    {
        var ledger = LedgerScene!.Instantiate<LedgerView>();
        _detailsColumn.AddChild(ledger);
        _detailLedgers.Add(ledger);
        ledger.SetLineWidth(WideLedgerWidth);
        return ledger;
    }

    /// <summary>Bottom edge <see cref="PopupGap"/> above the card, slid inside <see cref="PopupBounds"/>.</summary>
    private void PlaceHover()
    {
        if (!_hoverPanel.Visible) return;
        _hoverPanel.Size = _hoverPanel.GetCombinedMinimumSize();
        float x = 0;
        if (PopupBounds is { } bounds)
            x = Mathf.Max(Mathf.Min(x, bounds.Right - GlobalPosition.X - _hoverPanel.Size.X), bounds.Left - GlobalPosition.X);
        _hoverPanel.Position = new Vector2(Mathf.Round(x), -_hoverPanel.Size.Y - PopupGap);
    }

    /// <summary>Bottom-left anchored in <see cref="DetailsArea"/>, or above the card without one.</summary>
    private void PlaceDetails()
    {
        if (!_detailsPanel.Visible) return;
        _detailsPanel.Size = _detailsPanel.GetCombinedMinimumSize();
        _detailsPanel.GlobalPosition = DetailsArea is { } area
            ? new Vector2(area.Position.X, Mathf.Max(area.Position.Y, area.End.Y - _detailsPanel.Size.Y)).Round()
            : GlobalPosition + new Vector2(0, -_detailsPanel.Size.Y - PopupGap);
    }

    private void OnRowHovered(RollRow row, bool inside)
    {
        if (!inside) { HideHover(); return; }
        ShowRowLedger(System.Array.IndexOf(_rows, row));
    }
}
