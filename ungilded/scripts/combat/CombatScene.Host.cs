using System;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Terrain;
using Ungilded.UI;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>Controls a story host uses around a fight: the HUD on its own, the story modal, the
/// result banner, a target filter, the turn end at 0 actions, log lines and a heal beat.</summary>
public partial class CombatScene
{
    /// <summary>False skips the Victory and Defeat banners; the host shows its own beat.</summary>
    [Export] public bool ResultBannerEnabled { get; set; } = true;

    /// <summary>False skips the Victory banner alone; the Defeat banner follows <see cref="DefeatBannerEnabled"/>.</summary>
    [Export] public bool VictoryBannerEnabled { get; set; } = true;

    /// <summary>True while the result banner waits for Continue. The short Victory banner does not wait.</summary>
    public bool ResultShowing => _victoryBanner.Visible && !_victoryBanner.Flashing;

    /// <summary>The Defeat banner's button text. Empty keeps the banner's own text.</summary>
    public string DefeatButtonText
    {
        get => _victoryBanner.DefeatButtonText;
        set => _victoryBanner.DefeatButtonText = value;
    }

    /// <summary>Dev use: the result banner's button text as shown.</summary>
    public string ResultButtonText => _victoryBanner.ContinueText;

    /// <summary>Dev use: press the result banner's Continue, or end the short Victory banner.</summary>
    public void ContinueResult() => _victoryBanner.PressContinue();

    private Func<ICharacter, bool>? _targetFilter;
    private bool _autoEndTurn = true;
    private bool _storyModal;

    /// <summary>
    /// Opt in to the victory banner's Restart button (hidden by default — see
    /// <see cref="VictoryBanner.SetRestartVisible"/>). Call before or after StartEncounter; the
    /// host decides, this scene doesn't know which flow it's running in.
    /// </summary>
    public void SetVictoryRestartVisible(bool visible) => _victoryBanner.SetRestartVisible(visible);

    public event Action? ResultsContinued;

    /// <summary>A turn has begun or resumed, in the encounter's runtime and before the board shows it.</summary>
    public event Action? TurnBegan;

    public void ShowRewards(Ungilded.UI.CombatResultsView results) => _victoryBanner.ShowRewards(results);

    /// <summary>
    /// Show or hide the whole fight - the 3D board and the HUD CanvasLayer, which visibility does not
    /// reach on its own. A run host parks the scene here between fights instead of freeing it: the
    /// encounter loop keeps its process mode, so a fight that is still unwinding finishes normally.
    /// </summary>
    public void SetPresentationVisible(bool visible)
    {
        Visible = visible;
        _hud.Visible = visible;
        _introLayer.Visible = visible;
    }

    /// <summary>
    /// Toggle AI control for every player unit of the CURRENT encounter. The session hands off a
    /// turn that is already parked, so this works whenever it is called. Headless spikes use it to
    /// play a fight through with no input.
    /// </summary>
    public void SetAllPlayerAi(bool aiControlled) => InEncounter(() =>
    {
        if (_session == null) return;
        foreach (var unit in _session.Team1)
        {
            if (_session.IsAlly(unit)) continue;
            _session.SetAiToggle(unit, aiControlled);
        }
    });

    /// <summary>True while the current actor is under player control (its bands are showing).</summary>
    public bool IsPlayerTurn =>
        _session != null && _session.CurrentActor is { } actor && _session.IsPlayerControlled(actor);

    /// <summary>False drops a creature from Strike, skill and bomb target sets. Applies to the
    /// running encounter and every later one until it is cleared.</summary>
    public Func<ICharacter, bool>? TargetFilter
    {
        get => _targetFilter;
        set
        {
            _targetFilter = value;
            if (_controller != null) _controller.TargetFilter = value;
        }
    }

    /// <summary>False keeps a hero's turn open at 0 actions until End Turn is chosen.</summary>
    public bool AutoEndTurn
    {
        get => _autoEndTurn;
        set
        {
            _autoEndTurn = value;
            if (_controller != null) _controller.AutoEndTurn = value;
        }
    }

    private Action<PlayerOrder>? _beforePlayerCommand;

    /// <summary>Runs as the player commits an order: an action starts, End Turn, or an accepted
    /// reaction prompt. Every hover preview of that order has already run. The order names its
    /// target for a Strike, a bomb and a reaction.</summary>
    public Action<PlayerOrder>? BeforePlayerCommand
    {
        get => _beforePlayerCommand;
        set
        {
            _beforePlayerCommand = value;
            if (_controller != null) _controller.BeforeCommand = value;
        }
    }

    /// <summary>The combatant with this engine id in the running encounter, or null.</summary>
    private ICharacter? CombatantById(int? id)
        => id is not { } wanted || _session == null ? null
            : _session.Team1.Concat(_session.Team2).FirstOrDefault(c => c.UniqueId == wanted);

    private void ApplyHostControls()
    {
        _controller.TargetFilter = _targetFilter;
        _controller.AutoEndTurn = _autoEndTurn;
        _controller.BeforeCommand = _beforePlayerCommand;
    }

    /// <summary>Show or hide the HUD only; the board stays.</summary>
    public void SetHudVisible(bool visible) => _hud.Visible = visible;

