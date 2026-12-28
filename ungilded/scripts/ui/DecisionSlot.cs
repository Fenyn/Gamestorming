using System;
using Ungilded.Combat;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The one decision slot above the action bar: the forecast card for the aimed action and target, and under it
/// the hint line (targeting keys, Delay pick, the hovered move's cost as pips, or why the actor cannot Stride)
/// with the multi-target Cast and staged-order Confirm buttons. Passive: renders what the action bar forwards
/// and raises intents.
/// </summary>
public partial class DecisionSlot : VBoxContainer
{
    public event Action? ConfirmTargetsPressed;
    public event Action? ConfirmOrderPressed;

    private const string DelayPickHint = "Act after";

    private ForecastCard _forecast = null!;
    private Control _hintRow = null!;
    private Label _hint = null!;
    private PipRow _moveCost = null!;
    private Button _confirmTargets = null!;
    private Button _confirmOrder = null!;

    private bool _interactable = true;
    private bool _targeting;
    private bool _pickingDelaySlot;
    private MoveHoverView? _moveHover;
    private string? _moveRestriction;
    private int _selectedTargets;
    private int _targetLimit;
    private string _selectionNoun = "Targets";
    private bool _selectionMustFill;

    /// <summary>The visible card panel, the tutorial's focus rectangle.</summary>
    public Control Card => _forecast.CardPanel;

    /// <summary>The forecast card itself, with its rows, hover and details panels.</summary>
    public ForecastCard Forecast => _forecast;

    /// <summary>The hint line with its buttons.</summary>
    public Control HintRow => _hintRow;

    public string HintText => _hint.Text;
    public Button ConfirmTargetsButton => _confirmTargets;
    public Button ConfirmOrderButton => _confirmOrder;
    public bool CanConfirmTargets => _confirmTargets.Visible && !_confirmTargets.Disabled;

    public override void _Ready()
    {
        _forecast = GetNode<ForecastCard>("%ForecastCard");
        _hintRow = GetNode<Control>("%HintRow");
        _hint = GetNode<Label>("%TargetingHint");
        _moveCost = GetNode<PipRow>("%MoveCostPips");
        _confirmTargets = GetNode<Button>("%ConfirmTargets");
        _confirmOrder = GetNode<Button>("%ConfirmOrder");
        _confirmTargets.Pressed += () => ConfirmTargetsPressed?.Invoke();
        _confirmOrder.Pressed += () => ConfirmOrderPressed?.Invoke();
        RefreshHint();
    }

    public void ShowPreview(Forecast? forecast)
    {
        _forecast.Visible = forecast != null;
        if (forecast != null) _forecast.Render(forecast);
    }

    public void SetInteractable(bool interactable)
    {
        _interactable = interactable;
        RefreshHint();
    }

    public void SetTargeting(bool targeting, bool pickingDelaySlot)
    {
        _targeting = targeting;
        _pickingDelaySlot = pickingDelaySlot;
        RefreshHint();
    }

    public void SetMoveHover(MoveHoverView? hover)
    {
        _moveHover = hover;
        RefreshHint();
    }

    /// <summary>Why the actor cannot Stride ("Prone: Crawl 5 ft or Stand"). Shown while no band
    /// tile is hovered; null clears it.</summary>
    public void SetMoveRestriction(string? restriction)
    {
        _moveRestriction = restriction;
        RefreshHint();
    }

    public void SetSpellTargetSelection(int count, int limit)
    {
        _selectedTargets = count;
        _targetLimit = limit;
        _selectionNoun = "Targets";
        _selectionMustFill = false;
        RefreshHint();
    }

    /// <summary>Squares chosen for a contiguous-squares spell. Cast stays disabled until all are chosen.</summary>
    public void SetSquareSelection(int count, int needed)
    {
        _selectedTargets = count;
        _targetLimit = needed;
        _selectionNoun = "Squares";
        _selectionMustFill = true;
        RefreshHint();
    }

    public void SetStaged(bool staged)
    {
        _confirmOrder.Visible = staged;
        RefreshHint();
    }

    private void RefreshHint()
    {
        _confirmTargets.Visible = _interactable && _targetLimit > 1;
        _confirmTargets.Disabled = !_interactable || _selectedTargets == 0 || _selectionMustFill && _selectedTargets < _targetLimit;
        _moveCost.Visible = false;
        if (!_interactable) _hint.Text = "";
        else if (_targeting)
            _hint.Text = _targetLimit > 1 ? $"{_selectionNoun} {_selectedTargets} / {_targetLimit}"
                : _pickingDelaySlot ? DelayPickHint : "";
        else if (_moveHover == null) _hint.Text = _moveRestriction ?? "";
        else
        {
            _hint.Text = _moveHover.Label;
            _moveCost.SetCost(_moveHover.Actions, enabled: true);
            _moveCost.Visible = true;
        }
        _hint.Visible = _hint.Text.Length > 0;
        _hintRow.Visible = _hint.Visible || _confirmTargets.Visible || _confirmOrder.Visible;
    }
}
