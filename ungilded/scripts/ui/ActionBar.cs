using System;
using System.Collections.Generic;
using Ungilded.Combat;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// The command menu for the active ally, a slate panel beside the hero card: the turn's actions, class
/// resource pips when the hero has any, then any pinned rows (Stand, Escape), Move,
/// Strike, the Spells, Abilities, Skills and Items sub-menus, Delay and End Turn. Every entry
/// can carry a player hotkey (<see cref="HotkeyBinds"/>). The <see cref="DecisionSlot"/> (forecast)
/// sits apart at the bottom centre, between the unit cards.
/// Renders from <see cref="ActionBarState"/> and raises intent events only. Hotkeys gate on
/// <see cref="HudRoot.ModalActive"/> so the reaction prompt blocks them.
/// </summary>
public partial class ActionBar : Control
{
    [Export] public SpellIconCatalog? SpellIcons { get; set; }
    [Export] public PackedScene? ResourcePipScene { get; set; }
    [Export] public StringName ResourcePipFilled { get; set; } = "";
    [Export] public StringName ResourcePipSpent { get; set; } = "";

    /// <summary>The button hints along the bottom edge. They hide while a sub-menu covers them.</summary>
    [Export] public CommandPromptView? KeyHints { get; set; }

    /// <summary>Height of every menu and sub-menu row. 28 centres the 18 px font with 5 px each side.</summary>
    [Export] public float RowHeight { get; set; } = 28f;

    public event Action? ConfirmTargetsPressed;
    public event Action? ConfirmOrderPressed;
    public event Action? MovePressed;
    public event Action? StrikePressed;
    public event Action? RaiseShieldPressed;
    public event Action? DelayPressed;
    public event Action? EndTurnPressed;
    /// <summary>Raised with (spellId, variantIndex) when a spell chip is pressed.</summary>
    public event Action<string, int>? SpellChipPressed;
    /// <summary>Raised with (spellId, variantIndex, slotRank) when a row of a spell's rank list is pressed.</summary>
    public event Action<string, int, int>? SpellRankPressed;
    /// <summary>Raised with the skill action id when a skill chip is pressed.</summary>
    public event Action<string>? SkillChipPressed;

    private Control _stack = null!;
    private Control _header = null!;
    private VBoxContainer _resources = null!;
    private CaptionButton _moveBtn = null!;
    private CaptionButton _strikeBtn = null!;
    private CaptionButton _delayBtn = null!;
    private CaptionButton _endBtn = null!;
    private Control _bar = null!;
    private ChipFlyout _flyout = null!;
    private ChipFlyout _pinned = null!;

    /// <summary>The sub-menu rows, in menu order.</summary>
    private readonly Dictionary<ActionMenuGroup, CaptionButton> _groupButtons = new();

    /// <summary>Every caption button on the bar. Their labels are plain children, so
    /// <see cref="RefreshCaptionColors"/> re-applies colours whenever Disabled changes.</summary>
    private CaptionButton[] _captions = Array.Empty<CaptionButton>();

    private HudRoot? _hud;
    private bool _interactable = true;
    private string _lastActorName = "";
    private ActionBarState _state = new();

    private const string WaitingReason = "Waiting for this ally's turn";
    private const string DelayTooltip ="Act after a combatant you pick, this round or next. The choice is final.";

    /// <summary>Tutorial gate on menu labels and sub-entry names. A refused entry shows disabled and
    /// its hotkey does nothing. A sub-menu row stays open while one of its entries is allowed. Null
    /// allows every entry. Call <see cref="RefreshCommandGate"/> after the answer changes.</summary>
    public Func<string, bool>? CommandAllowed { get; set; }

    private bool Allowed(string label) => CommandAllowed?.Invoke(label) ?? true;

    private bool Allowed(CaptionButton button) => Allowed(button.ActionText);

    /// <summary>A modal (the reaction prompt, a story box or popup) holds the HUD: menu clicks do nothing.</summary>
    private bool Blocked => _hud?.ModalActive == true;

    public DecisionSlot Decision { get; private set; } = null!;
    public Control BarPanel => _bar;
    public string ActorName => _lastActorName;

    /// <summary>Global top edge of the forecast slot at the bottom centre (its bottom edge when empty).</summary>
    public float DecisionTop => Decision.GetGlobalRect().Position.Y;