    public bool HudVisible => _hud.Visible;

    /// <summary>Hold the HUD's modal state while a story box or popup covers the fight, so the
    /// board, the menu and the hotkeys take no input.</summary>
    public void SetStoryModal(bool open)
    {
        if (_storyModal == open) return;
        _storyModal = open;
        if (open) _tacticalHud.PushModal();
        else _tacticalHud.PopModal();
    }

    /// <summary>One combat log row with no roll behind it.</summary>
    public void AppendLog(string message, bool isDetail = false)
        => _log.AppendEntry(message, (int)CombatLogSeverity.Info, isDetail);

    /// <summary>One combat log row the dice panel reads as a check ("Medicine: 14 + 4 = 18 vs DC 15 → Success").
    /// With <paramref name="plate"/> false the row waits for the <see cref="ShowCheckPlate"/> that follows.</summary>
    public void AppendCheckLog(string message, bool plate = true)
    {
        var spot = _log.AppendEntry(message, (int)CombatLogSeverity.Info, true, showRoll: plate);
        if (plate) return;
        _log.SetHeld(spot, true);
        _heldChecks.Add(spot);
    }

    private readonly System.Collections.Generic.List<LogSpot> _heldChecks = new();

    /// <summary>Raised as the dice panel takes a plate from <see cref="ShowCheckPlate"/>.</summary>
    public event Action<CombatRoll>? CheckPlateShown;

    /// <summary>One dice plate for a check made several times: the last roll, with every total
    /// listed. <paramref name="checkLine"/> is the last roll's check row; <paramref name="context"/>
    /// the action it belongs to.</summary>
    public void ShowCheckPlate(string checkLine, System.Collections.Generic.IReadOnlyList<int> totals, string context)
    {
        if (CombatRoll.Parse(checkLine) is not { } roll) return;
        roll = roll with { Totals = totals, Card = _log.Cards.Read(roll, context) };
        CheckPlateShown?.Invoke(roll);
        _ = RevealChecks(_dice.ShowRoll(roll, context, place: _heldChecks.LastOrDefault()));
    }

    /// <summary>The log prints the checks once their die has landed.</summary>
    private async Task RevealChecks(Task landed)
    {
        var spots = _heldChecks.ToList();
        _heldChecks.Clear();
        await landed;
        // The result flies to the last of them; the lines before it are done.
        if (IsInstanceValid(_log)) foreach (var spot in spots.SkipLast(1)) _log.SetHeld(spot, false);
        await _dice.WaitForLandingAsync();
        if (IsInstanceValid(_log) && spots.Count > 0) _log.SetHeld(spots[^1], false);
    }

    /// <summary>Wait until the plate on show has reached its outcome and is in the log.</summary>
    public async Task WaitForRollPlates()
    {
        await _dice.WaitForResultsAsync();
        await _dice.WaitForLandingAsync();
    }

    /// <summary>The turn rows show every unit's conditions as the trackers hold them now, for a host
    /// that changed conditions after the fight's last event played.</summary>
    public void SyncConditionMarks() => _strip.SyncConditions();

    /// <summary>The Treat Wounds wrap, the +N floater and the HP bar for healing applied outside an
    /// action. The session's journal recorded the heal; claiming it keeps a later flush from playing
    /// it a second time.</summary>
    public Task PresentHeal(ICharacter healer, ICharacter target, int amount)
    {
        if (_presenter == null || amount <= 0) return Task.CompletedTask;
        var heal = new BattleEvent
        {
            Type = BattleEventType.Healed,
            Source = healer,
            Target = target,
            IntValue = amount,
        };
        _session?.ClaimPresented(heal);
        return InEncounter(() => _presenter.Present(heal));
    }

    /// <summary>Frame two units as an attack frames its attacker and target. The next HP change or
    /// <see cref="UnframeUnits"/> brings the planning view back.</summary>
    public void FrameUnits(ICharacter from, ICharacter to)
    {
        var heights = _board.Heights;
        _cameraRig.FrameAction(GridSpace.CreatureToWorld(from.GridPosition, from.TileWidth, heights),
            GridSpace.CreatureToWorld(to.GridPosition, to.TileWidth, heights));
    }

    /// <summary>The way a unit's token faces, x east and y south.</summary>
    public Vector2 FacingOf(ICharacter unit) => _board.Units.TryGetValue(unit.UniqueId, out var token) ? token.Facing : Vector2.Zero;

    /// <summary>Whether a creature's token is drawn looking left. It keeps its side when it faces straight up or down the screen.</summary>
    public bool LooksLeft(ICharacter unit) => _board.Units.TryGetValue(unit.UniqueId, out var token) && token.LooksLeft;

    /// <summary>Let a creature that has just joined come into sight now, with no effect of its own to wait for.</summary>
    public void ShowArrivals() => _presenter.ShowWaiting();

    public void UnframeUnits() => _cameraRig.RestorePlanningView();

    /// <summary>Dev use: true while the reaction prompt waits for a choice.</summary>
    public bool ReactionPromptOpen => _selection.PromptOpen;

    /// <summary>Dev use: answer the open reaction prompt as its buttons do.</summary>
    public void ChooseReaction(bool use) => _reactionPrompt.Choose(use);
}
