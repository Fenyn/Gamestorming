using System.Collections.Generic;
using System.Linq;
using System.Text.RegularExpressions;
using Godot;
using Ungilded.Combat;

namespace Ungilded.UI;

/// <summary>The log in the corner: the last few actions as sentences, or the whole fight by round
/// and turn once opened.</summary>
public partial class CombatLogPanel : Control
{
    /// <summary>A roll line arrived, with the title of its action and its place in the log.</summary>
    public event System.Action<CombatRoll, string, LogSpot>? RollObserved;

    [Export] public PackedScene EntryScene { get; set; } = null!;
    [Export] public PackedScene TurnScene { get; set; } = null!;
    [Export] public PackedScene RoundScene { get; set; } = null!;

    /// <summary>Actions the closed log shows, and the height it stays within; older ones drop out first.</summary>
    [Export] public int CompactActions { get; set; } = 3;
    [Export] public float CompactMaxHeight { get; set; } = 420f;

    /// <summary>Pixels between the log's text and an open breakdown.</summary>
    [Export] public float TipGap { get; set; } = 60f;

    /// <summary>The rule between two actions, and the pixels between it and the action under it.</summary>
    [Export] public Color RuleInk { get; set; } = Colors.White;
    [Export] public float RuleHeight { get; set; } = 2f;
    [Export] public float RuleGap { get; set; } = 6f;

    private static readonly Regex MoveLine = new(@"^.+ (strides|crawls|steps) (\d+ ft|to \(\d+, \d+\))$", RegexOptions.IgnoreCase);

    /// <summary>The bridge's severity for healing.</summary>
    private const int HealingGained = 5;

    private readonly CombatLogFormat _format = new();
    private RollCardReader? _cards;

    /// <summary>Reads who a roll is between; the caller sets where its faces come from.</summary>
    public RollCardReader Cards => _cards ??= new RollCardReader(_format);
    private readonly List<string> _history = new();
    private readonly List<CombatLogEntryView> _rows = new();
    private readonly List<CombatLogHeading> _headings = new();
    private PanelContainer _shell = null!;
    private ScrollContainer _scroll = null!;
    private VBoxContainer _entries = null!;
    private Button _latest = null!;
    private CombatLogTip _tip = null!;
    private CombatLogEntryView? _action;
    private CombatLogEntryView? _tipOwner;
    private string? _turnActor;
    private int _round;
    private int _unread;
    private bool _follow = true;
    private int _settle;

    public bool Expanded { get; private set; }

    /// <summary>Every line of the fight as it was logged, with the degrees in words.</summary>
    public string HistoryText => string.Join("\n", _history);

    /// <summary>The logged actions, oldest first.</summary>
    public IReadOnlyList<CombatLogEntryView> Rows => _rows;

    /// <summary>The drawn log, from its first shown line to its last.</summary>
    public Rect2 ShownRect => _shell.Visible ? _shell.GetGlobalRect() : new Rect2(GlobalPosition, Vector2.Zero);