    public override void _Ready()
    {
        _stack = GetNode<Control>("%Stack");
        _header = GetNode<Control>("%Header");
        _resources = GetNode<VBoxContainer>("%Resources");
        _moveBtn = GetNode<CaptionButton>("%MoveButton");
        _strikeBtn = GetNode<CaptionButton>("%StrikeButton");
        _delayBtn = GetNode<CaptionButton>("%DelayButton");
        _autoBtn = GetNode<CaptionButton>("%AutobattleButton");
        _endBtn = GetNode<CaptionButton>("%EndButton");
        _groupButtons[ActionMenuGroup.Spells] = GetNode<CaptionButton>("%SpellsButton");
        _groupButtons[ActionMenuGroup.Abilities] = GetNode<CaptionButton>("%AbilitiesButton");
        _groupButtons[ActionMenuGroup.Skills] = GetNode<CaptionButton>("%SkillsButton");
        _groupButtons[ActionMenuGroup.Items] = GetNode<CaptionButton>("%ItemsButton");
        _bar = GetNode<Control>("%Bar");
        _flyout = GetNode<ChipFlyout>("%Flyout");
        _pinned = GetNode<ChipFlyout>("%PinnedActions");
        Decision = GetNode<DecisionSlot>("%DecisionSlot");
        _hud = HudRoot.Find(this);
        _hotkeys = new HotkeyBinds(HotkeyFile);
        Settings.KeyBindings.Watch(this, () => _reservedKeys = null);

        var captions = new List<CaptionButton> { _moveBtn, _strikeBtn, _delayBtn, _autoBtn, _endBtn };
        foreach (var (group, button) in _groupButtons)
        {
            captions.Add(button);
            button.SetKeyText("");
            button.Toggled += on => SetFlyout(on ? group : null);
        }
        _captions = captions.ToArray();
        foreach (var caption in _captions) caption.SetMinHeight(RowHeight);
        _flyout.RowHeight = RowHeight;
        _pinned.RowHeight = RowHeight;
        RefreshCaptionColors();

        _pinned.ChipPressed += OnEntryPressed;
        _flyout.ChipPressed += OnEntryPressed;
        _flyout.ChipHovered += OnEntryHovered;
        _pinned.ChipHovered += OnEntryHovered;
        Decision.ConfirmTargetsPressed += () => ConfirmTargetsPressed?.Invoke();
        Decision.ConfirmOrderPressed += () => ConfirmOrderPressed?.Invoke();

        _moveBtn.Pressed += () => { if (!Blocked) MovePressed?.Invoke(); };
        _strikeBtn.Pressed += () => { if (!Blocked) StrikePressed?.Invoke(); };
        _delayBtn.Pressed += () => { if (!Blocked) DelayPressed?.Invoke(); };
        _endBtn.Pressed += () => { if (!Blocked) EndTurnPressed?.Invoke(); };

        if (_hud != null)
            _hud.ModalChanged += modal => { if (modal) CloseFlyout(); };
        WireAutobattle();
        WireTracks();
        WireHover();
        WireDock();
    }

    /// <summary>
    /// Enable or disable the whole bar (disabled while another combatant acts). The state lives in
    /// the buttons' disabled styles, never in the bar's Modulate. Per-action state returns with the
    /// next <see cref="Render"/>.
    /// </summary>
    public void SetInteractable(bool interactable)
    {
        _interactable = interactable;
        if (!interactable)
        {
            _moveBtn.Disabled = true;
            _strikeBtn.Disabled = true;
            _delayBtn.Disabled = true;
            CloseFlyout();
            string waiting = UnavailableTooltip(WaitingReason);
            foreach (var btn in _captions)
                btn.TooltipText = waiting;
        }
        RefreshCommandGate();
        Decision.SetInteractable(interactable);
    }

    /// <summary>Re-apply <see cref="CommandAllowed"/> to the entries that do not wait for the next
    /// <see cref="Render"/>: the sub-menu rows, End Turn and an open sub-menu.</summary>
    public void RefreshCommandGate()
    {
        _endBtn.Disabled = !_interactable || !Allowed(_endBtn);
        RefreshAutobattle();
        RebuildEntries();
        RefreshCaptionColors();
    }

    /// <summary>True when the menu entry or sub-menu entry whose label starts with
    /// <paramref name="label"/> is enabled now ("Strike" also finds "Strike -5"). Dev spikes read it.</summary>
    public bool IsCommandEnabled(string label)
    {
        foreach (var button in _captions)
            if (button.ActionText.StartsWith(label, StringComparison.OrdinalIgnoreCase)) return !button.Disabled;
        foreach (var entry in _entries)
            if (entry.Chip.Name.StartsWith(label, StringComparison.OrdinalIgnoreCase)) return entry.Chip.Enabled;
        return false;
    }

