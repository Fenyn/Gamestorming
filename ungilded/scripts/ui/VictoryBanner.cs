using Godot;

namespace Ungilded.UI;

/// <summary>
/// End-of-encounter overlay: a dimmed full-screen modal with the result title, combat summary,
/// party changes and notes. Passive: the host hands it a
/// <see cref="CombatResultsView"/>. Pushes <see cref="HudRoot"/>'s modal state on show.
/// </summary>
public partial class VictoryBanner : Control
{
    [Export] public PackedScene? FigureScene { get; set; }
    [Export] public PackedScene? SummaryFigureScene { get; set; }
    [Export] public PackedScene? RowScene { get; set; }
    [Export] public double RevealSeconds { get; set; } = 0.3;
    [Export] public float MaximumFrameWidth { get; set; } = 760;
    [Export] public float ScreenMargin { get; set; } = 32;
    [Export] public float TwoColumnWidth { get; set; } = 560;

    private Label _resultLabel = null!;
    private Button _restartButton = null!;
    private Button _continueButton = null!;
    private GridContainer _figures = null!;
    private VBoxContainer _levelChanges = null!;
    private HFlowContainer _summary = null!;
    private VBoxContainer _members = null!;
    private Label _notes = null!;
    private ProgressBar _progress = null!;
    private Tween? _reveal;
    public event System.Action? Continued;

    private HudRoot? _hud;
    private bool _modalHeld;

    public override void _Ready()
    {
        _resultLabel = GetNode<Label>("%ResultLabel");
        _restartButton = GetNode<Button>("%RestartButton");
        _continueButton = GetNode<Button>("%ContinueButton");
        _figures = GetNode<GridContainer>("%Figures");
        _levelChanges = GetNode<VBoxContainer>("%LevelChanges");
        _summary = GetNode<HFlowContainer>("%Summary");
        _members = GetNode<VBoxContainer>("%Members");
        _notes = GetNode<Label>("%Notes");
        _progress = GetNode<ProgressBar>("%XpProgress");
        _continueButton.Pressed += Continue;
        _hud = GetParentOrNull<HudRoot>();
        _restartButton.Pressed += () => GetTree().ReloadCurrentScene();
        // Only a host that owns its own fresh-preset fallback opts in through SetRestartVisible.
        _restartButton.Visible = false;
        Visible = false;
        Resized += FitFrame;
        FitFrame();
    }

    public override void _Input(InputEvent @event)
    {
        if (!IsVisibleInTree() || !_continueButton.Visible || _continueButton.Disabled) return;
        Vector2 position;
        if (@event is InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true } mouse)
            position = mouse.Position;
        else if (@event is InputEventScreenTouch { Pressed: true } touch)
            position = touch.Position;
        else return;
        if (_restartButton.IsVisibleInTree() && _restartButton.GetGlobalRect().HasPoint(position)) return;
        GetViewport().SetInputAsHandled();
        Continue();
    }

    private void Continue()
    {
        if (!IsVisibleInTree() || !_continueButton.Visible || _continueButton.Disabled) return;
        _continueButton.Disabled = true;
        HideResult();
        Continued?.Invoke();
    }

    private void FitFrame()
    {
        var frame = GetNode<Control>("%Frame");
        float width = Mathf.Min(MaximumFrameWidth, Mathf.Max(0, Size.X - ScreenMargin * 2));
        frame.CustomMinimumSize = new Vector2(width, 0);
        _figures.Columns = width >= TwoColumnWidth ? 2 : 1;
    }

    public override void _ExitTree()
    {
        if (!_modalHeld) return;
        _modalHeld = false;
        _hud?.PopModal();
    }

    /// <summary>Show/hide the Restart button. Opt-in — see the field's remarks above.</summary>
    public void SetRestartVisible(bool visible) => _restartButton.Visible = visible;

    /// <summary>Hide the banner and release the HUD modal it holds.</summary>
    public void HideResult()
    {
        _reveal?.Kill();
        Visible = false;
        if (!_modalHeld) return;
        _modalHeld = false;
        _hud?.PopModal();
    }

    /// <summary>Display the headline, combat summary and Continue button.</summary>
    public void ShowResult(string text, Color color, CombatResultsView? view = null)
    {
        _reveal?.Kill();
        GetNode<Control>("%Frame").Modulate = Colors.White;
        _continueButton.Visible = true;
        _continueButton.Disabled = false;
        FitFrame();
        RenderRows(view ?? new CombatResultsView());
        _resultLabel.Text = text.TrimEnd('!');
        _resultLabel.AddThemeColorOverride("font_color", color);
        Visible = true;
        _continueButton.GrabFocus();
        if (!_modalHeld)
        {
            _modalHeld = true;
            _hud?.PushModal();
        }
    }

    public void ShowRewards(CombatResultsView view)
    {
        RenderRows(view with { Summary = view.Summary.Count > 0 ? view.Summary : _view.Summary });
        _continueButton.Visible = true;
        _continueButton.Disabled = false;
        _continueButton.GrabFocus();
        _reveal?.Kill();
        var frame = GetNode<Control>("%Frame");
        frame.Modulate = new Color(Colors.White, 0f);
        _reveal = CreateTween();
        _reveal.TweenProperty(frame, "modulate:a", 1.0, RevealSeconds);
    }
}