    public override void _Ready()
    {
        _shell = GetNode<PanelContainer>("%Shell");
        _scroll = GetNode<ScrollContainer>("%LogScroll");
        _entries = GetNode<VBoxContainer>("%Entries");
        _latest = GetNode<Button>("%Latest");
        _tip = GetNode<CombatLogTip>("%Tip");
        _latest.Pressed += JumpToLatest;
        _entries.SortChildren += _entries.QueueRedraw;
        _entries.Draw += DrawRules;
        _shell.GuiInput += input =>
        {
            if (input is not InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true }) return;
            ToggleExpanded();
            _shell.AcceptEvent();
        };
        _scroll.GetVScrollBar().ValueChanged += _ =>
        {
            HideTip();
            if (_settle > 0) return;
            _follow = AtBottom();
            RefreshFollowing();
        };
        SetExpanded(false);
    }

    /// <summary>The fighters of the encounter, each with true for the enemy side.</summary>
    public void SetActors(IEnumerable<(string Name, bool Enemy)> actors) => _format.SetActors(actors);

    /// <summary>Start a turn's block in the opened log, and a round's when <paramref name="round"/> is new.</summary>
    public void BeginTurn(string name, int round = 0, Texture2D? face = null)
    {
        if (round > _round) AddHeading(RoundScene).Render($"Round {round}");
        _round = Mathf.Max(_round, round);
        var heading = AddHeading(TurnScene);
        _history.Add($"{name}'s turn");
        _turnActor = name;
        _action = null;
        heading.Render(CombatLogFormat.ShortName(name), _format.IsEnemy(name) ? heading.GetThemeColor("enemy", "CombatLogHeading")
            : heading.GetThemeColor("ally", "CombatLogHeading"), face);
        Record();
    }

    /// <param name="breakdown">The named modifiers behind a roll line.</param>
    /// <param name="enemyRoll">True when the roller is on the enemy side. The caller knows the roller's
    /// team; without it the panel falls back to the names.</param>
    /// <param name="bonusBeforeModifiers">The roll's bonus before the named modifiers, when the engine sent the
    /// resolved roll's breakdown.</param>
    /// <param name="showRoll">False logs a roll line without handing it to the dice panel.</param>
    /// <param name="dice">The dice behind a damage line.</param>
    /// <param name="spellRoll">The roll behind a spell's result on one target.</param>
    /// <param name="under">The action a detail belongs to, when that is not the newest one.</param>
    /// <param name="against">What a save was made against, when its action does not say.</param>
    public LogSpot AppendEntry(string message, int severity, bool isDetail, RollBreakdown? breakdown = null,
        bool? enemyRoll = null, int? bonusBeforeModifiers = null, bool showRoll = true, DamageRoll? dice = null, LogSpot? under = null,
        CombatRoll? spellRoll = null, string against = "")
    {
        _history.Add(DegreeWords.InText(message));
        var roll = CombatRoll.Parse(message);
        if (roll != null && breakdown != null)
            roll = bonusBeforeModifiers is { } before ? roll.WithEngineBreakdown(before, breakdown) : roll.WithBreakdown(breakdown);
        // A save line keeps its own wording; the roll only names what is in its bonus.
        if (roll == null && breakdown != null && bonusBeforeModifiers is { } plain)
            spellRoll ??= CombatLogSentence.ReadSave(message)?.WithEngineBreakdown(plain, breakdown);
        var line = new LogDetail(message, severity, roll ?? spellRoll, dice) { Against = against };
        var row = under is { Row: var owner } && IsInstanceValid(owner) ? owner : _action;
        // The line that stood in for this one goes as it arrives.
        if (isDetail && under != null) row?.Arrive(under.Line, line);
        else if (isDetail && row != null && (dice != null || severity == HealingGained)) row.ForgetExpected();
        if (isDetail && row != null) row.Details.Add(line);
        else row = _action = AddRow(line);
        row.Render(_format, Expanded);
        var spot = new LogSpot(row, line);
        if (showRoll && Staged(message, row.Title.Message, roll, enemyRoll, breakdown) is { } staged) RollObserved?.Invoke(staged, row.Title.Message, spot);
        Record();
        return spot;
    }

    /// <summary>A roll or save line as the dice panel shows it, or null for any other line.</summary>
    public CombatRoll? Staged(string message, string title, CombatRoll? roll = null, bool? enemyRoll = null,
        RollBreakdown? breakdown = null)
    {
        // The log words a save from its line, so only the dice panel reads it as a roll.
        roll ??= CombatRoll.Parse(message);
        if ((roll ?? CombatLogSentence.ReadSave(message)) is not { } shown) return null;
        string? roller = _format.LeadingActor(shown.Prefix) ?? _format.LeadingActor(title);
        return shown with
        {
            Breakdown = breakdown ?? shown.Breakdown,
            EnemyRoll = roll != null && enemyRoll is { } known ? known : _format.IsEnemy(roller),
            Card = Cards.Read(shown, title),
        };
    }

    /// <summary>True when the newest action is about the fighter.</summary>
    public bool NewestNames(string name) => _action is { } action && action.Details.Prepend(action.Title).Any(line => line.Message.Contains(name, System.StringComparison.Ordinal));

    /// <summary>The title of the newest action.</summary>
    public string LastTitle => _action?.Title.Message ?? "";

    /// <summary>Keep a line, and the lines after it in its action, out of the log until its die has landed.</summary>
    public void SetHeld(LogSpot spot, bool held)
    {
        if (!IsInstanceValid(spot.Row) || !(held ? spot.Row.Held.Add(spot.Line) : spot.Row.Held.Remove(spot.Line))) return;
        spot.Row.Render(_format, Expanded);
        RefreshRows();
        _settle = 3;
    }

    private CombatLogEntryView AddRow(LogDetail title)
    {
        var row = EntryScene.Instantiate<CombatLogEntryView>();
        _entries.AddChild(row);
        row.Configure(title, _turnActor, MoveLine.IsMatch(title.Message));
        row.TipChanged += ShowTip;
        _rows.Add(row);
        return row;
    }

    private CombatLogHeading AddHeading(PackedScene scene)
    {
        var heading = scene.Instantiate<CombatLogHeading>();
        heading.Visible = Expanded;
        _entries.AddChild(heading);
        _headings.Add(heading);
        return heading;
    }

    private void Record()
    {
        if (!_follow) _unread++;
        RefreshRows();
        _settle = 3;
        RefreshFollowing();
    }

    private void RefreshRows()
    {
        int shown = 0;
        float height = 0, gap = _entries.GetThemeConstant("separation");
        bool full = false;
        for (int i = _rows.Count - 1; i >= 0; i--)
        {
            var row = _rows[i];
            if (row.Waiting) { row.Visible = false; continue; }
            // The board shows a move, so only the opened log lists it.
            bool recent = !full && (!row.IsMove || row.Details.Count > 0);
            if (!Expanded && recent)
            {
                height += row.DrawnHeight + (shown > 0 ? gap : 0);
                full = shown == CompactActions || (shown > 0 && height > CompactMaxHeight);
                recent = !full;
            }
            row.Visible = Expanded || recent || row.Flying.Count > 0;
            if (recent) shown++;
        }
        Node? above = null;
        foreach (var child in _entries.GetChildren())
        {
            if (child is not CanvasItem { Visible: true }) continue;
            // A heading already sets its turn apart.
            if (child is CombatLogEntryView entry) entry.Ruled = above is CombatLogEntryView;
            above = child;
        }
        _entries.QueueRedraw();
        _shell.Visible = shown > 0 || (Expanded && _headings.Count > 0);
        if (_tipOwner is { Visible: false }) HideTip();
    }

    private void DrawRules()
    {
        foreach (var row in _rows)
            if (row.Visible && row.Ruled)
                _entries.DrawRect(new Rect2(0, row.Position.Y - RuleGap - RuleHeight, _entries.Size.X, RuleHeight), RuleInk);
    }

    public override void _Process(double delta)
    {
        if (_settle <= 0) return;
        _scroll.CustomMinimumSize = new Vector2(0, Expanded ? 0 : Mathf.Min(_entries.GetCombinedMinimumSize().Y, CompactMaxHeight));
        if (_follow) _scroll.ScrollVertical = (int)_scroll.GetVScrollBar().MaxValue;
        _settle--;
        RefreshFollowing();
    }

    private bool AtBottom()
    {
        var bar = _scroll.GetVScrollBar();
        return bar.Value >= bar.MaxValue - bar.Page - 2;
    }

    private void RefreshFollowing()
    {
        if (_follow) _unread = 0;
        _latest.Visible = Expanded && !_follow;
        _latest.Text = _unread > 0 ? $"Latest ({_unread} new)" : "Latest";
    }

    public void JumpToLatest()
    {
        _follow = true;
        _settle = 3;
        RefreshFollowing();
    }

    public void ClearLog()
    {
        foreach (var child in _entries.GetChildren()) { _entries.RemoveChild(child); child.QueueFree(); }
        _rows.Clear();
        _headings.Clear();
        _history.Clear();
        _action = null;
        _turnActor = null;
        _round = 0;
        _format.SetActors(System.Array.Empty<(string, bool)>());
        SetExpanded(false);
    }

    public void SetExpanded(bool expanded)
    {
        Expanded = expanded;
        HideTip();
        _shell.SizeFlagsVertical = _scroll.SizeFlagsVertical = expanded ? SizeFlags.ExpandFill : SizeFlags.ShrinkBegin;
        _scroll.VerticalScrollMode = expanded ? ScrollContainer.ScrollMode.Auto : ScrollContainer.ScrollMode.ShowNever;
        foreach (var heading in _headings) heading.Visible = expanded;
        foreach (var row in _rows) row.Render(_format, expanded);
        RefreshRows();
        JumpToLatest();
    }

    public void ToggleExpanded()
    {
        if (HudRoot.Find(this)?.ModalActive != true) SetExpanded(!Expanded);
    }

    private void ShowTip(CombatLogEntryView row, LogTip? tip)
    {
        if (tip == null) { if (_tipOwner == row) HideTip(); return; }
        _tipOwner = row;
        _tip.Open(tip, row.ColorOf(tip.Ink), new Vector2(GlobalPosition.X - TipGap, row.GetGlobalRect().End.Y));
    }

    private void HideTip()
    {
        _tipOwner = null;
        _tip.Visible = false;
    }
}