    /// <summary>True when the sub-menu entry with this name would be enabled now. Dev spikes read it.</summary>
    public bool IsChipEnabled(string name)
    {
        foreach (var entry in _entries)
            if (entry.Chip.Name == name) return entry.Chip.Enabled;
        return false;
    }

    private static string UnavailableTooltip(string? reason)
        => string.IsNullOrEmpty(reason) ? "" : $"Unavailable: {reason}";

    private void RefreshCaptionColors()
    {
        // Caption labels are plain children, so they take the menu's label styles here.
        foreach (var btn in _captions)
        {
            if (btn.ActionLabel != null)
                btn.ActionLabel.ThemeTypeVariation = btn.Disabled ? ThemeNames.CommandLabelDisabled
                    : btn.ButtonPressed ? ThemeNames.CommandLabelOpen : ThemeNames.CommandLabel;
            if (btn.KeyLabel != null) btn.KeyLabel.ThemeTypeVariation = ThemeNames.CommandKey;
        }
    }

    public void SetStaged(bool staged) => Decision.SetStaged(staged);

    public void Render(ActionBarState state)
    {
        _state = state;
        RenderTracks(state.Turn);
        RenderResources(state);
        Decision.SetMoveRestriction(state.MoveRestriction);

        _moveBtn.Disabled = !_interactable || !state.CanMove || !Allowed(_moveBtn);
        _moveBtn.TooltipText = UnavailableTooltip(state.MoveDisabledReason);
        _strikeBtn.SetActionText(state.Map < 0 ? $"Strike {state.Map}" : "Strike");
        _strikeBtn.Disabled = !_interactable || !state.CanStrike || !Allowed(_strikeBtn);
        _strikeBtn.TooltipText = UnavailableTooltip(state.StrikeDisabledReason);
        _delayBtn.Disabled = !_interactable || !state.CanDelay || !Allowed(_delayBtn);
        _delayBtn.TooltipText = state.CanDelay ? DelayTooltip : UnavailableTooltip(state.DelayDisabledReason);
        _endBtn.TooltipText = "";

        bool actorChanged = state.ActorName != _lastActorName;
        _lastActorName = state.ActorName;
        if (actorChanged)
        {
            CloseFlyout();
            LoadBinds(state);
        }
        RefreshCommandGate();
    }

    private void RenderResources(ActionBarState state)
    {
        while (_resources.GetChildCount() > state.ResourcePips.Count)
        {
            var extra = _resources.GetChild(_resources.GetChildCount() - 1);
            _resources.RemoveChild(extra);
            extra.QueueFree();
        }
        while (_resources.GetChildCount() < state.ResourcePips.Count && ResourcePipScene != null)
        {
            var row = new HBoxContainer { MouseFilter = MouseFilterEnum.Ignore, Alignment = BoxContainer.AlignmentMode.End };
            row.AddChild(new Label { ThemeTypeVariation = ThemeNames.CommandKey, MouseFilter = MouseFilterEnum.Ignore });
            var pips = ResourcePipScene.Instantiate<PipRow>();
            pips.FilledVariation = ResourcePipFilled;
            pips.SpentVariation = ResourcePipSpent;
            row.AddChild(pips);
            _resources.AddChild(row);
        }
        for (int i = 0; i < _resources.GetChildCount(); i++)
        {
            var resource = state.ResourcePips[i];
            var row = _resources.GetChild(i);
            row.GetChild<Label>(0).Text = resource.Name;
            var pips = row.GetChild<PipRow>(1);
            pips.SizeFlagsVertical = SizeFlags.ShrinkCenter;
            pips.SetActionEconomy(resource.Current, resource.Max);
        }
        _header.Visible = state.ResourcePips.Count > 0;
        _resources.TooltipText = state.Resources;
    }

    public void ShowAttackPreview(Forecast? forecast) => Decision.ShowPreview(forecast);

    public void SetTargetingHint(bool targeting, bool pickingDelaySlot = false)
        => Decision.SetTargeting(targeting, pickingDelaySlot);

    public void SetMoveHint(MoveHoverView? hover) => Decision.SetMoveHover(hover);

    public void SetSpellTargetSelection(int count, int limit) => Decision.SetSpellTargetSelection(count, limit);

    public void SetSquareSelection(int count, int needed) => Decision.SetSquareSelection(count, needed);
}
